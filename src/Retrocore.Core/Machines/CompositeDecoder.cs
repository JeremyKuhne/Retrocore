// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;

namespace Retrocore.Machines;

/// <summary>
///  Decodes a machine's composite video, NTSC unless told otherwise, as a period color television does: brightness
///  that alternates as fast as the color subcarrier is taken for color, so fine patterns and the edges of letters pick up
///  false colors.
/// </summary>
/// <remarks>
///  <para>
///   A machine gives each dot of a scan line as what it puts into the signal: its luminance, and its chroma as the U and
///   V the color burst would have a set decode it to. The set can't tell the two apart in the band around the
///   subcarrier, so everything there is demodulated as color and taken out of the brightness. The two filters are
///   complements, as SMPTE 170M's decoders and the Altirra Hardware Reference Manual (D.3) describe.
///  </para>
///  <para>
///   What a dot does to the dots around it is worked out once, from the signal's spectrum: the dot's rectangular pulse,
///   the roll-off of the video path and the band the set decodes. Three choices keep the picture crisp. The brightness is
///   not softened by the video path, only by losing its color band, but where a machine's dots are too fine for the path
///   to carry one by one. The dots the machine colors itself leave nothing of
///   their subcarrier in the brightness (the manual calls that crosstalk the least desirable). And no filter rings for
///   more than three cycles of NTSC's subcarrier with its band for color, and a wider band's rings for less.
///  </para>
///  <para>
///   <see cref="DecodeAdaptive"/> separates the two as later sets' adaptive filters do, by looking at the picture: only
///   brightness that keeps on alternating is taken for color, and everything else stays as sharp as the machine made it.
///  </para>
///  <para>
///   The false color's strength is relative to the machine's burst, which the set's automatic color control brings to its
///   standard size with everything else in the band. A set also holds back too strong a color (the overload detector of
///   RCA's CA3126 chroma processor), which <see cref="MostChroma"/> stands for, a dot at a time.
///  </para>
/// </remarks>
public sealed class CompositeDecoder
{
    /// <summary>
    ///  The NTSC color subcarrier's frequency in hertz, 315/88 MHz (SMPTE 170M).
    /// </summary>
    public const double SubcarrierHertz = 315_000_000.0 / 88;

    /// <summary>
    ///  The strongest color shown, as a fraction of white, chosen by eye: a little over half the 0.632 of a fully
    ///  saturated red or cyan (SMPTE 170M's equations), so that false colors don't glare beside a machine's own.
    /// </summary>
    public const float MostChroma = 0.33f;

    /// <summary>
    ///  How many cycles of the subcarrier a pattern must keep on for <see cref="DecodeAdaptive"/> to take it for color:
    ///  where a dot is half a cycle, one dot more than the widest alternation in a letter five dots across, an M's or W's.
    /// </summary>
    public const int LeastCycles = 3;

    // The least difference in luminance that counts as one in the adaptive decoding.
    private const float Difference = 0.01f;

    // Where the band taken as color is down to half, either side of the subcarrier: an equiband set's 0.6 MHz.
    private const double ChromaHertz = 600_000;

    // Where the video path is down 3 dB, NTSC's 4.2 MHz, and how steeply it falls.
    private const double VideoHertz = 4_200_000;
    private const int VideoOrder = 3;

    // How far a dot reaches, in cycles of NTSC's subcarrier and for NTSC's color band: where the raised cosine band's
    // response has its first zero. In time, it is as much longer as another band is narrower.
    private const double Reach = 3;

    private readonly int _radius;
    private readonly float[] _brightness;
    private readonly float[] _falseReal;
    private readonly float[] _falseImaginary;
    private readonly float[] _color;
    private readonly double _dotsPerCycle;

    // Whether dots alternate faster than the video path carries, so that they are evened out over their neighbors.
    private readonly bool _softens;

    private readonly double _phase;

    // The carrier at each dot, and a line's work, all as long as the widest line so far with room for the filters.
    private float[] _cosine = [];
    private float[] _sine = [];
    private float[] _inPhase = [];
    private float[] _quadrature = [];
    private float[] _y = [];
    private float[] _u = [];
    private float[] _v = [];

