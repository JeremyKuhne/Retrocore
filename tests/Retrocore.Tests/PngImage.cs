// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.IO.Compression;

namespace Retrocore.Tests;

/// <summary>
///  A PNG read into 24-bit colours, for comparing reference screenshots: 8-bit greyscale, RGB, palette, grey with
///  alpha and RGBA images, not interlaced.
/// </summary>
internal sealed class PngImage
{
    private readonly int[] _pixels;

    private PngImage(int width, int height, int[] pixels)
    {
        Width = width;
        Height = height;
        _pixels = pixels;
    }

    /// <summary>
    ///  Gets the width in pixels.
    /// </summary>
    public int Width { get; }

    /// <summary>
    ///  Gets the height in pixels.
    /// </summary>
    public int Height { get; }

    /// <summary>
    ///  Gets a pixel's colour as <c>0xRRGGBB</c>.
    /// </summary>
    /// <param name="x">The column.</param>
    /// <param name="y">The row.</param>
    /// <returns>The colour.</returns>
    public int this[int x, int y] => _pixels[(y * Width) + x];

    /// <summary>
    ///  Reads a PNG file.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <returns>The image.</returns>
    /// <exception cref="InvalidDataException">The file is not a PNG this reads.</exception>
    public static PngImage Load(string path)
    {
        try
        {
            return Decode(path);
        }
        catch (Exception exception) when (exception is ArgumentException or IndexOutOfRangeException or IOException)
        {
            throw new InvalidDataException($"{path} is cut short or damaged.", exception);
        }
    }

    private static PngImage Decode(string path)
    {
        byte[] file = File.ReadAllBytes(path);
        if (file.Length < 8 || BinaryPrimitives.ReadUInt64BigEndian(file) != 0x89504E470D0A1A0A)
        {
            throw new InvalidDataException($"{path} is not a PNG.");
        }

        int width = 0;
        int height = 0;
        int colourType = 0;
        int[] palette = [];
        using MemoryStream compressed = new();
        int offset = 8;
        while (offset + 8 <= file.Length)
        {
            int length = BinaryPrimitives.ReadInt32BigEndian(file.AsSpan(offset));
            string type = System.Text.Encoding.ASCII.GetString(file, offset + 4, 4);
            ReadOnlySpan<byte> data = file.AsSpan(offset + 8, length);
            switch (type)
            {
                case "IHDR":
                    width = BinaryPrimitives.ReadInt32BigEndian(data);
                    height = BinaryPrimitives.ReadInt32BigEndian(data[4..]);
                    colourType = data[9];
                    if (data[8] != 8 || data[12] != 0)
                    {
                        throw new InvalidDataException($"{path}: only 8-bit, non-interlaced images are read.");
                    }

                    break;
                case "PLTE":
                    palette = new int[length / 3];
                    for (int entry = 0; entry < palette.Length; entry++)
                    {
                        palette[entry] = (data[entry * 3] << 16) | (data[(entry * 3) + 1] << 8) | data[(entry * 3) + 2];
                    }

                    break;
                case "IDAT":
                    compressed.Write(data);
                    break;
            }

            offset += length + 12;
        }

        int channels = colourType switch
        {
            0 => 1,
            2 => 3,
            3 => 1,
            4 => 2,
            6 => 4,
            _ => throw new InvalidDataException($"{path}: colour type {colourType} is not read.")
        };

        compressed.Position = 0;
        using ZLibStream inflate = new(compressed, CompressionMode.Decompress);
        if (width <= 0 || height <= 0 || (long)width * height > 1 << 24)
        {
            throw new InvalidDataException($"{path}: a size of {width} × {height} is not read.");
        }

        int stride = width * channels;
        byte[] previous = new byte[stride];
        byte[] row = new byte[stride];

        int[] pixels = new int[width * height];
        for (int y = 0; y < height; y++)
        {
            int filter = inflate.ReadByte();
            inflate.ReadExactly(row);
            Unfilter(filter, row, previous, channels);
            for (int x = 0; x < width; x++)
            {
                int at = x * channels;
                pixels[(y * width) + x] = colourType switch
                {
                    3 => palette[row[at]],
                    0 or 4 => row[at] * 0x010101,
                    _ => (row[at] << 16) | (row[at + 1] << 8) | row[at + 2]
                };
            }

            (previous, row) = (row, previous);
        }

        return new(width, height, pixels);
    }

    private static void Unfilter(int filter, byte[] row, byte[] previous, int channels)
    {
        for (int index = 0; index < row.Length; index++)
        {
            int left = index >= channels ? row[index - channels] : 0;
            int up = previous[index];
            int upLeft = index >= channels ? previous[index - channels] : 0;
            row[index] += filter switch
            {
                1 => (byte)left,
                2 => (byte)up,
                3 => (byte)((left + up) / 2),
                4 => Paeth(left, up, upLeft),
                0 => 0,
                _ => throw new InvalidDataException($"Filter type {filter} is not PNG's.")
            };
        }
    }

    private static byte Paeth(int left, int up, int upLeft)
    {
        int estimate = left + up - upLeft;
        int toLeft = Math.Abs(estimate - left);
        int toUp = Math.Abs(estimate - up);
        int toUpLeft = Math.Abs(estimate - upLeft);
        return (byte)(toLeft <= toUp && toLeft <= toUpLeft ? left : toUp <= toUpLeft ? up : upLeft);
    }
}
