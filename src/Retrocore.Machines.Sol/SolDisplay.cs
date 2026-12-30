// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;

namespace Retrocore.Machines.Sol;

/// <summary>
///  The Sol video display section: 16 rows of 64 characters in 1 KB of static display RAM at <c>$CC00</c>–<c>$CFFF</c>,
///  rendered as 9×13 dot cells at <c>576×208</c> active resolution with hardware scrolling, window-shade top blanking,
///  the 250 ms scroll timer, horizontal scan-advance status, and CPU access contention blanking
///  (<em>Sol Systems Manual</em>, 730000, 4th printing, Feb 1978, §8.5.4 pp. VIII-22..33, Figures 8-1..8-6;
///  schematic <c>102002</c>, Sheet 4, p. X-17).
/// </summary>
/// <remarks>
///  <para>
///   Runs on demand inside the device: <see cref="Clock"/> only counts owed CPU cycles (capped at 4,096),
///   <see cref="Status"/> (<c>IN $FE</c>) computes scroll-timer and <c>SCAN ADV</c> bits in <c>O(1)</c> from the total
///   elapsed dot count without forcing pixel rendering, and state mutations (<c>OUT $FE</c>, display RAM reads/writes,
///   option changes, and <see cref="Render"/> with <c>scanned: true</c>) settle the elapsed character cells first.
///  </para>
/// </remarks>
public sealed class SolDisplay : IVideoSource, ICharacterSet
{
    /// <summary>
    ///  The starting address of the 1 KB onboard display RAM (<c>U14</c>–<c>U21</c>, p. VIII-12; <c>102002</c> Sheet 4,
    ///  p. X-17).
    /// </summary>
    public const ushort BaseAddress = 0xCC00;

    /// <summary>
    ///  The size of the onboard display RAM in bytes (16 rows × 64 columns = 1,024 bytes).
    /// </summary>
    public const int RamSize = 0x400;

    // Maximum deferred CPU clocks before forcing a scanout catch-up.
    private const int ClockBatch = 4096;

    // Dot in the frame where the last active scanline (207) finishes and the completed picture is latched.
    private const int ShownEndDot = SolTiming.ActiveHeight * SolTiming.DotsPerLine;

    // First dot offset within a scanline at which active character column 0's LOAD CLOCK fires (13 * 9 = 117; Fig. 8-4).
    private const int FirstActiveDotInLine = SolTiming.FirstActiveColumn * SolTiming.DotsPerCharacter;

    // Last dot offset within a scanline at which active character column 63's LOAD CLOCK fires ((13 + 63) * 9 = 684).
    private const int LastActiveCellDotInLine =
        (SolTiming.FirstActiveColumn + SolTiming.ActiveColumns - 1) * SolTiming.DotsPerCharacter;

    // Dot offset within a scanline where U33 pin 11 (QD, SCAN ADV) asserts (column 77 * 9 = 693).
    private const int ScanAdvanceDotInLine = SolTiming.ScanAdvanceColumn * SolTiming.DotsPerCharacter;

    // Duration of MEM GO contention during an onboard display RAM access: 3 base states + 1 wait state = 4 CPU cycles
    // (28 dot clocks). On 102002 Sheet 4 (p. X-17; §8.5.4 p. VIII-28), MEM GO holds address mux U44 on the CPU bus and
    // forces character latches U26/U27 to $20 across the entire 28-dot pulse, so any active column (dots 117..684)
    // whose LOAD CLOCK falls inside [accessDot, accessDot + 28) latches $20—including an access that begins late in
    // left blanking (e.g. dot 112..140) and is still holding MEM GO when column 0's LOAD CLOCK fires at dot 117.
    private const ulong ContentionDots = 4 * SolTiming.DotsPerCpuCycle;

    // 9-bit mask covering all horizontal dots of a character cell (bits 8..0 for dx = 0..8).
    private const int FullCellMask = 0x1FF;

    private static readonly uint s_on = Rgba(0xF0, 0xF0, 0xF0);
    private static readonly uint s_off = Rgba(0x10, 0x10, 0x10);

    private readonly byte[] _ram = new byte[RamSize];
    private readonly byte[] _characterGenerator;
    private readonly uint[] _workingFrame = new uint[SolTiming.ActiveWidth * SolTiming.ActiveHeight];
    private readonly uint[] _completedFrame = new uint[SolTiming.ActiveWidth * SolTiming.ActiveHeight];

