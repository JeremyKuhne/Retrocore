// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Pc;
using System.Buffers.Binary;

namespace Retrocore.Machines.Tandy1000;

/// <summary>
///  The Tandy 1000's video: a 6845 that addresses 128 KB of RAM shared with the CPU, and a video array that turns each
///  two bytes into a character or pixels and passes them through a palette.
/// </summary>
/// <remarks>
///  <para>
///   From the video controller's specification in the <i>Tandy 1000 SX Technical Reference Manual</i>, whose register
///   tables this class's methods follow, and "Video System Logic" in the <i>Tandy 1000 Service Manual</i>. Every
///   character the 6845 counts is 8 dots of the 14.31818 MHz clock with the mode register's bit 0 set and 16 without,
///   and shows two bytes: a character and its attribute, 16 pixels of one bit, 8 of two bits, 4 of four bits, or, in
///   the 640 by 200 4-color mode, 8 pixels with the low bits in the first byte and the high bits in the second.
///  </para>
///  <para>
///   A pixel's 4-bit color is masked by array register 1 and looks up one of the 16 palette registers. Outside the
///   picture the color select register's color goes the same way, or color 0 in the 640-dot graphics modes, where that
///   register is the foreground's only. The mode control's bit 2 puts the border register's color there instead, after
///   the palette. While the array's address is <c>10h</c> or more, the palette gives the register addressed for every
///   color, so all but that border shows it.
///  </para>
///  <para>
///   Where the manual is open or disagrees with itself: its palette section numbers the 2-color and 4-color modes'
///   colors 0 to 3, but its color select section, followed here, has that register take part in all but the 640 by
///   200 4-color mode. A picture turned off (mode bit 3) shows as border here. With blinking on, the manual gives
///   the color select register's bit 4 as the background's intensity; the BIOS sets that bit in every text mode, where
///   the background is plain black, so here a blinking mode's background is never intense. The cursor blinks every 8
///   frames and characters every 16, as on IBM's color adapter. The secondary 640 by 200 layout (mode control bit 5)
///   and the 1000 SX's 350-line monochrome monitor aren't modeled.
///  </para>
///  <para>
///   The composite output is <see cref="CgaComposite"/>'s. The manuals don't say when the
///   array gives a burst: here each line has one, unless the mode register's bit 2 makes the picture black and white.
///  </para>
///  <para>
///   The frame is 704 by 480: 704 dots of each line from 160 dots after the horizontal sync starts, and 240 lines from
///   the 20th after the vertical sync starts, each two pixels high. The BIOSes' modes start 192 to 208 dots and 38
///   lines (28 in text on a monitor) after the syncs, so their 640 by 200 or 225 picture sits inside a border.
///  </para>
///  <para>
///   The clocks are only counted, and drawn when something reads or changes the video, before the vertical sync next
///   changes, or before a write to the RAM that the picture comes from.
///  </para>
/// </remarks>
public sealed partial class Tandy1000Video : IVideoSource
{
    /// <summary>
    ///  The RAM's size.
    /// </summary>
    public const int MemorySize = 0x20000;

    /// <summary>
    ///  The character generator's size: 16 lines of 256 characters.
    /// </summary>
    public const int CharacterSize = 0x1000;

    /// <summary>
    ///  The frame's width in pixels.
    /// </summary>
    internal const int FrameWidth = 704;

    /// <summary>
    ///  The frame's height in pixels, two to a line.
    /// </summary>
    internal const int FrameHeight = 480;

    // The mode register, 3D8h.
    private const int FastClock = 0x01;
    private const int Graphics = 0x02;
    private const int BlackAndWhite = 0x04;
    private const int Enable = 0x08;
    private const int WideGraphics = 0x10;
    private const int Blink = 0x20;

    // The array's mode control, register 3.
    private const int BorderEnable = 0x04;
    private const int FourColorWide = 0x08;
    private const int SixteenColor = 0x10;

