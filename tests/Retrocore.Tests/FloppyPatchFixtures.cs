// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Tests;

/// <summary>
///  Independently authored raw JV3 and DMK images for the shared sector patchers.
/// </summary>
internal static class FloppyPatchFixtures
{
    /// <summary>
    ///  The bytes in a JV3 sector table, including its write-protect byte.
    /// </summary>
    internal const int Jv3TableSize = (2901 * 3) + 1;

    /// <summary>
    ///  Builds a JV3 table with sized free-entry holes, mixed sector sizes and a trailer larger than a table.
    /// </summary>
    /// <returns>The image, its two data offsets and the trailer offset.</returns>
    internal static (byte[] Image, int First, int Second, int Trailer) Jv3Sparse()
    {
        int first = Jv3TableSize + 256;
        int second = first + 128 + 128;
        int trailer = second + 256;
        byte[] image = new byte[trailer + Jv3TableSize];
        image.AsSpan(0, Jv3TableSize).Fill(0xFF);
        image[Jv3TableSize - 1] = 0xFF;
        image[3] = 0;
        image[4] = 1;
        image[5] = 0x81;
        image[8] = 0xFE;
        image[9] = 0;
        image[10] = 2;
        image[11] = 0x80;
        image[13] = 0xA5;
        image[14] = 0x5A;
        image.AsSpan(Jv3TableSize, 256).Fill(0xCC);
        for (int index = 0; index < 128; index++) { image[first + index] = (byte)index; }
        image.AsSpan(first + 128, 128).Fill(0xDD);
        for (int index = 0; index < 256; index++) { image[second + index] = (byte)(index * 3); }
        image.AsSpan(trailer).Fill(0xAA);
        return (image, first, second, trailer);
    }

    /// <summary>
    ///  Builds a JV3 table with all slots accounted for, followed by a second table and a short trailer.
    /// </summary>
    /// <param name="hole">Whether one first-table slot is free but still has its data block.</param>
    /// <returns>The image and the second table's data offset.</returns>
    internal static (byte[] Image, int SecondData) Jv3Continuation(bool hole = false)
    {
        int second = Jv3TableSize + (2901 * 128);
        byte[] image = new byte[second + Jv3TableSize + 128 + 3];
        image.AsSpan(0, Jv3TableSize).Fill(0xFF);
        image[Jv3TableSize - 1] = 0xFF;
        for (int index = 0; index < 2901; index++)
        {
            image[index * 3] = (byte)(index / 64);
            image[(index * 3) + 1] = (byte)(index % 64);
            image[(index * 3) + 2] = 0x81;
            image.AsSpan(Jv3TableSize + (index * 128), 128).Fill((byte)index);
        }

        if (hole)
        {
            image.AsSpan(1000 * 3, 3).Fill(0xFF);
            image[(1000 * 3) + 2] = 0xFE;
            image.AsSpan(Jv3TableSize + (1000 * 128), 128).Fill(0xCC);
        }

        image.AsSpan(second, Jv3TableSize).Fill(0xFF);
        image[second + Jv3TableSize - 1] = 0xFF;
        image[second] = 100;
        image[second + 1] = 0;
        image[second + 2] = 0x81;
        image.AsSpan(second + Jv3TableSize, 128).Fill(0x42);
        image.AsSpan(image.Length - 3).Fill(0xA5);
        return (image, second + Jv3TableSize);
    }

    /// <summary>
    ///  Builds a JV3 table with a free entry of a given size before a live sector.
    /// </summary>
    /// <param name="flags">The free entry's flags.</param>
    /// <param name="size">The free entry's data size.</param>
    /// <returns>The image and the live sector's data offset.</returns>
    internal static (byte[] Image, int Data) Jv3FreeSize(byte flags, int size)
    {
        byte[] image = new byte[Jv3TableSize + size + 128];
        image.AsSpan(0, Jv3TableSize).Fill(0xFF);
        image[2] = flags;
        image[3] = 0;
        image[4] = 1;
        image[5] = 0x81;
        image.AsSpan(Jv3TableSize, size).Fill(0xCC);
        image.AsSpan(Jv3TableSize + size, 128).Fill(0x42);
        return (image, Jv3TableSize + size);
    }

