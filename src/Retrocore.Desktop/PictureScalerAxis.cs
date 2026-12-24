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
    ///  Works out each pixel's dots.
    /// </summary>
    /// <param name="source">The dots along the axis.</param>
    /// <param name="target">The pixels they are scaled to.</param>
    internal PictureScalerAxis(int source, int target)
    {
        Source = source;
        Target = target;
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
    ///  Gets each pixel's first dot, how many it takes from, and where their weights start in <see cref="Weights"/>.
    /// </summary>
    internal (int First, int Count, int Weights)[] Spans { get; }

    /// <summary>
    ///  Gets the pixels' weights, one after another.
    /// </summary>
    internal uint[] Weights { get; }
}
