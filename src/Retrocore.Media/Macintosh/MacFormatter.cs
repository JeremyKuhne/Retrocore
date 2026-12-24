// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media.Macintosh;

/// <summary>
///  Makes empty volumes as the Macintosh's Disk Initialization Package does on a floppy disk.
/// </summary>
/// <remarks>
///  <para>
///   A 400K disk is MFS and the larger ones are HFS, as <em>Inside Macintosh</em>, Volume IV, has them. The sizes and
///   places of the tables are those that the package of the Systems 1.1 to 6.0.8 writes.
///  </para>
/// </remarks>
internal static class MacFormatter
{
    /// <summary>
    ///  The most characters in a volume's name.
    /// </summary>
    internal const int LongestName = 27;

    private const int BlockSize = 512;
    private const int InformationStart = 2 * BlockSize;
    private const int FlatKilobytes = 400;

    /// <summary>
    ///  Says why a volume cannot have a name.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <returns>Why not, or null when it can.</returns>
    internal static string? NameProblem(string name) =>
        name.Length is 0 or > LongestName || name.Any(character => character is < ' ' or ':' or '/' or '\x7F') || MacText.Write(name) is null
            ? $"'{name}' does not name a new Macintosh disk: its name is 1 to {LongestName} of the Macintosh's characters, none a colon or a slash."
            : null;

    /// <summary>
    ///  Makes a disk with an empty volume.
    /// </summary>
    /// <param name="name">Its name, in which <see cref="NameProblem"/> sees nothing wrong.</param>
    /// <param name="kilobytes">400 for MFS, or 800 or 1440 for HFS.</param>
    /// <param name="clock">The clock that dates it, or null for the computer's.</param>
    /// <returns>The disk's blocks.</returns>
    internal static byte[] Floppy(string name, int kilobytes, TimeProvider? clock = null)
    {
        byte[] codes = MacText.Write(name) ?? throw new ArgumentException(NameProblem(name), nameof(name));
        uint now = MacText.WriteTime((clock ?? TimeProvider.System).GetLocalNow().DateTime);
        byte[] disk = new byte[kilobytes * 1024];
        Span<byte> information = disk.AsSpan(InformationStart, BlockSize);
        BinaryPrimitives.WriteUInt32BigEndian(information[2..], now);
        BinaryPrimitives.WriteUInt32BigEndian(information[6..], now);
        information[36] = (byte)codes.Length;
        codes.CopyTo(information[37..]);
        bool isFlat = kilobytes == FlatKilobytes;
        if (isFlat) { Flat(information); } else { Hierarchical(disk, codes, now); }

        // The information's copy is in the last block but one.
        information.CopyTo(disk.AsSpan(disk.Length - (2 * BlockSize)));

        // The volume was put away, not left when the power went.
        if (!isFlat) { information[10] = 1; }
        return disk;
    }

    // The directory's 12 blocks are after the information and the map of blocks, and all 391 blocks of 1K are free.
    private static void Flat(Span<byte> information)
    {
        const int Blocks = 391;
        const int Size = 1024;
        BinaryPrimitives.WriteUInt16BigEndian(information, 0xD2D7);
        BinaryPrimitives.WriteUInt16BigEndian(information[14..], 4);
        BinaryPrimitives.WriteUInt16BigEndian(information[16..], 12);
        BinaryPrimitives.WriteUInt16BigEndian(information[18..], Blocks);
        BinaryPrimitives.WriteInt32BigEndian(information[20..], Size);
        BinaryPrimitives.WriteInt32BigEndian(information[24..], 8 * Size);
        BinaryPrimitives.WriteUInt16BigEndian(information[28..], 16);
        BinaryPrimitives.WriteInt32BigEndian(information[30..], 1);
        BinaryPrimitives.WriteUInt16BigEndian(information[34..], Blocks);
    }

