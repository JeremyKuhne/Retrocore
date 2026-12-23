// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Alto;

namespace Retrocore.Machines.Alto;

/// <summary>
///  The Alto II's display controller: the sync generator, the wakeups of the display's three tasks, the cursor task
///  and the memory refresh task, the 16-word buffer, the cursor, and the picture they make.
/// </summary>
/// <remarks>
///  <para>
///   From the <i>Alto Hardware Manual</i> (May 1979), sections 4.1-4.4, and the display control board's schematics
///   (drawing 216339G, see <see cref="AltoDisplayProms"/>), whose sync generator runs from the PROMs built there.
///   The board's clock and the processor's are separate oscillators, but their nominal rates make one sync state 7
///   processor cycles exactly, a scan line 224; this runs on the processor's cycles.
///  </para>
///  <para>
///   The wakeups follow the "Wakeups" sheet (PDF page 5). At the start of each field's vertical blank (VBLANKPULSE)
///   the vertical task (DVT) and the horizontal task (DHT) are woken, and DHT's and the cursor task's blocks are
///   cleared. DVT's and DHT's wakeups end when the task runs (DVTAC, DHTAC), so they run until they <c>TASK</c>; DHT is
///   woken again whenever the word task (DWT) blocks, unless DHT has blocked. DWT is woken while it hasn't blocked, DHT
///   hasn't blocked, the buffer holds fewer than 12 words (STOPWAKE) and the field isn't blanked; SCANEND, at the end
///   of each line, empties the buffer and clears its block. The cursor task (CURT) is woken once a line, at SCANEND,
///   until it runs, unless it has blocked this field. DWT's and CURT's wakeups pass through a latch (A18), so they
///   reach the processor a cycle late. The memory refresh task (MRT) is woken at the start of each horizontal sync
///   (SWAKMRT, once a line, the manual's 38.08 microseconds) and blocks itself; the Alto I's never blocks, and its
///   wakeup ends with its refresh cycle (<see cref="EndRefreshWakeup"/>).
///  </para>
///  <para>
///   A line is shown from the end of horizontal blank to SCANEND, 26 sync states, 624 bit clocks: the bit clock
///   (20.16 MHz, the manual's 50 ns, or half that in low resolution) takes a word from the buffer every 16 bits. The
///   first word taken is the line's first 16 points; the 1-word buffer and shift register between the buffer and the
///   screen delay every word alike, so they aren't modeled. A word taken from an empty buffer shows as 0, an
///   assumption. SETMODE's resolution and polarity take effect at SCANEND (the "Video Bit Clock" sheet latches them
///   with CLRBUF), from the next line. SETMODE takes the resolution from bus bit 0 and the polarity from bit 1 as
///   section 4.2 says, which ROM0's branch on the resolution bit confirms; that sheet's signal names give them the
///   other way round.
///  </para>
///  <para>
///   The cursor's X position (<c>XPREG&lt;-</c>) loads bits 6-15 of the bus into a counter that the bit clock counts
///   to 1024, when the cursor's 16 bits (<c>CSR&lt;-</c>) start to shift out ("Cursor" sheet); ROM0 loads it with x
///   XOR 177777B, so the cursor starts x + 1 bit clocks after the counting does, and x = -1 keeps it off the line.
///   The schematics don't settle that one bit clock against the picture's own delays, which aren't modeled either, so
///   the cursor is placed at point x, as section 4.4's coordinates mean; that placement is an assumption. The cursor
///   counts at 50 ns in either resolution (section 4.4), and its bits are ORed with the picture's before the polarity,
///   so it takes the line's polarity. The values used for a line are those the cursor task left at the line's start.
///  </para>
/// </remarks>
public sealed class AltoDisplay : IVideoSource
{
    /// <summary>
    ///  The points on a line.
    /// </summary>
    public const int Width = 606;

    /// <summary>
    ///  The lines on the screen, both fields.
    /// </summary>
    public const int Height = 808;

