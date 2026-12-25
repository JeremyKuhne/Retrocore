// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Collections.Immutable;
using System.Diagnostics;

namespace Retrocore.Desktop;

/// <summary>
///  Makes a picture that lingers from the machine's frames: what alternates every frame is steady, and what goes dark
///  fades as a phosphor does.
/// </summary>
/// <remarks>
///  <para>
///   A dot lights at once, and only one that flickers is ever dimmer than without this, so text that stands still is
///   unchanged. What is left of brighter light fades where it was, over black or a dimmer color: a white dot that turns
///   blue is pale at first. Red, green and blue fade each by itself.
///  </para>
///  <para>
///   The fading is from Hewlett-Packard's Application Note 115, <i>Principles of Cathode-Ray Tubes, Phosphors, and
///   High-Speed Oscillography</i>: Table 3-1 has a P1, an early green, at 10% of its light after 24 ms and 1% after
///   48, and Figure 3-29 is a P39's, the slow green that display tubes were made with so that they did not flicker.
///   The table's other phosphors for tubes like these, white P4 and green P31, are dark within a millisecond, so a
///   screen of one has nothing to fade. No document found says which phosphor each machine's monitor had, or gives an
///   amber's curve, so the choice is the user's and an amber screen fades as a green one does.
///  </para>
///  <para>
///   A color set's phosphors are fast too: what makes a sprite shown every other frame look steady is the eye, which
///   an LCD's frames, each held until the next, help less than a tube's flashes. So a dot that has gone back and forth
///   between two colors for six frames, a tenth of a second, shows the mix of their light. Fewer would smear text that
///   scrolls: a letter's two strokes, with the space before and between them, are four.
///  </para>
/// </remarks>
internal sealed class PictureAfterglow
{
    // The frames a dot must have alternated for.
    private const int Frames = 6;

    // The colors of a dot, which fade apart.
    private const int Colors = 3;

    // How long the slowest phosphor is followed for, in milliseconds.
    private const int Longest = 1024;

    // Figure 3-29's curve, read at its grid's lines: milliseconds after the beam has gone, and percent of the light.
    private static readonly ImmutableArray<(double At, double Percent)> s_slowCurve =
        [(0, 100), (25, 40), (50, 25), (75, 19), (100, 14.8), (125, 12), (150, 10), (200, 7.4), (250, 5.6), (275, 5)];

    private static readonly ImmutableArray<ushort> s_short = Fading(at => Math.Pow(10, -at / 24));
    private static readonly ImmutableArray<ushort> s_long = Fading(Slow);

    // The newest frame first.
    private readonly uint[][] _frames = new uint[Frames][];
    private int _count;

    // The picture without its fading, and for each dot's red, green and blue, the last light that was no less than what
    // was left of the light before it, and the millisecond it last was lit: three entries for each dot.
    private uint[] _steady = [];
    private uint[] _lit = [];
    private int[] _litAt = [];
    private PicturePersistence _kind;

    /// <summary>
    ///  Gets the picture's width.
    /// </summary>
    internal int Width { get; private set; }

    /// <summary>
    ///  Gets the picture's height.
    /// </summary>
    internal int Height { get; private set; }

    /// <summary>
    ///  Gets whether a frame has been taken since the last <see cref="Clear"/>.
    /// </summary>
    internal bool HasPicture => _count != 0;

    /// <summary>
    ///  Forgets the frames taken, and what is fading.
    /// </summary>
    internal void Clear() => _count = 0;

    /// <summary>
    ///  Takes a frame of the machine's.
    /// </summary>
    /// <param name="frame">The frame's pixels, four bytes each with alpha last.</param>
    /// <param name="width">Its width.</param>
    /// <param name="height">Its height.</param>
    /// <param name="kind">How the picture lingers.</param>
    /// <param name="time">When it is, by <see cref="Stopwatch.GetTimestamp"/>.</param>
    /// <param name="next">Whether it is the frame after the last one taken, and not a later one or the same.</param>
    internal void Take(ReadOnlySpan<uint> frame, int width, int height, PicturePersistence kind, long time, bool next)
    {
        if (width != Width || height != Height)
        {
            (Width, Height) = (width, height);
            for (int index = 0; index < Frames; index++) { _frames[index] = new uint[frame.Length]; }
            _steady = new uint[frame.Length];
            _lit = new uint[frame.Length];
            _litAt = new int[frame.Length * Colors];
            _count = 0;
        }

        bool fresh = _count == 0;
        uint[] newest = _frames[^1];
        Array.Copy(_frames, 0, _frames, 1, Frames - 1);
        _frames[0] = newest;
        frame.CopyTo(newest);
        _count = next ? Math.Min(_count + 1, Frames) : 1;

        // What the last kind left is not this one's to fade.
        fresh |= kind != _kind;
        _kind = kind;
        for (int start = 0; start < frame.Length; start += width) { Mix(start, width); }
        if (Curve is not { } curve) { return; }

        int now = Milliseconds(time);
        if (fresh)
        {
            _steady.CopyTo(_lit, 0);
            _litAt.AsSpan().Fill(now);
            return;
        }

        for (int start = 0; start < frame.Length; start += width)
        {
            ReadOnlySpan<uint> steady = _steady.AsSpan(start, width);
            Span<uint> lit = _lit.AsSpan(start, width);
            Span<int> litAt = _litAt.AsSpan(start * Colors, width * Colors);

            // Most of the picture stays as it was.
            if (steady.SequenceEqual(lit))
            {
                litAt.Fill(now);
                continue;
            }

            for (int x = 0; x < width; x++)
            {
                Span<int> dotAt = litAt.Slice(x * Colors, Colors);
                if (steady[x] == lit[x]) { dotAt.Fill(now); }
                else { lit[x] = Relight(steady[x], lit[x], dotAt, curve, now); }
            }
        }
    }

