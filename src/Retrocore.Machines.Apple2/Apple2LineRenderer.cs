// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;

namespace Retrocore.Machines.Apple2;

/// <summary>
///  Draws a line of the IIe's video, 560 pixels of RGBA, from its bytes and the switches each was fetched with: for
///  <see cref="Apple2Video"/>, whose remarks say how each mode is drawn and what it was checked against, and for the
///  Apple IIgs's video.
/// </summary>
internal sealed class Apple2LineRenderer
{
    private const int Width = Apple2Video.Width;

    // Each color's four bytes of RGBA as one value, in the order they are in memory.
    private readonly uint[] _palette;
    private readonly byte[] _characters;

    /// <summary>
    ///  Creates the renderer with a character generator and the IIe's colors.
    /// </summary>
    /// <param name="characters">
    ///  Glyphs of eight rows each in the form of <see cref="Apple2Roms.Characters"/>, 256 of them.
    /// </param>
    public Apple2LineRenderer(ReadOnlySpan<byte> characters)
        : this(characters, Palette)
    {
    }

    /// <summary>
    ///  Creates the renderer with a character generator and a machine's own colors.
    /// </summary>
    /// <param name="characters">
    ///  Glyphs of eight rows each in the form of <see cref="Apple2Roms.Characters"/>, 256 of them.
    /// </param>
    /// <param name="palette">The 16 lo-res colors, RGBA.</param>
    public Apple2LineRenderer(ReadOnlySpan<byte> characters, ReadOnlySpan<byte> palette)
    {
        _characters = characters.ToArray();
        _palette = MemoryMarshal.Cast<byte, uint>(palette).ToArray();
    }

    /// <summary>
    ///  Gets or sets the monitor the video is shown on.
    /// </summary>
    public Apple2Monitor Monitor { get; set; }

    /// <summary>
    ///  Gets or sets whether hi-res has no half-dot delay, as on an Apple II revision 0.
    /// </summary>
    public bool Revision0 { get; set; }

    /// <summary>
    ///  Draws a line.
    /// </summary>
    /// <param name="pixels">The line's 560 pixels.</param>
    /// <param name="row">The line, 0 to 191.</param>
    /// <param name="main">The 40 bytes fetched from main memory.</param>
    /// <param name="auxiliary">The 40 bytes fetched from auxiliary memory.</param>
    /// <param name="switches">The switches at each fetch.</param>
    /// <param name="flash">Whether flashing characters were in their inverse half at each fetch.</param>
    /// <param name="textColors">
    ///  At each fetch the text's color in the high four bits and its background's in the low four, or empty for the
    ///  IIe's text. Monochrome monitors take no notice of it.
    /// </param>
    public void Render(
        Span<byte> pixels,
        int row,
        ReadOnlySpan<byte> main,
        ReadOnlySpan<byte> auxiliary,
        ReadOnlySpan<Apple2Switches> switches,
        ReadOnlySpan<bool> flash,
        ReadOnlySpan<byte> textColors = default)
    {
        if (Monitor is Apple2Monitor.Color or Apple2Monitor.ColorRgb)
        {
            RenderColorLine(pixels, row, main, auxiliary, switches, flash, textColors);
        }
        else
        {
            RenderMonochromeLine(pixels, row, main, auxiliary, switches, flash);
        }
    }

    /// <summary>
    ///  Gets whether a line is shown as text: all of them in text mode, and the last 32 in mixed mode.
    /// </summary>
    /// <param name="switches">The switches.</param>
    /// <param name="row">The line.</param>
    /// <returns>Whether it is text.</returns>
    internal static bool IsText(Apple2Switches switches, int row) =>
        Has(switches, Apple2Switches.Text) || (Has(switches, Apple2Switches.Mixed) && row is >= 160 and < 192);

