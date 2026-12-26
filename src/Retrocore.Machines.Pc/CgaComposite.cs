// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  The composite output of the color/graphics adapter, the PCjr and the Tandy 1000, and what a color monitor makes of it.
/// </summary>
/// <remarks>
///  <para>
///   From sheets 3 and 5 of the adapter's diagrams in the <i>IBM Personal Computer Technical Reference</i> (April
///   1983), which are the old version's, and in volume 2 of the <i>Options and Adapters</i> reference (April 1984),
///   the new one's. The first reference (August 1981) has resistors for red, green and blue too, but no values.
///  </para>
///  <para>
///   Red, green and blue choose one of eight signals (U45): low for black, high for white, and for the other six a
///   square wave of the color subcarrier, whose phase is the hue. Yellow is the burst's; red comes a dot after it and
///   magenta a dot and a half, and blue, cyan and green are the opposites of those three. The signal goes into the
///   output through 2.2K ohms and the intensity through 5.6K, so the six hues are equally bright. In black and white
///   the flip-flops that make the waves are held, so that each color but black is as bright as white of its
///   intensity, and there is no burst.
///  </para>
///  <para>
///   The new version makes the same signal and the same burst, but adds the colors to it as they are: the signal goes
///   through 750 ohms, the intensity through 680, green through 1K, red through 2K and blue through 3K. What the
///   sync's resistor (680 ohms) and the bias (360 ohms to 5 volts, 130 to ground) do to the black level and the size of
///   the signal is left out, as the old version's is: a level here is a part of the way from black to white. The
///   shift register that times the sync has a feedback now, which gives the pulse and the burst the clocks they had. A
///   6845 sync of 14 of those clocks or more would start a second pulse, which isn't here.
///  </para>
///  <para>
///   A shift register times the burst from the 6845's horizontal sync, which holds it clear once it ends (U64). It
///   takes seven clocks of 16 dots, and the BIOS's sync with 80 columns lasts for five, so that text is in black and
///   white. A program can make the sync longer, or give the border a color: a monitor takes that for the burst, and
///   shows every hue turned by as much as that color is from yellow.
///  </para>
///  <para>
///   A cycle of the subcarrier is four dots of the counter that starts every character, so a dot's place in the frame
///   gives its phase. The gates between the 14 MHz clock and the output move it on: a dot of white goes through an
///   inverter that makes the clock's other half (U6), the latch of the colors (U101), U68 and U45's selection, and a
///   wave through its flip-flop and U45's data, with the inverter first for magenta and green. The intensity, and the
///   new version's red, green and blue, go from the latch to the output, about half a dot ahead of the signal, so a
///   pattern of dots has another hue on the new version. The typical delays are in <i>The TTL Data Book</i> (Texas
///   Instruments, volume 2, 1985).
///  </para>
///  <para>
///   The PCjr's gate array makes the signal, the burst and the horizontal sync itself, and the <i>IBM PCjr Technical
///   Reference</i> (November 1983) says only that a bit of its mode takes the burst and the color away. So the waves are
///   taken to be the adapter's, with no delays between them and the colors, and black and white to be as on the adapter.
///   Its resistors, on sheet 6 of the system board's diagrams, are nearly the new version's: 750 ohms for the signal and
///   for the intensity, 1.1K for green, 2.2K for red and 3.3K for blue.
///  </para>
///  <para>
///   The Tandy 1000's video array makes them inside too, and is taken to do it as the PCjr's. The first 1000 mixes the
///   colors with the PCjr's resistors (sheet 5 of drawing 8000226, in the <i>Supplement to the Tandy 1000 Service
///   Manual</i>, 1985), and the SX with the same but for the signal's, 1.2K. That makes the hues a smaller part of the
///   signal, which the monitor's color makes up for, so patterns of dots get stronger colors. The SX's schematics are
///   in its <i>Technical Reference Manual</i> (1986), which allows 20 ns at most between the colors and the signal, a
///   third of a dot.
///  </para>
///  <para>
///   The monitor's color and tint are set for the hues to come as near to the RGB monitor's colors as they can.
///  </para>
/// </remarks>
internal sealed class CgaComposite
{
    /// <summary>
    ///  Goes with a dot's color where the adapter is in black and white.
    /// </summary>
    internal const byte Monochrome = 0x10;

    /// <summary>
    ///  Goes with a dot's color in the text modes.
    /// </summary>
    internal const byte Text = 0x20;

    private const int CycleDots = 4;
    private const int Colors = 0x20;
    private const double DotHertz = CycleDots * CompositeDecoder.SubcarrierHertz;

