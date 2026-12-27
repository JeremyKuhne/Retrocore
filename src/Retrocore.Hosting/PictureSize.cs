// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Hosting;

/// <summary>
///  Reads how large a picture is from its first bytes, without drawing it: a small file can say that it is a picture
///  of more memory than there is.
/// </summary>
/// <remarks>
///  <para>
///   From the PNG specification (W3C, third edition) §11.2.1, the GIF89a specification §18, §20 and §24, and the JPEG
///   standard (ITU-T T.81) §B.1.1.3 and §B.2.2.
///  </para>
/// </remarks>
internal static class PictureSize
{
    /// <summary>
    ///  Reads the size of a PNG, GIF or JPEG picture.
    /// </summary>
    /// <param name="stream">The picture, at its start.</param>
    /// <returns>Its width and height in pixels, or null when it is none of these or does not say.</returns>
    internal static (int Width, int Height)? Read(Stream stream)
    {
        byte[] bytes = new byte[24];
        ReadOnlySpan<byte> start = bytes.AsSpan(0, stream.ReadAtLeast(bytes, bytes.Length, throwOnEndOfStream: false));
        if (start.StartsWith((ReadOnlySpan<byte>)[0x89, (byte)'P', (byte)'N', (byte)'G', 0x0D, 0x0A, 0x1A, 0x0A]))
        {
            return start.Length < 24 || !start[12..16].SequenceEqual("IHDR"u8)
                ? null
                : Size(BinaryPrimitives.ReadUInt32BigEndian(start[16..]), BinaryPrimitives.ReadUInt32BigEndian(start[20..]));
        }

        if (start.StartsWith("GIF87a"u8) || start.StartsWith("GIF89a"u8))
        {
            if (start.Length < 13) { return null; }
            stream.Position = 13 + ColorTable(start[10]);
            return Gif(stream) is { } image
                ? Size(
                    Math.Max(image.Width, BinaryPrimitives.ReadUInt16LittleEndian(start[6..])),
                    Math.Max(image.Height, BinaryPrimitives.ReadUInt16LittleEndian(start[8..])))
                : null;
        }

        if (!start.StartsWith((ReadOnlySpan<byte>)[0xFF, 0xD8, 0xFF])) { return null; }
        stream.Position = 2;
        return Jpeg(stream);
    }

    // The bytes of the color table that a GIF's packed fields say comes next.
    private static int ColorTable(byte packed) => (packed & 0x80) == 0 ? 0 : 3 << ((packed & 7) + 1);

    // Goes past the extensions to the first image, and gives how far it reaches from the corner of the screen. A reader
    // makes the screen larger for one that goes past it.
    private static (uint Width, uint Height)? Gif(Stream stream)
    {
        Span<byte> bytes = stackalloc byte[8];
        while (stream.ReadByte() is int introducer and (0x21 or 0x2C))
        {
            if (introducer == 0x2C)
            {
                return stream.ReadAtLeast(bytes, 8, throwOnEndOfStream: false) < 8
                    ? null
                    : ((uint)(BinaryPrimitives.ReadUInt16LittleEndian(bytes) + BinaryPrimitives.ReadUInt16LittleEndian(bytes[4..])),
                        (uint)(BinaryPrimitives.ReadUInt16LittleEndian(bytes[2..]) + BinaryPrimitives.ReadUInt16LittleEndian(bytes[6..])));
            }

            // Its label, then blocks until an empty one.
            stream.ReadByte();
            int length;
            while ((length = stream.ReadByte()) > 0) { stream.Position += length; }
            if (length < 0) { return null; }
        }

        return null;
    }

    // Goes from segment to segment to the one that starts the frame.
    private static (int Width, int Height)? Jpeg(Stream stream)
    {
        Span<byte> bytes = stackalloc byte[5];
        while (stream.ReadByte() == 0xFF)
        {
            int marker = stream.ReadByte();

            // Any number of FF bytes can come before a marker.
            while (marker == 0xFF) { marker = stream.ReadByte(); }

            // The scan or the end came before a frame did.
            if (marker is <= 0 or 0xD8 or 0xD9 or 0xDA) { return null; }

            // TEM and RST0 to RST7 are markers alone.
            if (marker is 0x01 or (>= 0xD0 and <= 0xD7)) { continue; }
            if (stream.ReadAtLeast(bytes[..2], 2, throwOnEndOfStream: false) < 2) { return null; }
            int length = BinaryPrimitives.ReadUInt16BigEndian(bytes);
            if (length < 2) { return null; }

            // SOF0 to SOF15, without DHT, JPG and DAC, which are among them.
            if (marker is >= 0xC0 and <= 0xCF and not (0xC4 or 0xC8 or 0xCC))
            {
                return length < 7 || stream.ReadAtLeast(bytes, 5, throwOnEndOfStream: false) < 5
                    ? null
                    : Size(BinaryPrimitives.ReadUInt16BigEndian(bytes[3..]), BinaryPrimitives.ReadUInt16BigEndian(bytes[1..]));
            }

            stream.Position += length - 2;
        }

        return null;
    }

    private static (int Width, int Height)? Size(uint width, uint height) =>
        width is 0 or > int.MaxValue || height is 0 or > int.MaxValue ? null : ((int)width, (int)height);
}
