// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;

namespace Retrocore.Machines.Macintosh;

/// <summary>
///  The classic Macintosh's video: 512 by 342 pixels, one bit each, read from main memory between the 68000's
///  accesses, and the frame's timing, which the 68000's waits for memory follow.
/// </summary>
/// <remarks>
///  <para>
///   A line is 704 pixels, 352 of the 68000's clocks, of which 512 pixels show, and a frame is 370 lines, of which 342
///   show [1, "The Video Interface"]. A frame is counted here from its first blank line, as the board counts it, and a
///   line from where its sound and disk speed word is read. Memory works in slots of four clocks [2]:
///  </para>
///  <list type="bullet">
///   <item>
///    <description>
///     Clocks 0-4 of every line read its word of the sound buffer.
///    </description>
///   </item>
///   <item>
///    <description>
///     On a line that shows, clocks 8-12, 16-20 and every other slot after, to 256-260, read the screen's 32 words.
///    </description>
///   </item>
///   <item>
///    <description>
///     Every other slot is the 68000's: a memory cycle of its own ends at the end of one.
///    </description>
///   </item>
///  </list>
///  <para>
///   The Macintosh SE's gate array reads two of the screen's words in a slot, so only every fourth is the screen's [3],
///   which leaves the 68000 the 3.2 MB a second that Apple gives [4]; that the first is still at clock 8 is taken
///   here.
///  </para>
///  <para>
///   Vertical sync, which is the VIA's CA1, falls at clock 9 of the first blank line and rises 20 lines and 3 clocks
///   later [2]. The horizontal blanking the VIA's PB6 reads (vH4) is set while no pixel of a line's 512 shows [1, "The
///   VIA"]. The prototype's equations [2] give that pin the fifth bit of the count of words instead.
///  </para>
///  <para>
///   The main screen starts <c>$5900</c> below the end of memory, and the alternate one <c>$8000</c> below that; the
///   main sound buffer starts <c>$300</c> below the end, and the alternate one <c>$5C00</c> below that [1]. A line
///   reads the sound buffer's word of its own number.
///  </para>
///  <para>
///   The Macintosh Classic has no knob on its case for the screen's brightness: the pulse of the disk speed bytes,
///   which no drive of its takes, sets it [5]. Its ROM's driver (<c>.Screen</c>) fills them with one of 44 values, each
///   a step longer a pulse than the last (see <see cref="MacDiskSpeed"/>), the brightest last. The pulse makes a
///   voltage, and the screen is brighter as it goes up and dark below 1.4 volts [5], but how bright by how long a pulse
///   isn't documented: Apple's service manual sets the tube to 40 foot-lamberts at "Full brightness" and 5 at "Half",
///   but not which values those are. Its light is taken here to go up in a line with the pulse, evened out over as many
///   lines as a disk's speed is.
///  </para>
///  <para>
///   References: [1] <em>Inside Macintosh</em>, "The Macintosh Hardware", second draft (Apple, February 1985); [2] the
///   equations of the board's PALs, decoded from the fuse maps of a 1983 prototype and run with the counters as the
///   schematic, 050-0073-C, wires them (the plans repository's <c>docs/macintosh/pals/sim</c>); [3] <em>Freeport
///   Prototype Developer Manual</em> (Apple, July 1986), the gate array's timing; [4] <em>Guide to the Macintosh Family
///   Hardware</em>, second edition (Apple, 1990), chapter 5; [5] <em>Macintosh Classic Developer Note</em> (Apple),
///   chapter 1.
///  </para>
/// </remarks>
public sealed class MacVideo : IVideoSource
{
    /// <summary>
    ///  The 68000 clocks in a line.
    /// </summary>
    public const int ClocksPerLine = 352;

    /// <summary>
    ///  The lines in a frame, retrace included.
    /// </summary>
    public const int LinesPerFrame = 370;

    /// <summary>
    ///  The blank lines, which come first.
    /// </summary>
    public const int BlankLines = 28;

    /// <summary>
    ///  The 68000 clocks in a frame.
    /// </summary>
    public const int ClocksPerFrame = ClocksPerLine * LinesPerFrame;

    /// <summary>
    ///  The clock of a frame at which vertical sync falls, the VIA's vertical blanking interrupt.
    /// </summary>
    public const int VerticalSyncStart = 9;

    /// <summary>
    ///  The clock of a frame at which vertical sync rises.
    /// </summary>
    public const int VerticalSyncEnd = VerticalSyncStart + (20 * ClocksPerLine) + 3;

    /// <summary>
    ///  The clocks in one of memory's slots.
    /// </summary>
    internal const int SlotClocks = 4;

