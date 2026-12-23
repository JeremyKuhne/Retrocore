// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Fat;
using Retrocore.Media.Floppy;

namespace Retrocore.Media.Volumes;

/// <summary>
///  The volumes with file allocation tables that an image holds: an Atari ST's floppy disk or hard disk.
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
        List<string> notes = [];
        if (AhdiPartitions.Read(image, notes) is not { } partitions)
        {
            if (found is not null)
            {
                return null;
            }

            return FatVolume.Read(image, FatMedium.Other) is { } whole ? new("Sectors", [whole], []) : null;
        }

        List<IMediaVolume> volumes = [];
        foreach ((int start, int length) in partitions)
        {
            FatVolume? volume = FatVolume.Read(image.AsSpan(start, length), FatMedium.Partition, Replace);
            if (volume is null)
            {
                notes.Add($"The partition at sector {start / StGeometry.SectorSize} has no volume that reads.");
            }
            else
            {
                volumes.Add(volume);
            }

            byte[] Replace(byte[] changed)
            {
                byte[] disk = [.. image];
                changed.CopyTo(disk, start);
                return disk;
            }
        }

        return new(HardDisk, volumes, notes);
    }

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
