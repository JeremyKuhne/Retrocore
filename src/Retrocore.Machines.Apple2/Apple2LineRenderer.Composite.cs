// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;

namespace Retrocore.Machines.Apple2;

/// <content>
///  The composite signal decoded: <see cref="Apple2Monitor.Composite"/> and <see cref="Apple2Monitor.Television"/>.
/// </content>
/// <remarks>
///  <para>
///   The Apple II has no color circuits but the burst: its video is dots of 14.318 MHz, four to a cycle of the color
///   subcarrier, and a set makes color of the patterns that repeat every cycle (the Apple IIe Technical Reference
///   Manual's "Display Mode" pages on NTSC video; the lo-res color numbers are those patterns). So the monochrome
///   monitor's dots are the signal, and <see cref="CompositeDecoder"/> takes it apart. The set's tint and color are taken
///   as turned to give the lo-res colors, and what no setting gives, each color's own brightness, is added back, so that
///   a solid area shows the same color as on <see cref="Apple2Monitor.Color"/>.
///  </para>
///  <para>
///   The burst is left out while the screen shows only text, but not on a revision 0 board, so its text has colored
///   fringes (the Apple II Reference Manual of 1979, "The Video Generator" and its table of revisions), as mixed mode's
///   four lines of text do on every board.
///  </para>
/// </remarks>
internal sealed partial class Apple2LineRenderer
{
    private const int CycleDots = Apple2CompositeSignal.CycleDots;

    private Apple2CompositeSignal? _signal;
    private float[] _patternDots = [];

    // Replaces the patterns that go on for a few cycles in hi-res and double hi-res by the solid colors they make.
    private void FillPatterns(
        Span<byte> pixels,
        int row,
        ReadOnlySpan<byte> main,
        ReadOnlySpan<byte> auxiliary,
        ReadOnlySpan<Apple2Switches> switches)
    {
        if (_patternDots.Length == 0) { _patternDots = new float[Width]; }
        Span<float> dots = _patternDots;
        bool any = false;
        for (int column = 0; column < 40; column++)
        {
            Span<float> cell = dots.Slice(column * CellDots, CellDots);
            if (IsText(switches[column], row) || !Has(switches[column], Apple2Switches.HiRes))
            {
                // Each unlike any other, so never part of a pattern.
                for (int dot = 0; dot < CellDots; dot++) { cell[dot] = -1 - (column * CellDots) - dot; }
                continue;
            }

            any = true;
            int bits = HiresDots(column, row, main, auxiliary, switches);
            for (int dot = 0; dot < CellDots; dot++) { cell[dot] = (bits >> dot) & 1; }
        }

        if (!any) { return; }
        Span<uint> line = MemoryMarshal.Cast<byte, uint>(pixels)[..Width];
        int at = 0;
        while (at < Width)
        {
            if (!CompositeDecoder.FindPattern(dots, at, CycleDots, out int first, out int last))
            {
                at++;
                continue;
            }

            int pattern = 0;
            for (int dot = first; dot < first + CycleDots; dot++) { pattern |= (int)dots[dot] << (dot & 3); }
            for (int dot = first; dot <= last; dot++)
            {
                bool doubled = IsDouble(switches[dot / CellDots]);
                line[dot] = doubled ? _palette[Turned(pattern)] : HiresColor(pattern);
            }

            at = last + 1;
        }
    }

    // Decodes a line as a television does.
    private void RenderTelevisionLine(
        Span<byte> pixels,
        int row,
        ReadOnlySpan<byte> main,
        ReadOnlySpan<byte> auxiliary,
        ReadOnlySpan<Apple2Switches> switches,
        ReadOnlySpan<bool> flash)
    {
        Apple2CompositeSignal signal = _signal ??= new([.. Enumerable.Range(0, 16).Select(HiresColor)], _palette, s_text[0], s_text[1]);

        // The burst comes before the line's first dot. Double hi-res and 80 columns start a dot, a quarter of a cycle,
        // off the others.
        bool burst = Revision0 || !Has(switches[0], Apple2Switches.Text);
        int turn = IsDouble(switches[0]) || (IsText(switches[0], row) && Has(switches[0], Apple2Switches.Column80)) ? 1 : 0;
        int margin = signal.Margin;
        signal.Clear();
        for (int column = 0; column < 40; column++)
        {
            Apple2Switches state = switches[column];
            int start = column * CellDots;
            int dots;
            byte kind = Apple2CompositeSignal.OtherDot;
            if (IsText(state, row))
            {
                dots = TextDots(state, row, main[column], auxiliary[column], flash[column]);
                kind = Apple2CompositeSignal.TextDot;
            }
            else if (!Has(state, Apple2Switches.HiRes))
            {
                (int first, int second) = LoresColors(state, row, main[column], auxiliary[column]);

                // Double lo-res draws the main memory's color a dot off, to match the auxiliary memory's.
                dots = LoresDots(start, first, IsDouble(state) ? (second >> 1) | ((second & 1) << 3) : second);
            }
            else
            {
                dots = HiresDots(column, row, main, auxiliary, switches);
                if (!IsDouble(state)) { kind = Apple2CompositeSignal.HiresDot; }
            }

            for (int dot = 0; dot < CellDots; dot++) { signal.Set(margin + start + dot, (dots >> dot) & 1, kind); }
        }

        signal.Render(MemoryMarshal.Cast<byte, uint>(pixels)[..Width], burst, turn);
    }

    // A solid hi-res color, by its pattern of four dots, the line's even hi-res dots' first in bit 0.
    private uint HiresColor(int pattern) => pattern switch
    {
        0b0000 => s_hires[0],
        0b0011 => s_hires[2],
        0b1100 => s_hires[1],
        0b0110 => s_hires[6],
        0b1001 => s_hires[5],
        0b1111 => s_hires[3],
        _ => _palette[pattern]
    };

    // A pattern's color where the line starts a dot later in the cycle.
    private static int Turned(int pattern) => ((pattern << 1) & 15) | (pattern >> 3);
}
