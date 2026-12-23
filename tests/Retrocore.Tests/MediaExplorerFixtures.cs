// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text;
using Retrocore.Media;
using Retrocore.Media.Floppy;
using Retrocore.Media.Tpdd;
using Retrocore.Media.Trs80;

namespace Retrocore.Tests;

/// <summary>
///  Independently authored filesystem images shared by media explorer regressions.
/// </summary>
internal static class MediaExplorerFixtures
{
    /// <summary>
    ///  Builds a D64 with two sequential files and optional good error codes.
    /// </summary>
    /// <param name="errors">Whether to append an error table.</param>
    /// <returns>The image.</returns>
    internal static byte[] D64(bool errors)
    {
        byte[] image = new byte[174848 + (errors ? 683 : 0)];
        Span<byte> header = D64Sector(image, 18, 0);
        header[0] = 18;
        header[1] = 1;
        header[2] = (byte)'A';
        header[0xAB] = 0x5A;
        for (int track = 1; track <= 35; track++)
        {
            int sectors = track <= 17 ? 21 : track <= 24 ? 19 : track <= 30 ? 18 : 17;
            int bits = (1 << sectors) - 1;
            header[track * 4] = (byte)sectors;
            header[(track * 4) + 1] = (byte)bits;
            header[(track * 4) + 2] = (byte)(bits >> 8);
            header[(track * 4) + 3] = (byte)(bits >> 16);
        }

        header.Slice(0x90, 16).Fill(0xA0);
        "VECTOR"u8.CopyTo(header[0x90..]);
        "ID"u8.CopyTo(header[0xA2..]);
        header[0xA5] = (byte)'2';
        header[0xA6] = (byte)'A';
        D64Free(header, 18, 0);
        D64Free(header, 18, 1);
        D64Free(header, 17, 0);
        D64Free(header, 17, 1);
        Span<byte> directory = D64Sector(image, 18, 1);
        directory[1] = 0xFF;
        D64Entry(directory, 0, "OLD", 0);
        D64Entry(directory, 1, "KEEP", 1);
        D64Sector(image, 17, 0)[1] = 4;
        "OLD"u8.CopyTo(D64Sector(image, 17, 0)[2..]);
        D64Sector(image, 17, 1)[1] = 5;
        "KEEP"u8.CopyTo(D64Sector(image, 17, 1)[2..]);
        D64Sector(image, 1, 0)[42] = 0xA5;
        if (errors) { for (int index = 0; index < 683; index++) { image[174848 + index] = (byte)(index % 2); } }
        return image;
    }

    /// <summary>
    ///  Gets a D64 sector from a raw image.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <param name="track">The track.</param>
    /// <param name="sector">The sector.</param>
    /// <returns>The sector.</returns>
    internal static Span<byte> D64Sector(byte[] image, int track, int sector)
    {
        int first = 0;
        for (int at = 1; at < track; at++) { first += at <= 17 ? 21 : at <= 24 ? 19 : at <= 30 ? 18 : 17; }
        return image.AsSpan((first + sector) * 256, 256);
    }

    /// <summary>
    ///  Writes a D64 directory entry.
    /// </summary>
    /// <param name="directory">The directory sector.</param>
    /// <param name="index">The entry index.</param>
    /// <param name="name">The file name.</param>
    /// <param name="sector">The first sector on track 17.</param>
    internal static void D64Entry(Span<byte> directory, int index, string name, int sector)
    {
        Span<byte> entry = directory.Slice(index * 32, 32);
        entry[2] = 0x81;
        entry[3] = 17;
        entry[4] = (byte)sector;
        entry.Slice(5, 16).Fill(0xA0);
        Encoding.ASCII.GetBytes(name, entry[5..]);
        entry[0x1E] = 1;
    }