    private void RenderColorLine(
        Span<byte> pixels,
        int row,
        ReadOnlySpan<byte> main,
        ReadOnlySpan<byte> auxiliary,
        ReadOnlySpan<Apple2Switches> switches,
        ReadOnlySpan<bool> flash,
        ReadOnlySpan<byte> textColors)
    {
        for (int dot = 0; dot < Width; dot++) { SetPixel(pixels, dot, color: 0); }
        for (int column = 0; column < 40; column++)
        {
            Apple2Switches state = switches[column];
            int start = column * 14;
            bool doubleMode = Has(state, Apple2Switches.Column80) && Has(state, Apple2Switches.DoubleHiRes);
            if (IsText(state, row))
            {
                bool wide = Has(state, Apple2Switches.Column80);
                for (int dot = 0; dot < 14; dot++)
                {
                    int code = wide && dot < 7 ? auxiliary[column] : main[column];
                    if (code is >= 0x40 and < 0x80 && !Has(state, Apple2Switches.AlternateCharacters))
                    {
                        code = (code & 0x3F) | (flash[column] ? 0 : 0x80);
                    }

                    int bit = wide ? dot % 7 : dot / 2;
                    bool lit = ((_characters[code * 8 + (row & 7)] >> bit) & 1) == 0;
                    if (textColors.IsEmpty)
                    {
                        SetTextPixel(pixels, start + dot, lit, Monitor == Apple2Monitor.ColorRgb);
                    }
                    else
                    {
                        SetPixel(pixels, start + dot, lit ? textColors[column] >> 4 : textColors[column] & 0x0F);
                    }
                }
            }
            else if (!Has(state, Apple2Switches.HiRes))
            {
                for (int dot = 0; dot < 14; dot++)
                {
                    bool aux = doubleMode && dot < 7;
                    int color = ((aux ? auxiliary[column] : main[column]) >> (row & 4)) & 15;
                    if (aux) { color = ((color << 1) & 15) | (color >> 3); }
                    SetPixel(pixels, start + dot, color);
                }
            }
            else if (doubleMode)
            {
                for (int dot = start; dot < start + 14; dot++)
                {
                    int group = dot & ~3;
                    int value = 0;
                    for (int bit = 0; bit < 4; bit++)
                    {
                        int position = group + bit;
                        int cell = position / 14;
                        int within = position % 14;
                        byte source = within < 7 ? auxiliary[cell] : main[cell];
                        value = (value << 1) | ((source >> (within % 7)) & 1);
                    }

                    int color = (value & 5) | ((value & 2) << 2) | ((value & 8) >> 2);
                    SetPixel(pixels, dot, color);
                }
            }
            else if (Monitor == Apple2Monitor.ColorRgb)
            {
                // Each hi-res dot is two of the line's 560 pixels, in place: an RGB card has no half-dot delay.
                for (int dot = start; dot < start + 14; dot++)
                {
                    SetPixel(pixels, dot, RgbHiresColor(main, switches, row, dot >> 1));
                }
            }
            else
            {
                // A delayed byte's first half dot is the previous column's last dot, carried over; it and the dots
                // either side count only where their columns are shown as hi-res (see ShownHiresDot).
                for (int dot = 0; dot < 14; dot++)
                {
                    bool delayed = !Revision0 && (main[column] & 128) != 0;
                    int within = dot - (delayed ? 1 : 0);
                    int position = within < 0 ? column * 7 - 1 : column * 7 + within / 2;
                    if (!ShownHiresDot(main, switches, row, position))
                    {
                        continue;
                    }

                    if (within < 0 && column != 0)
                    {
                        delayed = !Revision0 && (main[column - 1] & 128) != 0;
                    }

                    bool white = ShownHiresDot(main, switches, row, position - 1)
                        || ShownHiresDot(main, switches, row, position + 1);

                    int color = white ? 3 : delayed ? (position & 1) == 0 ? 6 : 5 : (position & 1) == 0 ? 2 : 1;
                    HiresPalette.Slice(color * 4, 4).CopyTo(pixels.Slice((start + dot) * 4, 4));
                }
            }
        }
    }

