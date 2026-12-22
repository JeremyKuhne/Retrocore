// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;

namespace Retrocore.Machines.Apple3;

/// <summary>
///  The Apple III's video: three text modes and four native graphics modes, on each of two pages, with a
///  128-character set in RAM, and the Apple II's modes in Apple II emulation.
/// </summary>
/// <remarks>
///  <para>
///   <c>$C050-$C057</c> set four switches, GR/TEXT, MIX, PG2 and HIRES (<see cref="Apple3Bus.VideoSwitches"/> bits
///   0-3), which choose the mode as the Service Reference Manual's truth table (6.24) has it. Without HIRES or MIX,
///   40-column text, in color with GR set; with MIX, 80-column text. With HIRES, 280×192 black and white, or with
///   GR a color byte per 7 dots; with HIRES and MIX, 560×192 black and white, or with GR 140×192 in 16 colors.
///  </para>
///  <para>
///   Text is in the system bank (page 1 <c>$0400</c>, page 2 <c>$0800</c>), graphics in bank 0 (seen at
///   <c>$2000-$9FFF</c>). Text modes that use both pages, for color text's characters and colors or 80 columns'
///   alternate bytes, swap them on page 2 (the manual's 6.2-6.8; MAME's 80 columns ignore the page). Graphics modes
///   that use two 8K areas have page 1 at <c>$2000</c> and <c>$4000</c> and page 2 at <c>$6000</c> and <c>$8000</c>.
///   For 280-dot color the manual's text (6.2-6.8) instead swaps page 1's areas, but its diagram (6.14) and the video
///   PROM's equations (6.29) move the page as in the other modes, and Apple's <c>.GRAFIX</c> driver and dealer
///   diagnostics draw there.
///  </para>
///  <para>
///   In Apple II emulation (<see cref="Apple3Bus.AppleIIMode"/>) the switches are the Apple II's, by the video PROM's
///   equations (6.29): the first is TEXT, MIX gives 40-column text on the last 32 lines, there are no 80 columns or
///   color text, and without HIRES a text byte is two lo-res blocks. Hi-res is one page of 280 dots, whose colors come
///   from the dots' places and each byte's bit 7: "identical to the Apple ][" (10.3), but for left-edge dots that some
///   colors at the right edge make blink, which is left out. So they are drawn as <see cref="Apple2.Apple2Video"/> draws
///   them, in the III's graphics colors. MAME draws the III's native modes there, so only 40-column text agrees.
///  </para>
///  <para>
///   Characters $00-$7F show inverse, or, where a glyph row's bit 7 is set, flash; $80-$FF show normally. Smooth
///   scrolling moves hi-res lines within each group of eight by <see cref="Apple3Bus.ScrollOffset"/>. With
///   <c>$C0DB</c> on, the character set loads from the screen holes as vertical blanking ends, as MAME does: a hole on
///   page 2 names the character and the hole on page 1 below it holds the row.
///  </para>
///  <para>
///   The colors are MAME's, which differ between text and graphics.
///  </para>
///  <para>
///   The Apple III Plus's picture has two rows for each line, both drawn alike until its interlace switch
///   is on. Then each field draws one of them: the second field the upper, as its vertical sync comes half a line
///   nearer its picture than the first's. The switch also puts the field on the FORCPAGE line of the video mode ROM,
///   342-0032, whose contents show page 1 in the III's own modes while the line is low, whichever page the program
///   chose. So page 1 shows on both rows, filling the space between lines, and when the program shows page 2, page 1
///   is on the rows between: the two pages make a picture of 384 rows. Apple II emulation's modes ignore the line.
///  </para>
/// </remarks>
public sealed class Apple3Video : IVideoSource, ICharacterSet
{
    private const int Lines = 192;

    // PG2 in the video switches: page 2.
    private const byte Page2Switch = 4;

    // In Apple II emulation, MIX shows text from this line on.
    private const int MixedTextLine = 160;

    // The graphics colors of the Apple II's hi-res dots: even and odd columns, then with the byte's bit 7 set.
    private const int Violet = 16 + 3;
    private const int Green = 16 + 12;
    private const int Blue = 16 + 6;
    private const int Orange = 16 + 9;

