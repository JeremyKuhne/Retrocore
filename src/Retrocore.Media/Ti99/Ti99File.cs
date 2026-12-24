// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media.Ti99;

/// <summary>
///  A file of a TI-99/4A's disk, as its descriptor record has it.
/// </summary>
/// <remarks>
///  <para>
///   A hard disk's record (<see cref="Ti99HardTree"/>) is the same up to where a floppy disk's has its clusters.
///  </para>
/// </remarks>
/// <param name="Place">The sector of its descriptor record.</param>
/// <param name="Bytes">The descriptor record.</param>
internal sealed record Ti99File(int Place, ReadOnlyMemory<byte> Bytes)
{
    /// <summary>
    ///  The characters of a name, which has spaces after it.
    /// </summary>
    internal const int NameLength = 10;

    /// <summary>
    ///  Where the flags are.
    /// </summary>
    internal const int FlagsAt = 12;

    /// <summary>
    ///  Where the count of the records in a sector is.
    /// </summary>
    internal const int RecordsPerSectorAt = 13;

    /// <summary>
    ///  Where the count of the file's sectors is, its high byte first.
    /// </summary>
    internal const int AllocatedAt = 14;

    /// <summary>
    ///  Where the place in the last sector is that the file ends at.
    /// </summary>
    internal const int EndAt = 16;

    /// <summary>
    ///  Where the length of a record is on a hard disk when it is over 255 bytes, two bytes.
    /// </summary>
    internal const int LongRecordAt = 10;

    /// <summary>
    ///  Where a hard disk's record has the high four bits of the count of sectors, and then those of the count of records.
    /// </summary>
    internal const int ExtendedAt = 38;

    /// <summary>
    ///  Where a record's length is.
    /// </summary>
    internal const int RecordLengthAt = 17;

    /// <summary>
    ///  Where the count of the records is, its low byte first, or for records of variable length that of the sectors in use.
    /// </summary>
    internal const int CountAt = 18;

    /// <summary>
    ///  Where other makers' disk controllers have the time of the last change.
    /// </summary>
    internal const int UpdatedAt = 24;

    /// <summary>
    ///  Where the clusters are, up to the record's end.
    /// </summary>
    internal const int ClustersAt = 28;

    /// <summary>
    ///  The bytes of a cluster: its first sector, and the number in the file of its last one, in 12 bits each.
    /// </summary>
    internal const int ClusterSize = 3;

    /// <summary>
    ///  The most clusters that a file can have.
    /// </summary>
    internal const int MaximumClusters = (Ti99Directory.SectorSize - ClustersAt) / ClusterSize;

    /// <summary>
    ///  Gets whether the record is a hard disk's.
    /// </summary>
    internal bool IsHard { get; init; }

    /// <summary>
    ///  Gets the name.
    /// </summary>
    internal string Name => Ti99Directory.Text(Bytes.Span[..NameLength]);

    /// <summary>
    ///  Gets the flags.
    /// </summary>
    internal byte Flags => Bytes.Span[FlagsAt];

    /// <summary>
    ///  Gets whether the file is protected.
    /// </summary>
    internal bool IsLocked => (Flags & Ti99FileType.ProtectedFlag) != 0;

    /// <summary>
    ///  Gets the type.
    /// </summary>
    internal Ti99FileType Type
    {
        get
        {
            Ti99FileType type = Ti99FileType.From(Flags, Bytes.Span[RecordLengthAt]);
            return IsHard && !type.IsProgram && type.RecordLength == 0
                ? type with { RecordLength = BinaryPrimitives.ReadUInt16BigEndian(Bytes.Span[LongRecordAt..]) }
                : type;
        }
    }

    /// <summary>
    ///  Gets how many sectors the file has, without its descriptor record.
    /// </summary>
    internal int Allocated => BinaryPrimitives.ReadUInt16BigEndian(Bytes.Span[AllocatedAt..])
        | (IsHard ? (Bytes.Span[ExtendedAt] >> 4) << 16 : 0);

    /// <summary>
    ///  Gets the file's length in bytes, as its records end.
    /// </summary>
    internal int Length
    {
        get
        {
            const int SectorSize = Ti99Directory.SectorSize;
            int end = Bytes.Span[EndAt];
            int count = BinaryPrimitives.ReadUInt16LittleEndian(Bytes.Span[CountAt..])
                | (IsHard ? (Bytes.Span[ExtendedAt] & 0x0F) << 16 : 0);

            Ti99FileType type = Type;
            if (type.IsProgram)
            {
                return Math.Max(0, (Allocated * SectorSize) - (end == 0 ? 0 : SectorSize - end));
            }

            if (type.IsVariable)
            {
                // Some programs leave the count's bytes in the other order.
                int used = Math.Min(count, Allocated);
                return used == 0 ? 0 : ((used - 1) * SectorSize) + end;
            }

            // Records of no length are 256 bytes long, and nothing counts them. A hard disk's longer ones are not told apart.
            int perSector = type.RecordsPerSector;
            if (perSector == 0) { return Allocated * SectorSize; }
            (int full, int rest) = Math.DivRem(count, perSector);
            return Math.Min(Allocated * SectorSize, (full * SectorSize) + (rest * type.RecordLength));
        }
    }

    /// <summary>
    ///  Follows the file's clusters.
    /// </summary>
    /// <param name="count">How many sectors the disk has.</param>
    /// <returns>
    ///  The file's sectors, without its descriptor record, and whether they are all there. Those before the first cluster
    ///  that is not one are given when they are not.
    /// </returns>
    internal (IReadOnlyList<int> Sectors, bool IsWhole) Sectors(int count)
    {
        List<int> sectors = [];
        ReadOnlySpan<byte> bytes = Bytes.Span;
        for (int cluster = 0; cluster < MaximumClusters && sectors.Count < Allocated; cluster++)
        {
            ReadOnlySpan<byte> packed = bytes.Slice(ClustersAt + (cluster * ClusterSize), ClusterSize);
            int first = ((packed[1] & 0x0F) << 8) | packed[0];
            int last = (packed[2] << 4) | (packed[1] >> 4);
            int length = last - sectors.Count + 1;
            if (first < Ti99Directory.FirstRecord || length <= 0 || first + length > count)
            {
                return (sectors, false);
            }

            sectors.AddRange(Enumerable.Range(first, Math.Min(length, Allocated - sectors.Count)));
        }

        return (sectors, sectors.Count == Allocated);
    }
}