    /// <summary>
    ///  Constructs a decoder for one machine's signal.
    /// </summary>
    /// <param name="dotHertz">The dot clock in hertz: more than the subcarrier's frequency.</param>
    /// <param name="phase">
    ///  The angle, in degrees in the U-V plane, of the false color of brightness that peaks at the middle of the line's
    ///  dot 0 and every whole cycle from it.
    /// </param>
    /// <param name="gain">
    ///  The strength of a false color: how many times larger the set makes a subcarrier in the luminance, relative to
    ///  black to white, to bring the machine's burst to its standard size.
    /// </param>
    public CompositeDecoder(double dotHertz, double phase, double gain)
        : this(dotHertz, phase, gain, SubcarrierHertz, VideoHertz, ChromaHertz)
    {
    }

    /// <summary>
    ///  Constructs a decoder for a signal of any standard.
    /// </summary>
    /// <param name="dotHertz">The dot clock in hertz: more than the subcarrier's frequency.</param>
    /// <param name="phase">The angle of the false color of brightness that peaks at dot 0, in degrees.</param>
    /// <param name="gain">The strength of a false color.</param>
    /// <param name="subcarrierHertz">The color subcarrier's frequency in hertz.</param>
    /// <param name="videoHertz">Where the video path is down 3 dB, in hertz.</param>
    /// <param name="chromaHertz">
    ///  Where the band taken as color is down to half, either side of the subcarrier, in hertz.
    /// </param>
    internal CompositeDecoder(
        double dotHertz,
        double phase,
        double gain,
        double subcarrierHertz,
        double videoHertz,
        double chromaHertz)
    {
        ArgumentOutOfRangeException.ThrowIfLessThanOrEqual(dotHertz, subcarrierHertz);

        _dotsPerCycle = dotHertz / subcarrierHertz;
        _phase = phase * Math.PI / 180;
        Gain = gain;
        double reach = Reach * (ChromaHertz / chromaHertz) * (subcarrierHertz / SubcarrierHertz);
        _radius = (int)Math.Ceiling(reach * _dotsPerCycle) - 1;
        int taps = (2 * _radius) + 1;
        _brightness = new float[taps];
        _falseReal = new float[taps];
        _falseImaginary = new float[taps];
        _color = new float[taps];

        double dot = 1 / dotHertz;
        double nyquist = dotHertz / 2;
        _softens = nyquist > videoHertz;
        double[] band = new double[taps];
        double[] color = new double[taps];
        double[] real = new double[taps];
        double[] imaginary = new double[taps];
        const int steps = 2_000;
        double step = 4 * chromaHertz / steps;
        for (int index = 0; index < steps; index++)
        {
            // Across the band, each frequency's offset from the subcarrier.
            double offset = (-2 * chromaHertz) + ((index + 0.5) * step);
            double hertz = subcarrierHertz + offset;
            double raised = Math.Cos(Math.PI / 4 * offset / chromaHertz);
            double chroma = raised * raised;
            double video = Video(hertz) / Video(subcarrierHertz);
            for (int tap = 0; tap < taps; tap++)
            {
                double time = (tap - _radius) * dot;
                double carried = 2 * Math.PI * offset * time;
                double weight = 2 * dot * step * chroma;
                if (hertz < nyquist) { band[tap] += weight * Math.Cos(2 * Math.PI * hertz * time); }
                real[tap] += weight * video * Pulse(hertz * dot) * Math.Cos(carried);
                imaginary[tap] += weight * video * Pulse(hertz * dot) * Math.Sin(carried);
                color[tap] += weight * video * Pulse(offset * dot) * Math.Cos(carried);
            }
        }

        // Cutting the filters off leaves them a little out, so they are put right where it would show: flat brightness is
        // left as it is and makes no color, brightness at the subcarrier's frequency is all taken, and a color keeps its
        // strength.
        double flat = 0;
        double carrier = 0;
        double even = 0;
        double leakReal = 0;
        double leakImaginary = 0;
        double full = 0;
        for (int tap = 0; tap < taps; tap++)
        {
            (double sine, double cosine) = Math.SinCos(2 * Math.PI * (tap - _radius) / _dotsPerCycle);
            flat += band[tap];
            carrier += band[tap] * cosine;
            even += cosine;
            leakReal += (real[tap] * cosine) - (imaginary[tap] * sine);
            leakImaginary += (real[tap] * sine) + (imaginary[tap] * cosine);
            full += color[tap];
        }

        // Dots too wide to alternate as fast as the subcarrier can't lose all of anything to it: they lose as much as the
        // band has of what they do carry, which is nothing below it.
        bool carries = _dotsPerCycle > 1.999;
        double scale = carries ? 1 / (carrier - (flat * even / taps)) : 1;
        double level = scale * flat / taps;
        for (int tap = 0; tap < taps; tap++)
        {
            (double sine, double cosine) = Math.SinCos(2 * Math.PI * (tap - _radius) / _dotsPerCycle);
            double leftReal = ((leakReal * cosine) + (leakImaginary * sine)) / taps;
            double leftImaginary = ((leakImaginary * cosine) - (leakReal * sine)) / taps;
            _brightness[tap] = (float)((tap == _radius ? 1 : 0) - ((band[tap] * scale) - level));
            _falseReal[tap] = (float)((real[tap] - leftReal) * gain);
            _falseImaginary[tap] = (float)((imaginary[tap] - leftImaginary) * gain);
            _color[tap] = (float)(color[tap] / full);
        }

        static double Pulse(double x) => x == 0 ? 1 : Math.Sin(Math.PI * x) / (Math.PI * x);

        double Video(double hertz) => 1 / Math.Sqrt(1 + Math.Pow(hertz / videoHertz, 2 * VideoOrder));
    }

