// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using System.Buffers.Binary;

namespace Retrocore.Machines.Pc;

/// <summary>
///  The PCjr's video: a 6845 that addresses the system's RAM, and IBM's Video Gate Array, which makes characters or
///  pixels of each two bytes and passes them through a palette.
/// </summary>
/// <remarks>
///  <para>
///   From "Video Color/Graphics Subsystem" and sheets 3 to 5 of the system board's diagrams in the <i>IBM PCjr Technical
///   Reference</i> (November 1983). A character that the 6845 counts is 8 dots of the 14.31818 MHz clock in the modes of
///   high bandwidth and 16 in the others. It shows two bytes: a character and its attribute, 16 pixels of one bit, 8 of
///   two, 4 of four, or, in the 640 by 200 mode of 4 colors, 8 pixels whose low bits are the first byte's.
///  </para>
///  <para>
///   Port <c>3DAh</c> has the gate array's address and its registers in turn, and a read of its status makes the next
///   write an address. A pixel's color, masked by register 1, looks up one of 16 palette registers. The border's color,
///   register 2's, doesn't pass the palette, and covers the picture while the video is disabled.
///  </para>
///  <para>
///   Blinking characters are off for 16 frames in 32, and the cursor for 8 in 16, as on the PC's color adapter: the
///   manual has no rates. While the gate array's address is that of a palette register, the video is disabled and the
///   screen shows that register's color; here that is all of it, the border too.
///  </para>
///  <para>
///   Left out: the gate array in its reset, which stops the RAM's cycles, so that only a program in ROM can set and
///   clear it, shows black here, and the RAM goes on; and port <c>61h</c> bit 2, by which the hardware sends the
///   memory's bytes through the character generator or around it, is taken to agree with the mode register. The modes of
///   high bandwidth, which IBM supports only with 128K, work here with 64K.
///  </para>
///  <para>
///   The composite output, which the television modulator has too, is <see cref="CgaComposite"/>'s. The gate array gives
///   each line a burst, unless its mode is black and white.
///  </para>
///  <para>
///   The frame is 704 by 480: 704 dots of each line from 176 dots after the horizontal sync starts, and 240 lines from
///   the 20th after the vertical sync starts, each two pixels high. The BIOS's modes start 192 to 224 dots and 38 lines
///   after the syncs, so their 640 by 200 picture sits inside a border.
///  </para>
///  <para>
///   The clocks are only counted, and drawn when something reads or changes the video, before the vertical sync next
///   changes, or before a write to the RAM that the picture comes from.
///  </para>
/// </remarks>
public sealed partial class PcjrVideo : IVideoSource
{
    /// <summary>
    ///  The frame's width in pixels.
    /// </summary>
    internal const int FrameWidth = 704;

    /// <summary>
    ///  The frame's height in pixels, two to a line.
    /// </summary>
    internal const int FrameHeight = 480;

    // Mode control 1, the gate array's register 0.
    private const int HighBandwidth = 0x01;
    private const int Graphics = 0x02;
    private const int BlackAndWhite = 0x04;
    private const int Enable = 0x08;
    private const int SixteenColor = 0x10;

    // Mode control 2, its register 3.
    private const int Blink = 0x02;
    private const int TwoColor = 0x08;

    // Either bit of register 4 is a reset.
    private const int AnyReset = 0x03;

    private const int PaletteAddress = 0x10;

    // The dots of the longest character, and a line and a frame of the BIOS's 6845 tables.
    private const int MaximumDots = 16;
    private const int DotsPerLine = 912;
    private const int LinesPerFrame = 262;

    // Intensity, red, green, blue; IBM's color displays make dark yellow brown.
    private static readonly uint[] s_colors = MakeColors(
    [
        0x000000, 0x0000AA, 0x00AA00, 0x00AAAA, 0xAA0000, 0xAA00AA, 0xAA5500, 0xAAAAAA,
        0x555555, 0x5555FF, 0x55FF55, 0x55FFFF, 0xFF5555, 0xFF55FF, 0xFFFF55, 0xFFFFFF
    ]);

    private readonly byte[] _memory;
    private readonly byte[] _font;
    private readonly byte[] _palette = new byte[16];
    private readonly Crtc6845 _crtc = new();
    private readonly CgaFrame _scanned = new();
    private readonly CgaFrame _whole = new();
    private CgaComposite? _composite;

