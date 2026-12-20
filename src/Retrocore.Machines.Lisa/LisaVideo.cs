// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;
using System.Runtime.InteropServices;

namespace Retrocore.Machines.Lisa;

/// <summary>
///  The Lisa's video: a 32K page of main memory, one bit a pixel, timed by the video state PROM.
/// </summary>
/// <remarks>
///  <para>
///   The state machine steps once every 16 pixel clocks of the 20.37504 MHz dot clock, which is four 68000 clocks.
///   Each step reads the PROM at the step's count within the line (bits 0-5), video address bit 8 (bit 6) and video
///   address bit 14 (bit 7), and the PROM's byte says what the step does: bit 0 ends the line, bit 1 is clear in
///   vertical sync, bit 2 fetches a word and counts the video address up, bit 3 ends the frame, bit 4 is clear in
///   composite sync, bit 5 is clear while the vertical retrace interrupt is requested, bit 6 is what MAME calls
///   horizontal sync, and bit 7 is a bit of the machine's serial number. Address bit 14 is how the PROM sees the end
///   of the 364 lines: the Lisa's PROM fetches 45 words a line, and 364 lines of them nearly fill the 16K words below
///   it.
///  </para>
///  <para>
///   The frame is what the PROM makes it; <see cref="LisaVideo"/> runs one through when it is created, as MAME's
///   <c>analyze_video_rom</c> does. The Lisa's PROM, 341-0229-A, gives 56 steps a line (896 pixel clocks), 371 lines,
///   and 45 words of 364 lines on screen: 720 by 364 pixels at about 61.3 frames a second. The Macintosh XL's
///   gives 608 by 431.
///  </para>
///  <para>
///   The vertical retrace interrupt is requested when bit 5 goes low, if the processor board's latch enables it, and
///   stays requested until the latch disables it, as in MAME. The latch's state is <see cref="InterruptEnabled"/>. The
///   manual (figure 2-19) has the video keep the request for 90 µs from the start of the retrace. The boot ROM's video
///   test disables and enables the interrupt a few microseconds after the bit reads clear and fails unless it then
///   reads set: so disabling ends the request at once, and enabling again in the same retrace doesn't request it
///   again. How long a request nothing disables lasts is MAME's.
///  </para>
///  <para>
///   The I/O board's contrast latch sets how bright white is (<see cref="Contrast"/>): the manual (6.7.3) has its value
///   turned into a voltage from fully black to fully white, and the boot ROM's <c>SetContrast</c> has 0 the brightest
///   and <c>$FF</c> off, and the ROM sets <c>$80</c>, mid-range, for normal use (its <c>DEFAULT_CONTRAST</c>, from the
///   Boot ROM Manual, 2.8). The video board's contrast pot (R5, 7.3.1) isn't modeled, so white is full from 0 to
///   <c>$80</c> and dims in proportion above it to black at <c>$FF</c>: the screen the ROM hides during its memory test
///   and the Office System's dimming show, and normal use stays white.
///  </para>
///  <para>
///   Sources: the Lisa Hardware Reference Manual (May 1983) sections 2.8, 4.2.4, 4.5 and 6.7.3, MAME's
///   <c>lisavideo.cpp</c> and LisaEm's contrast latch.
///  </para>
/// </remarks>
public sealed class LisaVideo : IVideoSource
{
    /// <summary>
    ///  The video state PROM's size.
    /// </summary>
    public const int StatePromSize = 0x100;

    /// <summary>
    ///  The 68000 clocks a state lasts: 16 pixel clocks at four to the 68000's one.
    /// </summary>
    public const int ClocksPerState = 4;

    /// <summary>
    ///  The video address latch's value at reset: the top 32K of the 2 MB the video page reaches.
    /// </summary>
    public const byte PageAtReset = 0x3F;

    /// <summary>
    ///  The contrast the boot ROM sets for normal use, the brightest that <see cref="Render"/> shows.
    /// </summary>
    public const byte DefaultContrast = 0x80;

    private const int PixelsPerWord = 16;

