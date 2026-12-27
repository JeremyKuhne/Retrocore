// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Fat;
using Retrocore.Media.Floppy;
using Retrocore.Media.Partitions;

namespace Retrocore.Media.Volumes;

/// <summary>
///  The volumes with file allocation tables that an image holds: an Atari ST's, MSX's or IBM PC's floppy disk, or an Atari
///  ST's or IBM PC's hard disk.
/// </summary>
internal static class FatVolumes
{
    /// <summary>
    ///  The format of a hard disk's sectors, as a reading names it.
    /// </summary>
    internal const string HardDisk = "Atari hard disk";

    /// <summary>
    ///  The format of an IBM PC's fixed disk's sectors, as a reading names it.
    /// </summary>
    internal const string PcHardDisk = "IBM PC fixed disk";

    /// <summary>
    ///  Reads an image of sectors, with no header.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <param name="kind">Its extension, in capitals and without its dot, or an empty string.</param>
    /// <returns>The reading, or null when it holds no such volume.</returns>
    internal static MediaReading? Sectors(byte[] image, string kind)
    {
        // The two machines' disks can have the same sectors.
        bool isPc = kind != StDiskFormat.Name && (PcDiskFormat.IsPcExtension(kind) || PcDiskFormat.IsPc(image));
        StGeometry? found = isPc ? PcDiskFormat.Find(image) : null;

        // An Atari ST's disk with more tracks than its boot sector says has a length that no PC's has.
        isPc = found is not null;
        found ??= StGeometry.Find(image);
        if (found is { } geometry)
        {
            if (Floppy(geometry.Read(image), Make) is { } floppy)
            {
                return new(isPc ? PcDiskFormat.Name : StDiskFormat.Name, [floppy], []);
            }

            byte[] Make(Action<FloppyDisk> change)
            {
                FloppyDisk disk = geometry.Read(image);
                change(disk);
                return geometry.Write(disk, new());
            }
        }

        // A small hard disk can have a floppy's length.
        if (PartitionedDisk.ReadAtari(image, container: null) is { } disk) { return Reading(disk, HardDisk); }
        if (PartitionedDisk.ReadPc(image, container: null) is { } pc) { return Reading(pc, PcHardDisk); }
        return found is null && FatVolume.Read(image, FatMedium.Other) is { } whole ? new("Sectors", [whole], []) : null;
    }

    /// <summary>
    ///  Reads a hard disk's sectors, from an image that has them in another form.
    /// </summary>
    /// <param name="sectors">The sectors.</param>
    /// <param name="format">The image's format.</param>
    /// <param name="container">Makes the image with its sectors changed.</param>
    /// <returns>The reading, or null when it holds no such volume.</returns>
    internal static MediaReading? Contained(byte[] sectors, string format, Func<byte[], byte[]> container)
    {
        PartitionedDisk? disk = PartitionedDisk.ReadAtari(sectors, container) ?? PartitionedDisk.ReadPc(sectors, container);
        if (disk is not null) { return Reading(disk, format); }
        return FatVolume.Read(sectors, FatMedium.Other, container) is { } whole ? new(format, [whole], []) : null;
    }

    private static MediaReading Reading(PartitionedDisk disk, string format) => new(format, disk.Volumes, disk.Notes)
    {
        Partitions = disk
    };

    /// <summary>
    ///  Reads a floppy disk.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="make">Makes its image with a change to its sectors, or null when its format is only read.</param>
    /// <returns>The volume, or null when the disk has none.</returns>
    internal static IMediaVolume? Floppy(FloppyDisk disk, Func<Action<FloppyDisk>, byte[]>? make)
    {
        // The boot sector says how many sectors the volume has on a track, and on how many sides. The disk can have more:
        // another sector on one track, or a side that an earlier volume left.
        FloppySector? boot = disk.Track(0, 0).FirstOrDefault(sector => sector.Sector == 1);
        if (boot is null) { return null; }
        if (StGeometry.OfVolume(boot.Data) is { } said && said.Sides <= disk.Sides && Read(said) is { } volume)
        {
            return volume;
        }

        // MS-DOS 1's doesn't say, but a whole disk of its sizes has a table that does.
        StGeometry whole = StGeometry.Of(disk);
        return whole.Cylinders == 40 && whole.Holds(new(40, Sides: 1, StGeometry.FewestSectors)) ? Read(whole) : null;

        IMediaVolume? Read(StGeometry geometry) => FatVolume.Read(
            geometry.Write(disk, new()),
            FatMedium.Floppy,
            changed => make is null
                ? throw new InvalidDataException("The image's format is only read. Convert it to another to change it.")
                : make(target => geometry.Change(target, changed)),
            missing: geometry.Missing(disk));
    }
}