    // The colors of the character that the beam is on, and how far it is into it.
    private readonly byte[] _dots = new byte[MaximumDots];
    private int _dot;
    private PcjrBeam _beam;
    private int _address;
    private bool _isDataNext;
    private byte _reset;
    private bool _lightPen;

    /// <summary>
    ///  Creates the video.
    /// </summary>
    /// <param name="memory">The system's RAM, 64K or 128K, which stays the caller's.</param>
    /// <param name="characters">The character generator, eight lines of each character in turn.</param>
    internal PcjrVideo(byte[] memory, ReadOnlySpan<byte> characters)
    {
        _memory = memory;
        _font = characters[..PcjrRoms.CharacterSize].ToArray();
        FindShownMemory();
    }

    /// <summary>
    ///  Gets the 6845, at ports <c>3D4h</c> and <c>3D5h</c>, which repeat from <c>3D0h</c>, advanced to the current clock.
    /// </summary>
    /// <remarks>Obtain it again after advancing the clock, and change it only through its ports.</remarks>
    public Crtc6845 Crtc { get { CatchUp(); return _crtc; } }

    /// <summary>
    ///  Gets or sets the monitor that <see cref="Render"/> shows the picture on.
    /// </summary>
    public CgaMonitor Monitor { get; set; }

    /// <summary>
    ///  Gets the gate array's mode control 1, its register 0.
    /// </summary>
    public byte Mode { get; private set; }

    /// <summary>
    ///  Gets the gate array's palette mask, its register 1.
    /// </summary>
    public byte PaletteMask { get; private set; }

    /// <summary>
    ///  Gets the gate array's border color, its register 2.
    /// </summary>
    public byte Border { get; private set; }

    /// <summary>
    ///  Gets the gate array's mode control 2, its register 3.
    /// </summary>
    public byte ModeControl { get; private set; }

    /// <summary>
    ///  Gets the page register, port <c>3DFh</c>: the 6845's page of 16K in bits 0 to 2, the processor's in 3 to 5, and
    ///  in 6 and 7 which of the 6845's row addresses take part in the address.
    /// </summary>
    public byte Pages { get; private set; }

    /// <summary>
    ///  Gets the 6845's vertical sync at the current clock, which <see cref="Advance"/> keeps without drawing.
    /// </summary>
    internal bool VerticalSync => _crtc.VerticalSync;

    /// <inheritdoc/>
    public int Width => FrameWidth;

    /// <inheritdoc/>
    public int Height => FrameHeight;

    /// <inheritdoc/>
    public int CyclesPerFrame => DotsPerLine * LinesPerFrame / PcTiming.DotsPerClock;

    private int CharacterDots => (Mode & HighBandwidth) != 0 ? 8 : 16;

    // Bit 0 the display, bit 1 the light pen's latch, bit 2 its switch, open, bit 3 the vertical sync, and bit 4 one of
    // the four color lines, which the address's low two bits choose.
    private byte Status
    {
        get
        {
            int status = 0xE4
                | (_crtc.DisplayEnable ? 0x01 : 0)
                | (_lightPen ? 0x02 : 0)
                | (_crtc.VerticalSync ? 0x08 : 0)
                | (((_dots[_dot] >> (_address & 3)) & 1) << 4);

            return (byte)status;
        }
    }

    /// <summary>
    ///  Gets a palette register: intensity, red, green and blue in bits 3 to 0.
    /// </summary>
    /// <param name="index">The register, 0 to 15.</param>
    /// <returns>The color.</returns>
    public byte Palette(int index) => _palette[index];

    /// <summary>
    ///  Gets the RAM address that the processor reaches through the window at <c>B8000h</c>, 16K that are there twice.
    /// </summary>
    /// <param name="offset">The offset into the window.</param>
    /// <returns>The address in the RAM.</returns>
    public int WindowAddress(int offset) =>
        ((((Pages >> 3) & 7) << 14) | (offset & 0x3FFF)) & (_memory.Length - 1);

