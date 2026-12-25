// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media.Partitions;

namespace Retrocore.Media.Fat;

/// <summary>
///  Makes the sectors of formatted disks for the Atari ST and the MSX, with no files.
/// </summary>
/// <remarks>
///  <para>
///   An Atari ST's floppy disk has the parameters that TOS gives one: those of its <c>Protobt</c> prototypes, which TOS 2.06 has for
///   single- and double-sided disks and for high density.
///  </para>
///  <para>
///   A hard disk is partitioned as Atari's <em>AHDI 3.00 Release Notes</em> (1989) describes: a root sector, the list of
///   bad sectors, with none in it, and one to four partitions of one size. Those under 16 MB are <c>GEM</c> ones of
///   512-byte sectors. Larger ones are <c>BGM</c>, whose sectors double in size until there are fewer than 32,768 of
///   them, and which AHDI reads from its version 3.00. HDX 3.5, of AHDI 4.02, makes partitions with the same parameters.
///  </para>
///  <para>
///   None of the Atari's boot or root sectors adds up to <c>$1234</c>, so TOS runs none of them. Its volumes have serial
///   numbers of their own, by which TOS tells that a disk was changed.
///  </para>
/// </remarks>
internal static class FatFormatter
{
    private const int DiskSector = 512;
    private const int ClusterSectors = 2;
    private const int Tables = 2;

    // The words of a sector that TOS runs add up to this.
    private const ushort Runs = 0x1234;

    // Where the MSX's ROM calls a boot sector, and the Z80's RET.
    private const int MsxStart = 0x1E;
    private const byte MsxReturn = 0xC9;

    private const int MostPartitions = 4;
    private const int PartitionRoot = 256;
    private const byte PartitionMedia = 0xF8;

    // The first partition follows the root sector and the list of bad sectors.
    private const int FirstPartition = 2;

    /// <summary>
    ///  GEMDOS's most sectors in a partition.
    /// </summary>
    internal const int MostSectors = 32767;

    /// <summary>
    ///  The most 512-byte sectors that a partition can have, whose own sectors have 32K at most.
    /// </summary>
    internal const int MostPartition = MostSectors * (32768 / DiskSector);

    // The size of the smallest partition, and the size from which one is a big one.
    private const int LeastPartition = 128;
    private const int BigPartition = AhdiPartitionTable.BigPartition;

    // The root sector's fields: the disk's sectors, the partitions, and where the list of bad sectors is.
    private const int DiskSize = 0x1C2;
    private const int Partitions = 0x1C6;
    private const int PartitionLength = 12;
    private const int BadList = 0x1F6;

    // What the bytes of the list of bad sectors add up to.
    private const byte BadListSum = 0xA5;

    /// <summary>
    ///  Makes a floppy disk of 80 tracks.
    /// </summary>
    /// <param name="sides">The sides, 1 or 2.</param>
    /// <param name="sectorsPerTrack">The sectors to a track: 9, or 18 in high density.</param>
    /// <returns>The disk's sectors in order.</returns>
    internal static byte[] Floppy(int sides, int sectorsPerTrack)
    {
        const int Tracks = 80;
        const int TableSectors = 5;
        bool isHighDensity = sectorsPerTrack > 9;
        byte[] image = new byte[Tracks * sides * sectorsPerTrack * DiskSector];
        byte media = isHighDensity ? (byte)0xF0 : (byte)0xF9;
        int root = isHighDensity ? 224 : 112;
        Volume(image, DiskSector, root, media, TableSectors);
        Word(image, 0x18, sectorsPerTrack);
        Word(image, 0x1A, sides);
        Seal(image);
        return image;
    }

    /// <summary>
    ///  Makes an MSX's floppy disk of 80 tracks, as Disk BASIC's <c>CALL FORMAT</c> does.
    /// </summary>
    /// <param name="sides">The sides, 1 or 2.</param>
    /// <returns>The disk's sectors in order.</returns>
    /// <remarks>
    ///  <para>
    ///   The boot sector starts with a jump, as an MSX-DOS disk's must, and its code at <c>$1E</c>, which the ROM calls,
    ///   only returns, so Disk BASIC starts.
    ///  </para>
    /// </remarks>
    internal static byte[] MsxFloppy(int sides)
    {
        byte[] image = new byte[80 * sides * 9 * DiskSector];
        bool two = sides == 2;
        Volume(image, DiskSector, root: 112, media: two ? (byte)0xF9 : (byte)0xF8, tableSectors: two ? 3 : 2);
        Word(image, 0x18, 9);
        Word(image, 0x1A, sides);
        image[0] = 0xEB;
        image[1] = 0xFE;
        image[2] = 0x90;
        image[MsxStart] = MsxReturn;
        return image;
    }

