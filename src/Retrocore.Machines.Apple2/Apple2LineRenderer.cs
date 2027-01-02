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
internal sealed partial class Apple2LineRenderer
{
    private const int Width = Apple2Video.Width;

    // The 14 MHz dots a column of the line takes.
    private const int CellDots = 14;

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
        _palette = Rgba(palette);
    }

    /// <summary>
    ///  Gets or sets the monitor the video is shown on.
    /// </summary>
    public Apple2Monitor Monitor { get; set; }

    /// <summary>
    ///  Gets or sets whether <see cref="Apple2Monitor.ColorRgb"/> shows hi-res in the four colors a composite monitor
    ///  does, which are brighter, rather than in the palette's.
    /// </summary>
    public bool HasCompositeHiresColors { get; set; }

    /// <summary>
    ///  Gets or sets whether hi-res has no half-dot delay, as on an Apple II revision 0.
    /// </summary>
    public bool Revision0 { get; set; }

    /// <summary>
    ///  Gets or sets whether annunciator 3, when off, takes the delay from 40-column hi-res and halves the speed of
    ///  40-column lo-res, as on a IIe and a IIc.
    /// </summary>
    public bool HasAnnunciator3Modes { get; set; }

    /// <summary>
    ///  Gets or sets whether <see cref="Apple2Monitor.ColorRgb"/> is by a card in a IIe's auxiliary slot, which has
    ///  40-column text and hi-res in two colors a byte while annunciator 3 is off.
    /// </summary>
    public bool HasRgbCard { get; set; }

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
        bool card = HasRgbCard && Monitor == Apple2Monitor.ColorRgb;
        if (HasAnnunciator3Modes && !card && HasSlowColumn(switches, row))
        {
            if (_slowMain.Length == 0) { (_slowMain, _slowSwitches) = (new byte[40], new Apple2Switches[40]); }
            SlowColumns(main, switches, row);
            main = _slowMain;
            switches = _slowSwitches;
        }

        if (Monitor == Apple2Monitor.Television)
        {
            RenderTelevisionLine(pixels, row, main, auxiliary, switches, flash);
        }
        else if (Monitor is Apple2Monitor.Color or Apple2Monitor.ColorRgb or Apple2Monitor.Composite)
        {
            RenderColorLine(pixels, row, main, auxiliary, switches, flash, textColors);
            if (Monitor == Apple2Monitor.Composite) { FillPatterns(pixels, row, main, auxiliary, switches); }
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
        Span<uint> line = MemoryMarshal.Cast<byte, uint>(pixels)[..Width];
        bool rgb = Monitor == Apple2Monitor.ColorRgb;
        bool card = rgb && HasRgbCard;

        // A text dot is white on black: on an RGB card its text color switches are taken as set to white.
        uint textLit = _palette[RgbWhite];
        uint textDark = _palette[RgbBlack];
        for (int column = 0; column < 40; column++)
        {
            Apple2Switches state = switches[column];
            Span<uint> cell = line.Slice(column * CellDots, CellDots);
            if (IsText(state, row))
            {
                int dots = TextDots(state, row, main[column], auxiliary[column], flash[column]);
                if (card && IsSlow(state))
                {
                    DrawTwoColors(cell, dots, auxiliary[column]);
                }
                else if (textColors.IsEmpty)
                {
                    Draw(cell, dots, textLit, textDark);
                }
                else
                {
                    Draw(cell, dots, _palette[textColors[column] >> 4], _palette[textColors[column] & 0x0F]);
                }
            }
            else if (!Has(state, Apple2Switches.HiRes))
            {
                (int first, int second) = LoresColors(state, row, main[column], auxiliary[column]);

                // The auxiliary color's bits are turned one place, as its dots start a quarter of a color cycle off.
                if (IsDouble(state)) { first = ((first << 1) & 15) | (first >> 3); }
                cell[..7].Fill(_palette[first]);
                cell[7..].Fill(_palette[second]);
            }
            else if (IsDouble(state))
            {
                if (rgb) { DrawRgbDoubleHires(cell, column, main, auxiliary, state); }
                else { DrawDoubleHires(cell, column, main, auxiliary); }
            }
            else if (card && IsSlow(state))
            {
                DrawTwoColors(cell, s_doubled[main[column] & 0x7F], auxiliary[column]);
            }
            else if (rgb)
            {
                DrawRgbHires(cell, column, NearbyHiresDots(main, switches, row, column), main);
            }
            else
            {
                DrawHires(cell, column, NearbyHiresDots(main, switches, row, column), main);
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
        Span<uint> line = MemoryMarshal.Cast<byte, uint>(pixels)[..Width];
        uint dark = s_phosphors[0];
        uint lit = Monitor switch
        {
            Apple2Monitor.Green => s_phosphors[1],
            Apple2Monitor.Amber => s_phosphors[2],
            _ => s_phosphors[3]
        };

        for (int column = 0; column < 40; column++)
        {
            Apple2Switches state = switches[column];
            int start = column * CellDots;
            int dots;
            if (IsText(state, row))
            {
                dots = TextDots(state, row, main[column], auxiliary[column], flash[column]);
            }
            else if (!Has(state, Apple2Switches.HiRes))
            {
                // Lo-res colors are patterns of four dots repeating along the line.
                (int first, int second) = LoresColors(state, row, main[column], auxiliary[column]);
                dots = LoresDots(state, start, first, second);
            }
            else
            {
                dots = HiresDots(column, row, main, auxiliary, switches);
            }

            Draw(line.Slice(start, CellDots), dots, lit, dark);
        }
    }

    // A lo-res column's 14 dots, the first in bit 0: seven of each color's pattern, by their places on the line. Double
    // lo-res draws the main memory's a dot off, to match the auxiliary memory's.
    private static int LoresDots(Apple2Switches state, int start, int first, int second)
    {
        if (IsDouble(state)) { second = (second >> 1) | ((second & 1) << 3); }
        return (((first * 0x11111) >> (start & 3)) & 0x7F) | (((second * 0x11111) >> (start & 3)) & 0x3F80);
    }

    // A hi-res or double hi-res column's 14 dots, the first in bit 0.
    private int HiresDots(
        int column,
        int row,
        ReadOnlySpan<byte> main,
        ReadOnlySpan<byte> auxiliary,
        ReadOnlySpan<Apple2Switches> switches)
    {
        if (IsDouble(switches[column])) { return DoubleDots(main[column], auxiliary[column]); }

        // Hi-res: each bit two dots wide, half a bit later when the byte's high bit is set. A delayed byte's first half
        // dot is the previous column's last dot, carried over only when that column is shown as hi-res (see
        // NearbyHiresDots).
        int dots = s_doubled[main[column] & 0x7F];
        if (!IsDelayed(main[column])) { return dots; }
        int carried = column != 0 && IsHires(switches[column - 1], row) ? (main[column - 1] >> 6) & 1 : 0;
        return (dots << 1) | carried;
    }

    // Draws a column's 14 dots, the first in bit 0.
    private static void Draw(Span<uint> cell, int dots, uint lit, uint dark)
    {
        for (int dot = 0; dot < cell.Length; dot++)
        {
            cell[dot] = ((dots >> dot) & 1) != 0 ? lit : dark;
        }
    }

    // A text column's 14 dots, the first in bit 0: two characters of seven at 80 columns, the auxiliary memory's first,
    // or one of seven dots twice as wide.
    private int TextDots(Apple2Switches state, int row, byte main, byte auxiliary, bool flash)
    {
        int second = GlyphDots(state, row, main, flash);
        return Has(state, Apple2Switches.Column80)
            ? GlyphDots(state, row, auxiliary, flash) | (second << 7)
            : s_doubled[second];
    }

    // A character's seven dots on a line, the first in bit 0. The character generator's bits are 0 where lit.
    private int GlyphDots(Apple2Switches state, int row, int code, bool flash)
    {
        if (code is >= 0x40 and < 0x80 && !Has(state, Apple2Switches.AlternateCharacters))
        {
            code = (code & 0x3F) | (flash ? 0 : 0x80);
        }

        return ~_characters[(code * 8) + (row & 7)] & 0x7F;
    }

    // The colors of a lo-res column's halves, which differ only in double lo-res.
    private static (int First, int Second) LoresColors(Apple2Switches state, int row, byte main, byte auxiliary)
    {
        int second = (main >> (row & 4)) & 15;
        return (IsDouble(state) ? (auxiliary >> (row & 4)) & 15 : second, second);
    }

    // Double hi-res: the auxiliary byte's seven bits, then the main byte's, one dot each.
    private static int DoubleDots(byte main, byte auxiliary) => (auxiliary & 0x7F) | ((main & 0x7F) << 7);

    // Double hi-res in color: each four dots from the line's start, whichever columns they are in, are one color, whose
    // bits are the dots' turned one place.
    private void DrawDoubleHires(Span<uint> cell, int column, ReadOnlySpan<byte> main, ReadOnlySpan<byte> auxiliary)
    {
        // An odd column starts two dots into a group and an even one ends two into the next.
        int start = column * CellDots;
        int into = start & 3;
        int dots = DoubleDots(main[column], auxiliary[column]) << into;
        if (into != 0)
        {
            dots |= DoubleDots(main[column - 1], auxiliary[column - 1]) >> (CellDots - into);
        }
        else
        {
            dots |= DoubleDots(main[column + 1], auxiliary[column + 1]) << CellDots;
        }

        for (int dot = 0; dot < cell.Length; dot++)
        {
            int group = (dots >> ((dot + into) & ~3)) & 15;
            cell[dot] = _palette[((group << 1) & 15) | (group >> 3)];
        }
    }

    // Single hi-res on a color monitor. A delayed byte's first half dot is the previous column's last dot, carried
    // over; it and the dots either side count only where their columns are shown as hi-res (see NearbyHiresDots).
    private void DrawHires(Span<uint> cell, int column, int nearby, ReadOnlySpan<byte> main)
    {
        bool delayed = IsDelayed(main[column]);
        int late = delayed ? 1 : 0;
        for (int dot = 0; dot < cell.Length; dot++)
        {
            // The dot's place among the nearby ones, whose bit 7 is this column's first.
            int within = dot - late;
            int place = within < 0 ? 6 : 7 + (within >> 1);
            if (((nearby >> place) & 1) == 0)
            {
                cell[dot] = s_hires[0];
                continue;
            }

            // The carried dot takes its own byte's delay; it is lit only when there is a column before this one.
            bool shifted = within < 0 ? IsDelayed(main[column - 1]) : delayed;
            bool white = (nearby & (0b101 << (place - 1))) != 0;
            bool even = ((column + place) & 1) != 0;
            cell[dot] = s_hires[white ? 3 : shifted ? even ? 6 : 5 : even ? 2 : 1];
        }
    }

    // Single hi-res on an RGB card, which turns the dot pattern into colors with no color fringing, each hi-res dot two
    // of the line's 560 pixels, in place: an RGB card has no half-dot delay.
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
    // Only dots of columns shown as hi-res count as lit (see NearbyHiresDots): where a scanned line changes mode
    // partway, the hi-res stretch ends as it does at the screen's edges, whatever bytes the text, lo-res or double
    // hi-res beside it hold.
    private void DrawRgbHires(Span<uint> cell, int column, int nearby, ReadOnlySpan<byte> main)
    {
        for (int dot = 0; dot < 7; dot++)
        {
            // The dot and the two either side, itself in bit 2.
            int around = (nearby >> (dot + 5)) & 0b11111;
            int color = RgbBlack;
            if ((around & 0b00100) != 0)
            {
                color = (around & 0b01010) != 0 ? RgbWhite : RgbLoneDotColor(column, dot, main[column]);
            }
            else if (around == 0b01010)
            {
                // The color is the dot's before, which may be the last column's last.
                color = dot == 0 ? RgbLoneDotColor(column - 1, 6, main[column - 1]) : RgbLoneDotColor(column, dot - 1, main[column]);
            }

            cell[dot * 2] = cell[(dot * 2) + 1] = HasCompositeHiresColors ? CompositeHiresColor(color) : _palette[color];
        }
    }

    // The hi-res dots lit in a column and the ones either side, for working out neighbors' colors: seven bits a column,
    // the line's earliest dot in bit 0. A column shown as text, lo-res or double hi-res holds other bytes, so its bits
    // are not hi-res dots, and a scanned line's hi-res stretch ends at a mid-line mode change as it does at the
    // screen's edges.
    private static int NearbyHiresDots(ReadOnlySpan<byte> bytes, ReadOnlySpan<Apple2Switches> switches, int row, int column)
    {
        int dots = (bytes[column] & 0x7F) << 7;
        if (column > 0 && IsHires(switches[column - 1], row)) { dots |= bytes[column - 1] & 0x7F; }
        if (column < 39 && IsHires(switches[column + 1], row)) { dots |= (bytes[column + 1] & 0x7F) << 14; }
        return dots;
    }

    // Whether a hi-res byte's dots are half a dot late: its high bit, which an Apple II revision 0 lacks.
    private bool IsDelayed(byte value) => !Revision0 && (value & 0x80) != 0;

    private static bool IsDouble(Apple2Switches switches) =>
        Has(switches, Apple2Switches.Column80) && Has(switches, Apple2Switches.DoubleHiRes);

    // Whether a column is shown as single hi-res: not text, not lo-res and not double hi-res.
    private static bool IsHires(Apple2Switches switches, int row) =>
        Has(switches, Apple2Switches.HiRes) && !IsText(switches, row) && !IsDouble(switches);

    // A lone hi-res dot's color on an RGB card: its place on the line (even or odd) and its byte's bit 7 pick one of
    // four.
    private int RgbLoneDotColor(int column, int dot, byte value) =>
        (((column + dot) & 1) == 0, IsDelayed(value)) switch
        {
            (true, false) => RgbViolet,
            (true, true) => RgbBlue,
            (false, false) => RgbGreen,
            _ => RgbOrange
        };

    // The composite monitor's color for one of the lo-res palette's that an RGB card shows hi-res in.
    private static uint CompositeHiresColor(int color) => s_hires[color switch
    {
        RgbBlack => 0,
        RgbGreen => 1,
        RgbViolet => 2,
        RgbOrange => 5,
        RgbBlue => 6,
        _ => 3
    }];

    // The lo-res palette entries that an RGB card shows hi-res and text in.
    private const int RgbBlack = 0;
    private const int RgbViolet = 3;
    private const int RgbBlue = 6;
    private const int RgbOrange = 9;
    private const int RgbGreen = 12;
    private const int RgbWhite = 15;

    private static bool Has(Apple2Switches switches, Apple2Switches flag) => (switches & flag) != 0;

    private static ReadOnlySpan<byte> Palette =>
    [
        0,0,0,255, 221,0,51,255, 0,0,153,255, 221,34,221,255,
        0,119,34,255, 85,85,85,255, 34,34,255,255, 102,170,255,255,
        136,85,0,255, 255,102,0,255, 170,170,170,255, 255,153,136,255,
        17,221,0,255, 255,255,0,255, 74,253,197,255, 255,255,255,255
    ];

    // The colors of a color monitor's hi-res dots, by the dot's half and its byte's delay, 3 white.
    private static readonly uint[] s_hires = Rgba(
    [
        0,0,0,255, 1,255,1,255, 255,1,255,255, 255,255,255,255,
        0,0,0,255, 255,150,1,255, 1,150,255,255, 255,255,255,255
    ]);

    // Monochrome monitors' dots: dark, then lit in green, amber and white.
    private static readonly uint[] s_phosphors = Rgba([0,0,0,255, 51,255,102,255, 255,176,0,255, 240,240,240,255]);

    // Seven dots each made two wide.
    private static readonly ushort[] s_doubled = Doubled();

    private static uint[] Rgba(ReadOnlySpan<byte> colors) => MemoryMarshal.Cast<byte, uint>(colors).ToArray();

    private static ushort[] Doubled()
    {
        ushort[] doubled = new ushort[128];
        for (int dots = 0; dots < doubled.Length; dots++)
        {
            for (int dot = 0; dot < 7; dot++)
            {
                if ((dots & (1 << dot)) != 0) { doubled[dots] |= (ushort)(0b11 << (dot * 2)); }
            }
        }

        return doubled;
    }
}
