// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Acorn;
using Retrocore.Media.Floppy;

namespace Retrocore.Media.Volumes;

/// <summary>
///  The ADFS volume that an image holds: a floppy disk's, or a hard disk's.
/// </summary>
internal static class AdfsVolumes
{
    /// <summary>
    ///  The format of a hard disk's sectors, as a reading names it.
    /// </summary>
    internal const string HardDisk = "ADFS hard disk";

    // The most sectors of a hard disk that is read: 512 MB.
    private const int MostSectors = 512 * 1024 * 1024 / AdfsDiskFormat.SectorSize;

    /// <summary>
    ///  Reads an image of sectors, with no header.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>The reading, or null when it holds no such volume.</returns>
    internal static MediaReading? Read(byte[] image)
    {
        if (!AdfsVolume.IsVolume(image)) { return null; }
        int sectors = AdfsDiskFormat.Sectors(image);
        int length = sectors * AdfsDiskFormat.SectorSize;
        if (AdfsDiskFormat.Shape(sectors) is not { } shape)
        {
            return sectors > MostSectors ? null : new(HardDisk, [AdfsVolume.Read(image, isFloppy: false, InOrder)], []);
        }

        AdfsVolume ordered = AdfsVolume.Read(image, isFloppy: true, InOrder);
        if (shape.Sides == 1) { return new(AdfsDiskFormat.Name, [ordered], []); }

        // The map and the root directory are on the first track, which both orders start with: the right one is that in which
        // the other directories read. An image with none has the sides in turn, as nearly all do.
        AdfsVolume inTurn = AdfsVolume.Read(
            AdfsDiskFormat.Reorder(Whole(image), toImage: false),
            isFloppy: true,
            changed => With(AdfsDiskFormat.Reorder(changed, toImage: true)),
            isCut: IsCut);

        return Damaged(ordered) < Damaged(inTurn)
            ? new(AdfsDiskFormat.Name, [ordered], [])
            : new(AdfsDiskFormat.InterleavedName, [inTurn], []);

        // Whether the image, with the sides in turn, ends before a sector does.
        bool IsCut(int index)
        {
            (int track, int side, int sector) = AdfsDiskFormat.Place(index, shape.Tracks);
            int before = (((track * 2) + side) * AdfsDiskFormat.SectorsPerTrack) + sector;
            return (before + 1) * AdfsDiskFormat.SectorSize > image.Length;
        }

        byte[] InOrder(byte[] changed) => With(changed);

        // What follows the disk in its image stays.
        byte[] With(byte[] changed) => image.Length <= length ? changed : [.. changed, .. image.AsSpan(length)];
        byte[] Whole(byte[] part) => part.Length >= length ? part[..length] : [.. part, .. new byte[length - part.Length]];
    }

    /// <summary>
    ///  Reads a floppy disk.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="make">Makes its image with a change to its sectors, or null when its format is only read.</param>
    /// <returns>The volume, or null when the disk has none.</returns>
    internal static IMediaVolume? Read(FloppyDisk disk, Func<Action<FloppyDisk>, byte[]>? make)
    {
        if (AdfsDiskFormat.Find(disk, 0, tracks: 80) is null) { return null; }
        byte[] start = [.. Enumerable.Range(0, AdfsVolume.FirstFree).SelectMany(index => Sector(index, tracks: 80))];
        if (!AdfsVolume.IsVolume(start)) { return null; }
        if (AdfsDiskFormat.Shape(AdfsDiskFormat.Sectors(start)) is not { } shape) { return null; }
        byte[] sectors = [.. Enumerable.Range(0, AdfsDiskFormat.Sectors(start)).SelectMany(index => Sector(index, shape.Tracks))];
        return AdfsVolume.Read(
            sectors,
            isFloppy: true,
            make is null ? null : changed => make(target => Write(target, sectors, changed, shape.Tracks)),
            index => AdfsDiskFormat.Find(disk, index, shape.Tracks) is null or { CrcError: true });

        byte[] Sector(int index, int tracks) => AdfsDiskFormat.Find(disk, index, tracks) is { } sector
            ? sector.Data.ToArray()
            : new byte[AdfsDiskFormat.SectorSize];
    }

    // Writes the sectors that differ.
    private static void Write(FloppyDisk disk, byte[] before, byte[] changed, int tracks)
    {
        for (int index = 0; index < changed.Length / AdfsDiskFormat.SectorSize; index++)
        {
            ReadOnlySpan<byte> data = changed.AsSpan(index * AdfsDiskFormat.SectorSize, AdfsDiskFormat.SectorSize);
            if (data.SequenceEqual(before.AsSpan(index * AdfsDiskFormat.SectorSize, AdfsDiskFormat.SectorSize)))
            {
                continue;
            }

            if (AdfsDiskFormat.Find(disk, index, tracks) is not { CrcError: false } sector)
            {
                (int track, int side, int number) = AdfsDiskFormat.Place(index, tracks);
                throw new InvalidDataException($"The change needs sector {number} of track {track}, side {side}, which the image lacks or has damaged, so it is not made.");
            }

            disk.Write(sector, data, sector.DataAddressMark);
        }
    }

    // How many directories do not read, or none when the root does not, which is the same in both orders.
    private static int Damaged(AdfsVolume volume)
    {
        if (!volume.HasRoot) { return 0; }
        int damaged = 0;
        Queue<string> directories = new([""]);
        while (directories.TryDequeue(out string? directory))
        {
            foreach (MediaFile file in volume.List(directory).Where(file => file.IsDirectory))
            {
                if (file.Problem is null) { directories.Enqueue(file.Path); } else { damaged++; }
            }
        }

        return damaged;
    }
}