    /// <summary>
    ///  The processor cycles in a sync state.
    /// </summary>
    public const int CyclesPerState = 7;

    /// <summary>
    ///  The processor cycles in a scan line.
    /// </summary>
    public const int CyclesPerLine = 32 * CyclesPerState;

    /// <summary>
    ///  The lines in a field.
    /// </summary>
    public const int LinesPerField = Height / 2;

    // Opaque RGBA as little-endian words: R in the low byte, A in the high.
    private const uint Black = 0xFF00_0000;
    private const uint White = 0xFFFF_FFFF;

    // F2 functions (appendix A).
    private const int DisplayDataFunction = 0x8;
    private const int SetModeFunction = 0x9;
    private const int EvenFieldFunction = 0x8;
    private const int CursorPositionFunction = 0x8;
    private const int CursorBitsFunction = 0x9;

    // Bit clocks are counted in sevenths: a processor cycle is 24 / 7 of them.
    private const int BitUnitsPerCycle = 24;
    private const int HighResolutionWordUnits = 16 * CyclesPerState;
    private const int LowResolutionWordUnits = 2 * HighResolutionWordUnits;
    private const int BufferWords = 16;
    private const int LineWords = 40;

    private static readonly byte[] s_horizontal = AltoDisplayProms.BuildHorizontal();
    private static readonly byte[] s_vertical = AltoDisplayProms.BuildVertical();

    private readonly byte[] _frame = new byte[Width * Height];
    private readonly ushort[] _buffer = new ushort[BufferWords];
    private readonly ushort[] _lineWords = new ushort[LineWords];

    private int _phase;
    private int _state;
    private int _halfLine = AltoDisplayProms.FirstHalfLine;
    private bool _horizontalBlank;
    private bool _horizontalSync;
    private bool _verticalBlank;

    private int _read;
    private int _write;

    private bool _verticalWake;
    private bool _horizontalWake;
    private bool _horizontalBlocked;
    private bool _wordBlocked;
    private bool _cursorLine;
    private bool _cursorBlocked;
    private bool _refreshWake;
    private bool _wordWakeLatched;
    private bool _cursorWakeLatched;

    private bool _pendingLowResolution;
    private bool _pendingPolarity;
    private bool _lowResolution;
    private bool _polarity;
    private ushort _cursorPosition;
    private ushort _cursorBits;

    private int _lineInField = LinesPerField;
    private bool _oddField;
    private int _lineY = -1;
    private int _lineSlots;
    private int _bitUnits;
    private int _lineCursorX;
    private ushort _lineCursorBits;

    /// <summary>
    ///  Gets the picture: <see cref="Width"/> x <see cref="Height"/> points, a byte each from the top left, 1 where
    ///  the screen is black and 0 where it is white.
    /// </summary>
    public ReadOnlySpan<byte> Frame => _frame;

    /// <summary>
    ///  The processor cycles in a frame, an even and an odd field: 874 and 876 half lines of 112 cycles.
    /// </summary>
    public const int CyclesPerFrame = (874 + 876) * (CyclesPerLine / 2);

    int IVideoSource.Width => Width;

    int IVideoSource.Height => Height;

    int IVideoSource.CyclesPerFrame => CyclesPerFrame;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The picture is always what the beam drew, line by line, so <paramref name="scanned"/> changes nothing:
    ///   black points are black and white ones white.
    ///  </para>
    /// </remarks>
    public void Render(Span<byte> pixels, bool scanned)
    {
        IVideoSource.ThrowIfNotFrame(pixels, Width, Height);
        Span<uint> output = MemoryMarshal.Cast<byte, uint>(pixels);
        byte[] frame = _frame;
        for (int i = 0; i < frame.Length; i++)
        {
            output[i] = White ^ ((uint)frame[i] * (White ^ Black));
        }
    }

    /// <summary>
    ///  Gets the fields started since power on: the vertical blanks begun.
    /// </summary>
    public long Fields { get; private set; }