    private const int ScreenWidth = 512;
    private const int ScreenHeight = LinesPerFrame - BlankLines;
    private const int BytesPerLine = ScreenWidth / 8;

    // The clocks of a line at which its first word and its last are read, and at which its first pixel and the end of
    // its last show.
    private const int FirstWord = 8;
    private const int LastWord = 256;
    private const int FirstPixel = 12;
    private const int EndOfPixels = FirstPixel + (ScreenWidth / 2);

    // From the end of memory.
    private const int MainScreen = 0x5900;
    private const int MainSound = 0x300;
    private const int AlternateScreen = 0x8000;
    private const int AlternateSound = 0x5C00;

    // The lines the brightness evens out over, and the gamma of the screen that shows the picture.
    private const int LinesAveraged = 1024;
    private const double Gamma = 2.2;

    private static readonly uint s_black = Rgba(0x00);
    private static readonly uint s_white = Rgba(0xFF);

    private readonly byte[] _ram;
    private readonly int _screenClocks;
    private readonly bool _hasBrightness;
    private readonly byte[] _scanned = new byte[BytesPerLine * ScreenHeight];
    private ulong _clock;
    private ulong _nextEvent;
    private int _line = -1;
    private double _brightness;

    /// <summary>
    ///  Creates the video over main memory, at the start of a frame.
    /// </summary>
    /// <param name="ram">Main memory.</param>
    /// <param name="readsTwoWords">Whether a slot reads two words of the screen, as on the Macintosh SE.</param>
    /// <param name="hasBrightness">Whether the pulse of the disk speed bytes sets the screen's brightness.</param>
    internal MacVideo(byte[] ram, bool readsTwoWords = false, bool hasBrightness = false)
    {
        _ram = ram;
        _screenClocks = (readsTwoWords ? 4 : 2) * SlotClocks;
        _hasBrightness = hasBrightness;
    }

    /// <inheritdoc/>
    public int Width => ScreenWidth;

    /// <inheritdoc/>
    public int Height => ScreenHeight;

    /// <inheritdoc/>
    public int CyclesPerFrame => ClocksPerFrame;

    /// <summary>
    ///  Gets the 68000 clock the video has run to.
    /// </summary>
    public ulong Clock => _clock;

    /// <summary>
    ///  Gets the frames begun since power-up, the first not counted.
    /// </summary>
    public ulong Frames => _clock / ClocksPerFrame;

    /// <summary>
    ///  Gets the line of the frame, 0 the first blank one.
    /// </summary>
    public int Line => (int)(_clock % ClocksPerFrame) / ClocksPerLine;

    /// <summary>
    ///  Gets whether the alternate screen shows (vPage2 clear).
    /// </summary>
    public bool ShowsAlternateScreen { get; internal set; }

    /// <summary>
    ///  Gets whether the alternate sound buffer is read (vSndPg2 clear).
    /// </summary>
    public bool ReadsAlternateSound { get; internal set; }

    /// <summary>
    ///  Gets the address in main memory of the screen that shows.
    /// </summary>
    public int ScreenAddress => _ram.Length - MainScreen - (ShowsAlternateScreen ? AlternateScreen : 0);

    /// <summary>
    ///  Gets the address in main memory of the sound and disk speed buffer read.
    /// </summary>
    public int SoundAddress => _ram.Length - MainSound - (ReadsAlternateSound ? AlternateSound : 0);

    /// <summary>
    ///  Gets the word of the sound buffer the last line read: a sound level in the high byte and a disk speed in the
    ///  low one.
    /// </summary>
    public ushort SoundWord { get; private set; }

    /// <summary>
    ///  Gets the drives' speed that the sound words' low bytes make.
    /// </summary>
    internal MacDiskSpeed DiskSpeed { get; } = new();

    /// <summary>
    ///  Brings <see cref="DiskSpeed"/> at once to the speed that the sound buffer asks for now.
    /// </summary>
    internal void SettleDiskSpeed() => DiskSpeed.Settle(_ram.AsSpan(SoundAddress, LinesPerFrame * 2));

    /// <summary>
    ///  Gets whether vertical sync is high, the VIA's CA1.
    /// </summary>
    public bool VerticalSync
    {
        get
        {
            uint clock = (uint)(_clock % ClocksPerFrame);
            return clock is < VerticalSyncStart or >= VerticalSyncEnd;
        }
    }

