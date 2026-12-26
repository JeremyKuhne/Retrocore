// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.IO.Compression;

namespace Retrocore.Machines.Devices.Documents;

/// <summary>
///  Writes a printer's picture, or a screen's, as a PNG file, from the <i>PNG Specification</i>, third edition (W3C).
/// </summary>
internal static class PngImage
{
    private const int HeaderLength = 13;

    // The color types.
    private const byte Palette = 3;
    private const byte TrueColorWithAlpha = 6;

    /// <summary>
    ///  Writes a picture.
    /// </summary>
    /// <param name="dots">
    ///  Its rows from the top, eight pixels to a byte, the leftmost the highest bit, which is set for black.
    /// </param>
    /// <param name="width">Its width in pixels.</param>
    /// <param name="height">Its height in pixels.</param>
    /// <returns>The file.</returns>
    internal static byte[] Write(ReadOnlySpan<byte> dots, int width, int height) =>
        Write(dots, width, height, bits: 1, color: Palette, palette: [0xFF, 0xFF, 0xFF, 0, 0, 0]);

    /// <summary>
    ///  Writes a picture in the ribbon's colors.
    /// </summary>
    /// <param name="inks">
    ///  Its rows from the top, two pixels to a byte, the left one the high half: the <see cref="PrinterInk"/> there.
    /// </param>
    /// <param name="width">Its width in pixels.</param>
    /// <param name="height">Its height in pixels.</param>
    /// <returns>The file.</returns>
    internal static byte[] WriteInks(ReadOnlySpan<byte> inks, int width, int height) =>
        Write(inks, width, height, bits: 4, color: Palette, PrinterInks.Palette);

    /// <summary>
    ///  Writes a picture in any colors.
    /// </summary>
    /// <param name="pixels">Its rows from the top, a pixel's red, green, blue and alpha a byte each.</param>
    /// <param name="width">Its width in pixels.</param>
    /// <param name="height">Its height in pixels.</param>
    /// <returns>The file.</returns>
    internal static byte[] WriteColors(ReadOnlySpan<byte> pixels, int width, int height) =>
        Write(pixels, width, height, bits: 8, color: TrueColorWithAlpha, palette: []);

    private static byte[] Write(ReadOnlySpan<byte> pixels, int width, int height, int bits, byte color, ReadOnlySpan<byte> palette)
    {
        using MemoryStream file = new();
        file.Write([0x89, .. "PNG\r\n"u8, 0x1A, 0x0A]);

        Span<byte> header = stackalloc byte[HeaderLength];
        header.Clear();
        BinaryPrimitives.WriteInt32BigEndian(header, width);
        BinaryPrimitives.WriteInt32BigEndian(header[4..], height);
        header[8] = (byte)bits;
        header[9] = color;
        WriteChunk(file, "IHDR"u8, header);
        if (color == Palette)
        {
            // The palette's first color is the paper's, which is clear so that a picture doesn't hide characters under it.
            WriteChunk(file, "PLTE"u8, palette);
            WriteChunk(file, "tRNS"u8, [0]);
        }

        // Each row starts with its filter, none.
        int stride = ((width * bits * (color == Palette ? 1 : 4)) + 7) / 8;
        using MemoryStream data = new();
        using (ZLibStream deflater = new(data, CompressionLevel.Optimal, leaveOpen: true))
        {
            for (int row = 0; row < height; row++)
            {
                deflater.WriteByte(0);
                deflater.Write(pixels.Slice(row * stride, stride));
            }
        }

        WriteChunk(file, "IDAT"u8, data.ToArray());
        WriteChunk(file, "IEND"u8, []);
        return file.ToArray();
    }

    private static void WriteChunk(MemoryStream file, ReadOnlySpan<byte> type, ReadOnlySpan<byte> data)
    {
        Span<byte> number = stackalloc byte[4];
        BinaryPrimitives.WriteInt32BigEndian(number, data.Length);
        file.Write(number);
        file.Write(type);
        file.Write(data);
        BinaryPrimitives.WriteUInt32BigEndian(number, ~Check(Check(uint.MaxValue, type), data));
        file.Write(number);
    }

    // The specification's cyclic redundancy check, whose polynomial is $EDB88320.
    private static uint Check(uint check, ReadOnlySpan<byte> data)
    {
        foreach (byte value in data)
        {
            check ^= value;
            for (int bit = 0; bit < 8; bit++)
            {
                check = (check & 1) != 0 ? (check >> 1) ^ 0xEDB8_8320 : check >> 1;
            }
        }

        return check;
    }
}