    // The PROM's outputs.
    private const byte EndOfLine = 0x01;
    private const byte NotVerticalSync = 0x02;
    private const byte FetchWord = 0x04;
    private const byte EndOfFrame = 0x08;
    private const byte NotCompositeSync = 0x10;
    private const byte NotInterrupt = 0x20;
    private const byte SerialNumber = 0x80;
    private const byte Shown = NotVerticalSync | FetchWord;

    // The PROM's state count within a line is six bits.
    private const int CountMask = 0x3F;

    // A frame this long is no video signal; a PROM that hasn't ended one by now is refused.
    private const int MaximumStates = 0x10000;

    private static readonly uint s_black = Rgba(0x00, 0x00, 0x00);

    private readonly byte[] _ram;
    private readonly int _wordMask;

    // Each state's PROM byte and the video address it fetches, through the frame.
    private readonly byte[] _signals;
    private readonly ushort[] _addresses;

    // The video addresses on screen, line by line.
    private readonly ushort[] _shown;
    private readonly ushort[] _scanned;
    private readonly int _interruptState;

    private ulong _clock;
    private ulong _nextInterruptState;
    private bool _interruptEnabled;
    private ulong _scans;

    /// <summary>
    ///  Creates the video over <paramref name="ram"/>, running the PROM through a frame.
    /// </summary>
    /// <param name="videoProm">The 256-byte video state PROM.</param>
    /// <param name="ram">Main memory, which the video reads.</param>
    /// <exception cref="ArgumentException">
    ///  <paramref name="videoProm"/> is not 256 bytes, never ends a frame, or shows nothing.
    /// </exception>
    internal LisaVideo(ReadOnlySpan<byte> videoProm, byte[] ram)
    {
        if (videoProm.Length != StatePromSize)
        {
            throw new ArgumentException("The video state PROM is 256 bytes.", nameof(videoProm));
        }

        _ram = ram;

        // The page reaches 2 MB; with less memory it wraps within the power of two that holds memory (MAME's mask,
        // rounded up), and a word above memory reads 0.
        _wordMask = (int)(BitOperations.RoundUpToPowerOf2((uint)ram.Length) / 2) - 1;

        List<byte> signals = [];
        List<ushort> addresses = [];
        List<int> lineStarts = [0];
        int count = 0;
        int address = 0;
        while (true)
        {
            if (signals.Count == MaximumStates)
            {
                throw new ArgumentException("The video state PROM never ends a frame.", nameof(videoProm));
            }

            byte value = videoProm[count | ((address & 0x100) != 0 ? 0x40 : 0) | ((address & 0x4000) != 0 ? 0x80 : 0)];
            signals.Add(value);
            addresses.Add((ushort)address);
            if ((value & FetchWord) != 0) { address = (address + 1) & 0xFFFF; }
            if ((value & EndOfFrame) != 0) { break; }

            if ((value & EndOfLine) != 0)
            {
                count = 0;
                lineStarts.Add(signals.Count);
            }
            else
            {
                count = (count + 1) & CountMask;
            }
        }

        lineStarts.Add(signals.Count);
        _signals = [.. signals];
        _addresses = [.. addresses];
        ScanLines = lineStarts.Count - 1;

        // The picture is the lines that show the most words; the line where vertical sync starts shows a few before
        // it does.
        int words = 0;
        int widest = 0;
        for (int line = 0; line < ScanLines; line++)
        {
            widest = Math.Max(widest, lineStarts[line + 1] - lineStarts[line]);
            words = Math.Max(words, ShownOn(lineStarts[line], lineStarts[line + 1]));
        }

        if (words == 0)
        {
            throw new ArgumentException("The video state PROM shows nothing.", nameof(videoProm));
        }

        List<ushort> shown = [];
        for (int line = 0; line < ScanLines; line++)
        {
            if (ShownOn(lineStarts[line], lineStarts[line + 1]) != words) { continue; }
            for (int state = lineStarts[line]; state < lineStarts[line + 1]; state++)
            {
                if ((_signals[state] & Shown) == Shown) { shown.Add(_addresses[state]); }
            }
        }

        _shown = [.. shown];
        _scanned = new ushort[_shown.Length];
        Width = words * PixelsPerWord;
        Height = _shown.Length / words;
        ScanWidth = widest * PixelsPerWord;

        // The interrupt is requested where bit 5 goes low.
        _interruptState = -1;
        for (int state = 0; state < _signals.Length; state++)
        {
            int previous = state == 0 ? _signals.Length - 1 : state - 1;
            if ((_signals[state] & NotInterrupt) == 0 && (_signals[previous] & NotInterrupt) != 0)
            {
                _interruptState = state;
                break;
            }
        }

        _nextInterruptState = _interruptState < 0
            ? ulong.MaxValue
            : _interruptState == 0 ? (ulong)_signals.Length : (ulong)_interruptState;

        Reset();
    }

