// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;

namespace Retrocore.Machines.Coco;

/// <summary>
///  Decodes the CoCo's composite signal from a line's dots: <see cref="CocoMonitor.Composite"/> and
///  <see cref="CocoMonitor.Television"/>.
/// </summary>
/// <remarks>
///  <para>
///   The VDG's 256 dots a line are half a cycle of the color subcarrier each, as its clock is the subcarrier's and it
///   puts out a dot in each half of it (the MC6847's data sheet), and the GIME's 640 a quarter. A set takes brightness
///   that alternates every cycle for color, one color or its opposite by which dots are lit. The set's tint and color are taken as turned so that those two are
///   the blue and red the machine's artifact colors are on <see cref="CocoMonitor.Color"/>, as nearly as one setting can.
///  </para>
///  <para>
///   That leaves the signal's red and blue as bright as each other, where <see cref="CocoMonitor.Color"/>'s are not. A
///   television shows the signal's. <see cref="CocoMonitor.Composite"/> shows <see cref="CocoMonitor.Color"/>'s, so that
///   changing from one to the other doesn't change a picture's colors, only how sharp its detail is.
///  </para>
/// </remarks>
internal sealed class CocoCompositeDecoder
{
    private readonly CompositeDecoder _litFirst;
    private readonly CompositeDecoder _darkFirst;
    private readonly int _cycleDots;
    private float[] _y = [];
    private float[] _u = [];
    private float[] _v = [];

    /// <summary>
    ///  Constructs a decoder.
    /// </summary>
    /// <param name="cycleDots">The dots to a cycle of the subcarrier, 2 or 4.</param>
    /// <param name="dark">The dark dots' color in the machine's artifact graphics.</param>
    /// <param name="lit">The lit dots' color.</param>
    /// <param name="blue">The color that half a cycle lit then half dark shows, in the blue-red order.</param>
    /// <param name="red">The color that dark then lit shows.</param>
    public CocoCompositeDecoder(int cycleDots, uint dark, uint lit, uint blue, uint red)
    {
        _cycleDots = cycleDots;
        float off = CompositeDecoder.Components(dark).Y;
        float on = CompositeDecoder.Components(lit).Y;
        float[] cycles = new float[2 * cycleDots];
        cycles.AsSpan().Fill(off);
        cycles.AsSpan(0, cycleDots / 2).Fill(on);
        cycles.AsSpan(cycleDots + (cycleDots / 2)).Fill(on);
        double dotHertz = cycleDots * CompositeDecoder.SubcarrierHertz;
        _litFirst = CompositeDecoder.Matching(dotHertz, cycles, [blue, red]);
        _darkFirst = new(dotHertz, _litFirst.Phase + 180, _litFirst.Gain);
    }

    /// <summary>
    ///  Decodes a line in place.
    /// </summary>
    /// <param name="line">The line's dots, border and all, from a whole number of cycles before its picture.</param>
    /// <param name="artifacts">
    ///  The line as <see cref="CocoMonitor.Color"/> shows it, whose artifact colors the composite monitor takes, or empty
    ///  for a television.
    /// </param>
    /// <param name="blueFirst">Whether lit then dark shows blue.</param>
    public void Decode(Span<uint> line, ReadOnlySpan<uint> artifacts, bool blueFirst)
    {
        CompositeDecoder decoder = blueFirst ? _litFirst : _darkFirst;
        int margin = decoder.Margin;
        int padded = line.Length + (2 * margin);
        if (_y.Length != padded)
        {
            _y = new float[padded];
            _u = new float[padded];
            _v = new float[padded];
        }

        // The border goes on past the line's ends. Most dots are the color of the one before.
        uint last = line[0];
        (float y, float u, float v) = CompositeDecoder.Components(last);
        for (int index = 0; index < padded; index++)
        {
            uint color = line[Math.Clamp(index - margin, 0, line.Length - 1)];
            if (color != last)
            {
                (y, u, v) = CompositeDecoder.Components(color);
                last = color;
            }

            _y[index] = y;
            _u[index] = u;
            _v[index] = v;
        }

        Span<byte> pixels = MemoryMarshal.AsBytes(line);
        if (artifacts.IsEmpty)
        {
            decoder.Decode(_y, _u, _v, pixels);
            return;
        }

        Range inside = margin..^margin;
        decoder.DecodeAdaptive(_y.AsSpan(inside), _u.AsSpan(inside), _v.AsSpan(inside), pixels);

        // Where the plain color screen has one color for the whole of a pattern but its ends, show that.
        ReadOnlySpan<float> luminance = _y.AsSpan(inside);
        for (int dot = 0; dot < line.Length; dot++)
        {
            if (!CompositeDecoder.FindPattern(luminance, dot, _cycleDots, out int first, out int end)) { continue; }
            uint artifact = artifacts[(first + end) / 2];
            if (!artifacts[(first + _cycleDots)..(end + 1 - _cycleDots)].ContainsAnyExcept(artifact))
            {
                line[first..(end + 1)].Fill(artifact);
            }

            dot = end;
        }
    }
}