    // Four bits each of red, green and blue: text colors, then graphics colors.
    private static readonly ushort[] s_palette =
    [
        0x000, 0x505, 0x009, 0xD2D, 0x072, 0xAAA, 0x22F, 0x6AF,
        0x850, 0xF60, 0x555, 0xF9F, 0x1D0, 0xEE0, 0x4ED, 0xFFF,
        0x000, 0xD03, 0x009, 0xD2D, 0x072, 0x555, 0x22F, 0x6AF,
        0x850, 0xF60, 0xAAA, 0xF98, 0x1D0, 0xFF0, 0x4F9, 0xFFF
    ];

    private static readonly uint[] s_rgbaPalette = BuildRgbaPalette();
    private static readonly int[] s_screenHoles = [0x478, 0x4F8, 0x578, 0x5F8, 0x678, 0x6F8, 0x778, 0x7F8];

    private readonly Apple3Bus _bus;
    private readonly byte[] _characters = new byte[128 * 8];
    private readonly int _rowsPerLine;
    private readonly Apple3VideoLine[] _rows;
    private int _frames;

    /// <summary>
    ///  Constructs the video for a bus.
    /// </summary>
    /// <param name="bus">The bus whose memory and switches it shows.</param>
    /// <param name="plus">Whether it is the Apple III Plus's, whose picture has two rows for each line.</param>
    public Apple3Video(Apple3Bus bus, bool plus = false)
    {
        _bus = bus;
        _rowsPerLine = plus ? 2 : 1;
        _rows = new Apple3VideoLine[Lines * _rowsPerLine];
        CyclesPerFrame = 65 * (plus ? Apple3Machine.PlusFrameLines : Apple3Machine.FrameLines);
    }

    /// <summary>
    ///  Gets or sets whether the picture is interlaced, as <see cref="Apple3Machine.Interlaced"/> has it.
    /// </summary>
    internal bool Interlaced { get; set; }

    /// <summary>
    ///  Gets or sets whether an interlaced picture's second field is being drawn, which has the upper row of each
    ///  line and shows the page the program chose.
    /// </summary>
    internal bool SecondField { get; set; }

    /// <summary>
    ///  Gets the frame width: 560 dots, so 40-column and 280-dot modes draw each dot twice.
    /// </summary>
    public int Width => 560;

    /// <summary>
    ///  Gets the frame height: 192, or the Apple III Plus's 384, two rows for each line.
    /// </summary>
    public int Height => _rows.Length;

    /// <summary>
    ///  Gets the frame's length in 1 MHz cycles, 65 a line; at 2 MHz the CPU runs more. An interlaced picture's second
    ///  field is a line shorter.
    /// </summary>
    public int CyclesPerFrame { get; }

    /// <summary>
    ///  Gets the character set: 128 characters of 8 rows, dots in bits 0-6 from the left, bit 7 to flash.
    /// </summary>
    public Span<byte> CharacterRam => _characters;

    /// <summary>
    ///  Gets the frames counted so far, each field of an interlaced picture as one; flashing characters change every
    ///  16.
    /// </summary>
    public int Frames => _frames;

    /// <inheritdoc/>
    public void Render(Span<byte> pixels, bool scanned)
    {
        IVideoSource.ThrowIfNotFrame(pixels, Width, Height);

        Span<uint> output = MemoryMarshal.Cast<byte, uint>(pixels);
        Apple3VideoLine upper = Capture(Interlaced);
        Apple3VideoLine lower = Capture(secondField: false);
        bool flashOn = ((_frames >> 4) & 1) != 0;
        for (int y = 0; y < Height; y++)
        {
            bool isLower = y % _rowsPerLine != 0;
            Apple3VideoLine state = scanned ? _rows[y] : isLower ? lower : upper;
            Span<uint> row = output.Slice(y * Width, Width);
            if (isLower && state == (scanned ? _rows[y - 1] : upper))
            {
                output.Slice((y - 1) * Width, Width).CopyTo(row);
                continue;
            }

            RenderLine(row, y / _rowsPerLine, state, flashOn);
        }
    }

