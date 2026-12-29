// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text;

namespace Retrocore.Tests;

/// <summary>
///  Makes ShrinkIt archives for tests, by the file type note for NuFX and what real archives showed of it.
/// </summary>
internal static class ShrinkItTestArchive
{
    private const int Stored = 0;
    private const int Lzw1 = 2;
    private const int Lzw2 = 3;

    /// <summary>
    ///  Makes a record of a disk.
    /// </summary>
    /// <param name="name">Its name.</param>
    /// <param name="disk">Its blocks.</param>
    /// <param name="format">Its compression.</param>
    /// <param name="version">The record's version.</param>
    /// <returns>The record.</returns>
    internal static byte[] Disk(string name, byte[] disk, int format, int version) =>
        Item(name, [new(2, 1, format, Pack(disk, format), 0, version == 3 ? Crc(0xFFFF, disk) : 0)], version, disk.Length / 512);

    /// <summary>
    ///  Makes a record of a file, changed on June 29, 1988, at 15:07.
    /// </summary>
    /// <param name="path">Its path.</param>
    /// <param name="data">Its data fork, or null for none.</param>
    /// <param name="type">Its type.</param>
    /// <param name="aux">Its auxiliary type.</param>
    /// <param name="resources">Its resource fork, or null for none.</param>
    /// <param name="separator">The byte that the record says is between the parts of its path.</param>
    /// <param name="access">Its access bits.</param>
    /// <returns>The record.</returns>
    internal static byte[] Packed(
        string path,
        byte[]? data,
        int type = 4,
        int aux = 0,
        byte[]? resources = null,
        char separator = '/',
        int access = 0xE3)
    {
        List<ShrinkItTestThread> threads = [];
        if (data is not null)
        {
            threads.Add(new(2, 0, Lzw2, Pack(data, Lzw2), data.Length, Crc(0xFFFF, data)));
        }

        if (resources is not null)
        {
            threads.Add(new(2, 2, Stored, resources, resources.Length, Crc(0xFFFF, resources)));
        }

        return Item(path, threads, 3, change: header =>
        {
            header[16] = (byte)separator;
            header[18] = (byte)access;
            header[22] = (byte)type;
            BinaryPrimitives.WriteUInt16LittleEndian(header.AsSpan(26), (ushort)aux);
            ((byte[])[0, 7, 15, 88, 28, 5, 0, 4]).CopyTo(header, 40);
        });
    }

    /// <summary>
    ///  Makes an archive.
    /// </summary>
    /// <param name="records">Its records.</param>
    /// <param name="binaryII">Whether a Binary II header is before it.</param>
    /// <returns>The archive.</returns>
    internal static byte[] Archive(IReadOnlyList<byte[]> records, bool binaryII = false)
    {
        byte[] master = new byte[48];
        ((byte[])[0x4E, 0xF5, 0x46, 0xE9, 0x6C, 0xE5]).CopyTo(master, 0);
        BinaryPrimitives.WriteInt32LittleEndian(master.AsSpan(8), records.Count);
        BinaryPrimitives.WriteUInt16LittleEndian(master.AsSpan(28), 2);
        BinaryPrimitives.WriteInt32LittleEndian(master.AsSpan(38), 48 + records.Sum(record => record.Length));
        BinaryPrimitives.WriteUInt16LittleEndian(master.AsSpan(6), Crc(0, master.AsSpan(8)));
        byte[] header = binaryII ? new byte[128] : [];
        if (binaryII) { (header[0], header[1], header[2], header[18]) = (0x0A, 0x47, 0x4C, 0x02); }
        return [.. header, .. master, .. records.SelectMany(record => record)];
    }