    /// <summary>
    ///  Gets the angle, in degrees in the U-V plane, that the decoder gives brightness that peaks at dot 0.
    /// </summary>
    public double Phase => _phase * 180 / Math.PI;

    /// <summary>
    ///  Gets the strength of a false color, as it was constructed with.
    /// </summary>
    public double Gain { get; }

    /// <summary>
    ///  Gets how many dots past each end of a line the decoder reads.
    /// </summary>
    public int Margin => _radius;

    /// <summary>
    ///  Creates a decoder for a machine whose false colors are known: it turns and strengthens them, as a set's tint and
    ///  color controls do, to come as near as one setting can.
    /// </summary>
    /// <param name="dotHertz">The dot clock in hertz: a whole number of dots to a cycle of the subcarrier.</param>
    /// <param name="cycles">
    ///  The luminances of patterns that repeat every cycle, one after another, each from a line's dot 0.
    /// </param>
    /// <param name="colors">The color each pattern shows, <c>0xAABBGGRR</c>.</param>
    /// <returns>The decoder.</returns>
    public static CompositeDecoder Matching(double dotHertz, ReadOnlySpan<float> cycles, ReadOnlySpan<uint> colors)
    {
        CompositeDecoder plain = new(dotHertz, 0, 1);
        int dots = plain.CycleDots;
        ArgumentOutOfRangeException.ThrowIfNotEqual(cycles.Length, colors.Length * dots);

        // The least squares turn and gain, with U and V as the parts of complex numbers.
        double real = 0;
        double imaginary = 0;
        double power = 0;
        for (int index = 0; index < colors.Length; index++)
        {
            (float u, float v) = plain.FalseColor(cycles.Slice(index * dots, dots));
            (_, float wantedU, float wantedV) = Components(colors[index]);
            real += (u * wantedU) + (v * wantedV);
            imaginary += (u * wantedV) - (v * wantedU);
            power += (u * u) + (v * v);
        }

        return new(
            dotHertz,
            Math.Atan2(imaginary, real) * 180 / Math.PI,
            Math.Sqrt((real * real) + (imaginary * imaginary)) / power);
    }

    /// <summary>
    ///  Gets the false color of a pattern of brightness that repeats every cycle of the subcarrier.
    /// </summary>
    /// <param name="cycle">The luminances of a cycle's dots, from the line's dot 0.</param>
    /// <returns>U and V.</returns>
    public (float U, float V) FalseColor(ReadOnlySpan<float> cycle)
    {
        ArgumentOutOfRangeException.ThrowIfNotEqual(cycle.Length, CycleDots);
        double u = 0;
        double v = 0;
        for (int tap = 0; tap < _falseReal.Length; tap++)
        {
            int dot = _radius - tap;
            (double sine, double cosine) = Math.SinCos(_phase - (2 * Math.PI * dot / _dotsPerCycle));
            double luminance = cycle[((dot % cycle.Length) + cycle.Length) % cycle.Length];
            u += luminance * ((cosine * _falseReal[tap]) - (sine * _falseImaginary[tap]));
            v += luminance * ((cosine * _falseImaginary[tap]) + (sine * _falseReal[tap]));
        }

        return ((float)u, (float)v);
    }

