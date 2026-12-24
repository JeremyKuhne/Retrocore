// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using SkiaSharp;
using System.Runtime.InteropServices;

namespace Retrocore.Desktop;

/// <summary>
///  The light a picture's bright parts spread around them in a tube's glass: the frame's light, small and blurred.
/// </summary>
internal static class PictureGlow
{
    /// <summary>
    ///  The glow's cells across, square on a 4 by 3 picture.
    /// </summary>
    internal const int Width = 48;

    /// <summary>
    ///  The glow's cells down.
    /// </summary>
    internal const int Height = 36;

    /// <summary>
    ///  Makes a frame's glow.
    /// </summary>
    /// <param name="source">The frame's pixels, four bytes each with alpha last.</param>
    /// <param name="width">The frame's width.</param>
    /// <param name="height">The frame's height.</param>
    /// <param name="stride">The pixels from one of the frame's rows to the next.</param>
    /// <returns>The glow, as light rather than sRGB values.</returns>
    internal static SKImage Of(ReadOnlySpan<uint> source, int width, int height, int stride)
    {
        Span<float> cells = new float[Width * Height * 4];
        Span<int> counts = new int[Width * Height];
        for (int y = 0; y < height; y++)
        {
            ReadOnlySpan<uint> row = source.Slice(y * stride, width);
            int down = y * Height / height * Width;
            for (int x = 0; x < row.Length; x++)
            {
                int cell = down + (x * Width / width);
                uint pixel = row[x];
                counts[cell]++;
                cells[cell * 4] += PictureScaler.LightOf((byte)pixel);
                cells[(cell * 4) + 1] += PictureScaler.LightOf((byte)(pixel >> 8));
                cells[(cell * 4) + 2] += PictureScaler.LightOf((byte)(pixel >> 16));
            }
        }

        for (int cell = 0; cell < counts.Length; cell++)
        {
            float share = 1f / (Math.Max(1, counts[cell]) * (float)ushort.MaxValue);
            for (int part = 0; part < 3; part++) { cells[(cell * 4) + part] *= share; }
            cells[(cell * 4) + 3] = 1;
        }

        Span<float> blurred = new float[cells.Length];
        Blur(cells, blurred, step: 4, Width, line: Width * 4, Height);
        Blur(blurred, cells, step: Width * 4, Height, line: 4, Width);

        Half[] halves = new Half[cells.Length];
        for (int part = 0; part < halves.Length; part++) { halves[part] = (Half)cells[part]; }
        SKImageInfo info = new(Width, Height, SKColorType.RgbaF16, SKAlphaType.Opaque);
        return SKImage.FromPixelCopy(info, MemoryMarshal.AsBytes<Half>(halves));
    }

    // Blurs along one axis by 1, 4, 6, 4, 1, a Gaussian a cell wide; past the edge is dark.
    private static void Blur(ReadOnlySpan<float> from, Span<float> to, int step, int length, int line, int lines)
    {
        ReadOnlySpan<float> kernel = [1 / 16f, 4 / 16f, 6 / 16f, 4 / 16f, 1 / 16f];
        for (int across = 0; across < lines; across++)
        {
            for (int at = 0; at < length; at++)
            {
                int target = (across * line) + (at * step);
                for (int part = 0; part < 4; part++)
                {
                    float sum = 0;
                    for (int near = Math.Max(0, at - 2); near <= Math.Min(length - 1, at + 2); near++)
                    {
                        sum += from[(across * line) + (near * step) + part] * kernel[near - at + 2];
                    }

                    to[target + part] = part == 3 ? 1 : sum;
                }
            }
        }
    }
}