    private ulong _settledDots;
    private int _owed;
    private ulong _scrollTimerEndDots;
    private ulong _blankUntilDot;
    private bool _hasCompletedFrame;

    /// <summary>
    ///  Creates the Sol video display section.
    /// </summary>
    /// <param name="configuration">The Sol configuration switches.</param>
    /// <param name="characterGenerator">The 2,048-byte character generator ROM (<c>U25</c>).</param>
    /// <exception cref="ArgumentException">
    ///  <paramref name="characterGenerator"/> is not <see cref="SolCharacterPatterns.RomSize"/> bytes.
    /// </exception>
    internal SolDisplay(SolConfiguration configuration, ReadOnlySpan<byte> characterGenerator)
    {
        ArgumentNullException.ThrowIfNull(configuration);
        if (characterGenerator.Length != SolCharacterPatterns.RomSize)
        {
            throw new ArgumentException(
                $"The character generator ROM is {SolCharacterPatterns.RomSize} bytes, not {characterGenerator.Length}.",
                nameof(characterGenerator));
        }

        _characterGenerator = [.. characterGenerator];
        BlankControlCharacters = configuration.BlankControlCharacters;
        ReverseVideo = configuration.ReverseVideo;
        Cursor = configuration.Cursor;
        _workingFrame.AsSpan().Fill(s_off);
        _completedFrame.AsSpan().Fill(s_off);
    }

    /// <summary>
    ///  Gets the display RAM row (<c>0</c>–<c>15</c>) shown at the first unblanked screen row, latched by bits
    ///  <c>0</c>–<c>3</c> of <c>OUT $FE</c> (<c>U2</c>, <c>102002</c> Sheet 4, p. X-17).
    /// </summary>
    public byte TopRow { get; private set; }

    /// <summary>
    ///  Gets the number of top screen rows (<c>0</c>–<c>15</c>) blanked by the "window shade" <c>PRE BLANK</c> counter,
    ///  latched by bits <c>4</c>–<c>7</c> of <c>OUT $FE</c> (<c>U13</c> and <c>U11</c>, p. VIII-32; <c>102002</c>
    ///  Sheet 4, p. X-17).
    /// </summary>
    public byte FirstDisplayedRow { get; private set; }

    /// <summary>
    ///  Gets or sets whether control characters (<c>$00</c>–<c>$1F</c>) are blanked on screen (<c>S1-3</c>,
    ///  <c>U61</c>/<c>U41</c> <c>CLR*</c> on <c>102002</c> Sheet 4, p. X-17).
    /// </summary>
    public bool BlankControlCharacters
    {
        get;
        set
        {
            CatchUp();
            field = value;
        }
    }

    /// <summary>
    ///  Gets or sets whether video polarity is reversed (<c>S1-4</c>, <c>U74</c> XOR on <c>102002</c> Sheet 4,
    ///  p. X-17).
    /// </summary>
    public bool ReverseVideo
    {
        get;
        set
        {
            CatchUp();
            field = value;
        }
    }

    /// <summary>
    ///  Gets or sets the cursor display mode (<c>S1-5</c> BLINK and <c>S1-6</c> SOLID, p. VIII-32; <c>102002</c>
    ///  Sheet 4, p. X-17).
    /// </summary>
    public SolCursorMode Cursor
    {
        get;
        set
        {
            CatchUp();
            field = value;
        }
    }

    /// <summary>
    ///  Gets or sets whether CPU accesses to <c>$CC00</c>–<c>$CFFF</c> during active scanout force character latches
    ///  <c>U26</c>/<c>U27</c> to blank space <c>$20</c> (<c>MEM GO</c>, p. VIII-28; <c>102002</c> Sheet 4, p. X-17).
    /// </summary>
    public bool ShowContention
    {
        get;
        set
        {
            CatchUp();
            field = value;
        }
    } = true;

    /// <summary>
    ///  Gets the total dot clocks elapsed since power-up.
    /// </summary>
    public ulong TotalDots => _settledDots + ((ulong)_owed * SolTiming.DotsPerCpuCycle);

    /// <summary>
    ///  Gets the number of complete video frames elapsed since power-up.
    /// </summary>
    public ulong Frames => TotalDots / SolTiming.DotsPerFrame;

    /// <summary>
    ///  Gets the current dot position (<c>0</c>–<c>238,679</c>) within the active frame.
    /// </summary>
    public int DotInFrame => (int)(TotalDots % SolTiming.DotsPerFrame);