    /// <summary>
    ///  Builds an ATR with a DOS 2 VTOC and one file.
    /// </summary>
    /// <param name="sectors">The sector count.</param>
    /// <returns>The image.</returns>
    internal static byte[] Atr(int sectors)
    {
        byte[] image = new byte[16 + (sectors * 128) + 3];
        image[0] = 0x96;
        image[1] = 2;
        BinaryPrimitives.WriteUInt16LittleEndian(image.AsSpan(2), (ushort)((sectors * 128) / 16));
        BinaryPrimitives.WriteUInt16LittleEndian(image.AsSpan(4), 128);
        image[7] = 0x5A;
        image[14] = 0xA5;
        image[15] = 0xA0;
        image.AsSpan(image.Length - 3).Fill(0xBB);
        Span<byte> vtoc = AtrSector(image, 360);
        vtoc[0] = 2;
        vtoc[1] = 0xC3;
        vtoc[2] = 2;
        vtoc[3] = 0xC2;
        vtoc[4] = 2;
        for (int sector = 4; sector < 720; sector++)
        {
            if (sector is >= 360 and <= 368) { continue; }
            vtoc[10 + (sector / 8)] |= (byte)(0x80 >> (sector % 8));
        }

        vtoc[10] &= 0xF7;
        Span<byte> entry = AtrSector(image, 361);
        entry[0] = 0x42;
        entry[1] = 1;
        entry[3] = 4;
        "OLD     DAT"u8.CopyTo(entry[5..]);
        Span<byte> data = AtrSector(image, 4);
        "OLD"u8.CopyTo(data);
        data[127] = 3;
        AtrSector(image, 7)[42] = 0xA5;
        if (sectors > 720)
        {
            Span<byte> extended = AtrSector(image, 1024);
            extended.Slice(84, 38).Fill(0xFF);
            extended[122] = 0x30;
            extended[123] = 1;
        }

        return image;
    }

    /// <summary>
    ///  Gets a 128-byte ATR sector.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <param name="sector">The sector.</param>
    /// <returns>The sector.</returns>
    internal static Span<byte> AtrSector(byte[] image, int sector) => image.AsSpan(16 + ((sector - 1) * 128), 128);

    /// <summary>
    ///  Builds a Portable Disk Drive's disk, which is only read, with one file.
    /// </summary>
    /// <returns>The image.</returns>
    internal static byte[] Portable()
    {
        TpddDisk disk = TpddDisk.Create(TpddModel.Tpdd1);
        TpddDirectory directory = new(disk);
        directory.Format();
        directory.Create(bank: 0, TpddNames.FromText("NOTE  .DO"), (byte)'F');
        directory.Append(new byte[2000]);
        directory.EndWrite();
        return disk.Snapshot().Image.ToArray();
    }

    /// <summary>
    ///  Builds a trimmed SSD with one DFS file.
    /// </summary>
    /// <returns>The image.</returns>
    internal static byte[] Ssd()
    {
        byte[] image = new byte[3 * 2560];
        "TEST"u8.CopyTo(image);
        image[256 + 6] = 1;
        image[256 + 7] = 0x90;
        image[256 + 5] = 8;
        "OLD    "u8.CopyTo(image.AsSpan(8));
        image[15] = (byte)'$';
        image[264] = 0;
        image[265] = 0x19;
        image[266] = 0x23;
        image[267] = 0x80;
        image[268] = 3;
        image[271] = 2;
        "OLD"u8.CopyTo(image.AsSpan(2 * 256));
        image[7000] = 0xA5;
        return image;
    }