    /// <summary>
    ///  Reads the vertical sync line and finds when the video next needs a step.
    /// </summary>
    /// <param name="next">Receives the clock of the next scan or sync edge, whichever comes first.</param>
    /// <returns>Whether vertical sync is high.</returns>
    internal bool VerticalSyncAndNextEvent(out ulong next)
    {
        ulong phase = _clock % ClocksPerFrame;
        ulong edge = phase switch
        {
            < VerticalSyncStart => VerticalSyncStart,
            < VerticalSyncEnd => VerticalSyncEnd,
            _ => ClocksPerFrame + VerticalSyncStart
        };

        next = Math.Min(_nextEvent, _clock - phase + edge);
        return phase is < VerticalSyncStart or >= VerticalSyncEnd;
    }

    /// <summary>
    ///  Gets the clock of vertical sync's last fall or rise, or 0 before the first.
    /// </summary>
    internal ulong LastSyncEdge
    {
        get
        {
            ulong phase = _clock % ClocksPerFrame;
            ulong frame = _clock - phase;
            return phase switch
            {
                >= VerticalSyncEnd => frame + VerticalSyncEnd,
                >= VerticalSyncStart => frame + VerticalSyncStart,
                _ => frame == 0 ? 0 : frame - ClocksPerFrame + VerticalSyncEnd
            };
        }
    }

    /// <summary>
    ///  Sets the video clock when no video event is due.
    /// </summary>
    /// <param name="clock">The 68000 clock.</param>
    internal void AdvanceClock(ulong clock) => _clock = clock;

    /// <summary>
    ///  Gets whether the beam is in horizontal blanking, the VIA's PB6 (vH4).
    /// </summary>
    public bool HorizontalBlank => (uint)(_clock % ClocksPerLine) is < FirstPixel or >= EndOfPixels;

    /// <summary>
    ///  Runs to a clock: each line it starts reads its sound word, and each that shows, as its first word is read, what
    ///  the beam will show.
    /// </summary>
    /// <param name="clock">The 68000 clock.</param>
    internal void RunTo(ulong clock)
    {
        while (_nextEvent <= clock)
        {
            if (_nextEvent % ClocksPerLine == 0)
            {
                _line = _line == LinesPerFrame - 1 ? 0 : _line + 1;
                int address = SoundAddress + (_line * 2);
                SoundWord = (ushort)((_ram[address] << 8) | _ram[address + 1]);
                DiskSpeed.AddLine(_ram[address + 1]);
                if (_hasBrightness)
                {
                    double part = 1 - (MacDiskSpeed.StepsLeft(_ram[address + 1]) / (double)MacDiskSpeed.StepsPerLine);
                    _brightness += (part - _brightness) / LinesAveraged;
                }

                _nextEvent += FirstWord;
                continue;
            }

            if (_line >= BlankLines)
            {
                int start = (_line - BlankLines) * BytesPerLine;
                _ram.AsSpan(ScreenAddress + start, BytesPerLine).CopyTo(_scanned.AsSpan(start));
            }

            _nextEvent += ClocksPerLine - FirstWord;
        }

        _clock = clock;
    }

    /// <summary>
    ///  Gets the clocks memory holds a 68000 cycle that starts at a clock: until the end of the first slot, at least
    ///  four clocks on, that neither the screen nor the sound has.
    /// </summary>
    /// <param name="clock">The clock the cycle starts at.</param>
    /// <returns>The clocks beyond a cycle's four.</returns>
    internal int MemoryWait(ulong clock)
    {
        int start = (int)(clock % ClocksPerFrame);
        int slot = (start + SlotClocks - 1) & ~(SlotClocks - 1);
        int line = slot / ClocksPerLine;
        int within = slot - (line * ClocksPerLine);

        // The slot after one taken is always the 68000's. A slot past the frame's last is its first, which is taken.
        bool isScreen = line >= BlankLines && within is >= FirstWord and <= LastWord;
        bool isTaken = within == 0 || (isScreen && (within - FirstWord) % _screenClocks == 0);

        return slot - start + (isTaken ? SlotClocks : 0);
    }

    /// <inheritdoc/>
    public void Render(Span<byte> pixels, bool scanned)
    {
        IVideoSource.ThrowIfNotFrame(pixels, Width, Height);
        Span<uint> output = MemoryMarshal.Cast<byte, uint>(pixels);
        uint white = _hasBrightness ? Rgba((byte)Math.Round(0xFF * Math.Pow(_brightness, 1 / Gamma))) : s_white;
        ReadOnlySpan<byte> source = scanned ? _scanned : _ram.AsSpan(ScreenAddress, _scanned.Length);
        for (int i = 0; i < source.Length; i++)
        {
            int value = source[i];
            Span<uint> run = output.Slice(i * 8, 8);
            for (int bit = 0; bit < 8; bit++) { run[bit] = (value & (0x80 >> bit)) != 0 ? s_black : white; }
        }
    }

    private static uint Rgba(byte level) => (uint)(level | (level << 8) | (level << 16) | (0xFF << 24));
}