    // Intensity, red, green, blue, with dark yellow made brown as IBM's and Tandy's color monitors do.
    private static readonly uint[] s_colors = MakeColors(
    [
        0x000000, 0x0000AA, 0x00AA00, 0x00AAAA, 0xAA0000, 0xAA00AA, 0xAA5500, 0xAAAAAA,
        0x555555, 0x5555FF, 0x55FF55, 0x55FFFF, 0xFF5555, 0xFF55FF, 0xFFFF55, 0xFFFFFF
    ]);

    private readonly byte[] _characters;
    private readonly bool _extended;
    private readonly byte[] _palette = new byte[16];
    private readonly byte[] _memory = new byte[MemorySize];
    private readonly Crtc6845 _crtc = new();
    private readonly CgaFrame _scanned = new();
    private readonly CgaFrame _whole = new();
    private CgaComposite? _composite;
    private int _arrayAddress;
    private byte _extendedPages;
    private int _dots;
    private bool _lightPen;
    private Tandy1000Beam _beam;

    /// <summary>
    ///  Creates the video.
    /// </summary>
    /// <param name="characters">
    ///  The character generator, line by line: the first line of all 256 characters, then the second, 16 lines in all.
    /// </param>
    /// <param name="extended">Whether it has the 1000 SX's extended RAM page register, port <c>3DDh</c>.</param>
    /// <exception cref="ArgumentException"><paramref name="characters"/> is too short.</exception>
    public Tandy1000Video(ReadOnlySpan<byte> characters, bool extended)
    {
        if (characters.Length < CharacterSize)
        {
            throw new ArgumentException($"The character generator is {CharacterSize} bytes.", nameof(characters));
        }

        _characters = characters[..CharacterSize].ToArray();
        _extended = extended;
        for (int index = 0; index < _palette.Length; index++) { _palette[index] = (byte)index; }
        FindShownMemory();
    }

    /// <summary>
    ///  Gets the RAM the video and the CPU share, after drawing to the current clock.
    /// </summary>
    /// <remarks>Obtain it again before writing after any further clocks.</remarks>
    public byte[] Memory { get { CatchUp(); return _memory; } }

    /// <summary>
    ///  Gets the 6845, at ports <c>3D4h</c> and <c>3D5h</c>, advanced to the current clock.
    /// </summary>
    /// <remarks>Obtain it again after advancing the clock, and change it only through its ports.</remarks>
    public Crtc6845 Crtc { get { CatchUp(); return _crtc; } }

    /// <summary>
    ///  Gets or sets the monitor that <see cref="Render"/> shows the picture on.
    /// </summary>
    public CgaMonitor Monitor { get; set; }

    /// <summary>
    ///  Gets the mode register, port <c>3D8h</c>.
    /// </summary>
    public byte Mode { get; private set; }

    /// <summary>
    ///  Gets the color select register, port <c>3D9h</c>.
    /// </summary>
    public byte ColorSelect { get; private set; }

    /// <summary>
    ///  Gets the page register, port <c>3DFh</c>.
    /// </summary>
    public byte Pages { get; private set; }

    /// <summary>
    ///  Gets the array's palette mask, register 1.
    /// </summary>
    public byte PaletteMask { get; private set; } = 0x0F;

    /// <summary>
    ///  Gets the array's border color, register 2.
    /// </summary>
    public byte Border { get; private set; }

    /// <summary>
    ///  Gets the array's mode control, register 3.
    /// </summary>
    public byte ModeControl { get; private set; }

    /// <summary>
    ///  Gets the 6845's vertical sync at the current clock, which <see cref="Advance"/> keeps without drawing.
    /// </summary>
    internal bool VerticalSync => _crtc.VerticalSync;

    /// <inheritdoc/>
    public int Width => FrameWidth;

    /// <inheritdoc/>
    public int Height => FrameHeight;

    /// <summary>
    ///  Dots in a frame, at 14.31818 MHz.
    /// </summary>
    public const int DotsPerFrame = Tandy1000Timing.DotsPerLine * Tandy1000Timing.LinesPerFrame;

    /// <inheritdoc/>
    public int CyclesPerFrame => DotsPerFrame / DotsPerClock;

