// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media.Volumes;

namespace Retrocore.Media.Macintosh;

/// <summary>
///  A Macintosh disk's blocks: a volume, or a SCSI disk's partitions with a volume in some.
/// </summary>
/// <remarks>
///  <para>
///   A SCSI disk starts with the drivers' map, whose signature is <c>ER</c>. The partitions' map is from block 1, in
///   one of two forms: <em>Inside Macintosh</em>, Volume V's has a block for each partition, and Volume IV's, the
///   Macintosh Plus's, has them all in one, 12 bytes each to one of zeros.
///  </para>
/// </remarks>
internal static class MacDisk
{
    private const int BlockSize = 512;
    private const ushort DriverMap = 0x4552;
    private const ushort PartitionEntry = 0x504D;
    private const ushort OldPartitionMap = 0x5453;
    private const uint MostPartitions = 1024;

    /// <summary>
    ///  Reads a disk's volumes.
    /// </summary>
    /// <param name="blocks">The disk's blocks.</param>
    /// <param name="notes">Gets why a volume that is there didn't open.</param>
    /// <param name="container">Makes the image that a change gives of the disk's changed blocks.</param>
    /// <param name="tags">The blocks' tags, 12 bytes for each, or nothing.</param>
    /// <returns>The volumes, or null when the blocks are not a Macintosh disk's.</returns>
    public static List<IMediaVolume>? Read(
        byte[] blocks,
        List<string> notes,
        Func<byte[], byte[]> container,
        ReadOnlyMemory<byte> tags = default)
    {
        if (IsVolume(blocks))
        {
            List<IMediaVolume> volume = [];
            Add(volume, blocks, notes, "The", container, tags);
            return volume;
        }

        if (blocks.Length < 2 * BlockSize || BinaryPrimitives.ReadUInt16BigEndian(blocks) != DriverMap) { return null; }
        List<(uint Start, uint Count)> partitions = BinaryPrimitives.ReadUInt16BigEndian(blocks.AsSpan(BlockSize)) switch
        {
            PartitionEntry => Partitions(blocks),
            OldPartitionMap => OldPartitions(blocks),
            _ => []
        };

        List<IMediaVolume> volumes = [];
        List<(long First, long End)> taken = [];
        for (int index = 0; index < partitions.Count; index++)
        {
            (uint start, uint count) = partitions[index];
            long first = start * (long)BlockSize;
            if (first >= blocks.Length) { continue; }

            // Any partition with a volume, whatever its type says.
            long end = Math.Min(blocks.Length, first + (count * (long)BlockSize));
            ReadOnlyMemory<byte> partition = blocks.AsMemory((int)first, (int)(end - first));
            if (!IsVolume(partition.Span)) { continue; }
            if (taken.Exists(other => first < other.End && other.First < end))
            {
                notes.Add($"Partition {index + 1} is over another, so it is not read.");
                continue;
            }

            taken.Add((first, end));
            Add(volumes, partition, notes, $"Partition {index + 1}'s", Replace);

            byte[] Replace(byte[] changed)
            {
                byte[] disk = [.. blocks];
                changed.CopyTo(disk, first);
                return container(disk);
            }
        }

        return volumes;
    }

    private static bool IsVolume(ReadOnlySpan<byte> blocks) => HfsVolume.IsVolume(blocks) || MfsVolume.IsVolume(blocks);

    private static void Add(
        List<IMediaVolume> volumes,
        ReadOnlyMemory<byte> blocks,
        List<string> notes,
        string whose,
        Func<byte[], byte[]> container,
        ReadOnlyMemory<byte> tags = default)
    {
        try
        {
            volumes.Add(HfsVolume.IsVolume(blocks.Span)
                ? HfsVolume.Read(blocks.Span, container, tags: tags)
                : MfsVolume.Read(blocks.Span, container, tags: tags));
        }
        catch (InvalidDataException exception)
        {
            notes.Add($"{whose} Macintosh volume does not open: {exception.Message}");
        }
    }

    // Each block of the map has the map's own count of blocks, then the partition's first block and count.
    private static List<(uint Start, uint Count)> Partitions(byte[] blocks)
    {
        List<(uint, uint)> partitions = [];
        uint count = Math.Min(BinaryPrimitives.ReadUInt32BigEndian(blocks.AsSpan(BlockSize + 4)), MostPartitions);
        for (int block = 1; block <= count && (block + 1) * BlockSize <= blocks.Length; block++)
        {
            ReadOnlySpan<byte> entry = blocks.AsSpan(block * BlockSize, BlockSize);
            if (BinaryPrimitives.ReadUInt16BigEndian(entry) != PartitionEntry) { break; }
            partitions.Add((BinaryPrimitives.ReadUInt32BigEndian(entry[8..]), BinaryPrimitives.ReadUInt32BigEndian(entry[12..])));
        }

        return partitions;
    }

    private static List<(uint Start, uint Count)> OldPartitions(byte[] blocks)
    {
        const int EntrySize = 12;
        List<(uint, uint)> partitions = [];
        for (int offset = 2; offset + EntrySize <= BlockSize; offset += EntrySize)
        {
            ReadOnlySpan<byte> entry = blocks.AsSpan(BlockSize + offset, EntrySize);
            if (!entry.ContainsAnyExcept((byte)0)) { break; }
            partitions.Add((BinaryPrimitives.ReadUInt32BigEndian(entry), BinaryPrimitives.ReadUInt32BigEndian(entry[4..])));
        }

        return partitions;
    }
}
