// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Collections.Immutable;
using System.Runtime.InteropServices;

namespace Retrocore.Desktop;

/// <summary>
///  Scales a picture to any size with every dot close to the same size: a pixel that dots share takes from each, by how
///  much of the pixel it covers in a picture made smaller, and more from the one that covers most in one enlarged.
/// </summary>
/// <remarks>
///  <para>
///   Dots stay solid inside, with an edge less than a pixel wide between them where they are enlarged
///   (<see cref="PictureScalerAxis.EdgeSharpness"/>). The shares are mixed as light rather than as sRGB values, as the eye
///   mixes them.
///  </para>
/// </remarks>
internal sealed class PictureScaler
{
    private const int WeightBits = PictureScalerAxis.WeightBits;
    private const uint Opaque = 0xFF00_0000;

    private static readonly ImmutableArray<ushort> s_light = [.. Enumerable.Range(0, 256).Select(value => (ushort)Math.Round(Light(value / 255.0) * ushort.MaxValue))];
    private static readonly ImmutableArray<byte> s_value = [.. Enumerable.Range(0, ushort.MaxValue + 1).Select(light => (byte)Math.Round(Value(light / (double)ushort.MaxValue) * 255))];

    /// <summary>
    ///  Gets each sRGB value's light, of 65535.
    /// </summary>
    internal static ReadOnlySpan<ushort> LightOf => s_light.AsSpan();

    /// <summary>
    ///  Gets each light's sRGB value, for lights of 65535.
    /// </summary>
    internal static ReadOnlySpan<byte> ValueOf => s_value.AsSpan();

    private PictureScalerAxis _across = new(1, 1, enlarged: true);
    private PictureScalerAxis _down = new(1, 1, enlarged: true);
    private ushort[] _row = [];
    private uint[] _rowPixels = [];

    /// <summary>
    ///  Scales a picture.
    /// </summary>
    /// <param name="source">The picture's pixels, four bytes each with alpha last, row after row.</param>
    /// <param name="width">The picture's width.</param>
    /// <param name="height">The picture's height.</param>
    /// <param name="stride">The pixels from one of the picture's rows to the next.</param>
    /// <param name="target">Where the scaled picture goes.</param>
    /// <param name="targetWidth">The scaled picture's width.</param>
    /// <param name="targetHeight">The scaled picture's height.</param>
    /// <param name="targetStride">The pixels from one of the target's rows to the next.</param>
    internal void Scale(ReadOnlySpan<uint> source, int width, int height, int stride, Span<uint> target, int targetWidth, int targetHeight, int targetStride)
    {
        bool enlarged = targetWidth >= width && targetHeight >= height;
        if (_across.Source != width || _across.Target != targetWidth || _across.Enlarged != enlarged)
        {
            _across = new(width, targetWidth, enlarged);
        }

        if (_down.Source != height || _down.Target != targetHeight || _down.Enlarged != enlarged)
        {
            _down = new(height, targetHeight, enlarged);
        }

        if (_rowPixels.Length != width)
        {
            _rowPixels = new uint[width];
            _row = new ushort[width * 3];
        }

        (int First, int Count) drawn = (-1, 0);
        for (int y = 0; y < targetHeight; y++)
        {
            (int first, int count, int weights) = _down.Spans[y];
            Span<uint> line = target.Slice(y * targetStride, targetWidth);

            // The rows inside a dot are all alike.
            if (count == 1 && drawn == (first, 1))
            {
                target.Slice((y - 1) * targetStride, targetWidth).CopyTo(line);
                continue;
            }

            drawn = (first, count);
            Mix(source, width, stride, first, _down.Weights.AsSpan(weights, count));
            Draw(line);
        }
    }

    // Mixes rows of the picture into one, as light and as pixels.
    private void Mix(ReadOnlySpan<uint> source, int width, int stride, int first, ReadOnlySpan<uint> weights)
    {
        if (weights.Length == 1)
        {
            source.Slice(first * stride, width).CopyTo(_rowPixels);
            ReadOnlySpan<byte> bytes = MemoryMarshal.AsBytes<uint>(_rowPixels);
            for (int x = 0; x < width; x++)
            {
                _rowPixels[x] |= Opaque;
                _row[x * 3] = s_light[bytes[x * 4]];
                _row[(x * 3) + 1] = s_light[bytes[(x * 4) + 1]];
                _row[(x * 3) + 2] = s_light[bytes[(x * 4) + 2]];
            }

            return;
        }

        for (int x = 0; x < width; x++)
        {
            uint red = 0;
            uint green = 0;
            uint blue = 0;
            for (int row = 0; row < weights.Length; row++)
            {
                uint pixel = source[((first + row) * stride) + x];
                uint weight = weights[row];
                red += s_light[(byte)pixel] * weight;
                green += s_light[(byte)(pixel >> 8)] * weight;
                blue += s_light[(byte)(pixel >> 16)] * weight;
            }

            _row[x * 3] = (ushort)(red >> WeightBits);
            _row[(x * 3) + 1] = (ushort)(green >> WeightBits);
            _row[(x * 3) + 2] = (ushort)(blue >> WeightBits);
            _rowPixels[x] = Pixel(red, green, blue);
        }
    }

    // Draws the mixed row across a line.
    private void Draw(Span<uint> line)
    {
        ReadOnlySpan<uint> pixels = _rowPixels;
        ReadOnlySpan<ushort> row = _row;
        ReadOnlySpan<uint> allWeights = _across.Weights;
        ReadOnlySpan<(int First, int Count, int Weights)> spans = _across.Spans;
        for (int x = 0; x < line.Length; x++)
        {
            (int first, int count, int start) = spans[x];
            uint pixel = pixels[first];
            if (count == 1 || !pixels.Slice(first + 1, count - 1).ContainsAnyExcept(pixel))
            {
                line[x] = pixel;
                continue;
            }

            uint red = 0;
            uint green = 0;
            uint blue = 0;
            for (int dot = 0; dot < count; dot++)
            {
                uint weight = allWeights[start + dot];
                int at = (first + dot) * 3;
                red += row[at] * weight;
                green += row[at + 1] * weight;
                blue += row[at + 2] * weight;
            }

            line[x] = Pixel(red, green, blue);
        }
    }

    private static uint Pixel(uint red, uint green, uint blue) =>
        s_value[(int)(red >> WeightBits)]
            | ((uint)s_value[(int)(green >> WeightBits)] << 8)
            | ((uint)s_value[(int)(blue >> WeightBits)] << 16)
            | Opaque;

    // sRGB's transfer function and its inverse (IEC 61966-2-1).
    private static double Light(double value) => value <= 0.04045 ? value / 12.92 : Math.Pow((value + 0.055) / 1.055, 2.4);

    private static double Value(double light) => light <= 0.0031308 ? light * 12.92 : (1.055 * Math.Pow(light, 1 / 2.4)) - 0.055;
}