    // The whole dots to a cycle, for what looks at patterns of dots.
    private int CycleDots
    {
        get
        {
            int dots = (int)Math.Round(_dotsPerCycle);
            return Math.Abs(_dotsPerCycle - dots) < 0.001
                ? dots
                : throw new InvalidOperationException("The machine has no whole number of dots to a cycle.");
        }
    }

    /// <summary>
    ///  Decodes one scan line.
    /// </summary>
    /// <param name="luminance">
    ///  The dots' luminances, 0 black to 1 white, with <see cref="Margin"/> more at each end; the line's dot 0 is at that
    ///  index.
    /// </param>
    /// <param name="u">The dots' own U, blue less luminance, as long.</param>
    /// <param name="v">The dots' own V, red less luminance, as long.</param>
    /// <param name="rgba">The line's pixels, four bytes a dot, without the margins.</param>
    public void Decode(ReadOnlySpan<float> luminance, ReadOnlySpan<float> u, ReadOnlySpan<float> v, Span<byte> rgba)
    {
        int width = rgba.Length / 4;
        Decode(luminance, u, v, width, out ReadOnlySpan<float> y, out ReadOnlySpan<float> blue, out ReadOnlySpan<float> red);
        for (int x = 0; x < width; x++)
        {
            Show(rgba, x, y[x], blue[x], red[x], u[x + _radius], v[x + _radius]);
        }
    }

    /// <summary>
    ///  Decodes one scan line to luminance, U and V, with no limit to the color.
    /// </summary>
    /// <param name="luminance">The dots' luminances, with <see cref="Margin"/> more at each end.</param>
    /// <param name="u">The dots' own U, as long.</param>
    /// <param name="v">The dots' own V, as long.</param>
    /// <param name="width">The line's dots, without the margins.</param>
    /// <param name="decodedY">The decoded luminances, good until the next line is decoded, as the others are.</param>
    /// <param name="decodedU">The decoded U.</param>
    /// <param name="decodedV">The decoded V.</param>
    public void Decode(
        ReadOnlySpan<float> luminance,
        ReadOnlySpan<float> u,
        ReadOnlySpan<float> v,
        int width,
        out ReadOnlySpan<float> decodedY,
        out ReadOnlySpan<float> decodedU,
        out ReadOnlySpan<float> decodedV)
    {
        int padded = width + (2 * _radius);
        ArgumentOutOfRangeException.ThrowIfNotEqual(luminance.Length, padded);
        ArgumentOutOfRangeException.ThrowIfNotEqual(u.Length, padded);
        ArgumentOutOfRangeException.ThrowIfNotEqual(v.Length, padded);
        if (_cosine.Length < padded) { Widen(padded); }

        // Bring what is around the subcarrier in the brightness down to U and V.
        for (int index = 0; index < padded; index++)
        {
            _inPhase[index] = luminance[index] * _cosine[index];
            _quadrature[index] = luminance[index] * _sine[index];
        }

        Span<float> y = _y.AsSpan(0, width);
        Span<float> blue = _u.AsSpan(0, width);
        Span<float> red = _v.AsSpan(0, width);
        y.Clear();
        blue.Clear();
        red.Clear();
        ReadOnlySpan<float> inPhase = _inPhase.AsSpan(0, padded);
        ReadOnlySpan<float> quadrature = _quadrature.AsSpan(0, padded);
        for (int tap = 0; tap < _brightness.Length; tap++)
        {
            // A dot's effect at `tap - radius` dots after it is what the dot that far before contributes here.
            int from = (2 * _radius) - tap;
            Add(y, luminance.Slice(from, width), _brightness[tap]);
            Add(blue, inPhase.Slice(from, width), _falseReal[tap], quadrature.Slice(from, width), -_falseImaginary[tap]);
            Add(blue, u.Slice(from, width), _color[tap]);
            Add(red, inPhase.Slice(from, width), _falseImaginary[tap], quadrature.Slice(from, width), _falseReal[tap]);
            Add(red, v.Slice(from, width), _color[tap]);
        }

        if (_softens)
        {
            float before = y[0];
            for (int x = 0; x < width; x++)
            {
                float here = y[x];
                y[x] = (before + (2 * here) + (x + 1 < width ? y[x + 1] : here)) / 4;
                before = here;
            }
        }

        decodedY = y;
        decodedU = blue;
        decodedV = red;
    }