    /// <summary>
    ///  Gets the half line counter, H, from 150 to 1899.
    /// </summary>
    public int HalfLine => _halfLine;

    /// <summary>
    ///  Gets whether the sync generator is in the even field (EVENFIELD): H[1024] is 0.
    /// </summary>
    public bool EvenField => (_halfLine & 0x400) == 0;

    /// <summary>
    ///  Gets whether the field is blanked (VBLANK).
    /// </summary>
    public bool VerticalBlank => _verticalBlank;

    /// <summary>
    ///  Gets the wakeups the display asks for: MRT, DWT, CURT, DHT and DVT, bit N for task N.
    /// </summary>
    public ushort Wakeups
    {
        get
        {
            int wakeups = 0;
            wakeups |= _refreshWake ? 1 << AltoTasks.MemoryRefresh : 0;
            wakeups |= _wordWakeLatched ? 1 << AltoTasks.DisplayWord : 0;
            wakeups |= _cursorWakeLatched ? 1 << AltoTasks.Cursor : 0;
            wakeups |= _horizontalWake && !_horizontalBlocked ? 1 << AltoTasks.DisplayHorizontal : 0;
            wakeups |= _verticalWake ? 1 << AltoTasks.DisplayVertical : 0;
            return (ushort)wakeups;
        }
    }

    /// <summary>
    ///  Gets whether the last cycle woke the memory refresh task: the SWAKMRT pulse, which the wakeup itself outlasts
    ///  until the task blocks, or on the Alto I refreshes.
    /// </summary>
    public bool RefreshPulse { get; private set; }

    /// <summary>
    ///  Gets the words in the 16-word buffer.
    /// </summary>
    public int BufferedWords => (_write - _read) & (BufferWords - 1);

    /// <summary>
    ///  Gets whether a point of <see cref="Frame"/> is black.
    /// </summary>
    /// <param name="x">The point, 0 at the left.</param>
    /// <param name="y">The line, 0 at the top.</param>
    /// <returns><see langword="true"/> if it is black.</returns>
    public bool IsBlack(int x, int y) => _frame[(y * Width) + x] != 0;

    /// <summary>
    ///  Starts a processor cycle: the task whose instruction runs is active, which ends DVT's, DHT's and CURT's
    ///  wakeups.
    /// </summary>
    /// <param name="task">The active task.</param>
    public void BeginCycle(int task)
    {
        switch (task)
        {
            case AltoTasks.DisplayVertical:
                _verticalWake = false;
                break;
            case AltoTasks.DisplayHorizontal:
                _horizontalWake = false;
                break;
            case AltoTasks.Cursor:
                _cursorLine = false;
                break;
        }
    }

    /// <summary>
    ///  Ends the memory refresh task's wakeup, as the refresh cycle does on the Alto I.
    /// </summary>
    public void EndRefreshWakeup() => _refreshWake = false;

    /// <summary>
    ///  Ends a processor cycle: shows the line, runs the sync generator, and latches DWT's and CURT's wakeups.
    /// </summary>
    public void EndCycle()
    {
        RefreshPulse = false;
        if (_lineY >= 0 && !_horizontalBlank && !_verticalBlank)
        {
            if (_bitUnits <= 0)
            {
                ushort word = Unload();
                if (_lineSlots < LineWords)
                {
                    _lineWords[_lineSlots++] = word;
                }

                _bitUnits += _lowResolution ? LowResolutionWordUnits : HighResolutionWordUnits;
            }

            _bitUnits -= BitUnitsPerCycle;
        }

        if (++_phase == CyclesPerState)
        {
            _phase = 0;
            ClockSync();
        }

        bool roomInBuffer = ((_write - _read) & (BufferWords - 1)) < 12;
        bool wordTaskFree = !_wordBlocked && !_horizontalBlocked;
        _wordWakeLatched = wordTaskFree && !_verticalBlank && roomInBuffer;
        _cursorWakeLatched = _cursorLine && !_cursorBlocked;
    }