    /// <summary>
    ///  Gets the current CPU clock offset within the active frame.
    /// </summary>
    public int CycleInFrame => DotInFrame / SolTiming.DotsPerCpuCycle;

    /// <summary>
    ///  Gets whether the 250 ms scroll-timer one-shot (<c>U102</c>/<c>U88</c>, p. VIII-33; <c>102002</c> Sheet 4,
    ///  p. X-17) is currently active.
    /// </summary>
    public bool ScrollTimerRunning => TotalDots < _scrollTimerEndDots;

    /// <summary>
    ///  Gets whether the horizontal scan counter is in the scan-advance interval (character columns <c>77</c>–<c>101</c>,
    ///  <c>U33</c> pin 11 <c>QD</c>, <c>102002</c> Sheet 4, p. X-17).
    /// </summary>
    public bool IsScanAdvance => (DotInFrame % SolTiming.DotsPerLine) >= ScanAdvanceDotInLine;

    /// <summary>
    ///  Gets the display status byte read at port <c>$FE</c>: bit 0 is <c>OK SCR</c> (<c>1</c> while the 250 ms scroll
    ///  one-shot runs, <c>0</c> when expired), bit 1 is <c>SCAN ADV</c> (<c>1</c> during columns <c>77</c>–<c>101</c>),
    ///  and bits <c>2</c>–<c>7</c> float high (<c>$FC</c>) (Table 8-1, p. VIII-20; §8.5.4 p. VIII-33; <c>102002</c>
    ///  Sheet 4, p. X-17).
    /// </summary>
    public byte Status =>
        (byte)(0xFC | (IsScanAdvance ? 0x02 : 0x00) | (ScrollTimerRunning ? 0x01 : 0x00));

    /// <inheritdoc/>
    public int Width => SolTiming.ActiveWidth;

    /// <inheritdoc/>
    public int Height => SolTiming.ActiveHeight;

    /// <inheritdoc/>
    public int CyclesPerFrame => SolTiming.CyclesPerFrame;

    /// <inheritdoc/>
    int ICharacterSet.CharacterWidth => 8;

    /// <inheritdoc/>
    int ICharacterSet.CharacterHeight => SolTiming.LinesPerRow;

    /// <summary>
    ///  Advances the display by one CPU clock state (7 dot clocks), deferring scanout until observed or batched.
    /// </summary>
    internal void Clock()
    {
        if (++_owed == ClockBatch)
        {
            CatchUp();
        }
    }

    /// <summary>
    ///  Writes port <c>$FE</c>: settles elapsed dots, latches <see cref="TopRow"/> (bits <c>0</c>–<c>3</c>) and
    ///  <see cref="FirstDisplayedRow"/> (bits <c>4</c>–<c>7</c>), and retriggers the 250 ms scroll-timer one-shot
    ///  (§8.5.4 pp. VIII-32..33; <c>102002</c> Sheet 4, p. X-17).
    /// </summary>
    /// <param name="value">The control byte written to port <c>$FE</c>.</param>
    public void WriteControl(byte value)
    {
        CatchUp();
        TopRow = (byte)(value & 0x0F);
        FirstDisplayedRow = (byte)((value >> 4) & 0x0F);
        _scrollTimerEndDots = _settledDots + SolTiming.ScrollTimerDots;
    }

    /// <summary>
    ///  Reads a byte from onboard display RAM (<c>$CC00</c>–<c>$CFFF</c>) on a CPU bus cycle, recording <c>MEM GO</c>
    ///  contention blanking across the 4-state access (§8.5.4 p. VIII-28; <c>102002</c> Sheet 4, p. X-17).
    /// </summary>
    /// <param name="offset">The offset from <see cref="BaseAddress"/>.</param>
    /// <returns>The byte stored in display RAM.</returns>
    public byte ReadRam(int offset)
    {
        CatchUp();
        if (ShowContention)
        {
            _blankUntilDot = Math.Max(_blankUntilDot, _settledDots + ContentionDots);
        }

        return _ram[offset & (RamSize - 1)];
    }