    /// <summary>
    ///  Makes a hard disk with partitions.
    /// </summary>
    /// <param name="kilobytes">What it holds, in K.</param>
    /// <returns>The disk's sectors in order.</returns>
    internal static byte[] HardDisk(int kilobytes)
    {
        int sectors = kilobytes * (1024 / DiskSector);
        int room = sectors - FirstPartition;
        int count = Math.Min(MostPartitions, (room / BigPartition) + 1);
        int size = room / count;

        byte[] image = new byte[sectors * DiskSector];
        BinaryPrimitives.WriteInt32BigEndian(image.AsSpan(DiskSize), sectors);
        BinaryPrimitives.WriteInt32BigEndian(image.AsSpan(BadList), 1);
        BinaryPrimitives.WriteInt32BigEndian(image.AsSpan(BadList + 4), 1);
        image[DiskSector + 3] = BadListSum;

        for (int index = 0; index < count; index++)
        {
            bool isBig = size >= BigPartition;
            int start = FirstPartition + (index * size);
            Span<byte> part = image.AsSpan(Partitions + (index * PartitionLength), PartitionLength);
            part[0] = 1;
            (isBig ? "BGM"u8 : "GEM"u8).CopyTo(part[1..]);
            BinaryPrimitives.WriteInt32BigEndian(part[4..], start);
            BinaryPrimitives.WriteInt32BigEndian(part[8..], size);

            Partition(size).CopyTo(image.AsSpan(start * DiskSector));
        }

        Seal(image);
        return image;
    }

    /// <summary>
    ///  Makes a hard disk's partition with no files.
    /// </summary>
    /// <param name="blocks">Its 512-byte sectors.</param>
    /// <returns>Its bytes.</returns>
    /// <exception cref="ArgumentException">No partition has the size.</exception>
    internal static byte[] Partition(int blocks)
    {
        if (blocks is < LeastPartition or > MostPartition)
        {
            throw new ArgumentException($"An Atari ST's partition has {LeastPartition / 2}K to {MostPartition / 2:N0}K.", nameof(blocks));
        }

        byte[] volume = new byte[blocks * DiskSector];
        int sectorSize = DiskSector;
        while (volume.Length / sectorSize > MostSectors) { sectorSize *= 2; }
        Volume(volume, sectorSize, PartitionRoot, PartitionMedia, WideTable(volume.Length, sectorSize));
        Seal(volume);
        return volume;
    }

    /// <summary>
    ///  Gets how many sectors a table of 16-bit entries takes, as if the whole volume were clusters, which is a little
    ///  more than it needs.
    /// </summary>
    /// <param name="length">The volume's bytes.</param>
    /// <param name="sectorSize">The bytes in one of its sectors.</param>
    /// <returns>The table's sectors.</returns>
    private static int WideTable(int length, int sectorSize)
    {
        int clusters = length / (ClusterSectors * sectorSize);
        return (((clusters + FatShape.FirstCluster) * 2) + sectorSize - 1) / sectorSize;
    }

    // A volume's boot sector and tables. Everything after them is zeros.
    private static void Volume(Span<byte> volume, int sectorSize, int root, byte media, int tableSectors)
    {
        Word(volume, 0x0B, sectorSize);
        volume[0x0D] = ClusterSectors;
        Word(volume, 0x0E, 1);
        volume[0x10] = Tables;
        Word(volume, 0x11, root);
        Word(volume, 0x13, volume.Length / sectorSize);
        volume[0x15] = media;
        Word(volume, 0x16, tableSectors);

        // The first two entries, of 12 bits, or of 16 on a partition, are the kind of disk and ones.
        bool wide = root == PartitionRoot;
        for (int table = 0; table < Tables; table++)
        {
            Span<byte> entries = volume[((1 + (table * tableSectors)) * sectorSize)..];
            entries[0] = media;
            entries.Slice(1, wide ? 3 : 2).Fill(0xFF);
        }
    }

    // Gives a boot sector a serial number that doesn't make TOS run it. A root sector uses none of these bytes.
    private static void Seal(Span<byte> sector)
    {
        do
        {
            Random.Shared.NextBytes(sector.Slice(8, 3));
        }
        while (Sum(sector[..DiskSector]) == Runs);
    }

    private static ushort Sum(ReadOnlySpan<byte> sector)
    {
        ushort sum = 0;
        for (int at = 0; at < sector.Length; at += 2) { sum += BinaryPrimitives.ReadUInt16BigEndian(sector[at..]); }
        return sum;
    }

    private static void Word(Span<byte> bytes, int offset, int value) =>
        BinaryPrimitives.WriteUInt16LittleEndian(bytes[offset..], (ushort)value);
}