    /// <summary>
    ///  Gets the bits the display's functions OR into NEXT: SETMODE's resolution and EVENFIELD.
    /// </summary>
    /// <param name="functions">The instruction's task-specific functions.</param>
    /// <param name="bus">The bus.</param>
    /// <returns>The bits.</returns>
    public int NextModifier(in AltoTaskFunctions functions, ushort bus)
    {
        if (functions.Task == AltoTasks.DisplayHorizontal && functions.Function2 == SetModeFunction)
        {
            return (bus & 0x8000) != 0 ? 1 : 0;
        }

        if (functions.Task is AltoTasks.DisplayHorizontal or AltoTasks.DisplayVertical
            && functions.Function2 == EvenFieldFunction)
        {
            return EvenField ? 1 : 0;
        }

        return 0;
    }

    /// <summary>
    ///  Carries out the display's functions: <c>BLOCK</c>, <c>DDR&lt;-</c>, <c>SETMODE</c>, <c>XPREG&lt;-</c> and
    ///  <c>CSR&lt;-</c>.
    /// </summary>
    /// <param name="functions">The instruction's task-specific functions.</param>
    /// <param name="bus">The bus.</param>
    public void Execute(in AltoTaskFunctions functions, ushort bus)
    {
        int task = functions.Task;
        if (functions.Function1 == AltoFunction1.Block)
        {
            switch (task)
            {
                case AltoTasks.MemoryRefresh:
                    _refreshWake = false;
                    break;
                case AltoTasks.DisplayWord:
                    _wordBlocked = true;
                    _horizontalWake = true;
                    break;
                case AltoTasks.DisplayHorizontal:
                    _horizontalBlocked = true;
                    break;
                case AltoTasks.Cursor:
                    _cursorBlocked = true;
                    break;
            }
        }

        switch (task, functions.Function2)
        {
            case (AltoTasks.DisplayWord, DisplayDataFunction):
                _buffer[_write] = bus;
                _write = (_write + 1) & (BufferWords - 1);
                break;
            case (AltoTasks.DisplayHorizontal, SetModeFunction):
                _pendingLowResolution = (bus & 0x8000) != 0;
                _pendingPolarity = (bus & 0x4000) != 0;
                break;
            case (AltoTasks.Cursor, CursorPositionFunction):
                _cursorPosition = bus;
                break;
            case (AltoTasks.Cursor, CursorBitsFunction):
                _cursorBits = bus;
                break;
        }
    }

    // One clock of the sync generator: the end of a state.
    private void ClockSync()
    {
        int outputs = s_horizontal[_state | (((_halfLine & 1) == 0) ? 0x10 : 0)];
        if ((outputs & AltoDisplayProms.ScanEnd) != 0)
        {
            ScanEnd();
        }

        bool wasBlanked = _verticalBlank;
        if ((outputs & AltoDisplayProms.HalfLineGate) != 0)
        {
            // The N298 latches the vertical PROM's outputs for the half line ending, as the counter moves on.
            int vertical = (_halfLine & 0x300) == 0 ? s_vertical[_halfLine & 0xFF] : 0xF;
            bool even = (_halfLine & 0x400) == 0;
            int blank = even ? AltoDisplayProms.EvenVerticalBlank : AltoDisplayProms.OddVerticalBlank;
            _verticalBlank = (vertical & blank) == 0;
            _halfLine = _halfLine == AltoDisplayProms.LastHalfLine ? AltoDisplayProms.FirstHalfLine : _halfLine + 1;
        }

        bool wasHorizontalBlank = _horizontalBlank;
        bool wasSync = _horizontalSync;
        _state = (outputs >> 2) & 0xF;
        _horizontalBlank = (outputs & AltoDisplayProms.HorizontalBlank) != 0;
        _horizontalSync = (outputs & AltoDisplayProms.HorizontalSync) != 0;

        if (_verticalBlank && !wasBlanked)
        {
            VerticalBlankPulse();
        }

        if (_horizontalSync && !wasSync)
        {
            _refreshWake = true;
            RefreshPulse = true;
        }

        if (wasHorizontalBlank && !_horizontalBlank && !_verticalBlank)
        {
            StartLine();
        }
    }