    /// <inheritdoc/>
    public int Width { get; }

    /// <summary>
    ///  Gets or sets the contrast latch: 0 the brightest to <c>$FF</c> off. A latch nothing has loaded shows as
    ///  <see cref="DefaultContrast"/>.
    /// </summary>
    public byte Contrast { get; set; } = DefaultContrast;

    /// <inheritdoc/>
    public int Height { get; }

    /// <summary>
    ///  Gets a line's width in pixel clocks, retrace included.
    /// </summary>
    public int ScanWidth { get; }

    /// <summary>
    ///  Gets the frame's lines, retrace included.
    /// </summary>
    public int ScanLines { get; }

    /// <summary>
    ///  Gets the states in a frame.
    /// </summary>
    public int StatesPerFrame => _signals.Length;

    /// <inheritdoc/>
    public int CyclesPerFrame => _signals.Length * ClocksPerState;

    /// <summary>
    ///  Gets the state in the frame at which the vertical retrace interrupt is requested, or -1 if the PROM never
    ///  requests it.
    /// </summary>
    public int InterruptState => _interruptState;

    /// <summary>
    ///  Gets the 68000 clock the video has run to.
    /// </summary>
    public ulong Clock => _clock;

    /// <summary>
    ///  Gets the state within the frame.
    /// </summary>
    public int State => (int)((_clock / ClocksPerState) % (ulong)_signals.Length);

    /// <summary>
    ///  Gets the frames begun since power-up, the first not counted.
    /// </summary>
    public ulong Frames => _clock / ClocksPerState / (ulong)_signals.Length;

    /// <summary>
    ///  Gets a count that goes up each time a call to <see cref="RunTo"/> passes the end of the picture, where the
    ///  video has read the words it shows (once however many frames the call passes; never with a PROM that requests
    ///  no vertical retrace interrupt).
    /// </summary>
    internal ulong Scans => _scans;

    /// <summary>
    ///  Gets the video address latch: bits 15-20 of the physical address of the 32K page shown.
    /// </summary>
    public byte Page { get; internal set; }

    /// <summary>
    ///  Gets whether the processor board's latch enables the vertical retrace interrupt; disabling it ends a request.
    /// </summary>
    public bool InterruptEnabled
    {
        get => _interruptEnabled;
        internal set
        {
            _interruptEnabled = value;
            if (!value) { InterruptRequest = false; }
        }
    }

    /// <summary>
    ///  Gets whether the vertical retrace interrupt is requested, at level 1.
    /// </summary>
    public bool InterruptRequest { get; private set; }

    /// <summary>
    ///  Gets the current state's serial number bit, which the MMU's registers read as bit 15.
    /// </summary>
    public bool SerialNumberBit => (_signals[State] & SerialNumber) != 0;

    /// <summary>
    ///  Gets the status register's video bits for the current state: bit 2 clear while the vertical retrace interrupt
    ///  is requested, bit 4 the video data and bit 5 clear in composite sync.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The manual calls bit 5 horizontal sync; it is composite sync here, as in MAME, set outside sync and clear in
    ///   it. For bit 4, which pixel of the word the read sees isn't known; it is bit 8 of the word the state fetches,
    ///   mid-word, as in MAME.
    ///  </para>
    /// </remarks>
    internal ushort StatusBits
    {
        get
        {
            int state = State;
            int bits = InterruptRequest ? 0 : 0x04;
            if ((Word(_addresses[state]) & 0x0100) != 0) { bits |= 0x10; }
            if ((_signals[state] & NotCompositeSync) != 0) { bits |= 0x20; }
            return (ushort)bits;
        }
    }