    /// <summary>
    ///  Builds an LDOS-compatible physical disk in JV3 or DMK.
    /// </summary>
    /// <param name="format">The format.</param>
    /// <returns>The image and its trailer offset.</returns>
    internal static (byte[] Image, int Trailer) Trs(string format)
    {
        FloppyDisk disk = new();
        for (int cylinder = 0; cylinder < 40; cylinder++)
        {
            for (int sector = 0; sector < 18; sector++)
            {
                byte[] data = new byte[256];
                if (cylinder == 0 && sector == 0) { data[2] = 17; }
                if (cylinder == 17 && sector == 0)
                {
                    data.AsSpan(0, 40).Fill(0xF8);
                    data[0] = 0xFB;
                    data[17] = 0xFF;
                    data[0xCC] = 5;
                    data[0xCD] = 0x42;
                }

                if (cylinder == 17 && sector == 1) { data[8] = Hash("OLD     CMD"); }
                if (cylinder == 17 && sector == 10)
                {
                    data[0] = 0x10;
                    data[3] = 3;
                    "OLD     CMD"u8.CopyTo(data.AsSpan(5));
                    data[16] = data[18] = 0x96;
                    data[17] = data[19] = 0x42;
                    data[20] = 1;
                    data.AsSpan(22, 10).Fill(0xFF);
                    data[22] = 0;
                    data[23] = 0x20;
                }

                if (cylinder == 0 && sector == 6) { "OLD"u8.CopyTo(data); }
                disk.Add(cylinder, 0, new((byte)cylinder, 0, (byte)sector, data, doubleDensity: true, cylinder == 17 ? (byte)0xF8 : (byte)0xFB));
            }
        }

        byte[] image = format == "JV3" ? Jv3Format.Write(disk) : DmkFormat.Write(disk);
        if (format == "JV3")
        {
            image[(720 * 3) + 1] = 0xA5;
            image[(720 * 3) + 2] = 0x5A;
        }
        else
        {
            image.AsSpan(5, 11).Fill(0xA5);
        }

        int trailer = image.Length;
        return ([.. image, 0xAA, 0xBB, 0xCC], trailer);
    }

    /// <summary>
    ///  Builds a ProDOS volume with a root file and a subdirectory file.
    /// </summary>
    /// <param name="blocks">The physical block count.</param>
    /// <returns>The image.</returns>
    internal static byte[] ProDos(int blocks)
    {
        byte[] image = new byte[blocks * 512];
        int directoryBlock = 6 + ((blocks + 4095) / 4096);
        int childBlock = directoryBlock + 1;
        int oldBlock = directoryBlock + 2;
        for (int block = 2; block <= 5; block++)
        {
            Word(Block(image, block), 0, block == 2 ? 0 : block - 1);
            Word(Block(image, block), 2, block == 5 ? 0 : block + 1);
        }

        Span<byte> root = Block(image, 2);
        root[4] = 0xF4;
        "WORK"u8.CopyTo(root[5..]);
        root[0x23] = 0x27;
        root[0x24] = 0x0D;
        Word(root, 0x25, 2);
        Word(root, 0x27, 6);
        Word(root, 0x29, blocks);
        Entry(root.Slice(4 + 0x27, 0x27), "DIR", 13, directoryBlock, 1, 0, 15, 0, 0xE3);
        Entry(root.Slice(4 + (2 * 0x27), 0x27), "OLD", 1, oldBlock, 1, 3, 6, 0x2000, 0xE3);
        Span<byte> directory = Block(image, directoryBlock);
        directory[4] = 0xE3;
        "DIR"u8.CopyTo(directory[5..]);
        directory[0x23] = 0x27;
        directory[0x24] = 0x0D;
        Word(directory, 0x25, 1);
        Word(directory, 0x27, 2);
        Word(directory, 0x29, 1);
        Entry(directory.Slice(4 + 0x27, 0x27), "CHILD", 1, childBlock, 1, 5, 4, 0, 0xE3);
        Word(directory, 4 + 0x27 + 0x25, directoryBlock);
        "CHILD"u8.CopyTo(Block(image, childBlock));
        "OLD"u8.CopyTo(Block(image, oldBlock));
        Block(image, oldBlock + 11)[0] = 0xA5;
        Block(image, 6).Fill(0xFF);
        for (int block = 0; block <= oldBlock; block++) { Mark(image, block, free: false); }
        return image;
    }