    /// <summary>
    ///  Gets the RAM address of the first of the two bytes that the 6845 fetches.
    /// </summary>
    /// <param name="address">The 6845's address.</param>
    /// <param name="line">The 6845's row address.</param>
    /// <returns>The address in the RAM.</returns>
    public int FetchAddress(int address, int line)
    {
        int bit13 = (Pages & 0x40) != 0 ? line & 1 : (address >> 12) & 1;
        int bit14 = (Pages & 0x80) != 0 ? (line >> 1) & 1 : Pages & 1;
        return (((address & 0x0FFF) << 1) | (bit13 << 13) | (bit14 << 14) | ((Pages & 6) << 14))
            & (_memory.Length - 1);
    }

    /// <summary>
    ///  Writes the RAM.
    /// </summary>
    /// <param name="address">The address in the RAM.</param>
    /// <param name="value">The byte.</param>
    internal void WriteMemory(int address, byte value)
    {
        if ((address & _shownMask) == _shownAddress) { CatchUp(); }
        _memory[address] = value;
    }

    /// <inheritdoc/>
    public void Render(Span<byte> pixels, bool scanned)
    {
        IVideoSource.ThrowIfNotFrame(pixels, Width, Height);
        CatchUp();
        if (!scanned) { DrawWhole(); }
        CgaComposite? composite =
            Monitor == CgaMonitor.Rgb ? null : _composite ??= new(s_colors, CgaCompositeOutput.Pcjr);

        (scanned ? _scanned : _whole).Render(pixels, s_colors, Monitor, composite);
    }

