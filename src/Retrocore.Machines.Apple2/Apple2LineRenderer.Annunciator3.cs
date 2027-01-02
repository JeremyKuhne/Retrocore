// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Apple2;

/// <content>
///  What annunciator 3 does but turn the double modes on: the 40-column modes with it off, and an RGB card's modes.
/// </content>
/// <remarks>
///  <para>
///   With a 64K card, annunciator 3 off makes the video's timing that of text. With 80 columns on that gives double
///   lo-res and double hi-res. With them off, lo-res's patterns come out at hi-res's speed and hi-res loses the half-dot
///   delay (Jim Sather, <i>Understanding the Apple IIe</i>, "Video Generation Timing Signals").
///  </para>
///  <para>
///   The RGB cards of Video-7's design use those 40-column modes for two colors a byte, which the auxiliary memory holds,
///   and have four ways to show double hi-res, which a program picks by turning annunciator 3 on with 80 columns on or
///   off (US patent 4,631,692). How each mode's bytes are laid out is what the driver on Video-7's own demonstration
///   disk writes.
///  </para>
/// </remarks>
internal sealed partial class Apple2LineRenderer
{
    private byte[] _slowMain = [];
    private Apple2Switches[] _slowSwitches = [];

    // Whether a column has annunciator 3 off and 80 columns off.
    private static bool IsSlow(Apple2Switches switches) =>
        (switches & (Apple2Switches.Column80 | Apple2Switches.DoubleHiRes)) == Apple2Switches.DoubleHiRes;

    private static bool HasSlowColumn(ReadOnlySpan<Apple2Switches> switches, int row)
    {
        foreach (Apple2Switches state in switches)
        {
            if (IsSlow(state) && !IsText(state, row)) { return true; }
        }

        return false;
    }

    // Takes the line with each such column of graphics as the plain hi-res that gives the same dots: hi-res without its
    // delay, and lo-res as the first seven dots of its pattern, each twice as wide.
    private void SlowColumns(ReadOnlySpan<byte> main, ReadOnlySpan<Apple2Switches> switches, int row)
    {
        for (int column = 0; column < 40; column++)
        {
            Apple2Switches state = switches[column];
            byte value = main[column];
            if (IsSlow(state) && !IsText(state, row))
            {
                if (!Has(state, Apple2Switches.HiRes))
                {
                    int color = (value >> (row & 4)) & 15;
                    value = (byte)((color * 0x11111) >> ((column * CellDots) & 3));
                }

                value &= 0x7F;
                state |= Apple2Switches.HiRes;
            }

            _slowMain[column] = value;
            _slowSwitches[column] = state;
        }
    }

    // A column's 14 dots on an RGB card in the two colors of its auxiliary byte: the high four bits' where lit, and the
    // low four bits' where dark.
    private void DrawTwoColors(Span<uint> cell, int dots, byte colors) =>
        Draw(cell, dots, _palette[colors >> 4], _palette[colors & 15]);

    // Double hi-res on an RGB card, in the mode its two bits pick.
    private void DrawRgbDoubleHires(
        Span<uint> cell,
        int column,
        ReadOnlySpan<byte> main,
        ReadOnlySpan<byte> auxiliary,
        Apple2Switches state)
    {
        switch (state & (Apple2Switches.RgbMode1 | Apple2Switches.RgbMode2))
        {
            case Apple2Switches.RgbMode1 when HasRgbCard:
                DrawRgb160(cell, main[column], auxiliary[column]);
                break;
            case Apple2Switches.RgbMode2:
                // A byte with bit 7 set is in color.
                DrawDoubleHires(cell, column, main, auxiliary);
                int dots = DoubleDots(main[column], auxiliary[column]);
                if ((auxiliary[column] & 0x80) == 0) { Draw(cell[..7], dots, _palette[RgbWhite], _palette[RgbBlack]); }
                if ((main[column] & 0x80) == 0) { Draw(cell[7..], dots >> 7, _palette[RgbWhite], _palette[RgbBlack]); }
                break;
            case Apple2Switches.RgbMode1 | Apple2Switches.RgbMode2:
                Draw(cell, DoubleDots(main[column], auxiliary[column]), _palette[RgbWhite], _palette[RgbBlack]);
                break;
            default:
                DrawDoubleHires(cell, column, main, auxiliary);
                break;
        }
    }

    // 160 colored dots a line: two in each byte, the low four bits' first. Each is three and a half of the line's 560
    // pixels wide, here four and then three.
    private void DrawRgb160(Span<uint> cell, byte main, byte auxiliary)
    {
        cell[..4].Fill(_palette[auxiliary & 15]);
        cell[4..7].Fill(_palette[auxiliary >> 4]);
        cell[7..11].Fill(_palette[main & 15]);
        cell[11..].Fill(_palette[main >> 4]);
    }
}