    /// <summary>
    ///  Gets or sets the dots of a CPU clock, which the 1000 SX's port <c>62h</c> changes.
    /// </summary>
    internal int DotsPerClock { get; set; } = Tandy1000Timing.DotsPerSlowClock;

    /// <summary>
    ///  Gets a palette register: intensity, red, green and blue in bits 3 to 0.
    /// </summary>
    /// <param name="index">The register, 0 to 15.</param>
    /// <returns>The color.</returns>
    public byte Palette(int index) => _palette[index];

    /// <summary>
    ///  Gets the RAM address the CPU reaches through the window at <c>B8000h</c>: 32 KB, or 16 KB twice when the page
    ///  register gives an odd page.
    /// </summary>
    /// <param name="offset">The offset into the window, 0 to <c>7FFFh</c>.</param>
    /// <returns>The address in <see cref="Memory"/>.</returns>
    public int WindowAddress(int offset)
    {
        int page = (Pages >> 3) & 7;
        int address = (page << 14) | (offset & ((page & 1) != 0 ? 0x3FFF : 0x7FFF));
        return (address | ((_extendedPages & 0x20) << 12)) & (MemorySize - 1);
    }

    /// <summary>
    ///  Gets the RAM address of the even byte of the two the 6845 fetches.
    /// </summary>
    /// <param name="address">The 6845's address.</param>
    /// <param name="line">The 6845's row address.</param>
    /// <returns>The address in <see cref="Memory"/>.</returns>
    public int FetchAddress(int address, int line)
    {
        // Graphics always switch 8K banks, as address mode bit 0 does (the page register's description).
        int mode = (Pages >> 6) | ((Mode & Graphics) != 0 ? 1 : 0);
        int page = (Pages & 7) << 14;
        int result = ((_extendedPages & 1) << 2 | mode) switch
        {
            0 => page | ((address & 0x1FFF) << 1),
            1 => page | ((address & 0x0FFF) << 1) | ((line & 1) << 13),
            2 => (page & 0x18000) | ((address & 0x1FFF) << 1) | ((line & 1) << 14),
            3 => (page & 0x18000) | ((address & 0x0FFF) << 1) | ((line & 3) << 13),
            4 => (page & 0x18000) | ((address & 0x3FFF) << 1),
            _ => (page & 0x10000) | ((address & 0x3FFF) << 1) | ((line & 1) << 15)
        };

        return (result | ((_extendedPages & 0x08) << 14)) & (MemorySize - 1);
    }

    /// <summary>
    ///  Writes the RAM.
    /// </summary>
    /// <param name="address">The address in <see cref="Memory"/>.</param>
    /// <param name="value">The byte.</param>
    internal void WriteMemory(int address, byte value)
    {
        if ((address & _shownMask) == _shownAddress) { CatchUp(); }
        _memory[address] = value;
    }

    /// <summary>
    ///  Reads the RAM, which the video doesn't change.
    /// </summary>
    /// <param name="address">The address in <see cref="Memory"/>.</param>
    /// <returns>The byte.</returns>
    internal byte PeekMemory(int address) => _memory[address];

    /// <inheritdoc/>
    public void Render(Span<byte> pixels, bool scanned)
    {
        IVideoSource.ThrowIfNotFrame(pixels, Width, Height);
        CatchUp();
        if (!scanned) { DrawWhole(); }
        CgaComposite? composite = Monitor == CgaMonitor.Rgb
            ? null
            : _composite ??= new(s_colors, _extended ? CgaCompositeOutput.Tandy1000Sx : CgaCompositeOutput.Pcjr);

        (scanned ? _scanned : _whole).Render(pixels, s_colors, Monitor, composite);
    }