    /// <summary>
    ///  Renders a frame from current memory and switches.
    /// </summary>
    /// <returns><see cref="Width"/> by <see cref="Height"/> RGBA.</returns>
    public byte[] RenderBitmap()
    {
        byte[] pixels = new byte[Width * Height * 4];
        Render(pixels, scanned: false);
        return pixels;
    }

    /// <summary>
    ///  Notes the switches as the beam starts a visible line, for <see cref="Render"/> of what was scanned.
    /// </summary>
    /// <param name="line">The line, 0-191.</param>
    internal void StartLine(int line)
    {
        Apple3VideoLine state = Capture(SecondField);
        int upper = line * _rowsPerLine;
        if (!Interlaced)
        {
            _rows.AsSpan(upper, _rowsPerLine).Fill(state);
            return;
        }

        _rows[SecondField ? upper : upper + 1] = state;
    }

    /// <summary>
    ///  Ends vertical blanking: loads the character set from the screen holes when <c>$C0DB</c> asks, and counts the
    ///  frame.
    /// </summary>
    internal void EndVerticalBlank()
    {
        _frames++;
        if (!_bus.CharacterWrite) { return; }
        ReadOnlySpan<byte> ram = _bus.Ram;
        int system = ram.Length - 0x8000;
        for (int i = 0; i < s_screenHoles.Length; i++)
        {
            int hole = system + s_screenHoles[i];
            for (int j = 0; j < 4; j++)
            {
                _characters[(((ram[hole + 0x400 + j] & 0x7F) * 8) + ((i & 3) * 2)) & 0x3FF] = ram[hole + j];
                _characters[(((ram[hole + 0x404 + j] & 0x7F) * 8) + ((i & 3) * 2) + 1) & 0x3FF] = ram[hole + 4 + j];
            }
        }
    }

    /// <inheritdoc/>
    int ICharacterSet.CharacterWidth => 7;