    /// <summary>
    ///  Writes a byte to onboard display RAM (<c>$CC00</c>–<c>$CFFF</c>) on a CPU bus cycle, settling prior dots and
    ///  recording <c>MEM GO</c> contention blanking across the 4-state access (§8.5.4 p. VIII-28; <c>102002</c>
    ///  Sheet 4, p. X-17).
    /// </summary>
    /// <param name="offset">The offset from <see cref="BaseAddress"/>.</param>
    /// <param name="value">The byte to store.</param>
    public void WriteRam(int offset, byte value)
    {
        CatchUp();
        if (ShowContention)
        {
            _blankUntilDot = Math.Max(_blankUntilDot, _settledDots + ContentionDots);
        }

        _ram[offset & (RamSize - 1)] = value;
    }

    /// <summary>
    ///  Reads display RAM without side effects or contention blanking.
    /// </summary>
    /// <param name="offset">The offset from <see cref="BaseAddress"/>.</param>
    /// <returns>The byte stored in display RAM.</returns>
    public byte PeekRam(int offset) => _ram[offset & (RamSize - 1)];

    /// <summary>
    ///  Writes display RAM for debugger inspection without triggering <c>MEM GO</c> contention blanking.
    /// </summary>
    /// <param name="offset">The offset from <see cref="BaseAddress"/>.</param>
    /// <param name="value">The byte to store.</param>
    public void PokeRam(int offset, byte value)
    {
        CatchUp();
        _ram[offset & (RamSize - 1)] = value;
    }

    /// <summary>
    ///  Resets transient timer state on <c>POC*</c>. Static display RAM (<c>U14</c>–<c>U21</c>) and scroll latches
    ///  <c>U2</c>/<c>U13</c> (which have no <c>POC*</c> clear pin on <c>102002</c> Sheet 4, p. X-17) retain their
    ///  values until cleared by firmware.
    /// </summary>
    public void Reset()
    {
        CatchUp();
        _scrollTimerEndDots = 0;
        _blankUntilDot = 0;
    }

    /// <summary>
    ///  Gets the 64 characters currently mapped to a visible screen row (<c>0</c>–<c>15</c>), with spaces for blanked
    ///  rows, control codes, and <c>$7F</c>, and bit 7 stripped.
    /// </summary>
    /// <param name="screenRow">The screen row from the top, <c>0</c> to <c>15</c>.</param>
    /// <returns>The 64-character row text.</returns>
    /// <exception cref="ArgumentOutOfRangeException">
    ///  <paramref name="screenRow"/> is outside <c>0</c>–<c>15</c>.
    /// </exception>
    public string RowText(int screenRow)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(screenRow);
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual(screenRow, SolTiming.ActiveRows);
        if (screenRow < FirstDisplayedRow)
        {
            return new string(' ', SolTiming.ActiveColumns);
        }

        // On 102002 Sheet 4 (p. X-17), U11 holds PRE BLANK active across rows 0..FirstDisplayedRow - 1, which also
        // holds U1 (74LS193 Beginning Address Counter, pin 11 LOAD*) parallel-loaded with TopRow until row
        // FirstDisplayedRow begins.
        int ramRow = (TopRow + screenRow - FirstDisplayedRow) & 0x0F;
        int rowBase = ramRow << 6;
        char[] chars = new char[SolTiming.ActiveColumns];
        for (int column = 0; column < chars.Length; column++)
        {
            char character = Character(_ram[rowBase + column]);
            chars[column] = character == '\0' ? ' ' : character;
        }