    // Draws from a copy of the 6845 until a whole frame has gone by; a stopped or odd one gives up after three.
    private void DrawWhole()
    {
        _whole.Clear();
        Crtc6845 crtc = _crtc.Clone();
        PcjrBeam beam = default;
        Span<byte> dots = stackalloc byte[MaximumDots];
        int frames = 0;
        bool sync = crtc.VerticalSync;
        int width = CharacterDots;
        for (int dot = 0; dot < DotsPerLine * LinesPerFrame * 3 && frames < 2; dot += width)
        {
            crtc.Tick();
            Draw(ref beam, _whole, dots[..width], crtc);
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
    ///  Takes the board's reset line.
    /// </summary>
    internal void Reset()
    {
        CatchUp();
        Mode = 0;
        _isDataNext = false;
        _address = 0;
        _crtc.Reset();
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
            case < 8:
                _crtc.Write(port & 1, value);
                break;
            case 0xA or 0xE:
                if (_isDataNext) { WriteRegister(value); }
                else { _address = value & 0x1F; }
                _isDataNext = !_isDataNext;
                break;
            case 0xB:
                _lightPen = false;
                break;
            case 0xC:
                StrobeLightPen();
                break;
            case 0xF:
                Pages = value;
                FindShownMemory();
                break;
        }

        FindNextSync();
    }

    /// <summary>
    ///  Reads one of the ports <c>3D0h</c> to <c>3DFh</c>.
    /// </summary>
    /// <param name="port">The port; its low four bits count.</param>
    /// <returns>The value; <c>FFh</c> for a port that can't be read.</returns>
    internal byte Read(int port)
    {
        CatchUp();
        switch (port & 0x0F)
        {
            case < 8:
                return _crtc.Read(port & 1);
            case 0xA or 0xE:
                _isDataNext = false;
                return Status;
            default:
                return 0xFF;
        }
    }

    // The latch must be cleared before the 6845 takes another strobe.
    private void StrobeLightPen()
    {
        if (_lightPen) { return; }
        _lightPen = true;
        _crtc.StrobeLightPen();
    }

    private void WriteRegister(byte value)
    {
        switch (_address)
        {
            case 0:
                Mode = (byte)(value & 0x1F);
                break;
            case 1:
                PaletteMask = (byte)(value & 0x0F);
                break;
            case 2:
                Border = (byte)(value & 0x0F);
                break;
            case 3:
                ModeControl = (byte)(value & 0x0F);
                break;
            case 4:
                _reset = value;
                break;
            case >= PaletteAddress:
                _palette[_address & 0x0F] = (byte)(value & 0x0F);
                break;
        }
    }

    private void Draw(ref PcjrBeam beam, CgaFrame frame, Span<byte> dots, Crtc6845 crtc)
    {
        const byte yellow = 6;
        Shade(dots, crtc);
        bool isColor = (Mode & BlackAndWhite) == 0;
        Span<byte> output = beam.Advance(
            frame,
            dots.Length,
            crtc.HorizontalSync,
            crtc.VerticalSync,
            burst: isColor ? yellow : (byte)0);

        if (output.IsEmpty) { return; }
        ulong flags = KindFlags;
        BinaryPrimitives.WriteUInt64LittleEndian(output, flags | BinaryPrimitives.ReadUInt64LittleEndian(dots));
        if (output.Length == 16)
        {
            BinaryPrimitives.WriteUInt64LittleEndian(output[8..], flags | BinaryPrimitives.ReadUInt64LittleEndian(dots[8..]));
        }
    }

    private void Shade(Span<byte> dots, Crtc6845 crtc)
    {
        if ((_reset & AnyReset) != 0)
        {
            dots.Clear();
        }
        else if (_address >= PaletteAddress)
        {
            dots.Fill(_palette[_address & 0x0F]);
        }
        else if (!crtc.DisplayEnable || (Mode & Enable) == 0)
        {
            dots.Fill(Border);
        }
        else
        {
            DrawCell(dots, crtc.Address, crtc);
        }
    }

    private void DrawCell(Span<byte> dots, int cell, Crtc6845 crtc)
    {
        int address = FetchAddress(cell, crtc.RowAddress);
        int first = _memory[address];
        int second = _memory[address + 1];
        if ((Mode & Graphics) != 0)
        {
            DrawPixels(dots, first, second);
        }
        else
        {
            DrawCharacter(dots, first, second, crtc.RowAddress, crtc.Cursor);
        }
    }

    // What the monitor is told of every dot, in each byte.
    private ulong KindFlags
    {
        get
        {
            int kind = ((Mode & BlackAndWhite) == 0 ? 0 : CgaComposite.Monochrome)
                | ((Mode & Graphics) != 0 ? 0 : CgaComposite.Text);

            return (uint)kind * 0x0101010101010101UL;
        }
    }

    private void DrawCharacter(Span<byte> dots, int character, int attribute, int line, bool cursor)
    {
        // The generator has eight lines, and RA3 turns it off past them.
        int shape = (line & 8) == 0 ? _font[(character << 3) | (line & 7)] : 0;
        int background = attribute >> 4;
        if ((ModeControl & Blink) != 0)
        {
            background &= 7;
            if ((attribute & 0x80) != 0 && IsBlinkOn) { shape = 0; }
        }

        if (cursor && (_crtc.Fields & 8) == 0) { shape = 0xFF; }
        byte on = _palette[attribute & 0x0F & PaletteMask];
        byte off = _palette[background & PaletteMask];
        CgaFrame.DrawTextDots(dots, shape, on, off);
    }

    private void DrawPixels(Span<byte> dots, int first, int second)
    {
        int data = (first << 8) | second;
        if ((Mode & SixteenColor) != 0)
        {
            int span = dots.Length / 4;
            for (int pixel = 0; pixel < 4; pixel++)
            {
                dots.Slice(pixel * span, span).Fill(Color((data >> (12 - (pixel * 4))) & 0x0F));
            }

            return;
        }

        if ((ModeControl & TwoColor) != 0)
        {
            // With high bandwidth a dot is half a pixel's time, so the first of each two shows.
            int step = 16 / dots.Length;
            byte on = Color(1);
            byte off = Color(0);
            for (int dot = 0; dot < dots.Length; dot++)
            {
                dots[dot] = (data & (0x8000 >> (dot * step))) != 0 ? on : off;
            }

            return;
        }

        if ((Mode & HighBandwidth) != 0)
        {
            for (int dot = 0; dot < dots.Length; dot++)
            {
                int bit = 7 - dot;
                dots[dot] = Color(((first >> bit) & 1) | (((second >> bit) & 1) << 1));
            }

            return;
        }

        for (int pixel = 0; pixel < 8; pixel++)
        {
            dots.Slice(pixel * 2, 2).Fill(Color((data >> (14 - (pixel * 2))) & 3));
        }
    }

    private bool IsBlinkOn => (_crtc.Fields & 0x10) != 0;

    // A pixel's color. With blinking on, the blink takes the place of the palette address's highest bit, past the mask.
    private byte Color(int pixel)
    {
        int index = pixel & PaletteMask;
        if ((ModeControl & Blink) != 0) { index = (index & 7) | (IsBlinkOn ? 8 : 0); }
        return _palette[index];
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