    /// <summary>
    ///  Builds a JV3 table with two entries naming the same sector.
    /// </summary>
    /// <returns>The image.</returns>
    internal static byte[] Jv3Duplicate()
    {
        byte[] image = new byte[Jv3TableSize + 256];
        image.AsSpan(0, Jv3TableSize).Fill(0xFF);
        image[Jv3TableSize - 1] = 0xFF;
        image[0] = image[3] = 0;
        image[1] = image[4] = 1;
        image[2] = image[5] = 0x81;
        image.AsSpan(Jv3TableSize, 128).Fill(0x11);
        image.AsSpan(Jv3TableSize + 128, 128).Fill(0x22);
        return image;
    }

    /// <summary>
    ///  Builds a raw single-sided double-density DMK track with a sector and optional duplicate or truncated CRC.
    /// </summary>
    /// <param name="truncatedCrc">Whether the second CRC byte is outside the track.</param>
    /// <param name="duplicate">Whether a second field names the same sector.</param>
    /// <returns>The image and the first field's data and CRC offsets.</returns>
    internal static (byte[] Image, int Data, int Crc) Dmk(bool truncatedCrc = false, bool duplicate = false)
    {
        const int Header = 16;
        const int Id = 128;
        const int Mark = 140;
        int length = truncatedCrc ? 398 : duplicate ? 800 : 512;
        byte[] image = new byte[Header + length + 3];
        image[0] = 0;
        image[1] = 1;
        image[2] = (byte)length;
        image[3] = (byte)(length >> 8);
        image[4] = 0x10;
        Span<byte> track = image.AsSpan(Header, length);
        track.Fill(0x4E);
        track[0] = 0x80;
        track[1] = 0x80;
        Field(track, Id, Mark, 1, 0x11);
        track[137] = 0xA5;
        if (duplicate)
        {
            track[2] = 0x90;
            track[3] = 0x81;
            Field(track, 400, 412, 1, 0x22);
        }

        image.AsSpan(Header + length).Fill(0xA5);
        return (image, Header + Mark + 1, Header + Mark + 1 + 256);
    }

    /// <summary>
    ///  Computes the DMK CRC independently of the codec.
    /// </summary>
    /// <param name="mark">The data address mark.</param>
    /// <param name="data">The sector data.</param>
    /// <returns>The CRC.</returns>
    internal static ushort DmkCrc(byte mark, ReadOnlySpan<byte> data)
    {
        ushort crc = 0xFFFF;
        foreach (byte value in (ReadOnlySpan<byte>)[0xA1, 0xA1, 0xA1, mark])
        {
            crc = Crc(crc, value);
        }

        foreach (byte value in data) { crc = Crc(crc, value); }
        return crc;
    }

    private static void Field(Span<byte> track, int id, int mark, byte sector, byte fill)
    {
        track[id] = 0xFE;
        track[id + 1] = 0;
        track[id + 2] = 0;
        track[id + 3] = sector;
        track[id + 4] = 1;
        track[id + 5] = 0;
        track[id + 6] = 0;
        track[mark] = 0xFB;
        track.Slice(mark + 1, 256).Fill(fill);
        ushort crc = DmkCrc(0xFB, track.Slice(mark + 1, 256));
        if (mark + 257 < track.Length) { track[mark + 257] = (byte)(crc >> 8); }
        if (mark + 258 < track.Length) { track[mark + 258] = (byte)crc; }
    }

    private static ushort Crc(ushort crc, byte value)
    {
        crc ^= (ushort)(value << 8);
        for (int bit = 0; bit < 8; bit++)
        {
            crc = (crc & 0x8000) != 0 ? (ushort)((crc << 1) ^ 0x1021) : (ushort)(crc << 1);
        }

        return crc;
    }
}
