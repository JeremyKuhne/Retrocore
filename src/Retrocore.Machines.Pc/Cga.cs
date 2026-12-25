// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using System.Buffers.Binary;
using System.Runtime.InteropServices;

namespace Retrocore.Machines.Pc;

/// <summary>
///  IBM's Color/Graphics Monitor Adapter: a 6845, 16K of memory at <c>B8000h</c> that the processor shares with it, and
///  a monitor.
/// </summary>
/// <remarks>
///  <para>
///   From "IBM Color/Graphics Monitor Adapter" and its diagrams in the <i>IBM Personal Computer Technical Reference</i>
///   (April 1983); the names of gates and signals here are the diagrams'.
///  </para>
///  <para>
///   A counter of 16 dots of the 14.31818 MHz clock makes all the timing (U4 and U5, sheet 3). The 6845's character is
///   all 16 from step 8 on, or 8 with the mode register's bit 0 set. The processor's memory cycle waits for the counter
///   to come to 6, which gives it the memory for the next 8 dots, and I/O CH RDY ends the cycle after them (U2, sheet
///   4). The command reaches the adapter a dot after T2 starts and must be there before the counter's step, so a cycle
///   has from four to nine wait states.
///  </para>
///  <para>
///   With 8-dot characters both halves of the counter fetch for the picture, and the processor takes the second one's
///   turn. In text the character fetched then has the processor's byte for its code and its attribute: the adapter's
///   snow. The graphics modes with 8-dot characters, which no program was meant to use, get it too.
///  </para>
///  <para>
///   The frame is 704 by 480: 704 dots of each line from 160 dots after the horizontal sync starts, and 240 lines from
///   the 20th after the vertical sync starts, each two pixels high. The BIOS's modes start 192 dots and 38 lines after
///   the syncs, so their 640 by 200 picture sits inside a border.
///  </para>
///  <para>
///   The 6845's start address reads back, as it does from Hitachi's; IBM's table says that it is only written.
///  </para>
/// </remarks>
public sealed class Cga : IPcCard, IVideoSource
{
    /// <summary>
    ///  The memory's address.
    /// </summary>
    public const uint MemoryAddress = 0xB8000;

    /// <summary>
    ///  The memory's size; it is there twice in the 32K from <see cref="MemoryAddress"/>.
    /// </summary>
    public const int MemorySize = 0x4000;

    /// <summary>
    ///  The frame's width in pixels.
    /// </summary>
    internal const int FrameWidth = 704;

    /// <summary>
    ///  The frame's height in pixels, two to a line.
    /// </summary>
    internal const int FrameHeight = 480;

    // The mode register, 3D8h.
    private const int HighResolution = 0x01;
    private const int Graphics = 0x02;
    private const int BlackAndWhite = 0x04;
    private const int Enable = 0x08;
    private const int WideGraphics = 0x10;
    private const int Blink = 0x20;

    // A line and a frame of the BIOS's 6845 tables.
    private const int DotsPerLine = 912;
    private const int LinesPerFrame = 262;

    // The counter's step that gives the processor the memory, the dots it keeps it, and the dots from T2's start to the
    // first step that can see the processor's cycle.
    private const int GrantStep = 6;
    private const int GrantDots = 8;
    private const int SelectDots = 2;

    // The step that LCLK, the clock of the 16-dot characters, rises with.
    private const int LowClockStep = 8;

    // The character generator's third font of 2K is the one that the adapter's jumper P3 leaves in use: 7 dots wide,
    // with strokes two dots wide. The 5-dot font is before it.
    private const int FontOffset = 0x1800;

    // Red, green and blue, and the intensity that goes to all three; the monitor makes dark yellow brown.
    private static readonly uint[] s_colors = MakeColors(
    [
        0x000000, 0x0000AA, 0x00AA00, 0x00AAAA, 0xAA0000, 0xAA00AA, 0xAA5500, 0xAAAAAA,
        0x555555, 0x5555FF, 0x55FF55, 0x55FFFF, 0xFF5555, 0xFF55FF, 0xFFFF55, 0xFFFFFF
    ]);

    private readonly byte[] _font;

    // The frame that the beam draws, and one drawn whole.
    private readonly CgaFrame _scanned = new();
    private readonly CgaFrame _whole = new();
    private CgaComposite? _composite;
    private CgaBeam _beam;
    private int _counter;
    private bool _lightPen;

