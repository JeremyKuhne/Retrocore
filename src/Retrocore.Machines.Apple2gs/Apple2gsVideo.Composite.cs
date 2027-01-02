// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;
using Retrocore.Machines.Apple2;

namespace Retrocore.Machines.Apple2gs;

/// <content>The composite output on a color television.</content>
/// <remarks>
///  <para>
///   The IIe's video is a train of dots that a set makes color of. The IIgs's is not: its composite output is the RGB
///   picture, which a Motorola MC1377 encodes [1 ch. 4, "Video from the Mega II IC"; 6, <c>schematic</c> part 3]. So
///   this starts from the RGB picture, whose colors a set runs into their neighbors, and no pattern of dots makes a
///   color that the RGB monitor doesn't show. The MC1377 is given the brightness through a delay line alone, whose
///   parts pass the color subcarrier's frequency whole, so fine detail in it does make false colors.
///  </para>
///  <para>
///   The VGC turns the MC1377's color off, and the burst with it, where the screen is text and where bit 7 of
///   <c>$C021</c> is set [1 ch. 4, "Monochrome/Color register"; 3 ch. 2, "Text with color"]: text, its background and
///   the border are then grays. Mixed mode's four lines of text keep the color, and so have fringes. The signal that
///   does it has a capacitor (C17) that takes about a line to charge, so it can't change within one; here each line is
///   wholly gray or not, by its state as its pixels start.
///  </para>
///  <para>
///   The dots and the subcarrier come from one clock, and a line is 228 cycles of it, so the false colors stand still.
///   Their hues are this model's reading: those of the IIe's dots, as the subcarrier is the Mega II's color reference
///   in both, inverted once on the way to the MC1377 and once more as it makes the burst. The chips' own delays, which
///   would turn them, aren't in the documents.
///  </para>
/// </remarks>
public sealed partial class Apple2gsVideo
{
    private const int CellDots = 14;
    private const int CycleDots = Apple2CompositeSignal.CycleDots;
    private const double DotHertz = CycleDots * CompositeDecoder.SubcarrierHertz;

    // 228 cycles of the subcarrier: 65 Mega II cycles of 14 dots, the last with two more.
    private const int LineDots = (Apple2gsClock.CyclesPerLine * CellDots) + 2;

    // Super Hi-Res's narrow pixels to one of the 14.3 MHz dots.
    private const double PixelsPerDot = (double)PixelsPerCycle / CellDots;

    // Whether each of the scan's lines has no color on the composite output.
    private readonly bool[] _isGray = new bool[Apple2gsClock.LinesPerFrame];

    // A set for each place a line's first dot can have in the subcarrier's cycle: the IIe's modes', those of its lines
    // that start a dot off the others, and Super Hi-Res's.
    private CompositeTelevision[]? _televisions;

    /// <summary>
    ///  Gets or sets whether the video is shown on a color television, from the composite output, rather than on the
    ///  RGB monitor.
    /// </summary>
    public bool IsTelevision { get; set; }

    // Whether the composite output has no color now.
    private bool IsGray => _megaII.Vgc.Monochrome
        || ((_megaII.NewVideo & SuperHiRes) == 0 && (_megaII.Switches & Apple2Switches.Text) != 0);

    // Turns the RGB picture into what the television shows.
    private void ShowOnTelevision(Span<byte> pixels, bool scanned)
    {
        CompositeTelevision[] televisions = _televisions ??= CreateTelevisions();
        for (int line = 0; line < Height; line++)
        {
            Span<byte> output = pixels.Slice(line * Width * 4, Width * 4);
            if (scanned ? _isGray[ScanLine(line)] : IsGray)
            {
                ShowGray(output);
                continue;
            }

            int row = line - DisplayTop;
            int television = 0;
            if (row is >= 0 and < SuperHiResRows
                && (scanned ? _isSuperHiRes[row] : (_megaII.NewVideo & SuperHiRes) != 0))
            {
                television = 2;
            }
            else if (row is >= 0 and < Rows && IsTurned(scanned ? _switches[row * Columns] : _megaII.Switches, row))
            {
                television = 1;
            }

            televisions[television].Show(output, Width);
        }
    }

    // Whether a line starts a dot, a quarter of a cycle, off the others, as double hi-res and 80 columns do on the IIe.
    private static bool IsTurned(Apple2Switches switches, int row) => (switches & Apple2Switches.Column80) != 0
        && ((switches & Apple2Switches.DoubleHiRes) != 0 || Apple2LineRenderer.IsText(switches, row));

    private static CompositeTelevision[] CreateTelevisions()
    {
        // The hue of the lo-res colors' own patterns of dots.
        float[] cycles = new float[16 * CycleDots];
        for (int dot = 0; dot < cycles.Length; dot++)
        {
            cycles[dot] = ((dot / CycleDots) >> (dot % CycleDots)) & 1;
        }

        double phase = CompositeDecoder.Matching(DotHertz, cycles, MemoryMarshal.Cast<byte, uint>(Palette)).Phase;

        // The frame starts a whole number of cycles before the IIe's first dot, and before Super Hi-Res's first pixel,
        // which starts with that dot but, being narrower, has its middle sooner.
        double sooner = 360.0 / CycleDots * (1 - (1 / PixelsPerDot)) / 2;
        return
        [
            new(DotHertz, LineDots, phase),
            new(DotHertz, LineDots, phase - (360.0 / CycleDots)),
            new(DotHertz * PixelsPerDot, LineDots * PixelsPerDot, phase + sooner)
        ];
    }

    // With no burst a set shows no color, and takes nothing out of the brightness.
    private static void ShowGray(Span<byte> line)
    {
        foreach (ref uint pixel in MemoryMarshal.Cast<byte, uint>(line))
        {
            pixel = CompositeDecoder.Rgba(CompositeDecoder.Components(pixel).Y, 0, 0);
        }
    }
}
