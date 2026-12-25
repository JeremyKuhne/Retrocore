// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Fat;
using Retrocore.Media.Floppy;
using Retrocore.Media.Partitions;

namespace Retrocore.Media.Volumes;

/// <summary>
///  The volumes with file allocation tables that an image holds: an Atari ST's floppy disk or hard disk, or an MSX's floppy disk.
/// </summary>
internal static class FatVolumes
{
    /// <summary>
    ///  The format of a hard disk's sectors, as a reading names it.
    /// </summary>
    internal const string HardDisk = "Atari hard disk";

    /// <summary>
    ///  Reads an image of sectors, with no header.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>The reading, or null when it holds no such volume.</returns>
    internal static MediaReading? Sectors(byte[] image)
    {
        StGeometry? found = StGeometry.Find(image);
        if (found is { } geometry)
        {
            if (Floppy(geometry.Read(image), Make) is { } floppy)
            {
                return new(StDiskFormat.Name, [floppy], []);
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
        return found is null && FatVolume.Read(image, FatMedium.Other) is { } whole ? new("Sectors", [whole], []) : null;
    }

    /// <summary>
    ///  Reads a hard disk's sectors, from an image that has them in another form.
    /// </summary>
    /// <param name="sectors">The sectors.</param>
    /// <param name="format">The image's format.</param>
    /// <param name="container">Makes the image with its sectors changed.</param>
    /// <returns>The reading, or null when it holds no such volume.</returns>
    internal static MediaReading? Contained(byte[] sectors, string format, Func<byte[], byte[]> container) =>
        PartitionedDisk.ReadAtari(sectors, container) is { } disk
            ? Reading(disk, format)
            : FatVolume.Read(sectors, FatMedium.Other, container) is { } whole ? new(format, [whole], []) : null;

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
        if (boot is null || StGeometry.OfVolume(boot.Data) is not { } geometry || geometry.Sides > disk.Sides)
        {
            return null;
        }

        byte[] sectors = geometry.Write(disk, new());
        return FatVolume.Read(sectors, FatMedium.Floppy, Replace, missing: geometry.Missing(disk));

        byte[] Replace(byte[] changed) => make is null
            ? throw new InvalidDataException("The image's format is only read. Convert it to another to change it.")
            : make(target => geometry.Change(target, changed));
    }
}