    /// <summary>
    ///  Decodes one scan line of a machine with a whole number of dots to a cycle of the subcarrier, telling fine detail
    ///  from color.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Where a pattern repeats for <see cref="LeastCycles"/> cycles or more, it shows as solid color at its mean
    ///   brightness, from its first dot to its last, and changes color where the machine's own does. Every other dot
    ///   keeps its own brightness and color.
    ///  </para>
    /// </remarks>
    /// <param name="luminance">The dots' luminances, 0 black to 1 white, without margins.</param>
    /// <param name="u">The dots' own U, blue less luminance, as long.</param>
    /// <param name="v">The dots' own V, red less luminance, as long.</param>
    /// <param name="rgba">The line's pixels, four bytes a dot.</param>
    /// <exception cref="InvalidOperationException">The machine has no whole number of dots to a cycle.</exception>
    public void DecodeAdaptive(ReadOnlySpan<float> luminance, ReadOnlySpan<float> u, ReadOnlySpan<float> v, Span<byte> rgba)
    {
        int width = rgba.Length / 4;
        ArgumentOutOfRangeException.ThrowIfNotEqual(luminance.Length, width);
        ArgumentOutOfRangeException.ThrowIfNotEqual(u.Length, width);
        ArgumentOutOfRangeException.ThrowIfNotEqual(v.Length, width);

        int dots = CycleDots;
        Span<float> cycle = stackalloc float[dots];
        int dot = 0;
        while (dot < width)
        {
            if (!FindPattern(luminance, dot, dots, out int first, out int last))
            {
                // The dot after may start a pattern, so only this one is done.
                Show(rgba, dot, luminance[dot], u[dot], v[dot], u[dot], v[dot]);
                dot++;
                continue;
            }

            for (; dot < first; dot++) { Show(rgba, dot, luminance[dot], u[dot], v[dot], u[dot], v[dot]); }
            float y = 0;
            for (int index = first; index < first + dots; index++)
            {
                cycle[index % dots] = luminance[index];
                y += luminance[index] / dots;
            }

            (float falseU, float falseV) = FalseColor(cycle);
            while (dot <= last)
            {
                // The machine's own color can change where the brightness doesn't, as under an Atari's player.
                int end = dot + 1;
                while (end <= last && (end - dot < dots || (u[end] == u[end - dots] && v[end] == v[end - dots])))
                {
                    end++;
                }

                float ownU = 0;
                float ownV = 0;
                int count = Math.Min(dots, end - dot);
                for (int index = dot; index < dot + count; index++)
                {
                    ownU += u[index] / count;
                    ownV += v[index] / count;
                }

                for (; dot < end; dot++) { Show(rgba, dot, y, ownU + falseU, ownV + falseV, ownU, ownV); }
            }
        }
    }

    /// <summary>
    ///  Finds whether a pattern that repeats every cycle for <see cref="LeastCycles"/> cycles or more starts at a dot.
    /// </summary>
    /// <param name="luminance">The dots' luminances.</param>
    /// <param name="dot">The dot.</param>
    /// <param name="cycle">The dots to a cycle.</param>
    /// <param name="first">
    ///  The pattern's first dot: past the dot looked at where that is the same as what comes before it, as such dots are
    ///  background.
    /// </param>
    /// <param name="last">The pattern's last dot, likewise.</param>
    /// <returns>Whether one does.</returns>
    public static bool FindPattern(ReadOnlySpan<float> luminance, int dot, int cycle, out int first, out int last)
    {
        first = dot;
        last = dot;
        if (dot + (LeastCycles * cycle) > luminance.Length) { return false; }
        bool varies = false;
        for (int index = 1; index < cycle; index++) { varies |= !Same(luminance[dot], luminance[dot + index]); }
        if (!varies) { return false; }

        int end = dot + cycle - 1;
        while (end + 1 < luminance.Length && Same(luminance[end + 1], luminance[end + 1 - cycle])) { end++; }
        if (end - dot + 1 < LeastCycles * cycle) { return false; }

        last = end;

        // Dots that differ from each other can both be the same as the background, so all of them may go.
        while (dot > 0 && first <= end && Same(luminance[first], luminance[dot - 1]))
        {
            first++;
        }

        while (end + 1 < luminance.Length && last >= first && Same(luminance[last], luminance[end + 1]))
        {
            last--;
        }

        return last - first + 1 >= LeastCycles * cycle;

        static bool Same(float first, float second) => Math.Abs(first - second) <= Difference;
    }