    // The dots until the processor's cycle is ready, and until the character that its turn spoils is drawn.
    private int _readyDots;
    private int _snowDots;
    private byte _processorData;

    /// <summary>
    ///  Creates the adapter.
    /// </summary>
    /// <param name="characters">The 8K character generator, IBM's part 5788005.</param>
    /// <param name="version">Its version.</param>
    /// <exception cref="ArgumentException"><paramref name="characters"/> has another size.</exception>
    public Cga(ReadOnlySpan<byte> characters, CgaVersion version = CgaVersion.Old)
    {
        if (characters.Length != PcRoms.CharacterSize)
        {
            throw new ArgumentException($"The character generator is {PcRoms.CharacterSize} bytes.", nameof(characters));
        }

        _font = characters[FontOffset..].ToArray();
        Version = version;
    }

    /// <summary>
    ///  Gets the adapter's version, which only its composite output shows.
    /// </summary>
    public CgaVersion Version { get; }

    /// <summary>
    ///  Gets the memory.
    /// </summary>
    public byte[] Memory { get; } = new byte[MemorySize];

    /// <summary>
    ///  Gets the 6845, at ports <c>3D4h</c> and <c>3D5h</c>.
    /// </summary>
    public Crtc6845 Crtc { get; } = new();

    /// <summary>
    ///  Gets the mode control register, port <c>3D8h</c>.
    /// </summary>
    public byte Mode { get; private set; }

    /// <summary>
    ///  Gets the color select register, port <c>3D9h</c>.
    /// </summary>
    public byte ColorSelect { get; private set; }

    /// <summary>
    ///  Gets or sets the monitor that <see cref="Render"/> shows the picture on. The adapter drives both kinds at once.
    /// </summary>
    public CgaMonitor Monitor { get; set; }

    /// <inheritdoc/>
    public int Width => FrameWidth;

    /// <inheritdoc/>
    public int Height => FrameHeight;

    /// <inheritdoc/>
    public int CyclesPerFrame => DotsPerLine * LinesPerFrame / PcTiming.DotsPerClock;

    /// <inheritdoc/>
    public bool IsReady => _readyDots <= 0;

    private int CharacterDots => (Mode & HighResolution) != 0 ? 8 : 16;

    /// <inheritdoc/>
    public PcMemoryArea AreaAt(uint address) =>
        (address & 0xF8000) == MemoryAddress ? PcMemoryArea.Video : PcMemoryArea.Empty;

    /// <inheritdoc/>
    public void SelectMemory(uint address, byte? value)
    {
        _processorData = value ?? PeekMemory(address);
        int grant = SelectDots + ((GrantStep - _counter - SelectDots) & 0x0F);
        _readyDots = grant + GrantDots;

        // The second 8-dot character ends as the counter comes round to 0.
        _snowDots = grant + 16 - GrantStep;
    }

    /// <inheritdoc/>
    public byte ReadMemory(uint address) => PeekMemory(address);

    /// <inheritdoc/>
    public byte PeekMemory(uint address) => Memory[address & (MemorySize - 1)];

    /// <inheritdoc/>
    public void WriteMemory(uint address, byte value) => Memory[address & (MemorySize - 1)] = value;

    /// <inheritdoc/>
    public bool HasPort(int port) => (port & 0x3F0) == 0x3D0;

    /// <inheritdoc/>
    public byte ReadPort(int port)
    {
        switch (port & 0x0F)
        {
            case < 8:
                return Crtc.Read(port & 1);
            case 0xA:
                return Status;
            case 0xB or 0xC:
                WritePort(port, 0);
                break;
        }

        return 0xFF;
    }

    /// <inheritdoc/>
    public void WritePort(int port, byte value)
    {
        switch (port & 0x0F)
        {
            case < 8:
                Crtc.Write(port & 1, value);
                break;
            case 0x8:
                Mode = (byte)(value & 0x3F);
                break;
            case 0x9:
                ColorSelect = (byte)(value & 0x3F);
                break;
            case 0xB:
                _lightPen = false;
                break;
            case 0xC:
                StrobeLightPen();
                break;
        }
    }

