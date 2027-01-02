// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Partitions;
using Retrocore.Media.Volumes;

namespace Retrocore.Hosting;

/// <summary>
///  What Retrocore Desktop and the editors share of showing a hard disk's partitions (<see cref="PartitionedDisk"/>).
/// </summary>
internal static class PartitionTables
{
    /// <summary>
    ///  Finds the partitions among a disk's readings.
    /// </summary>
    /// <param name="readings">The readings of its image.</param>
    /// <returns>The disk with its table, or null when it has none that Retrocore reads.</returns>
    internal static PartitionedDisk? Find(IReadOnlyList<MediaReading> readings) =>
        readings.Select(reading => reading.Partitions).FirstOrDefault(disk => disk is not null);

    /// <summary>
    ///  Gets whether a disk has partitions, or is a blank one that can have them.
    /// </summary>
    /// <param name="image">The disk's image.</param>
    /// <param name="extension">The image's extension, with its dot.</param>
    /// <param name="readings">The image's readings.</param>
    /// <returns>Whether it is.</returns>
    internal static bool Takes(ReadOnlySpan<byte> image, string extension, IReadOnlyList<MediaReading> readings)
    {
        const int LeastBytes = 1024 * 1024;

        // A blank disk's first blocks have one byte throughout. A 2MG's header is before them.
        const int Header = 64;
        const int Looked = 64 * PartitionedDisk.BlockSize;
        return Find(readings) is not null
            || (readings.All(reading => reading.Volumes.Count == 0)
                && image.Length >= LeastBytes
                && extension.ToLowerInvariant() is ".img" or ".hda" or ".hdv" or ".po" or ".2mg"
                && !image.Slice(Header, Looked).ContainsAnyExcept(image[Header]));
    }

    /// <summary>
    ///  Gets the machines that a blank disk can have a table for: only one that is its blocks alone can be an
    ///  Atari's or an IBM PC's.
    /// </summary>
    /// <param name="extension">The image's extension, with its dot.</param>
    /// <returns>The machines.</returns>
    internal static IReadOnlyList<PartitionMachine> Machines(string extension) =>
        extension.ToLowerInvariant() is ".img" or ".hda"
            ? [PartitionMachine.Macintosh, PartitionMachine.AppleII, PartitionMachine.AtariST, PartitionMachine.IbmPcAt, PartitionMachine.IbmPcXt, PartitionMachine.Clone286, PartitionMachine.Tandy1000]
            : [PartitionMachine.Macintosh, PartitionMachine.AppleII];

    /// <summary>
    ///  Gets what a machine is called, and the table that its disk gets.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <returns>The name and a sentence on the table.</returns>
    internal static (string Name, string Table) Describe(PartitionMachine machine) => machine switch
    {
        PartitionMachine.Macintosh => ("Macintosh", "Apple's partition map, with the driver that starts a Macintosh from a SCSI disk."),
        PartitionMachine.AppleII => ("Apple II or IIGS", "Apple's partition map, for the Apple II SCSI Card, which needs no driver."),
        PartitionMachine.IbmPcAt => ("IBM PC AT", "A master boot record, as FDISK makes it, for the cylinders and heads of the AT BIOS's drive of the disk's size."),
        PartitionMachine.IbmPcXt => ("IBM PC XT", "A master boot record, as FDISK makes it, for the cylinders and heads of the disk's size on IBM's fixed disk adapter of 1982. A new disk for a PC XT of 1986 takes the PC AT's."),
        PartitionMachine.Clone286 => ("286 clone", "A master boot record, as FDISK makes it, for all of a disk of any size, as Retrocore's own BIOS takes it."),
        PartitionMachine.Tandy1000 => ("Tandy 1000", "A master boot record, as FDISK makes it, for the cylinders and heads of the hard disk card's drive of the disk's size."),
        _ => ("Atari ST", "A root sector, as Atari's own programs make it.")
    };

