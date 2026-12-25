// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  The dots each pixel of a scaled picture takes from along one axis, and how much from each.
/// </summary>
internal sealed class PictureScalerAxis
{
    /// <summary>
    ///  The bits of a whole share: a pixel's weights add up to one shifted this far.
    /// </summary>
    internal const int WeightBits = 16;

    /// <summary>
    ///  How much narrower than a pixel the edge between two enlarged dots is: the wider dot's share grows by this from
    ///  even. An edge is crisper for it, and moves by at most a quarter of a pixel, so a dot is at most half a pixel wider
    ///  or narrower than an even one.
    /// </summary>
    internal const int EdgeSharpness = 2;

    /// <summary>
    ///  Works out each pixel's dots.
    /// </summary>
    /// <param name="source">The dots along the axis.</param>
    /// <param name="target">The pixels they are scaled to.</param>
    /// <param name="enlarged">Whether to narrow the edges between dots, for a picture enlarged both ways.</param>
    internal PictureScalerAxis(int source, int target, bool enlarged)
    {
        Source = source;
        Target = target;
        Enlarged = enlarged;
        Spans = new (int, int, int)[target];
        List<uint> weights = [];
        for (int pixel = 0; pixel < target; pixel++)
        {
            // In units of a dot over the target's size, a pixel is as long as the source's size.
            long from = (long)pixel * source;
            long to = from + source;
            int first = (int)(from / target);
            int last = (int)((to - 1) / target);
            Spans[pixel] = (first, last - first + 1, weights.Count);
            uint left = 1u << WeightBits;
            for (int dot = first; dot < last; dot++)
            {
                long covered = Math.Min(to, (long)(dot + 1) * target) - Math.Max(from, (long)dot * target);
                uint weight = (uint)((covered << WeightBits) / source);
                if (enlarged)
                {
                    const int even = 1 << (WeightBits - 1);
                    weight = (uint)Math.Clamp((((int)weight - even) * EdgeSharpness) + even, 0, 1 << WeightBits);
                }

                weights.Add(weight);
                left -= weight;
            }

            weights.Add(left);
        }

        Weights = [.. weights];
    }

    /// <summary>
    ///  Gets the dots along the axis.
    /// </summary>
    internal int Source { get; }

    /// <summary>
    ///  Gets the pixels they are scaled to.
    /// </summary>
    internal int Target { get; }

    /// <summary>
    ///  Gets whether the edges between dots are narrowed.
    /// </summary>
    internal bool Enlarged { get; }

    /// <summary>
    ///  Gets each pixel's first dot, how many it takes from, and where their weights start in <see cref="Weights"/>.
    /// </summary>
    internal (int First, int Count, int Weights)[] Spans { get; }

    /// <summary>
    ///  Gets the pixels' weights, one after another.
    /// </summary>
    internal uint[] Weights { get; }
}