    // The two trees are first among the blocks, each of a 128th of the disk.
    private static void Hierarchical(byte[] disk, byte[] name, uint now)
    {
        const int First = 4;
        const int BlocksAfter = 2;
        int blocks = (disk.Length / BlockSize) - First - BlocksAfter;
        int treeBlocks = blocks / 128;
        int treeSize = treeBlocks * BlockSize;
        Span<byte> information = disk.AsSpan(InformationStart, BlockSize);
        BinaryPrimitives.WriteUInt16BigEndian(information, 0x4244);
        BinaryPrimitives.WriteUInt16BigEndian(information[14..], 3);
        BinaryPrimitives.WriteUInt16BigEndian(information[18..], (ushort)blocks);
        BinaryPrimitives.WriteInt32BigEndian(information[20..], BlockSize);
        BinaryPrimitives.WriteInt32BigEndian(information[24..], 4 * BlockSize);
        BinaryPrimitives.WriteUInt16BigEndian(information[28..], First);
        BinaryPrimitives.WriteInt32BigEndian(information[30..], 16);
        BinaryPrimitives.WriteUInt16BigEndian(information[34..], (ushort)(blocks - (2 * treeBlocks)));
        BinaryPrimitives.WriteInt32BigEndian(information[70..], 2);
        BinaryPrimitives.WriteInt32BigEndian(information[74..], treeSize);
        BinaryPrimitives.WriteInt32BigEndian(information[78..], treeSize);

        // Each tree's length and its first run.
        BinaryPrimitives.WriteInt32BigEndian(information[130..], treeSize);
        BinaryPrimitives.WriteUInt16BigEndian(information[136..], (ushort)treeBlocks);
        BinaryPrimitives.WriteInt32BigEndian(information[146..], treeSize);
        BinaryPrimitives.WriteUInt16BigEndian(information[150..], (ushort)treeBlocks);
        BinaryPrimitives.WriteUInt16BigEndian(information[152..], (ushort)treeBlocks);
        for (int block = 0; block < 2 * treeBlocks; block++)
        {
            disk[(3 * BlockSize) + (block / 8)] |= (byte)(0x80 >> (block % 8));
        }

        EmptyTree(disk.AsSpan(First * BlockSize, treeSize), longestKey: 7);

        // The catalog has one leaf, its root, with the root directory and its thread.
        Span<byte> catalog = disk.AsSpan((First + treeBlocks) * BlockSize, treeSize);
        EmptyTree(catalog, longestKey: 37);
        BinaryPrimitives.WriteUInt16BigEndian(catalog[14..], 1);
        BinaryPrimitives.WriteInt32BigEndian(catalog[16..], 1);
        BinaryPrimitives.WriteInt32BigEndian(catalog[20..], 2);
        BinaryPrimitives.WriteInt32BigEndian(catalog[24..], 1);
        BinaryPrimitives.WriteInt32BigEndian(catalog[28..], 1);
        BinaryPrimitives.WriteInt32BigEndian(catalog[40..], treeBlocks - 2);
        catalog[HeaderMap] = 0xC0;

        Span<byte> leaf = catalog.Slice(BlockSize, BlockSize);
        leaf[8] = 0xFF;
        leaf[9] = 1;
        leaf[11] = 2;

        // The directory's key is its parent, 1, and its name, its length made odd so that the record is at an even place.
        // The record has its number, 2, and its dates.
        const int Directory = 14;
        int key = (6 + name.Length) | 1;
        int record = Directory + 1 + key;
        leaf[Directory] = (byte)key;
        BinaryPrimitives.WriteInt32BigEndian(leaf[(Directory + 2)..], 1);
        leaf[Directory + 6] = (byte)name.Length;
        name.CopyTo(leaf[(Directory + 7)..]);
        leaf[record] = 1;
        BinaryPrimitives.WriteInt32BigEndian(leaf[(record + 6)..], 2);
        BinaryPrimitives.WriteUInt32BigEndian(leaf[(record + 10)..], now);
        BinaryPrimitives.WriteUInt32BigEndian(leaf[(record + 14)..], now);

        // The thread's key is the directory's number, and its record the directory's parent and name.
        int thread = record + 70;
        leaf[thread] = 7;
        BinaryPrimitives.WriteInt32BigEndian(leaf[(thread + 2)..], 2);
        leaf[thread + 8] = 3;
        BinaryPrimitives.WriteInt32BigEndian(leaf[(thread + 18)..], 1);
        leaf[thread + 22] = (byte)name.Length;
        name.CopyTo(leaf[(thread + 23)..]);
        BinaryPrimitives.WriteUInt16BigEndian(leaf[510..], Directory);
        BinaryPrimitives.WriteUInt16BigEndian(leaf[508..], (ushort)thread);
        BinaryPrimitives.WriteUInt16BigEndian(leaf[506..], (ushort)(thread + 8 + 46));
    }

    private const int HeaderMap = 0xF8;

    // A tree with only its header: how many nodes it has and which are taken, itself alone.
    private static void EmptyTree(Span<byte> tree, int longestKey)
    {
        int nodes = tree.Length / BlockSize;
        tree[8] = 1;
        tree[11] = 3;
        BinaryPrimitives.WriteUInt16BigEndian(tree[32..], BlockSize);
        BinaryPrimitives.WriteUInt16BigEndian(tree[34..], (ushort)longestKey);
        BinaryPrimitives.WriteInt32BigEndian(tree[36..], nodes);
        BinaryPrimitives.WriteInt32BigEndian(tree[40..], nodes - 1);
        tree[HeaderMap] = 0x80;
        ((ReadOnlySpan<byte>)[0x01, 0xF8, 0x00, 0xF8, 0x00, 0x78, 0x00, 0x0E]).CopyTo(tree[(BlockSize - 8)..]);
    }
}