    // In dots: how much later the waves are than the colors, and magenta's and green's waves than the others'.
    private readonly double _waveDelay;
    private readonly double _inverterDelay;

    // The decoder for each color of the burst, and what it shows for much of each color.
    private readonly CompositeDecoder?[] _decoders = new CompositeDecoder?[7];
    private readonly uint[][] _solids = new uint[7][];

    // What the inputs that go past the selection bring to a dot from it, the next one and the one before. They are ahead
    // by the selection's delay: these keep the mean and turn the subcarrier's part by that much.
    private readonly float _here;
    private readonly float _next;
    private readonly float _last;

    // The signal of each color at each of a cycle's dots, and what goes past the selection; 1 is everything high.
    private readonly float[] _signals = new float[Colors * CycleDots];
    private readonly float[] _direct = new float[Colors];
    private readonly CompositeDecoder _yellow;
    private readonly uint[] _gray = new uint[Colors];

    // A line, with the decoder's margins, and its colors as what the decoder looks for patterns in.
    private readonly float[] _line;
    private readonly float[] _none;
    private readonly float[] _dots = new float[Cga.FrameWidth];

    /// <summary>
    ///  Creates the output.
    /// </summary>
    /// <param name="colors">The RGB monitor's 16 colors, <c>0xAABBGGRR</c>.</param>
    /// <param name="circuit">The output's resistors and gates.</param>
    public CgaComposite(ReadOnlySpan<uint> colors, CgaCompositeOutput circuit)
    {
        _waveDelay = (circuit.WaveDelay - circuit.ColorDelay) * DotHertz;
        _inverterDelay = circuit.InverterDelay * DotHertz;
        double ahead = 2 * Math.PI * circuit.SelectionDelay * DotHertz / CycleDots;
        _here = (float)Math.Cos(ahead);
        _next = (float)((1 - _here + Math.Sin(ahead)) / 2);
        _last = 1 - _here - _next;

        // How much of the output each input makes, by the conductances of the resistors.
        ReadOnlySpan<double> resistors =
            [circuit.Signal, circuit.Blue, circuit.Green, circuit.Red, circuit.Intensity];

        double all = 0;
        foreach (double resistor in resistors) { all += 1 / resistor; }
        float[] levels = new float[Colors * CycleDots];
        for (int index = 0; index < levels.Length; index++)
        {
            int color = index / CycleDots;
            double direct = 0;

            // Blue, green, red and the intensity.
            for (int bit = 0; bit < 4; bit++)
            {
                if ((color & (1 << bit)) != 0) { direct += 1 / resistors[bit + 1]; }
            }

            _direct[color] = (float)(direct / all);
            _signals[index] = (float)(Wave(color, index % CycleDots) / resistors[0] / all);
            levels[index] = _direct[color] + _signals[index];
        }

        // The six hues, dark and bright.
        float[] cycles = [.. levels.AsSpan(1 * CycleDots, 6 * CycleDots), .. levels.AsSpan(9 * CycleDots, 6 * CycleDots)];
        CompositeDecoder decoder = CompositeDecoder.Matching(DotHertz, cycles, [.. colors.Slice(1, 6), .. colors.Slice(9, 6)]);
        _line = new float[Cga.FrameWidth + (2 * decoder.Margin)];
        _none = new float[_line.Length];
        for (int color = 0; color < Colors; color++)
        {
            _gray[color] = CompositeDecoder.Rgba(Mean(levels.AsSpan(color * CycleDots, CycleDots)), 0, 0);
        }

        _yellow = decoder;
    }

    /// <summary>
    ///  Shows a line.
    /// </summary>
    /// <param name="dots">The dots' colors, 0 to 15, with <see cref="Monochrome"/> and <see cref="Text"/>.</param>
    /// <param name="burst">The burst's color, 1 to 6, or 0 for none.</param>
    /// <param name="monitor">The monitor, one of the composite ones.</param>
    /// <param name="output">The line's pixels.</param>
    public void Show(ReadOnlySpan<byte> dots, int burst, CgaMonitor monitor, Span<uint> output)
    {
        if (burst == 0)
        {
            for (int x = 0; x < output.Length; x++) { output[x] = _gray[dots[x] & (Colors - 1)]; }
            return;
        }

        CompositeDecoder decoder = _decoders[burst] ??= Turned(burst);
        uint[] solid = _solids[burst] ??= Solid(decoder);
        if (monitor == CgaMonitor.Television)
        {
            ShowAll(decoder, dots, output);
        }
        else if ((dots[0] & Text) != 0)
        {
            for (int x = 0; x < output.Length; x++) { output[x] = solid[dots[x] & (Colors - 1)]; }
        }
        else
        {
            ShowPatterns(decoder, solid, dots, output);
        }
    }

