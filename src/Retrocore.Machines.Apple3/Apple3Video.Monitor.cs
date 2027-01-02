// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;
using Retrocore.Machines.Apple2;

namespace Retrocore.Machines.Apple3;

/// <content>What the monitors on the machine's video outputs make of the picture.</content>
/// <remarks>
///  <para>
///   The Service Reference Manual's schematics (6.25 and 6.27) put each dot's color, a number of four bits, on four
///   lines. The black and white output weighs them by resistors of 18K, 9.1K, 4.3K and 1.8K from the lowest bit to the
///   highest, so the colors are grays in the order of their numbers. The color output adds them alike for brightness,
///   and for color one of them less the one two places on, each for a quarter of the subcarrier's cycle in turn.
///  </para>
///  <para>
///   Apple II emulation's hi-res dots, like text's, are all four bits set or none, which has no color of its own: a set
///   makes their color, as on the Apple II, from dots that alternate as fast as the subcarrier. So the RGB output,
///   which no choice here stands for, shows that hi-res in black and white, as the SOS Device Driver Writer's
///   Guide says of the Emulator.
///  </para>
///  <para>
///   The video PROM (6.29) stops the color burst while the emulation's switches show only text, and in the III's own
///   modes that are black and white, so those stay free of false color.
///  </para>
///  <para>
///   The television's colors are the plain picture's, as if its tint and color were turned to match.
///  </para>
/// </remarks>
public sealed partial class Apple3Video
{
    // The graphics colors start at the palette's second half.
    private const int GraphicsColors = 16;

    // What the monochrome monitors take for a fully lit dot.
    private const double White = 240;

    private const int CycleDots = Apple2CompositeSignal.CycleDots;

    private static readonly uint[] s_grays = BuildGrays();

    private readonly float[] _patternDots = new float[Apple2Video.Width];
    private Apple2CompositeSignal? _signal;

    /// <summary>
    ///  Gets or sets the monitor the picture is drawn for.
    /// </summary>
    public Apple3Monitor Monitor { get; set; }

    private uint[] Palette => Monitor == Apple3Monitor.Monochrome ? s_grays : s_rgbaPalette;

    // Whether a line has a color burst, as the video PROM's COLRKL has it.
    private static bool HasBurst(Apple3VideoLine state)
    {
        bool text = (state.Switches & 1) != 0;
        bool mix = (state.Switches & 2) != 0;
        bool hires = (state.Switches & 8) != 0;
        return state.AppleII ? !text : text && (hires || !mix);
    }

    // Draws a line of Apple II emulation's hi-res.
    private void RenderAppleIIHires(Span<uint> line, ReadOnlySpan<byte> bytes)
    {
        uint[] palette = Palette;
        uint white = palette[15];
        uint black = palette[0];
        bool plain = Monitor == Apple3Monitor.Monochrome;
        Span<float> dots = _patternDots;
        for (int x = 0; x < line.Length; x++)
        {
            // Bit 7 delays a byte's dots by half a dot, and the dot before reaches into the gap.
            int column = x / 14;
            bool delayed = (bytes[column] & 0x80) != 0;
            int within = (x % 14) - (delayed ? 1 : 0);
            int dot = within < 0 ? (column * 7) - 1 : (column * 7) + (within / 2);
            bool lit = Lit(bytes, dot);
            dots[x] = lit ? 1 : 0;
            if (!lit)
            {
                line[x] = black;
                continue;
            }

            // Two dots side by side are white; a lone one has the color of its place.
            if (plain || Lit(bytes, dot - 1) || Lit(bytes, dot + 1))
            {
                line[x] = white;
                continue;
            }

            bool even = (dot & 1) == 0;
            line[x] = palette[(bytes[dot / 7] & 0x80) != 0 ? (even ? Blue : Orange) : (even ? Violet : Green)];
        }

        if (Monitor == Apple3Monitor.Composite) { FillPatterns(line); }

        static bool Lit(ReadOnlySpan<byte> bytes, int dot) =>
            dot is >= 0 and < 280 && ((bytes[dot / 7] >> (dot % 7)) & 1) != 0;
    }

    // Replaces the patterns of hi-res dots that go on for a few cycles by the solid colors they make, whose numbers they
    // are.
    private void FillPatterns(Span<uint> line)
    {
        int at = 0;
        while (at < line.Length)
        {
            if (!CompositeDecoder.FindPattern(_patternDots, at, CycleDots, out int first, out int last))
            {
                at++;
                continue;
            }

            int pattern = 0;
            for (int dot = first; dot < first + CycleDots; dot++) { pattern |= (int)_patternDots[dot] << (dot & 3); }
            line[first..(last + 1)].Fill(s_rgbaPalette[GraphicsColors + pattern]);
            at = last + 1;
        }
    }

    // Shows a drawn line that has a color burst as a television does.
    private void ShowOnTelevision(Span<uint> line, bool appleIIHires)
    {
        ReadOnlySpan<uint> colors = s_rgbaPalette.AsSpan(GraphicsColors, 16);
        Apple2CompositeSignal signal = _signal ??= new(colors, colors, colors[0], colors[15]);
        signal.Clear();
        for (int x = 0; x < line.Length; x++)
        {
            int dot = signal.Margin + x;
            if (appleIIHires)
            {
                signal.Set(dot, (int)_patternDots[x], Apple2CompositeSignal.HiresDot);
            }
            else
            {
                signal.Set(dot, line[x]);
            }
        }

        signal.Render(line, burst: true, turn: 0);
    }

    // The black and white output's grays: text's 16 colors, then graphics', which are the same numbers.
    private static uint[] BuildGrays()
    {
        ReadOnlySpan<double> weights = [1 / 18.0, 1 / 9.1, 1 / 4.3, 1 / 1.8];
        double most = weights[0] + weights[1] + weights[2] + weights[3];
        uint[] grays = new uint[2 * GraphicsColors];
        Span<byte> pixel = stackalloc byte[4];
        for (int color = 0; color < grays.Length; color++)
        {
            double level = 0;
            for (int bit = 0; bit < weights.Length; bit++) { level += ((color >> bit) & 1) * weights[bit]; }
            pixel[..3].Fill((byte)Math.Round(White * level / most));
            pixel[3] = 0xFF;
            grays[color] = MemoryMarshal.Read<uint>(pixel);
        }

        return grays;
    }
}