    /// <summary>
    ///  Writes a ProDOS directory entry.
    /// </summary>
    /// <param name="entry">The entry span.</param>
    /// <param name="name">The name.</param>
    /// <param name="storage">The storage type.</param>
    /// <param name="key">The key block.</param>
    /// <param name="blocks">The blocks used.</param>
    /// <param name="length">The EOF.</param>
    /// <param name="type">The file type.</param>
    /// <param name="aux">The auxiliary type.</param>
    /// <param name="access">The access bits.</param>
    internal static void Entry(Span<byte> entry, string name, int storage, int key, int blocks, int length, int type, int aux, byte access)
    {
        entry[0] = (byte)((storage << 4) | name.Length);
        Encoding.ASCII.GetBytes(name, entry[1..]);
        entry[0x10] = (byte)type;
        Word(entry, 0x11, key);
        Word(entry, 0x13, blocks);
        entry[0x15] = (byte)length;
        entry[0x16] = (byte)(length >> 8);
        entry[0x17] = (byte)(length >> 16);
        entry[0x1E] = access;
        Word(entry, 0x1F, aux);
        Word(entry, 0x25, 2);
    }

    /// <summary>
    ///  Wraps ProDOS blocks in a 2MG with opaque metadata.
    /// </summary>
    /// <param name="blocks">The blocks.</param>
    /// <returns>The wrapped image.</returns>
    internal static byte[] Wrapped(byte[] blocks)
    {
        byte[] image = TwoImgContainer.Create((uint)(blocks.Length / 512)).Wrap(blocks, locked: false);
        image[32] = 0xA5;
        image[33] = 0x5A;
        image[18] = 0xA5;
        BinaryPrimitives.WriteUInt32LittleEndian(image.AsSpan(36), 4);
        BinaryPrimitives.WriteUInt32LittleEndian(image.AsSpan(40), (uint)image.Length);
        return [.. image, .. "META"u8];
    }

    /// <summary>
    ///  Gets a ProDOS block span.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <param name="block">The block.</param>
    /// <returns>The block.</returns>
    internal static Span<byte> Block(byte[] image, int block) => image.AsSpan(block * 512, 512);

    /// <summary>
    ///  Writes a little-endian word.
    /// </summary>
    /// <param name="data">The data.</param>
    /// <param name="offset">The offset.</param>
    /// <param name="value">The value.</param>
    internal static void Word(Span<byte> data, int offset, int value)
    {
        data[offset] = (byte)value;
        data[offset + 1] = (byte)(value >> 8);
    }

    /// <summary>
    ///  Writes a ProDOS index pointer.
    /// </summary>
    /// <param name="index">The index block.</param>
    /// <param name="at">The entry index.</param>
    /// <param name="block">The block.</param>
    internal static void Point(Span<byte> index, int at, int block)
    {
        index[at] = (byte)block;
        index[256 + at] = (byte)(block >> 8);
    }

    /// <summary>
    ///  Changes a ProDOS bitmap bit.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <param name="block">The block.</param>
    /// <param name="free">Whether it is free.</param>
    internal static void Mark(byte[] image, int block, bool free)
    {
        int mask = 0x80 >> (block % 8);
        if (free) { Block(image, 6)[block / 8] |= (byte)mask; }
        else { Block(image, 6)[block / 8] &= (byte)~mask; }
    }

    private static void D64Free(Span<byte> header, int track, int sector)
    {
        header[(track * 4) + 1 + (sector / 8)] &= (byte)~(1 << (sector % 8));
        header[track * 4]--;
    }

    private static byte Hash(string name)
    {
        byte hash = 0;
        foreach (byte value in Encoding.ASCII.GetBytes(name))
        {
            hash ^= value;
            hash = (byte)((hash << 1) | (hash >> 7));
        }

        return hash == 0 ? (byte)1 : hash;
    }
}