    private void ShowAll(CompositeDecoder decoder, ReadOnlySpan<byte> dots, Span<uint> output)
    {
        // The border goes on past the ends of the frame.
        int margin = decoder.Margin;
        for (int index = 0; index < _line.Length; index++)
        {
            int x = index - margin;
            _line[index] = Level(At(dots, x - 1), At(dots, x), At(dots, x + 1), x);
        }

        decoder.Decode(
            _line,
            _none,
            _none,
            output.Length,
            out ReadOnlySpan<float> y,
            out ReadOnlySpan<float> u,
            out ReadOnlySpan<float> v);

        for (int x = 0; x < output.Length; x++) { output[x] = CompositeDecoder.Rgba(y[x], u[x], v[x]); }
    }

    private void ShowPatterns(CompositeDecoder decoder, uint[] solid, ReadOnlySpan<byte> dots, Span<uint> output)
    {
        for (int x = 0; x < dots.Length; x++) { _dots[x] = dots[x]; }
        Span<float> cycle = stackalloc float[CycleDots];
        int dot = 0;
        while (dot < dots.Length)
        {
            if (!CompositeDecoder.FindPattern(_dots, dot, CycleDots, out int first, out int last))
            {
                output[dot] = solid[dots[dot] & (Colors - 1)];
                dot++;
                continue;
            }

            for (; dot < first; dot++) { output[dot] = solid[dots[dot] & (Colors - 1)]; }
            for (int index = 0; index < CycleDots; index++)
            {
                byte before = dots[first + ((index + CycleDots - 1) % CycleDots)];
                byte after = dots[first + ((index + 1) % CycleDots)];
                cycle[(first + index) % CycleDots] = Level(before, dots[first + index], after, first + index);
            }

            output[first..(last + 1)].Fill(Show(decoder, cycle));
            dot = last + 1;
        }
    }

    private static byte At(ReadOnlySpan<byte> dots, int x) => dots[Math.Clamp(x, 0, dots.Length - 1)];

    // The output at a dot of the line, by its color and those beside it.
    private float Level(byte before, byte color, byte after, int dot) =>
        _signals[((color & (Colors - 1)) * CycleDots) + (dot & (CycleDots - 1))]
            + (_here * _direct[color & (Colors - 1)])
            + (_next * _direct[after & (Colors - 1)])
            + (_last * _direct[before & (Colors - 1)]);

    // The decoder for a burst of another color, which it takes for yellow's.
    private CompositeDecoder Turned(int burst) =>
        burst == 6 ? _yellow : new(DotHertz, _yellow.Phase + (Peak(burst) * 360 / CycleDots), _yellow.Gain);

    private uint[] Solid(CompositeDecoder decoder)
    {
        uint[] solid = new uint[Colors];
        Span<float> cycle = stackalloc float[CycleDots];
        for (int color = 0; color < Colors; color++)
        {
            for (int dot = 0; dot < CycleDots; dot++)
            {
                cycle[dot] = Level((byte)color, (byte)color, (byte)color, dot);
            }

            solid[color] = Show(decoder, cycle);
        }

        return solid;
    }

    // What the monitor shows for a cycle that goes on.
    private static uint Show(CompositeDecoder decoder, ReadOnlySpan<float> cycle)
    {
        (float u, float v) = decoder.FalseColor(cycle);
        return CompositeDecoder.Rgba(Mean(cycle), u, v);
    }

    private static float Mean(ReadOnlySpan<float> cycle) => (cycle[0] + cycle[1] + cycle[2] + cycle[3]) / CycleDots;

    // A color's signal at a dot, 0 to 1 on average. The waves' edges don't come between dots, so this is what has the
    // same mean and the same part at the subcarrier's frequency as the wave, once the dots have made steps of it: for
    // one that is high for exactly two dots, 1, 1, 0 and 0.
    private static double Step(double peak, int dot) =>
        0.5 + (Math.Sqrt(0.5) * Math.Cos(2 * Math.PI * (dot - peak) / CycleDots));

    private double Wave(int color, int dot) => (color & 7) switch
    {
        0 => 0,
        7 => 1,
        _ => (color & Monochrome) != 0 ? 1 : Step(Peak(color & 7) + _waveDelay, dot)
    };

    // The dot whose middle is the middle of a wave's high half, but for the delays that all the waves have.
    private double Peak(int color) => color switch
    {
        1 => 2,
        2 => 3.5 + _inverterDelay,
        3 => 3,
        4 => 1,
        5 => 1.5 + _inverterDelay,
        _ => 0
    };
}
