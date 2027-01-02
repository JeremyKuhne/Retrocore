// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Apple2;

/// <summary>
///  A line of the Apple II's composite signal, dot by dot, and what a color television makes of it. The Apple III's is
///  the same but for dots that have colors of their own.
/// </summary>
internal sealed class Apple2CompositeSignal
{
    /// <summary>
    ///  A dot of text, which has colors of its own.
    /// </summary>
    internal const byte TextDot = 0;

    /// <summary>
    ///  A dot of single hi-res, whose solid areas have other colors than lo-res.
    /// </summary>
    internal const byte HiresDot = 1;

    /// <summary>
    ///  A dot of any other graphics.
    /// </summary>
    internal const byte OtherDot = 2;

    // A dot with a color of its own.
    private const byte OwnDot = 3;

    /// <summary>
    ///  The dots to a cycle of the color subcarrier.
    /// </summary>
    internal const int CycleDots = 4;

    private const double DotHertz = CycleDots * CompositeDecoder.SubcarrierHertz;

    private readonly CompositeDecoder _decoder;
    private readonly CompositeDecoder _turnedDecoder;

    // For each kind of dot but text, how far the 16 patterns' decoded colors are from the ones to show.
    private readonly (float Y, float U, float V)[] _corrections = new (float, float, float)[3 * 16];
    private readonly (float Y, float U, float V) _dark;
    private readonly (float Y, float U, float V) _lit;
    private readonly float _strongest;
    private readonly byte[] _dots;
    private readonly byte[] _kinds;

    // The colors of the dots that have their own.
    private readonly (float Y, float U, float V)[] _own;
    private readonly float[] _y;
    private readonly float[] _u;
    private readonly float[] _v;

    /// <summary>
    ///  Constructs a line of one machine's colors.
    /// </summary>
    /// <param name="hires">The colors of the 16 patterns of four dots in hi-res, the first dot in bit 0.</param>
    /// <param name="palette">Their colors in other graphics, the lo-res colors.</param>
    /// <param name="dark">The color of text's dark dots.</param>
    /// <param name="lit">The color of its lit dots.</param>
    public Apple2CompositeSignal(ReadOnlySpan<uint> hires, ReadOnlySpan<uint> palette, uint dark, uint lit)
    {
        _dark = CompositeDecoder.Components(dark);
        _lit = CompositeDecoder.Components(lit);
        float[] cycles = new float[16 * CycleDots];
        for (int dot = 0; dot < cycles.Length; dot++)
        {
            cycles[dot] = ((dot / CycleDots) >> (dot % CycleDots)) & 1;
        }

        _decoder = CompositeDecoder.Matching(DotHertz, cycles, palette);

        // A dot later in the cycle.
        _turnedDecoder = new(DotHertz, _decoder.Phase - 90, _decoder.Gain);
        for (int pattern = 0; pattern < 16; pattern++)
        {
            ReadOnlySpan<float> cycle = cycles.AsSpan(pattern * CycleDots, CycleDots);
            (float u, float v) = _decoder.FalseColor(cycle);
            float y = (cycle[0] + cycle[1] + cycle[2] + cycle[3]) / CycleDots;
            Correct(HiresDot, hires[pattern]);
            Correct(OtherDot, palette[pattern]);

            void Correct(int kind, uint color)
            {
                (float wantedY, float wantedU, float wantedV) = CompositeDecoder.Components(color);
                _corrections[(kind * 16) + pattern] = (wantedY - y, wantedU - u, wantedV - v);
            }

            (_, float shownU, float shownV) = CompositeDecoder.Components(hires[pattern]);
            _strongest = MathF.Max(_strongest, MathF.Sqrt((shownU * shownU) + (shownV * shownV)));
        }

        int padded = Apple2Video.Width + (2 * Margin);
        _dots = new byte[padded];
        _kinds = new byte[padded];
        _own = new (float, float, float)[padded];
        _y = new float[padded];
        _u = new float[padded];
        _v = new float[padded];
    }