    /// <inheritdoc/>
    public void Clock()
    {
        int width = CharacterDots;
        int left = width - ((_counter - LowClockStep) & (width - 1));
        if (left <= PcTiming.DotsPerClock)
        {
            Crtc.Tick();
            bool isLowClock = ((_counter + left) & 0x0F) == LowClockStep;
            Draw(ref _beam, _scanned, Crtc, isLowClock, isSnow: _snowDots == left && width == 8);
        }

        _counter = (_counter + PcTiming.DotsPerClock) & 0x0F;
        if (_readyDots > 0) { _readyDots -= PcTiming.DotsPerClock; }
        if (_snowDots > 0) { _snowDots -= PcTiming.DotsPerClock; }
    }

    /// <inheritdoc/>
    public void Reset()
    {
        Mode = 0;
        ColorSelect = 0;
        Crtc.Reset();
    }

    /// <inheritdoc/>
    public void Render(Span<byte> pixels, bool scanned)
    {
        IVideoSource.ThrowIfNotFrame(pixels, Width, Height);
        if (!scanned) { DrawWhole(); }
        CgaFrame frame = scanned ? _scanned : _whole;
        Span<uint> output = MemoryMarshal.Cast<byte, uint>(pixels);
        CgaComposite? composite = Monitor == CgaMonitor.Rgb ? null : _composite ??= new(s_colors, Version);
        for (int line = 0; line < CgaFrame.Lines; line++)
        {
            ReadOnlySpan<byte> from = frame.Dots.AsSpan(line * FrameWidth, FrameWidth);
            Span<uint> row = output.Slice(line * 2 * FrameWidth, FrameWidth);
            if (composite is null)
            {
                for (int x = 0; x < FrameWidth; x++) { row[x] = s_colors[from[x] & 0x0F]; }
            }
            else
            {
                composite.Show(from, frame.Bursts[line], Monitor, row);
            }

            row.CopyTo(output[(((line * 2) + 1) * FrameWidth)..]);
        }
    }

    // Draws from a copy of the 6845 until a whole frame has gone by; a stopped or odd one gives up after three.
    private void DrawWhole()
    {
        _whole.Clear();
        Crtc6845 crtc = Crtc.Clone();
        CgaBeam beam = default;
        int frames = 0;
        bool sync = crtc.VerticalSync;
        int width = CharacterDots;
        int step = (_counter & 8) + 8;
        for (int dot = 0; dot < DotsPerLine * LinesPerFrame * 3 && frames < 2; dot += width)
        {
            crtc.Tick();
            Draw(ref beam, _whole, crtc, isLowClock: width == 16 || ((step + dot) & 0x0F) == LowClockStep, isSnow: false);
            if (crtc.VerticalSync && !sync) { frames++; }
            sync = crtc.VerticalSync;
        }
    }

    /// <summary>
    ///  Renders the scanned frame.
    /// </summary>
    /// <returns>704×480 RGBA.</returns>
    public byte[] RenderBitmap()
    {
        byte[] pixels = new byte[FrameWidth * FrameHeight * 4];
        Render(pixels, scanned: true);
        return pixels;
    }

    // Bit 0 no display, bit 1 the light pen's latch, bit 2 its switch, open, and bit 3 the vertical sync.
    private byte Status => (byte)(
        0xF0 | (Crtc.DisplayEnable ? 0 : 1) | (_lightPen ? 2 : 0) | 4 | (Crtc.VerticalSync ? 8 : 0));

    // The latch must be cleared before the 6845 takes another strobe.
    private void StrobeLightPen()
    {
        if (_lightPen) { return; }
        _lightPen = true;
        Crtc.StrobeLightPen();
    }