    /// <summary>
    ///  Shows a dot, its color held to what a set lets through, or to its own where that is stronger.
    /// </summary>
    /// <param name="rgba">The line's pixels, four bytes a dot.</param>
    /// <param name="dot">The dot.</param>
    /// <param name="y">Its decoded luminance.</param>
    /// <param name="u">Its decoded U.</param>
    /// <param name="v">Its decoded V.</param>
    /// <param name="ownU">The U the machine gave it.</param>
    /// <param name="ownV">The V the machine gave it.</param>
    internal static void Show(Span<byte> rgba, int dot, float y, float u, float v, float ownU, float ownV)
    {
        float most = MathF.Max(MostChroma, MathF.Sqrt((ownU * ownU) + (ownV * ownV)));
        float strength = MathF.Sqrt((u * u) + (v * v));
        float held = strength > most ? most / strength : 1;
        BitConverter.TryWriteBytes(rgba.Slice(dot * 4, 4), Rgba(y, u * held, v * held));
    }

    /// <summary>
    ///  Gets a color's luminance, U and V, which <see cref="Rgba"/> turns back into it.
    /// </summary>
    /// <param name="color">The color, <c>0xAABBGGRR</c>.</param>
    /// <returns>The luminance, 0 to 1, U and V.</returns>
    public static (float Y, float U, float V) Components(uint color)
    {
        float red = (color & 0xFF) / 255f;
        float green = ((color >> 8) & 0xFF) / 255f;
        float blue = ((color >> 16) & 0xFF) / 255f;
        float y = (0.299f * red) + (0.587f * green) + (0.114f * blue);
        return (y, (blue - y) / 2.032f, (red - y) / 1.140f);
    }

    /// <summary>
    ///  Gets the color of a luminance, U and V (the Altirra manual's D.1, from SMPTE 170M's equations).
    /// </summary>
    /// <param name="y">The luminance, 0 black to 1 white.</param>
    /// <param name="u">U, blue less luminance.</param>
    /// <param name="v">V, red less luminance.</param>
    /// <returns>The color as <c>0xAABBGGRR</c>, each part held to what a screen can show.</returns>
    public static uint Rgba(float y, float u, float v) => 0xFF000000u
        | (Channel(y + (2.032f * u)) << 16)
        | (Channel(y - (0.395f * u) - (0.581f * v)) << 8)
        | Channel(y + (1.140f * v));

    private static uint Channel(float level) => (uint)((Math.Clamp(level, 0, 1) * 255) + 0.5f);

    private static void Add(Span<float> sum, ReadOnlySpan<float> values, float weight)
    {
        int index = 0;
        Vector<float> weights = new(weight);
        for (; index <= sum.Length - Vector<float>.Count; index += Vector<float>.Count)
        {
            (new Vector<float>(sum[index..]) + (new Vector<float>(values[index..]) * weights)).CopyTo(sum[index..]);
        }

        for (; index < sum.Length; index++) { sum[index] += values[index] * weight; }
    }

    private static void Add(Span<float> sum, ReadOnlySpan<float> first, float firstWeight, ReadOnlySpan<float> second, float secondWeight)
    {
        Add(sum, first, firstWeight);
        Add(sum, second, secondWeight);
    }

    // Makes room for a line, with the carrier's turn at each of its dots.
    private void Widen(int padded)
    {
        _cosine = new float[padded];
        _sine = new float[padded];
        _inPhase = new float[padded];
        _quadrature = new float[padded];
        _y = new float[padded];
        _u = new float[padded];
        _v = new float[padded];
        for (int index = 0; index < padded; index++)
        {
            double angle = _phase - (2 * Math.PI * (index - _radius) / _dotsPerCycle);
            _cosine[index] = (float)Math.Cos(angle);
            _sine[index] = (float)Math.Sin(angle);
        }
    }
}