    /// <summary>
    ///  Gets how many dots past each end of the line the signal has, all dark.
    /// </summary>
    public int Margin => _decoder.Margin;

    /// <summary>
    ///  Makes the line dark.
    /// </summary>
    public void Clear()
    {
        _dots.AsSpan().Clear();
        _kinds.AsSpan().Fill(OtherDot);
    }

    /// <summary>
    ///  Sets a dot.
    /// </summary>
    /// <param name="dot">The dot, from the start of the margin before the line.</param>
    /// <param name="lit">1 where it is lit, else 0.</param>
    /// <param name="kind">What it is part of.</param>
    public void Set(int dot, int lit, byte kind)
    {
        _dots[dot] = (byte)lit;
        _kinds[dot] = kind;
    }

    /// <summary>
    ///  Sets a dot that the machine gives a color, in the signal as brightness and chroma.
    /// </summary>
    /// <param name="dot">The dot, from the start of the margin before the line.</param>
    /// <param name="color">The color, <c>0xAABBGGRR</c>.</param>
    public void Set(int dot, uint color)
    {
        _dots[dot] = 0;
        _kinds[dot] = OwnDot;
        _own[dot] = CompositeDecoder.Components(color);
    }

    /// <summary>
    ///  Decodes the line.
    /// </summary>
    /// <param name="line">The line's pixels.</param>
    /// <param name="burst">Whether the line has a color burst.</param>
    /// <param name="turn">How many dots later in the color cycle the line starts, 0 or 1.</param>
    public void Render(Span<uint> line, bool burst, int turn)
    {
        for (int index = 0; index < _dots.Length; index++)
        {
            (_y[index], _u[index], _v[index]) = _kinds[index] switch
            {
                TextDot => _dots[index] != 0 ? _lit : _dark,
                OwnDot => _own[index],
                _ => (_dots[index], 0, 0)
            };
        }

        int margin = Margin;
        if (!burst)
        {
            // With no burst the set shows no color, and nothing is taken out of the brightness.
            for (int x = 0; x < line.Length; x++)
            {
                line[x] = CompositeDecoder.Rgba(_y[x + margin], _u[x + margin], _v[x + margin]);
            }

            return;
        }

        (turn == 0 ? _decoder : _turnedDecoder).Decode(
            _y,
            _u,
            _v,
            line.Length,
            out ReadOnlySpan<float> y,
            out ReadOnlySpan<float> u,
            out ReadOnlySpan<float> v);

        // Each dot's correction is that of the four dots around it, evened out over three.
        (float Y, float U, float V) before = Correction(margin - 1, turn);
        (float Y, float U, float V) here = Correction(margin, turn);
        for (int x = 0; x < line.Length; x++)
        {
            (float Y, float U, float V) after = Correction(margin + x + 1, turn);
            float shownU = u[x] + ((before.U + here.U + after.U) / 3);
            float shownV = v[x] + ((before.V + here.V + after.V) / 3);
            float strength = MathF.Sqrt((shownU * shownU) + (shownV * shownV));
            float most = _kinds[margin + x] switch
            {
                TextDot => CompositeDecoder.MostChroma,
                OwnDot => MathF.Max(CompositeDecoder.MostChroma, Strength(_own[margin + x])),
                _ => _strongest
            };

            float held = strength > most ? most / strength : 1;
            line[x] = CompositeDecoder.Rgba(y[x] + ((before.Y + here.Y + after.Y) / 3), shownU * held, shownV * held);
            before = here;
            here = after;
        }

        static float Strength((float Y, float U, float V) color) => MathF.Sqrt((color.U * color.U) + (color.V * color.V));
    }

    private (float Y, float U, float V) Correction(int index, int turn)
    {
        if (_kinds[index] is TextDot or OwnDot) { return default; }
        int pattern = 0;
        for (int near = index - 1; near < index + 3; near++)
        {
            pattern |= _dots[near] << ((near - Margin + turn) & 3);
        }

        return _corrections[(_kinds[index] * 16) + pattern];
    }
}