    private void Draw(ref CgaBeam beam, CgaFrame frame, Crtc6845 crtc, bool isLowClock, bool isSnow)
    {
        Span<byte> dots = beam.Advance(frame, CharacterDots, isLowClock, crtc.HorizontalSync, crtc.VerticalSync);
        if (beam.IsBurst && beam.IsInFrame) { SetBurst(in beam, frame, crtc); }
        if (dots.IsEmpty) { return; }
        bool isGraphics = (Mode & Graphics) != 0;
        int kind = ((Mode & BlackAndWhite) != 0 ? CgaComposite.Monochrome : 0) | (isGraphics ? 0 : CgaComposite.Text);
        if (!crtc.DisplayEnable || (Mode & Enable) == 0)
        {
            // The register is the 640-dot modes' foreground, and outside the picture they are black. With the video off
            // the shift registers and the attribute are held at zero (sheet 2), so the picture is color 0, black in
            // text.
            bool isRegister = (Mode & WideGraphics) == 0 && (isGraphics || !crtc.DisplayEnable);
            dots.Fill((byte)(kind | (isRegister ? ColorSelect & 0x0F : 0)));
            return;
        }

        int address = isGraphics
            ? ((crtc.Address & 0x0FFF) << 1) | ((crtc.RowAddress & 1) << 13)
            : (crtc.Address & 0x1FFF) << 1;

        int first = isSnow ? _processorData : Memory[address];
        int second = isSnow ? _processorData : Memory[address + 1];
        if (isGraphics)
        {
            DrawPixels(dots, (first << 8) | second, kind);
        }
        else
        {
            DrawCharacter(dots, first, second, kind, crtc);
        }
    }

    // The adapter's burst is yellow. With 8-dot characters the BIOS's sync ends too soon for one, and a monitor finds
    // the border's color where it looks for it, which can stand in for a burst.
    private void SetBurst(in CgaBeam beam, CgaFrame frame, Crtc6845 crtc)
    {
        const int yellow = 6;
        bool isBorder = !crtc.DisplayEnable && (Mode & WideGraphics) == 0;
        int color = (Mode & BlackAndWhite) != 0 ? 0 : beam.HasBurst ? yellow : isBorder ? ColorSelect & 7 : 0;
        ref byte burst = ref frame.Bursts[beam.Line];
        if (beam.IsBurstStart || burst == 0) { burst = (byte)(color == 7 ? 0 : color); }
    }

    private void DrawCharacter(Span<byte> dots, int character, int attribute, int kind, Crtc6845 crtc)
    {
        int shape = _font[(character << 3) | (crtc.RowAddress & 7)];
        int background = attribute >> 4;

        // The cursor is on for 8 frames in 16, and a blinking character for 16 in 32.
        if (crtc.Cursor)
        {
            if ((Crtc.Fields & 8) == 0) { shape = 0xFF; }
            background = (Mode & Blink) != 0 ? background & 7 : background;
        }
        else if ((Mode & Blink) != 0)
        {
            background &= 7;
            if ((attribute & 0x80) != 0 && (Crtc.Fields & 0x10) != 0) { shape = 0; }
        }

        byte on = (byte)(kind | (attribute & 0x0F));
        byte off = (byte)(kind | background);
        int shift = dots.Length >> 4;
        for (int dot = 0; dot < dots.Length; dot++)
        {
            dots[dot] = (shape & (0x80 >> (dot >> shift))) != 0 ? on : off;
        }
    }

    private void DrawPixels(Span<byte> dots, int data, int kind)
    {
        if ((Mode & WideGraphics) != 0)
        {
            // With 8-dot characters a dot is two pixels long, of which the first shows here.
            int step = 16 / dots.Length;
            byte on = (byte)(kind | (ColorSelect & 0x0F));
            for (int dot = 0; dot < dots.Length; dot++)
            {
                dots[dot] = (data & (0x8000 >> (dot * step))) != 0 ? on : (byte)kind;
            }

            return;
        }

        int width = dots.Length / 8;
        for (int pixel = 0; pixel < 8; pixel++)
        {
            dots.Slice(pixel * width, width).Fill((byte)(kind | FourColor((data >> (14 - (pixel * 2))) & 3)));
        }
    }

    // A pixel's bit 1 is red and bit 0 green; the color select register gives the intensity and the blue, or, in black
    // and white, bit 0 is the blue as well. Color 0 is the register's.
    private int FourColor(int pixel)
    {
        if (pixel == 0) { return ColorSelect & 0x0F; }
        int blue = (Mode & BlackAndWhite) != 0 ? pixel & 1 : (ColorSelect >> 5) & 1;
        return ((ColorSelect >> 1) & 8) | (pixel << 1) | blue;
    }

    private static uint[] MakeColors(ReadOnlySpan<int> colors)
    {
        uint[] result = new uint[colors.Length];
        for (int index = 0; index < result.Length; index++)
        {
            uint rgba = ((uint)colors[index] << 8) | 0xFF;
            result[index] = BitConverter.IsLittleEndian ? BinaryPrimitives.ReverseEndianness(rgba) : rgba;
        }

        return result;
    }
}