        return new string(chars);
    }

    /// <summary>
    ///  Gets the 64 characters currently mapped to a visible screen row (<c>0</c>–<c>15</c>).
    /// </summary>
    /// <param name="row">The screen row from the top, <c>0</c> to <c>15</c>.</param>
    /// <returns>The 64-character row text.</returns>
    public string Line(int row) => RowText(row);

    /// <inheritdoc/>
    public void Render(Span<byte> pixels, bool scanned)
    {
        IVideoSource.ThrowIfNotFrame(pixels, Width, Height);
        Span<uint> output = MemoryMarshal.Cast<byte, uint>(pixels);
        if (scanned)
        {
            CatchUp();
            (_hasCompletedFrame ? _completedFrame : _workingFrame).AsSpan().CopyTo(output);
            return;
        }

        bool cursorVisible = IsCursorVisible(Frames);
        uint on = s_on;
        uint off = s_off;
        for (int screenRow = 0; screenRow < SolTiming.ActiveRows; screenRow++)
        {
            bool preBlank = screenRow < FirstDisplayedRow;
            int rowBase = ((TopRow + screenRow - FirstDisplayedRow) & 0x0F) << 6;
            for (int dy = 0; dy < SolTiming.LinesPerRow; dy++)
            {
                int scan = (screenRow * SolTiming.LinesPerRow) + dy;
                Span<uint> line = output.Slice(scan * SolTiming.ActiveWidth, SolTiming.ActiveWidth);
                if (preBlank)
                {
                    line.Fill(ReverseVideo ? on : off);
                    continue;
                }

                for (int column = 0; column < SolTiming.ActiveColumns; column++)
                {
                    int pattern = CellPattern(_ram[rowBase + column], dy, cursorVisible);
                    WriteCellPixels(line.Slice(column * SolTiming.DotsPerCharacter, SolTiming.DotsPerCharacter), pattern);
                }
            }
        }
    }

    /// <inheritdoc/>
    public bool IsLit(byte code, int line, int pixel, bool flashed)
    {
        if ((uint)line >= SolTiming.LinesPerRow || (uint)pixel >= SolTiming.DotsPerCharacter)
        {
            return false;
        }

        bool cursorVisible = Cursor == SolCursorMode.Solid || (Cursor == SolCursorMode.Blinking && !flashed);
        int pattern = CellPattern(code, line, cursorVisible);
        return (pattern & (0x100 >> pixel)) != 0;
    }

    /// <inheritdoc/>
    public char Character(byte code)
    {
        int ascii = code & 0x7F;
        return ascii is >= 0x20 and < 0x7F ? (char)ascii : '\0';
    }

    private void CatchUp()
    {
        int clocks = _owed;
        if (clocks == 0)
        {
            return;
        }

        _owed = 0;
        ulong fromDot = _settledDots;
        ulong toDot = fromDot + ((ulong)clocks * SolTiming.DotsPerCpuCycle);
        _settledDots = toDot;
        ScanRange(fromDot, toDot);
    }

    private void ScanRange(ulong fromDot, ulong toDot)
    {
        ulong dot = fromDot;
        while (dot < toDot)
        {
            ulong frame = dot / SolTiming.DotsPerFrame;
            ulong frameStart = frame * SolTiming.DotsPerFrame;
            int dotInFrame = (int)(dot - frameStart);
            if (dotInFrame >= ShownEndDot)
            {
                // Vertical blanking after scanline 207 has already latched _completedFrame.
                dot = Math.Min(toDot, frameStart + SolTiming.DotsPerFrame);
                continue;
            }

            int scan = dotInFrame / SolTiming.DotsPerLine;
            int dotInLine = dotInFrame - (scan * SolTiming.DotsPerLine);
            ulong lineStart = frameStart + (ulong)(scan * SolTiming.DotsPerLine);
            ulong nextLine = lineStart + SolTiming.DotsPerLine;
            if (dotInLine > LastActiveCellDotInLine)
            {
                if (toDot < nextLine)
                {
                    break;
                }

                dot = nextLine;
                if (scan == SolTiming.ActiveHeight - 1)
                {
                    _workingFrame.AsSpan().CopyTo(_completedFrame);
                    _hasCompletedFrame = true;
                }

                continue;
            }

            int offsetFromActive = Math.Max(0, dotInLine - FirstActiveDotInLine);
            int firstColumn = (offsetFromActive + (SolTiming.DotsPerCharacter - 1)) / SolTiming.DotsPerCharacter;
            ulong activeStart = lineStart + FirstActiveDotInLine;
            ulong firstCellDot = activeStart + (ulong)(firstColumn * SolTiming.DotsPerCharacter);
            if (firstCellDot >= toDot)
            {
                break;
            }

            ulong maxOffsetFromActive = (toDot - 1) - activeStart;
            int lastColumn = (int)Math.Min(
                (ulong)(SolTiming.ActiveColumns - 1),
                maxOffsetFromActive / SolTiming.DotsPerCharacter);

            DrawScanColumns(frame, scan, activeStart, firstColumn, lastColumn);

            if (lastColumn < SolTiming.ActiveColumns - 1 || toDot < nextLine)
            {
                break;
            }

            dot = nextLine;
            if (scan == SolTiming.ActiveHeight - 1)
            {
                _workingFrame.AsSpan().CopyTo(_completedFrame);
                _hasCompletedFrame = true;
            }
        }
    }

    private void DrawScanColumns(ulong frame, int scan, ulong activeStart, int firstColumn, int lastColumn)
    {
        int screenRow = scan / SolTiming.LinesPerRow;
        int dy = scan - (screenRow * SolTiming.LinesPerRow);
        Span<uint> line = _workingFrame.AsSpan(scan * SolTiming.ActiveWidth, SolTiming.ActiveWidth);

        if (screenRow < FirstDisplayedRow)
        {
            int startPixel = firstColumn * SolTiming.DotsPerCharacter;
            int pixelCount = (lastColumn - firstColumn + 1) * SolTiming.DotsPerCharacter;
            line.Slice(startPixel, pixelCount).Fill(ReverseVideo ? s_on : s_off);
            return;
        }

        // U11's PRE BLANK holds U1 (74LS193) parallel-loaded with TopRow until screenRow reaches FirstDisplayedRow.
        int rowBase = ((TopRow + screenRow - FirstDisplayedRow) & 0x0F) << 6;
        bool cursorVisible = IsCursorVisible(frame);
        bool checkContention = ShowContention && activeStart < _blankUntilDot;

        for (int column = firstColumn; column <= lastColumn; column++)
        {
            ulong cellDot = activeStart + (ulong)(column * SolTiming.DotsPerCharacter);
            byte code = checkContention && cellDot < _blankUntilDot ? (byte)0x20 : _ram[rowBase + column];
            int pattern = CellPattern(code, dy, cursorVisible);
            WriteCellPixels(line.Slice(column * SolTiming.DotsPerCharacter, SolTiming.DotsPerCharacter), pattern);
        }
    }

    private bool IsCursorVisible(ulong frame) => Cursor switch
    {
        SolCursorMode.Solid => true,
        SolCursorMode.Blinking => ((frame / SolTiming.CursorBlinkHalfPeriodFrames) & 1) == 0,
        _ => false,
    };

    // Computes the 9-bit horizontal dot mask (bit 8 leftmost dx = 0, bit 0 rightmost dx = 8) for one scanline of a
    // character cell per 102002 Sheet 4 (U25, U40, U41, U61, U74) and §8.5.4 pp. VIII-24..32.
    private int CellPattern(byte code, int dy, bool cursorVisible)
    {
        int glyphCode = code & 0x7F;
        byte glyphByte = 0;

        // U40 counts 15, 0, 1, ..., 11 across dy = 0..12: dy = 0 (count 15) is always blanked.
        if (dy > 0 && !(BlankControlCharacters && glyphCode < 0x20))
        {
            if (SolCharacterPatterns.IsDescender(glyphCode))
            {
                // Descenders (, ; g j p q y) are blank for dy = 1..3 (U40 = 0..2) and read rows 0..8 on dy = 4..12.
                if (dy >= 4)
                {
                    glyphByte = _characterGenerator[(glyphCode << 4) + (dy - 4)];
                }
            }
            else if (dy <= 9)
            {
                // Non-descenders read rows 0..8 on dy = 1..9 (U40 = 0..8) and are blank on dy = 10..12.
                glyphByte = _characterGenerator[(glyphCode << 4) + (dy - 1)];
            }
        }

        // Bits 7..1 of the ROM byte shift out as dx = 0..6; U41's grounded SER/PH inputs supply two blank dots dx = 7..8.
        int pattern = (glyphByte & 0xFE) << 1;
        if ((code & 0x80) != 0 && cursorVisible)
        {
            pattern ^= FullCellMask;
        }

        if (ReverseVideo)
        {
            pattern ^= FullCellMask;
        }

        return pattern;
    }

    private static void WriteCellPixels(Span<uint> cell, int pattern)
    {
        if (pattern == 0)
        {
            cell.Fill(s_off);
            return;
        }

        if (pattern == FullCellMask)
        {
            cell.Fill(s_on);
            return;
        }

        cell[0] = (pattern & 0x100) != 0 ? s_on : s_off;
        cell[1] = (pattern & 0x080) != 0 ? s_on : s_off;
        cell[2] = (pattern & 0x040) != 0 ? s_on : s_off;
        cell[3] = (pattern & 0x020) != 0 ? s_on : s_off;
        cell[4] = (pattern & 0x010) != 0 ? s_on : s_off;
        cell[5] = (pattern & 0x008) != 0 ? s_on : s_off;
        cell[6] = (pattern & 0x004) != 0 ? s_on : s_off;
        cell[7] = (pattern & 0x002) != 0 ? s_on : s_off;
        cell[8] = (pattern & 0x001) != 0 ? s_on : s_off;
    }

    private static uint Rgba(byte red, byte green, byte blue) =>
        (uint)(red | (green << 8) | (blue << 16) | (0xFF << 24));
}