    /// <summary>
    ///  Resets the video address latch to <see cref="PageAtReset"/> and disables the interrupt. The state machine runs
    ///  on.
    /// </summary>
    internal void Reset()
    {
        Page = PageAtReset;
        InterruptEnabled = false;
    }

    /// <summary>
    ///  Runs the video to a 68000 clock, requesting the vertical retrace interrupt if it passes the state that does.
    /// </summary>
    /// <param name="clocks">The 68000 clocks since power-up.</param>
    /// <exception cref="ArgumentOutOfRangeException">
    ///  <paramref name="clocks"/> is before <see cref="Clock"/>.
    /// </exception>
    public void RunTo(ulong clocks)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(clocks, _clock);
        ulong to = clocks / ClocksPerState;
        _clock = clocks;
        if (to < _nextInterruptState) { return; }

        // The beam has left the picture.
        for (int i = 0; i < _shown.Length; i++)
        {
            _scanned[i] = Word(_shown[i]);
        }

        _scans++;
        if (_interruptEnabled) { InterruptRequest = true; }

        ulong length = (ulong)_signals.Length;
        _nextInterruptState = to < _nextInterruptState + length
            ? _nextInterruptState + length
            : to + 1 + (((ulong)_interruptState + length - ((to + 1) % length)) % length);
    }

    /// <inheritdoc/>
    public void Render(Span<byte> pixels, bool scanned)
    {
        IVideoSource.ThrowIfNotFrame(pixels, Width, Height);
        Span<uint> output = MemoryMarshal.Cast<byte, uint>(pixels);
        int dimmed = (0xFF - Contrast) * 0xFF / (0xFF - DefaultContrast);
        byte level = (byte)Math.Min(dimmed, 0xFF);
        uint white = Rgba(level, level, level);
        for (int i = 0; i < _shown.Length; i++)
        {
            int word = scanned ? _scanned[i] : Word(_shown[i]);
            Span<uint> run = output.Slice(i * PixelsPerWord, PixelsPerWord);
            for (int bit = 0; bit < PixelsPerWord; bit++)
            {
                run[bit] = (word & (0x8000 >> bit)) != 0 ? s_black : white;
            }
        }
    }

    /// <summary>
    ///  Finds the first word on screen, in the current page, that holds a byte with bad parity.
    /// </summary>
    /// <param name="badParity">A bit per byte of memory, set where the byte's parity is bad.</param>
    /// <param name="address">The physical address of the word found.</param>
    /// <returns>Whether a word on screen holds a byte with bad parity.</returns>
    internal bool TryFindBadParity(ReadOnlySpan<ulong> badParity, out int address)
    {
        foreach (ushort shown in _shown)
        {
            int index = ((Page & 0x3F) << 14 | shown) & _wordMask;
            int even = index * 2;
            if (even < _ram.Length && ((badParity[even >> 6] >> (even & 63)) & 3) != 0)
            {
                address = even;
                return true;
            }
        }

        address = 0;
        return false;
    }

    // The word the video reads at a video address in the current page; above memory, nothing.
    private ushort Word(ushort address)
    {
        int index = ((Page & 0x3F) << 14 | address) & _wordMask;
        return index * 2 < _ram.Length ? (ushort)(_ram[index * 2] << 8 | _ram[(index * 2) + 1]) : (ushort)0;
    }

    private int ShownOn(int start, int end)
    {
        int words = 0;
        for (int state = start; state < end; state++)
        {
            if ((_signals[state] & Shown) == Shown) { words++; }
        }

        return words;
    }

    private static uint Rgba(byte red, byte green, byte blue) =>
        (uint)(red | (green << 8) | (blue << 16) | (0xFF << 24));
}