    /// <inheritdoc/>
    int ICharacterSet.CharacterHeight => 8;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   From the character set in RAM as the screen draws it: $00-$7F inverse, or flashing where a glyph row's bit 7
    ///   is set, with <paramref name="flashed"/> the phase that shows it normal; $80-$FF normal.
    ///  </para>
    /// </remarks>
    bool ICharacterSet.IsLit(byte code, int line, int pixel, bool flashed)
    {
        if (line is < 0 or >= 8 || pixel is < 0 or >= 7) { return false; }
        byte dots = _characters[((code & 0x7F) * 8) + line];
        bool inverse = (code & 0x80) == 0 && ((dots & 0x80) == 0 || !flashed);
        return (((dots >> pixel) & 1) != 0) != inverse;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The character set is SOS's, loaded into RAM, which follows ASCII; control codes have no character.
    ///  </para>
    /// </remarks>
    char ICharacterSet.Character(byte code)
    {
        char ascii = (char)(code & 0x7F);
        return ascii is >= ' ' and < (char)0x7F ? ascii : '\0';
    }

    // What the video hardware is set to. An interlaced picture's first field holds FORCPAGE low, which shows page 1 in
    // the III's own modes.
    private Apple3VideoLine Capture(bool secondField)
    {
        bool appleII = _bus.AppleIIMode;
        bool firstPage = Interlaced && !secondField && !appleII;
        return new(
            (byte)(firstPage ? _bus.VideoSwitches & ~Page2Switch : _bus.VideoSwitches),
            (byte)(_bus.SmoothScroll ? _bus.ScrollOffset : 0),
            (_bus.Environment & Apple3Bus.VideoEnable) != 0,
            appleII);
    }

    private void RenderLine(Span<uint> line, int y, Apple3VideoLine state, bool flashOn)
    {
        if (!state.VideoOn)
        {
            line.Clear();
            return;
        }

        if (state.AppleII)
        {
            RenderAppleIILine(line, y, state, flashOn);
            return;
        }

        bool gr = (state.Switches & 1) != 0;
        bool mix = (state.Switches & 2) != 0;
        bool page2 = (state.Switches & 4) != 0;
        bool hires = (state.Switches & 8) != 0;
        ReadOnlySpan<byte> ram = _bus.Ram;
        uint[] palette = s_rgbaPalette;
        if (!hires)
        {
            int system = ram.Length - 0x8000;
            int text = system + TextRow(y >> 3);
            int glyphRow = y & 7;
            int primary = text + (page2 ? 0x800 : 0x400);
            int secondary = text + (page2 ? 0x400 : 0x800);
            if (mix)
            {
                uint white = palette[15];
                uint black = palette[0];
                for (int x = 0; x < 40; x++)
                {
                    Glyph(line, x * 14, ram[primary + x], glyphRow, flashOn, wide: false, white, black);
                    Glyph(line, (x * 14) + 7, ram[secondary + x], glyphRow, flashOn, wide: false, white, black);
                }
            }
            else
            {
                for (int x = 0; x < 40; x++)
                {
                    byte colors = gr ? ram[secondary + x] : (byte)0xF0;
                    Glyph(
                        line,
                        x * 14,
                        ram[primary + x],
                        glyphRow,
                        flashOn,
                        wide: true,
                        palette[colors >> 4],
                        palette[colors & 0x0F]);
                }
            }

            return;
        }

        int ly = (y & ~7) | (((y & 7) + state.Scroll) & 7);
        int row = HiresRow(ly);
        if (!mix)
        {
            // 280 dots: black and white, page 2 at $4000; or with a color byte per 7 dots 8K on, page 2 at $6000.
            int dots = row + (page2 ? (gr ? 0x4000 : 0x2000) : 0);
            int colors = dots + 0x2000;
            uint bwOn = palette[15];
            uint bwOff = palette[0];
            for (int x = 0; x < 40; x++)
            {
                byte b = ram[dots + x];
                uint on = gr ? palette[16 + (ram[colors + x] >> 4)] : bwOn;
                uint off = gr ? palette[16 + (ram[colors + x] & 0x0F)] : bwOff;
                int offset = x * 14;
                for (int bit = 0; bit < 7; bit++)
                {
                    uint pixel = ((b >> bit) & 1) != 0 ? on : off;
                    line[offset] = pixel;
                    line[offset + 1] = pixel;
                    offset += 2;
                }
            }

            return;
        }

        int first = row + (page2 ? 0x4000 : 0);
        int second = row + (page2 ? 0x6000 : 0x2000);
        if (!gr)
        {
            // 560 dots: 7 from the primary byte, then 7 from the secondary.
            uint white = palette[15];
            uint black = palette[0];
            for (int x = 0; x < 40; x++)
            {
                byte b0 = ram[first + x];
                byte b1 = ram[second + x];
                int offset = x * 14;
                for (int bit = 0; bit < 7; bit++)
                {
                    line[offset + bit] = ((b0 >> bit) & 1) != 0 ? white : black;
                    line[offset + 7 + bit] = ((b1 >> bit) & 1) != 0 ? white : black;
                }
            }

            return;
        }

        // 140 dots in 16 colors: four bytes, primary and secondary alternately, hold seven 4-bit dots.
        for (int x = 0; x < 20; x++)
        {
            int bits = (ram[first + (2 * x)] & 0x7F)
                | ((ram[second + (2 * x)] & 0x7F) << 7)
                | ((ram[first + (2 * x) + 1] & 0x7F) << 14)
                | ((ram[second + (2 * x) + 1] & 0x7F) << 21);

            int baseOffset = x * 28;
            for (int dot = 0; dot < 7; dot++)
            {
                uint pixel = palette[16 + ((bits >> (dot * 4)) & 0x0F)];
                int offset = baseOffset + (dot * 4);
                line[offset] = pixel;
                line[offset + 1] = pixel;
                line[offset + 2] = pixel;
                line[offset + 3] = pixel;
            }
        }
    }

    // The Apple II's modes: text, lo-res and hi-res, each graphics mode with or without four rows of text.
    private void RenderAppleIILine(Span<uint> line, int y, Apple3VideoLine state, bool flashOn)
    {
        bool text = (state.Switches & 1) != 0 || ((state.Switches & 2) != 0 && y >= MixedTextLine);
        bool page2 = (state.Switches & 4) != 0;
        bool hires = (state.Switches & 8) != 0;
        ReadOnlySpan<byte> ram = _bus.Ram;
        uint[] palette = s_rgbaPalette;
        uint white = palette[15];
        uint black = palette[0];
        if (text || !hires)
        {
            ReadOnlySpan<byte> row = ram.Slice(ram.Length - 0x8000 + TextRow(y >> 3) + (page2 ? 0x800 : 0x400), 40);
            for (int x = 0; x < 40; x++)
            {
                if (text)
                {
                    Glyph(line, x * 14, row[x], y & 7, flashOn, wide: true, white, black);
                    continue;
                }

                // A byte is two blocks, the low nibble above the high one.
                uint color = palette[16 + ((row[x] >> (y & 4)) & 0x0F)];
                line.Slice(x * 14, 14).Fill(color);
            }

            return;
        }

        int scrolled = (y & ~7) | (((y & 7) + state.Scroll) & 7);
        ReadOnlySpan<byte> bytes = ram.Slice(HiresRow(scrolled) + (page2 ? 0x2000 : 0), 40);
        for (int x = 0; x < Width; x++)
        {
            // Bit 7 delays a byte's dots by half a dot, and the dot before reaches into the gap.
            int column = x / 14;
            bool delayed = (bytes[column] & 0x80) != 0;
            int within = (x % 14) - (delayed ? 1 : 0);
            int dot = within < 0 ? (column * 7) - 1 : (column * 7) + (within / 2);
            if (!Lit(bytes, dot))
            {
                line[x] = black;
                continue;
            }

            // Two dots side by side are white; a lone one has the color of its place.
            if (Lit(bytes, dot - 1) || Lit(bytes, dot + 1))
            {
                line[x] = white;
                continue;
            }

            bool even = (dot & 1) == 0;
            line[x] = palette[(bytes[dot / 7] & 0x80) != 0 ? (even ? Blue : Orange) : (even ? Violet : Green)];
        }

        static bool Lit(ReadOnlySpan<byte> bytes, int dot) =>
            dot is >= 0 and < 280 && ((bytes[dot / 7] >> (dot % 7)) & 1) != 0;
    }

    private void Glyph(
        Span<uint> line,
        int x,
        byte character,
        int glyphRow,
        bool flashOn,
        bool wide,
        uint foreground,
        uint background)
    {
        byte dots = _characters[((character & 0x7F) * 8) + glyphRow];
        bool inverse = (character & 0x80) == 0 && ((dots & 0x80) == 0 || flashOn);
        if (wide)
        {
            for (int bit = 0; bit < 7; bit++)
            {
                bool lit = ((dots >> bit) & 1) != 0;
                uint pixel = lit != inverse ? foreground : background;
                line[x + (bit * 2)] = pixel;
                line[x + (bit * 2) + 1] = pixel;
            }
        }
        else
        {
            for (int bit = 0; bit < 7; bit++)
            {
                bool lit = ((dots >> bit) & 1) != 0;
                line[x + bit] = lit != inverse ? foreground : background;
            }
        }
    }

    // A text row's offset in a page: the II's interleave, rows 0-7, 8-15 and 16-23 sharing each 128-byte block.
    private static int TextRow(int row) => ((row & 7) << 7) + ((row >> 3) * 40);

    // A hi-res line's offset in bank 0, for page 1 at $2000.
    private static int HiresRow(int line) => ((line & 7) << 10) + (((line >> 3) & 7) << 7) + ((line >> 6) * 40);

    private static uint[] BuildRgbaPalette()
    {
        uint[] palette = new uint[s_palette.Length];
        Span<byte> bytes = stackalloc byte[4];
        bytes[3] = 0xFF;
        for (int i = 0; i < s_palette.Length; i++)
        {
            ushort color = s_palette[i];
            bytes[0] = (byte)(((color >> 8) & 0x0F) * 17);
            bytes[1] = (byte)(((color >> 4) & 0x0F) * 17);
            bytes[2] = (byte)((color & 0x0F) * 17);
            palette[i] = MemoryMarshal.Read<uint>(bytes);
        }

        return palette;
    }
}