    /// <summary>
    ///  Draws the picture as it looks at a time.
    /// </summary>
    /// <param name="target">Where the picture goes, <see cref="Width"/> by <see cref="Height"/> pixels.</param>
    /// <param name="time">When it is, by <see cref="Stopwatch.GetTimestamp"/>.</param>
    internal void Show(Span<uint> target, long time)
    {
        _steady.CopyTo(target);
        if (Curve is not { } curve) { return; }
        int now = Milliseconds(time);
        for (int start = 0; start < target.Length; start += Width)
        {
            ReadOnlySpan<uint> lit = _lit.AsSpan(start, Width);
            Span<uint> row = target.Slice(start, Width);
            if (lit.SequenceEqual(row)) { continue; }
            ReadOnlySpan<int> litAt = _litAt.AsSpan(start * Colors, Width * Colors);
            for (int x = 0; x < row.Length; x++)
            {
                if (lit[x] == row[x]) { continue; }
                row[x] = Brighter(row[x], lit[x], litAt.Slice(x * Colors, Colors), curve, now);
            }
        }
    }

    private ImmutableArray<ushort>? Curve => _kind switch
    {
        PicturePersistence.Short => s_short,
        PicturePersistence.Long => s_long,
        _ => null
    };

    // Draws a row without its fading: the newest frame's, but for the dots that alternate.
    private void Mix(int start, int width)
    {
        ReadOnlySpan<uint> first = _frames[0].AsSpan(start, width);
        ReadOnlySpan<uint> second = _frames[1].AsSpan(start, width);
        Span<uint> steady = _steady.AsSpan(start, width);
        first.CopyTo(steady);
        if (_count < Frames || first.SequenceEqual(second)) { return; }
        for (int x = 0; x < width; x++)
        {
            uint one = first[x];
            uint other = second[x];
            if (one != other && Alternates(start + x, one, other)) { steady[x] = Half(one, other); }
        }
    }

    private bool Alternates(int dot, uint one, uint other)
    {
        for (int index = 2; index < Frames; index++)
        {
            if (_frames[index][dot] != ((index & 1) == 0 ? one : other)) { return false; }
        }

        return true;
    }

    private static uint Half(uint one, uint other)
    {
        ReadOnlySpan<ushort> light = PictureScaler.LightOf;
        ReadOnlySpan<byte> value = PictureScaler.ValueOf;
        uint pixel = 0xFF00_0000;
        for (int shift = 0; shift < 24; shift += 8)
        {
            pixel |= (uint)value[(light[(byte)(one >> shift)] + light[(byte)(other >> shift)]) / 2] << shift;
        }

        return pixel;
    }

    // The light a dot is remembered by after a frame: each color as the frame has it, unless more is left of the last.
    private static uint Relight(uint pixel, uint lit, Span<int> litAt, ImmutableArray<ushort> curve, int now)
    {
        uint result = 0xFF00_0000;
        for (int color = 0; color < Colors; color++)
        {
            int shift = color * 8;
            byte value = (byte)(pixel >> shift);
            byte last = (byte)(lit >> shift);
            if (value >= last || value >= Fade(last, Left(curve, now, litAt[color])))
            {
                last = value;
                litAt[color] = now;
            }

            result |= (uint)last << shift;
        }

        return result;
    }

    // Each color of a pixel, or what is left of the light that was there where that is more.
    private static uint Brighter(uint pixel, uint lit, ReadOnlySpan<int> litAt, ImmutableArray<ushort> curve, int now)
    {
        uint result = 0xFF00_0000;
        for (int color = 0; color < Colors; color++)
        {
            int shift = color * 8;
            byte value = (byte)(pixel >> shift);
            byte last = (byte)(lit >> shift);
            result |= (uint)(last > value ? Math.Max(value, Fade(last, Left(curve, now, litAt[color]))) : value) << shift;
        }

        return result;
    }

    // A color's value when a part of its light, in 65535ths, is left.
    private static byte Fade(byte value, uint left) =>
        PictureScaler.ValueOf[(int)(PictureScaler.LightOf[value] * left / ushort.MaxValue)];

    private static uint Left(ImmutableArray<ushort> curve, int now, int litAt)
    {
        int age = now - litAt;
        return (uint)age < Longest ? curve[age] : 0u;
    }

    // Wraps every 49 days, which the difference of two leaves out.
    private static int Milliseconds(long time) => unchecked((int)(time / (Stopwatch.Frequency / 1000)));

    // Between the grid's lines the light falls by equal parts in equal times, as does what follows the curve's end.
    private static double Slow(double at)
    {
        int next = 1;
        while (next < s_slowCurve.Length - 1 && s_slowCurve[next].At < at) { next++; }
        (double fromAt, double from) = s_slowCurve[next - 1];
        (double toAt, double to) = s_slowCurve[next];
        return from / 100 * Math.Pow(to / from, (at - fromAt) / (toAt - fromAt));
    }

    private static ImmutableArray<ushort> Fading(Func<double, double> curve) =>
        [.. Enumerable.Range(0, Longest).Select(at => (ushort)Math.Round(curve(at) * ushort.MaxValue))];
}