    /// <summary>
    ///  Puts a table with no partitions on a blank disk.
    /// </summary>
    /// <param name="image">The disk's image, which is not changed.</param>
    /// <param name="extension">The image's extension, with its dot.</param>
    /// <param name="machine">The machine that the disk is for.</param>
    /// <returns>The new image.</returns>
    /// <exception cref="ArgumentException">The image is of another format, or its size suits no table.</exception>
    /// <exception cref="InvalidDataException">The image is damaged.</exception>
    /// <exception cref="IOException">The disk has something, or the image is locked.</exception>
    internal static byte[] Make(byte[] image, string extension, PartitionMachine machine)
    {
        PartitionScheme scheme = machine switch
        {
            PartitionMachine.AtariST => PartitionScheme.Atari,
            PartitionMachine.IbmPcAt or PartitionMachine.IbmPcXt or PartitionMachine.Clone286 or PartitionMachine.Tandy1000 => PartitionScheme.Pc,
            _ => PartitionScheme.Apple
        };

        PcDriveTable drives = machine switch
        {
            PartitionMachine.IbmPcXt => PcDriveTable.Xt,
            PartitionMachine.Clone286 => PcDriveTable.Any,
            PartitionMachine.Tandy1000 => PcDriveTable.Tandy1000,
            _ => PcDriveTable.At
        };

        byte[] made = PartitionedDisk.CreateOn(image, extension, scheme, drives: drives);
        return machine == PartitionMachine.Macintosh ? MacScsiDriver.Complete(made, extension) : made;
    }

    /// <summary>
    ///  Gets what a partition is called: its volume's name, or its own, or its type; after its drive's letter.
    /// </summary>
    /// <param name="partition">The partition.</param>
    /// <returns>The name.</returns>
    internal static string NameOf(Partition partition)
    {
        string name = partition.Volume is { Name.Length: > 0 } volume ? volume.Name : partition.Name;
        return (partition.Drive, name) switch
        {
            (null, "") => partition.Type,
            (null, _) => name,
            ({ } drive, "") => $"{drive}:",
            ({ } drive, _) => $"{drive}: {name}"
        };
    }

    /// <summary>
    ///  Gets what a table is called.
    /// </summary>
    /// <param name="scheme">Its scheme.</param>
    /// <returns>The name.</returns>
    internal static string NameOf(PartitionScheme scheme) => scheme switch
    {
        PartitionScheme.Apple => "Apple partition map",
        PartitionScheme.AppleOld => "Apple partition map, older form",
        PartitionScheme.Pc => "IBM PC partition table",
        _ => "Atari hard disk"
    };

    /// <summary>
    ///  Gets the kind of new disk whose volume is of a partition's kind.
    /// </summary>
    /// <param name="kind">One of <see cref="PartitionedDisk.Kinds"/>.</param>
    /// <returns>The kind of disk.</returns>
    internal static NewImageKind KindOf(string kind)
    {
        string id = kind switch
        {
            "hfs" => "mac-hd",
            "prodos" => "prodos",
            "dos" => "msdos-hd",
            _ => "atarist-hd"
        };

        return NewImage.Kinds.First(each => each.Id == id);
    }

    /// <summary>
    ///  Gets whether the partitions of a kind of new disk can be chosen.
    /// </summary>
    /// <param name="kind">The kind of disk.</param>
    /// <returns>Whether they can.</returns>
    internal static bool HasPartitions(NewImageKind kind) => kind.Id is "mac-hd" or "atarist-hd" or "msdos-hd";

    /// <summary>
    ///  Gets where a partition can be moved, but for where it is alone.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="partition">The partition.</param>
    /// <returns>The first and last blocks that it can start at, in each place.</returns>
    internal static IReadOnlyList<(int First, int Last)> Moves(PartitionedDisk disk, Partition partition)
    {
        BlockRun own = partition.Blocks;
        return [.. disk.Room(partition.Number).Where(run => run != own).Select(run => (run.Start, run.End - own.Length))];
    }
}