    // A monochrome monitor's line: each 14 MHz dot lit or dark, as the video signal has it, with no color.
    private void RenderMonochromeLine(
        Span<byte> pixels,
        int row,
        ReadOnlySpan<byte> main,
        ReadOnlySpan<byte> auxiliary,
        ReadOnlySpan<Apple2Switches> switches,
        ReadOnlySpan<bool> flash)
    {
        ReadOnlySpan<byte> phosphor = Monitor switch
        {
            Apple2Monitor.Green => [51, 255, 102],
            Apple2Monitor.Amber => [255, 176, 0],
            _ => [240, 240, 240]
        };

        for (int column = 0; column < 40; column++)
        {
            Apple2Switches state = switches[column];
            int start = column * 14;
            bool doubleMode = Has(state, Apple2Switches.Column80) && Has(state, Apple2Switches.DoubleHiRes);
            for (int dot = 0; dot < 14; dot++)
            {
                bool lit;
                if (IsText(state, row))
                {
                    bool wide = Has(state, Apple2Switches.Column80);
                    int code = wide && dot < 7 ? auxiliary[column] : main[column];
                    if (code is >= 0x40 and < 0x80 && !Has(state, Apple2Switches.AlternateCharacters))
                    {
                        code = (code & 0x3F) | (flash[column] ? 0 : 0x80);
                    }

                    int bit = wide ? dot % 7 : dot / 2;
                    lit = ((_characters[code * 8 + (row & 7)] >> bit) & 1) == 0;
                }
                else if (!Has(state, Apple2Switches.HiRes))
                {
                    // Lo-res colors are patterns of four dots repeating along the line.
                    bool aux = doubleMode && dot < 7;
                    int color = ((aux ? auxiliary[column] : main[column]) >> (row & 4)) & 15;
                    lit = ((color >> ((start + dot) & 3)) & 1) != 0;
                }
                else if (doubleMode)
                {
                    // Double hi-res: the auxiliary byte's seven bits, then the main byte's, one dot each.
                    byte source = dot < 7 ? auxiliary[column] : main[column];
                    lit = ((source >> (dot % 7)) & 1) != 0;
                }
                else
                {
                    // Hi-res: each bit two dots wide, half a bit later when the byte's high bit is set. A delayed
                    // byte's first half dot is the previous column's last dot, carried over only when that column
                    // is shown as hi-res (see ShownHiresDot).
                    bool delayed = !Revision0 && (main[column] & 128) != 0;
                    int within = dot - (delayed ? 1 : 0);
                    lit = within < 0
                        ? ShownHiresDot(main, switches, row, column * 7 - 1)
                        : ((main[column] >> (within / 2)) & 1) != 0;
                }

                Span<byte> pixel = pixels.Slice((start + dot) * 4, 4);
                pixel[0] = lit ? phosphor[0] : (byte)0;
                pixel[1] = lit ? phosphor[1] : (byte)0;
                pixel[2] = lit ? phosphor[2] : (byte)0;
                pixel[3] = 255;
            }
        }
    }

    private static bool HiresBit(ReadOnlySpan<byte> bytes, int position) =>
        position is >= 0 and < 280 && (bytes[position / 7] & (1 << (position % 7))) != 0;
    private bool HiresHigh(ReadOnlySpan<byte> bytes, int position) => !Revision0 && (bytes[position / 7] & 128) != 0;

    // The palette color an RGB card shows for hi-res dot 0-279 of a line. The card turns the dot pattern into colors
    // with no color fringing:
    //
    //  - A lit dot beside another lit dot is white. A run of lit dots is white to its exact edges, with no colored
    //    fringe at either end, so a white line or a white area is white throughout.
    //  - A lone lit dot (dark on both sides) is its color: violet or blue on an even dot, green or orange on an odd
    //    one, blue and orange when bit 7 of its byte is set. A one-dot-wide line, such as a steep HPLOT diagonal,
    //    therefore stays colored, as it does on the real cards: a lone dot carries no white.
    //  - A dark dot between two lone lit dots (the middle of 10101) takes their color, so the alternating patterns
    //    that draw colored areas ($55 and $2A, $D5 and $AA) fill solid instead of striped.
    //  - Any other dark dot is black. That includes the gap in 11011, between two white runs; AppleWin colors it, and
    //    neither the Video-7 nor Apple's card manual says which is right.
    //
    // Only dots of columns shown as hi-res count as lit (see ShownHiresDot): where a scanned line changes mode partway,
    // the hi-res stretch ends as it does at the screen's edges, whatever bytes the text, lo-res or double hi-res beside
    // it hold.
    private int RgbHiresColor(
        ReadOnlySpan<byte> bytes,
        ReadOnlySpan<Apple2Switches> switches,
        int row,
        int position)
    {
        if (ShownHiresDot(bytes, switches, row, position))
        {
            bool inRun = ShownHiresDot(bytes, switches, row, position - 1) || ShownHiresDot(bytes, switches, row, position + 1);
            return inRun ? RgbWhite : RgbLoneDotColor(bytes, position);
        }

        return IsLoneShownHiresDot(bytes, switches, row, position - 1) && IsLoneShownHiresDot(bytes, switches, row, position + 1)
            ? RgbLoneDotColor(bytes, position - 1)
            : RgbBlack;
    }

