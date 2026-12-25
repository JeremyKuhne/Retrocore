// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media.Macintosh;

/// <summary>
///  Makes empty volumes as the Macintosh's Disk Initialization Package does on a floppy disk or a hard disk's partition.
/// </summary>
/// <remarks>
///  <para>
///   A 400K disk is MFS and the larger ones are HFS, as <em>Inside Macintosh</em>, Volume IV, has them. The sizes and
///   places of the tables are those that the package of the Systems 1.1 to 6.0.8 writes.
///  </para>
///  <para>
///   A volume has at most 65,535 allocation blocks, so those of one over 32 MB are of more than one of the disk's. Its
///   two trees start with 1 MB at most, as their first nodes' maps have bits for no more, and they grow when they need
///   to.
///  </para>
/// </remarks>
internal static class MacFormatter
{
    /// <summary>
    ///  The most characters in a volume's name.
    /// </summary>
    internal const int LongestName = 27;

    /// <summary>
    ///  The fewest blocks that a volume is made with.
    /// </summary>
    internal const int LeastBlocks = 400;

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
    internal static byte[] Floppy(string name, int kilobytes, TimeProvider? clock = null) =>
        Make(name, kilobytes * 1024, isFlat: kilobytes == FlatKilobytes, clock);

    /// <summary>
    ///  Makes an empty HFS volume.
    /// </summary>
    /// <param name="name">Its name, in which <see cref="NameProblem"/> sees nothing wrong.</param>
    /// <param name="blocks">Its 512-byte blocks.</param>
    /// <param name="clock">The clock that dates it, or null for the computer's.</param>
    /// <returns>Its blocks.</returns>
    /// <exception cref="ArgumentException">It would be too small.</exception>
    internal static byte[] Volume(string name, int blocks, TimeProvider? clock = null) => blocks < LeastBlocks
        ? throw new ArgumentException($"An HFS volume has {LeastBlocks / 2}K or more.", nameof(blocks))
        : Make(name, blocks * BlockSize, isFlat: false, clock);

    private static byte[] Make(string name, int length, bool isFlat, TimeProvider? clock)
    {
        byte[] codes = MacText.Write(name) ?? throw new ArgumentException(NameProblem(name), nameof(name));
        uint now = MacText.WriteTime((clock ?? TimeProvider.System).GetLocalNow().DateTime);
        byte[] disk = new byte[length];
        Span<byte> information = disk.AsSpan(InformationStart, BlockSize);
        BinaryPrimitives.WriteUInt32BigEndian(information[2..], now);
        BinaryPrimitives.WriteUInt32BigEndian(information[6..], now);
        information[36] = (byte)codes.Length;
        codes.CopyTo(information[37..]);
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

    // The two trees are first among the blocks, each of a 128th of the disk, up to 1 MB.
    private static void Hierarchical(byte[] disk, byte[] name, uint now)
    {
        const int MapStart = 3;
        const int BlocksAfter = 2;
        const int LargestTree = 8 * (HeaderMapEnd - HeaderMap) * BlockSize;

        // The map of blocks takes some of the room for them.
        int total = disk.Length / BlockSize;
        int size = BlockSize;
        int first;
        int blocks;
        while (true)
        {
            int most = (total - MapStart - 1 - BlocksAfter) / (size / BlockSize);
            first = MapStart + MapBlocks(most);
            blocks = (total - first - BlocksAfter) / (size / BlockSize);
            if (blocks <= MostBlocks) { break; }
            size += BlockSize;
        }

        int treeBlocks = Math.Min(blocks / 128, LargestTree / size);
        int treeSize = treeBlocks * size;
        Span<byte> information = disk.AsSpan(InformationStart, BlockSize);
        BinaryPrimitives.WriteUInt16BigEndian(information, 0x4244);
        BinaryPrimitives.WriteUInt16BigEndian(information[14..], MapStart);
        BinaryPrimitives.WriteUInt16BigEndian(information[18..], (ushort)blocks);
        BinaryPrimitives.WriteInt32BigEndian(information[20..], size);
        BinaryPrimitives.WriteInt32BigEndian(information[24..], 4 * size);
        BinaryPrimitives.WriteUInt16BigEndian(information[28..], (ushort)first);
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
            disk[(MapStart * BlockSize) + (block / 8)] |= (byte)(0x80 >> (block % 8));
        }

        EmptyTree(disk.AsSpan(first * BlockSize, treeSize), longestKey: 7);

        // The catalog has one leaf, its root, with the root directory and its thread.
        Span<byte> catalog = disk.AsSpan((first * BlockSize) + treeSize, treeSize);
        EmptyTree(catalog, longestKey: 37);
        BinaryPrimitives.WriteUInt16BigEndian(catalog[14..], 1);
        BinaryPrimitives.WriteInt32BigEndian(catalog[16..], 1);
        BinaryPrimitives.WriteInt32BigEndian(catalog[20..], 2);
        BinaryPrimitives.WriteInt32BigEndian(catalog[24..], 1);
        BinaryPrimitives.WriteInt32BigEndian(catalog[28..], 1);
        BinaryPrimitives.WriteInt32BigEndian(catalog[40..], (treeSize / BlockSize) - 2);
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

    /// <summary>
    ///  The most allocation blocks that a volume has.
    /// </summary>
    internal const int MostBlocks = 65535;

    private const int HeaderMap = 0xF8;
    private const int HeaderMapEnd = 0x1F8;

    /// <summary>
    ///  Gets how many of the disk's blocks a map of allocation blocks takes.
    /// </summary>
    /// <param name="blocks">The allocation blocks.</param>
    /// <returns>The disk's blocks.</returns>
    internal static int MapBlocks(int blocks) => (blocks + (8 * BlockSize) - 1) / (8 * BlockSize);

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