    // Draws from a copy of the 6845 until a whole frame has gone by; a stopped or odd one gives up after three.
    private void DrawWhole()
    {
        _whole.Clear();
        Crtc6845 crtc = _crtc.Clone();
        Tandy1000Beam beam = default;
        int frames = 0;
        bool sync = crtc.VerticalSync;
        int width = CharacterDots;
        int dots = Tandy1000Timing.DotsPerLine * Tandy1000Timing.LinesPerFrame * 3;
        for (int dot = 0; dot < dots && frames < 2; dot += width)
        {
            crtc.Tick();
            Draw(ref beam, _whole, crtc);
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

    /// <summary>
    ///  Sets the registers as a system reset does.
    /// </summary>
    internal void Reset()
    {
        // The manual says so of the extended page register only; the rest is set by the BIOS before the picture is on.
        CatchUp();
        _extendedPages = 0;
        Mode = 0;
        _arrayAddress = 0;
        FindShownMemory();
        FindNextSync();
    }

    /// <summary>
    ///  Writes one of the ports <c>3D0h</c> to <c>3DFh</c>.
    /// </summary>
    /// <param name="port">The port; its low four bits count.</param>
    /// <param name="value">The value.</param>
    internal void Write(int port, byte value)
    {
        CatchUp();
        switch (port & 0x0F)
        {
            case 0x4 or 0x5:
                _crtc.Write(port, value);
                break;
            case 0x8:
                Mode = value;
                break;
            case 0x9:
                ColorSelect = value;
                break;
            case 0xA:
                _arrayAddress = value & 0x1F;
                break;
            case 0xB:
                _lightPen = false;
                break;
            case 0xC:
                StrobeLightPen();
                break;
            case 0xD when _extended:
                _extendedPages = value;
                break;
            case 0xE:
                WriteArray(value);
                break;
            case 0xF:
                Pages = value;
                break;
        }

        FindShownMemory();
        FindNextSync();
    }

    /// <summary>
    ///  Reads one of the ports <c>3D0h</c> to <c>3DFh</c>.
    /// </summary>
    /// <param name="port">The port; its low four bits count.</param>
    /// <returns>The value; <c>FFh</c> for a port that cannot be read.</returns>
    internal byte Read(int port) => (port & 0x0F) switch
    {
        0x5 => _crtc.Read(1),
        0xA => Status,
        _ => 0xFF
    };

    // The color select register's color, but black where that is the 640-dot modes' foreground.
    private int OutsideColor =>
        (Mode & Graphics) != 0 && (Mode & WideGraphics) != 0 ? 0 : ColorSelect & 0x0F;

    private int CharacterDots => (Mode & FastClock) != 0 ? 8 : 16;

    // Bit 0 no display, bit 1 the light pen's latch, bit 2 its switch, open, and bit 3 the vertical sync.
    private byte Status
    {
        get
        {
            CatchUp();
            return (byte)((_crtc.DisplayEnable ? 0 : 1) | (_lightPen ? 2 : 0) | 4 | (_crtc.VerticalSync ? 8 : 0));
        }
    }

    // The latch must be cleared before the 6845 takes another strobe.
    private void StrobeLightPen()
    {
        if (_lightPen) { return; }
        _lightPen = true;
        _crtc.StrobeLightPen();
    }

    private void WriteArray(byte value)
    {
        switch (_arrayAddress)
        {
            case 1:
                PaletteMask = (byte)(value & 0x0F);
                break;
            case 2:
                Border = (byte)(value & 0x0F);
                break;
            case 3:
                ModeControl = value;
                break;
            case >= 0x10:
                _palette[_arrayAddress & 0x0F] = (byte)(value & 0x0F);
                break;
        }
    }

    // A 4-bit color through the mask and the palette.
    private byte Color(int color) =>
        _palette[_arrayAddress >= 0x10 ? _arrayAddress & 0x0F : color & PaletteMask];

    private void Draw(ref Tandy1000Beam beam, CgaFrame frame, Crtc6845 crtc)
    {
        int width = CharacterDots;
        beam.Dot += width;
        bool horizontal = crtc.HorizontalSync;
        if (horizontal && !beam.HorizontalSync)
        {
            beam.Dot = 0;
            beam.Line++;
        }

        beam.HorizontalSync = horizontal;
        bool vertical = crtc.VerticalSync;
        if (vertical && !beam.VerticalSync) { beam.Line = -Tandy1000Beam.FirstLine; }
        beam.VerticalSync = vertical;

        const byte yellow = 6;
        bool isColor = (Mode & BlackAndWhite) == 0;
        if (beam.Dot == 0 && beam.IsInFrame) { frame.Bursts[beam.Line] = isColor ? yellow : (byte)0; }
        Span<byte> dots = beam.Dots(frame, width);
        if (dots.IsEmpty) { return; }
        DrawCells(dots, width, crtc.Address, crtc);
    }

    // Draws whole characters, with the outputs that the 6845 has now but for the address.
    private void DrawCells(Span<byte> dots, int width, int cell, Crtc6845 crtc)
    {
        bool isGraphics = (Mode & Graphics) != 0;
        int kind = ((Mode & BlackAndWhite) == 0 ? 0 : CgaComposite.Monochrome) | (isGraphics ? 0 : CgaComposite.Text);
        if (!crtc.DisplayEnable || (Mode & Enable) == 0)
        {
            dots.Fill((byte)(kind | ((ModeControl & BorderEnable) != 0 ? Border : Color(OutsideColor))));
            return;
        }

        for (int x = 0; x < dots.Length; x += width, cell++)
        {
            DrawPicture(dots.Slice(x, width), cell & 0x3FFF, crtc, kind, isGraphics);
        }
    }

    private void DrawPicture(Span<byte> dots, int cell, Crtc6845 crtc, int kind, bool isGraphics)
    {
        int address = FetchAddress(cell, crtc.RowAddress);
        int first = _memory[address];
        int second = _memory[address + 1];
        if (isGraphics)
        {
            DrawPixels(dots, first, second, kind);
        }
        else
        {
            DrawCharacter(dots, first, second, crtc.RowAddress, crtc.Cursor, kind);
        }
    }

    private void DrawCharacter(Span<byte> dots, int character, int attribute, int line, bool cursor, int kind)
    {
        int shape = _characters[((line & 0x0F) << 8) | character];
        int background = attribute >> 4;
        if ((Mode & Blink) != 0)
        {
            background &= 7;
            if ((attribute & 0x80) != 0 && (_crtc.Fields & 0x10) != 0) { shape = 0; }
        }

        if (cursor && (_crtc.Fields & 8) == 0) { shape = 0xFF; }
        byte on = (byte)(kind | Color(attribute & 0x0F));
        byte off = (byte)(kind | Color(background));
        CgaFrame.DrawTextDots(dots, shape, on, off);
    }

    private void DrawPixels(Span<byte> dots, int first, int second, int kind)
    {
        int data = (first << 8) | second;
        if ((ModeControl & SixteenColor) != 0)
        {
            int span = dots.Length / 4;
            for (int pixel = 0; pixel < 4; pixel++)
            {
                dots.Slice(pixel * span, span).Fill((byte)(kind | Color((data >> (12 - (pixel * 4))) & 0x0F)));
            }

            return;
        }

        if ((ModeControl & FourColorWide) != 0)
        {
            int span = dots.Length / 8;
            for (int pixel = 0; pixel < 8; pixel++)
            {
                int bit = 7 - pixel;
                int color = ((first >> bit) & 1) | (((second >> bit) & 1) << 1);
                dots.Slice(pixel * span, span).Fill((byte)(kind | Color(color)));
            }

            return;
        }

        if ((Mode & WideGraphics) != 0)
        {
            // At the fast clock a dot is half a pixel's time, so the first of each two shows.
            int step = 16 / dots.Length;
            byte on = (byte)(kind | Color(ColorSelect & 0x0F));
            byte off = (byte)(kind | Color(0));
            for (int dot = 0; dot < dots.Length; dot++)
            {
                dots[dot] = (data & (0x8000 >> (dot * step))) != 0 ? on : off;
            }

            return;
        }

        int width = dots.Length / 8;
        for (int pixel = 0; pixel < 8; pixel++)
        {
            dots.Slice(pixel * width, width).Fill((byte)(kind | Color(FourColor((data >> (14 - (pixel * 2))) & 3))));
        }
    }

    // The 320 by 200 4-color mode: bit 1 of the pixel is red and bit 0 green; the color select register gives the
    // intensity and the blue, or, in black and white, bit 0 is the blue as well.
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