    // Whether hi-res dot 0-279 is lit, for working out its neighbours' colors: its bit is set and its column is shown
    // as hi-res. A column shown as text, lo-res or double hi-res holds other bytes, so its bits are not hi-res dots,
    // and a scanned line's hi-res stretch ends at a mid-line mode change as it does at the screen's edges.
    private static bool ShownHiresDot(ReadOnlySpan<byte> bytes, ReadOnlySpan<Apple2Switches> switches, int row, int position)
    {
        return HiresBit(bytes, position) && IsHires(switches[position / 7], row);
    }

    // A lit dot with dark dots on both sides, counting only dots shown as hi-res.
    private static bool IsLoneShownHiresDot(
        ReadOnlySpan<byte> bytes,
        ReadOnlySpan<Apple2Switches> switches,
        int row,
        int position)
    {
        bool lit = ShownHiresDot(bytes, switches, row, position);
        bool before = ShownHiresDot(bytes, switches, row, position - 1);
        bool after = ShownHiresDot(bytes, switches, row, position + 1);
        return lit && !before && !after;
    }

    // Whether a column is shown as single hi-res: not text, not lo-res and not double hi-res.
    private static bool IsHires(Apple2Switches switches, int row)
    {
        bool doubleHires = Has(switches, Apple2Switches.Column80) && Has(switches, Apple2Switches.DoubleHiRes);
        return Has(switches, Apple2Switches.HiRes) && !IsText(switches, row) && !doubleHires;
    }

    // A lone hi-res dot's color on an RGB card: its column (even or odd) and its byte's bit 7 pick one of four.
    private int RgbLoneDotColor(ReadOnlySpan<byte> bytes, int position) =>
        ((position & 1) == 0, HiresHigh(bytes, position)) switch
        {
            (true, false) => RgbViolet,
            (true, true) => RgbBlue,
            (false, false) => RgbGreen,
            _ => RgbOrange
        };

    // The lo-res palette entries that an RGB card shows hi-res and text in.
    private const int RgbBlack = 0;
    private const int RgbViolet = 3;
    private const int RgbBlue = 6;
    private const int RgbOrange = 9;
    private const int RgbGreen = 12;
    private const int RgbWhite = 15;

    private static bool Has(Apple2Switches switches, Apple2Switches flag) => (switches & flag) != 0;

    // A text dot: white on black on an RGB card (its text color switches set to white), else the composite monitor's
    // text color.
    private void SetTextPixel(Span<byte> pixels, int position, bool lit, bool rgb)
    {
        if (rgb)
        {
            SetPixel(pixels, position, lit ? RgbWhite : RgbBlack);
            return;
        }

        Span<byte> pixel = pixels.Slice(position * 4, 4);
        pixel[0] = lit ? (byte)182 : (byte)16;
        pixel[1] = lit ? (byte)243 : (byte)21;
        pixel[2] = lit ? (byte)182 : (byte)16;
        pixel[3] = 255;
    }

    private void SetPixel(Span<byte> pixels, int position, int color) =>
        MemoryMarshal.Write(pixels.Slice(position * 4, 4), _palette[color]);

    private static ReadOnlySpan<byte> Palette =>
    [
        0,0,0,255, 221,0,51,255, 0,0,153,255, 221,34,221,255,
        0,119,34,255, 85,85,85,255, 34,34,255,255, 102,170,255,255,
        136,85,0,255, 255,102,0,255, 170,170,170,255, 255,153,136,255,
        17,221,0,255, 255,255,0,255, 74,253,197,255, 255,255,255,255
    ];

    private static ReadOnlySpan<byte> HiresPalette =>
    [
        0,0,0,255, 1,255,1,255, 255,1,255,255, 255,255,255,255,
        0,0,0,255, 255,150,1,255, 1,150,255,255, 255,255,255,255
    ];
}