    /// <summary>
    ///  Makes a record, whose name is in a thread from version 3, with more room than it needs.
    /// </summary>
    /// <param name="name">Its name.</param>
    /// <param name="threads">Its other threads.</param>
    /// <param name="version">The record's version.</param>
    /// <param name="blocks">How many blocks its disk has.</param>
    /// <param name="change">Changes its attributes before their checksum is made, or null.</param>
    /// <returns>The record.</returns>
    internal static byte[] Item(string name, IReadOnlyList<ShrinkItTestThread> threads, int version, int blocks = 0, Action<byte[]>? change = null)
    {
        byte[] letters = Encoding.ASCII.GetBytes(name);
        List<ShrinkItTestThread> all = [.. threads];
        if (version == 3 && name.Length != 0)
        {
            byte[] room = [.. letters, .. new byte[32 - letters.Length]];
            all.Insert(0, new(3, 0, 0, room, letters.Length));
        }

        byte[] inHeader = version == 3 ? [] : letters;
        byte[] header = new byte[58 + inHeader.Length + (all.Count * 16)];
        ((byte[])[0x4E, 0xF5, 0x46, 0xD8]).CopyTo(header, 0);
        Word(6, 58);
        Word(8, version);
        Word(10, all.Count);
        Word(26, blocks);
        Word(30, 512);
        Word(56, inHeader.Length);
        inHeader.CopyTo(header, 58);
        foreach ((int index, ShrinkItTestThread thread) in all.Index())
        {
            int at = 58 + inHeader.Length + (index * 16);
            Word(at, thread.Class);
            Word(at + 2, thread.Format);
            Word(at + 4, thread.Kind);
            Word(at + 6, thread.Crc);
            BinaryPrimitives.WriteInt32LittleEndian(header.AsSpan(at + 8), thread.Length);
            BinaryPrimitives.WriteInt32LittleEndian(header.AsSpan(at + 12), thread.Packed.Length);
        }

        change?.Invoke(header);
        Word(4, Crc(0, header.AsSpan(6)));
        return [.. header, .. all.SelectMany(thread => thread.Packed)];

        void Word(int at, int value) => BinaryPrimitives.WriteUInt16LittleEndian(header.AsSpan(at), (ushort)value);
    }

    // Packs bytes as ShrinkIt does: each 4,096 with runs when that is shorter, and then as codes when that is.
    private static byte[] Pack(byte[] bytes, int format)
    {
        if (format == Stored) { return bytes; }
        byte[] whole = [.. bytes, .. new byte[(4096 - (bytes.Length % 4096)) % 4096]];
        List<byte> packed = [];
        if (format == Lzw1)
        {
            ushort crc = Crc(0, whole);
            packed.AddRange([(byte)crc, (byte)(crc >> 8)]);
        }

        packed.AddRange([254, 0xDB]);
        ShrinkItTestPacker packer = new();
        for (int at = 0; at < whole.Length; at += 4096)
        {
            byte[] chunk = whole[at..(at + 4096)];
            byte[] runs = Runs(chunk);
            if (runs.Length < chunk.Length) { chunk = runs; }
            if (format == Lzw1) { packer.Clear(); }
            byte[] codes = packer.Pack(chunk, clears: format == Lzw2);
            bool isCoded = codes.Length < chunk.Length;
            int length = chunk.Length;
            if (format == Lzw1)
            {
                packed.AddRange([(byte)length, (byte)(length >> 8), (byte)(isCoded ? 1 : 0)]);
            }
            else
            {
                int word = length | (isCoded ? 0x8000 : 0);
                packed.AddRange([(byte)word, (byte)(word >> 8)]);
                if (isCoded) { packed.AddRange([(byte)(codes.Length + 4), (byte)((codes.Length + 4) >> 8)]); }
            }

            packed.AddRange(isCoded ? codes : chunk);
            if (!isCoded) { packer.Clear(); }
        }

        return [.. packed];
    }

    private static byte[] Runs(byte[] chunk)
    {
        List<byte> runs = [];
        for (int at = 0; at < chunk.Length;)
        {
            int count = 1;
            while (count < 256 && at + count < chunk.Length && chunk[at + count] == chunk[at]) { count++; }
            if (count > 3 || chunk[at] == 0xDB) { runs.AddRange([0xDB, chunk[at], (byte)(count - 1)]); }
            else { runs.AddRange(Enumerable.Repeat(chunk[at], count)); }
            at += count;
        }

        return [.. runs];
    }

    /// <summary>
    ///  Writes codes, the lowest bit first.
    /// </summary>
    /// <param name="codes">The codes.</param>
    /// <param name="width">How many bits each has.</param>
    /// <returns>Their bytes.</returns>
    internal static byte[] Codes(IReadOnlyList<int> codes, Func<int, int> width)
    {
        List<byte> bytes = [];
        ulong bits = 0;
        int held = 0;
        foreach ((int index, int code) in codes.Index())
        {
            bits |= (ulong)code << held;
            for (held += width(index); held >= 8; held -= 8)
            {
                bytes.Add((byte)bits);
                bits >>= 8;
            }
        }

        if (held > 0) { bytes.Add((byte)bits); }
        return [.. bytes];
    }

    private static ushort Crc(ushort crc, ReadOnlySpan<byte> bytes)
    {
        foreach (byte value in bytes)
        {
            crc ^= (ushort)(value << 8);
            for (int bit = 0; bit < 8; bit++) { crc = (ushort)((crc & 0x8000) != 0 ? (crc << 1) ^ 0x1021 : crc << 1); }
        }

        return crc;
    }
}