    // VBLANKPULSE: a field starts.
    private void VerticalBlankPulse()
    {
        Fields++;
        _verticalWake = true;
        _horizontalWake = true;
        _horizontalBlocked = false;
        _cursorBlocked = false;
        _oddField = !EvenField;
        _lineInField = 0;
    }

    // The end of horizontal blank in a shown field: a line starts.
    private void StartLine()
    {
        if (_lineInField >= LinesPerField)
        {
            return;
        }

        _lineY = (2 * _lineInField) + (_oddField ? 1 : 0);
        _lineInField++;
        _lineSlots = 0;
        _bitUnits = 0;
        _lineCursorX = ~_cursorPosition & 0x3FF;
        _lineCursorBits = _cursorBits;
    }

    // SCANEND and CLRBUF: the line ends; the buffer empties, DWT's block clears, CURT is woken, the mode is taken.
    private void ScanEnd()
    {
        if (_lineY >= 0)
        {
            ShowLine();
            _lineY = -1;
        }

        _read = 0;
        _write = 0;
        _wordBlocked = false;
        _cursorLine = true;
        _lowResolution = _pendingLowResolution;
        _polarity = _pendingPolarity;
    }

    private ushort Unload()
    {
        if (_read == _write)
        {
            return 0;
        }

        ushort word = _buffer[_read];
        _read = (_read + 1) & (BufferWords - 1);
        return word;
    }

    private void ShowLine()
    {
        Span<byte> line = _frame.AsSpan(_lineY * Width, Width);
        int polarity = _polarity ? 1 : 0;
        byte background = (byte)polarity;
        byte foreground = (byte)(1 ^ polarity);
        ushort[] words = _lineWords;
        int slots = _lineSlots;
        int x = 0;

        if (_lowResolution)
        {
            int maxSlots = Math.Min(slots, (Width + 31) >> 5);
            for (int slot = 0; slot < maxSlots; slot++)
            {
                ushort word = words[slot];
                int remaining = Width - x;
                if (word == 0)
                {
                    int span = Math.Min(32, remaining);
                    line.Slice(x, span).Fill(background);
                    x += span;
                    continue;
                }

                int bits = Math.Min(16, remaining >> 1);
                for (int bit = 0; bit < bits; bit++)
                {
                    byte pixel = ((word >> (15 - bit)) & 1) != 0 ? foreground : background;
                    line[x] = pixel;
                    line[x + 1] = pixel;
                    x += 2;
                }
            }
        }
        else
        {
            int fullSlots = Math.Min(slots, Width >> 4);
            for (int slot = 0; slot < fullSlots; slot++)
            {
                ushort word = words[slot];
                if (word == 0)
                {
                    line.Slice(x, 16).Fill(background);
                    x += 16;
                    continue;
                }

                for (int bit = 0; bit < 16; bit++)
                {
                    line[x + bit] = ((word >> (15 - bit)) & 1) != 0 ? foreground : background;
                }

                x += 16;
            }

            if (fullSlots < slots && x < Width)
            {
                ushort word = words[fullSlots];
                int tailBits = Width - x;
                for (int bit = 0; bit < tailBits; bit++)
                {
                    line[x + bit] = ((word >> (15 - bit)) & 1) != 0 ? foreground : background;
                }

                x = Width;
            }
        }

        if (x < Width)
        {
            line[x..].Fill(background);
        }

        ushort cursorBits = _lineCursorBits;
        if (cursorBits != 0)
        {
            int cursorStart = Math.Max(0, _lineCursorX);
            int cursorEnd = Math.Min(Width, _lineCursorX + 16);
            for (int cx = cursorStart; cx < cursorEnd; cx++)
            {
                if (((cursorBits >> (15 - (cx - _lineCursorX))) & 1) != 0)
                {
                    line[cx] = foreground;
                }
            }
        }
    }
}
