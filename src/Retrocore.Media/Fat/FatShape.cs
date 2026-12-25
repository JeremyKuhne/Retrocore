// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media.Floppy;

namespace Retrocore.Media.Fat;

/// <summary>
///  Where the parts of a volume with a file allocation table are, as its boot sector gives them.
/// </summary>
/// <param name="SectorSize">The bytes in one of the volume's sectors, one or more of the disk's 512-byte ones.</param>
/// <param name="ClusterSectors">The sectors in a cluster.</param>
/// <param name="Reserved">The sectors before the first table, the boot sector among them.</param>
/// <param name="Tables">The copies of the table, 1 or 2.</param>
/// <param name="RootEntries">The entries the root directory has room for.</param>
/// <param name="Sectors">The volume's sectors.</param>
/// <param name="TableSectors">The sectors in each table.</param>
/// <param name="IsWide">Whether the table's entries have 16 bits, or 12.</param>
/// <param name="Media">The table's first byte, which says what kind of disk it is on.</param>
internal sealed record FatShape(
    int SectorSize,
    int ClusterSectors,
    int Reserved,
    int Tables,
    int RootEntries,
    int Sectors,
    int TableSectors,
    bool IsWide,
    byte Media)
{
    /// <summary>
    ///  The size of a directory's entry.
    /// </summary>
    internal const int EntrySize = 32;

    /// <summary>
    ///  The number of the first cluster.
    /// </summary>
    internal const int FirstCluster = 2;

    // The most clusters that have 12-bit entries where only their number says, as MS-DOS has it.
    private const int MostNarrow = 4084;

    private const int BootSize = 512;

    /// <summary>
    ///  Gets where the root directory starts, in bytes.
    /// </summary>
    internal int Root => (Reserved + (Tables * TableSectors)) * SectorSize;

    /// <summary>
    ///  Gets the first sector of the clusters.
    /// </summary>
    internal int FirstData =>
        Reserved + (Tables * TableSectors) + (((RootEntries * EntrySize) + SectorSize - 1) / SectorSize);

    /// <summary>
    ///  Gets the number of clusters.
    /// </summary>
    internal int Clusters => (Sectors - FirstData) / ClusterSectors;

    /// <summary>
    ///  Gets the bytes in a cluster.
    /// </summary>
    internal int ClusterSize => ClusterSectors * SectorSize;

    /// <summary>
    ///  Gets the volume's bytes.
    /// </summary>
    internal long Length => (long)Sectors * SectorSize;

    /// <summary>
    ///  Gets where a cluster starts, in bytes.
    /// </summary>
    /// <param name="cluster">The cluster.</param>
    /// <returns>The place.</returns>
    internal int Place(int cluster) => (FirstData * SectorSize) + ((cluster - FirstCluster) * ClusterSize);

    /// <summary>
    ///  Reads a volume's shape from its boot sector.
    /// </summary>
    /// <param name="image">The volume's bytes.</param>
    /// <param name="kind">What the volume is on, which decides the width of the table's entries.</param>
    /// <returns>
    ///  The shape, or null when neither the boot sector nor, on a 40-track disk, the table's first byte gives one, it does
    ///  not fit the image, or the table does not start as one does.
    /// </returns>
    /// <remarks>
    ///  <para>
    ///   A table's first two entries are no clusters', and have the kind of disk and ones. TOS doesn't look at them, and
    ///   the floppy disk of Atari's AHDI 2.0 has zeros, so on a floppy two tables that are the same do as well.
    ///  </para>
    /// </remarks>
    internal static FatShape? Read(ReadOnlySpan<byte> image, FatMedium kind)
    {
        if (image.Length < BootSize) { return null; }
        FatShape shape = new(
            Word(image, 0x0B),
            image[0x0D],
            Word(image, 0x0E),
            image[0x10],
            Word(image, 0x11),
            Word(image, 0x13),
            Word(image, 0x16),
            IsWide: false,
            Media: 0);

        bool sound = shape.SectorSize is >= BootSize and <= 0x8000
            && int.IsPow2(shape.SectorSize)
            && int.IsPow2(shape.ClusterSectors)
            && shape.Reserved != 0
            && shape.Tables is 1 or 2
            && shape.RootEntries != 0
            && shape.TableSectors != 0
            && shape.Sectors > shape.FirstData
            && shape.Clusters != 0
            && shape.Length <= image.Length;

        if (!sound)
        {
            // MS-DOS 1's boot sector gives no shape, so the first byte of its table does.
            return kind == FatMedium.Floppy && PcDiskShape.OfTables(image) is { } early
                ? new(
                    StGeometry.SectorSize,
                    early.ClusterSectors,
                    Reserved: 1,
                    Tables: 2,
                    early.RootEntries,
                    early.Disk.Length / StGeometry.SectorSize,
                    early.TableSectors,
                    IsWide: false,
                    early.Media)
                : null;
        }

        int bytes = shape.TableSectors * shape.SectorSize;
        int entries = shape.Clusters + FirstCluster;
        bool isWide = kind switch
        {
            FatMedium.Floppy => false,
            FatMedium.Partition => bytes >= entries * 2,
            _ => shape.Clusters > MostNarrow
        };

        // Numbers from these up say that a file ends, or that a cluster is bad.
        if (entries > (isWide ? 0xFFF0 : 0xFF0)) { return null; }
        if (bytes < (isWide ? entries * 2 : ((entries * 3) + 1) / 2)) { return null; }
        ReadOnlySpan<byte> table = image[(shape.Reserved * shape.SectorSize)..];
        bool isUsual = table is [>= 0xF0, 0xFF, 0xFF, ..];
        bool isTwice = shape.Tables == 2 && table[..bytes].SequenceEqual(table.Slice(bytes, bytes));
        if (!isUsual && !(kind == FatMedium.Floppy && isTwice)) { return null; }
        return shape with { IsWide = isWide, Media = table[0] };
    }

    private static int Word(ReadOnlySpan<byte> bytes, int offset) =>
        BinaryPrimitives.ReadUInt16LittleEndian(bytes[offset..]);
}
