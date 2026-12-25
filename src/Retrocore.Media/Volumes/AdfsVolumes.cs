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
    ///  Reads a hard disk's sectors, from an image that has them in another form.
    /// </summary>
    /// <param name="sectors">The sectors.</param>
    /// <param name="format">The image's format.</param>
    /// <param name="container">Makes the image with its sectors changed.</param>
    /// <returns>The reading, or null when it holds no such volume.</returns>
    internal static MediaReading? Contained(byte[] sectors, string format, Func<byte[], byte[]> container) =>
        AdfsVolume.IsVolume(sectors) && AdfsDiskFormat.Sectors(sectors) <= MostSectors
            ? new(format, [AdfsVolume.Read(sectors, isFloppy: false, container)], [])
            : null;

    /// <summary>
    ///  Reads an image of sectors, with no header.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <param name="kind">Its extension in capitals, without the period, or an empty string.</param>
    /// <returns>The reading, or null when it holds no such volume.</returns>
    internal static MediaReading? Read(byte[] image, string kind)
    {
        if (!AdfsVolume.IsVolume(image)) { return null; }
        int sectors = AdfsDiskFormat.Sectors(image);
        int length = sectors * AdfsDiskFormat.SectorSize;
        if (AdfsDiskFormat.Shape(sectors) is not { } shape)
        {
            return sectors > MostSectors ? null : new(HardDisk, [AdfsVolume.Read(image, isFloppy: false, InOrder)], []);
        }

        if (shape.Sides == 1)
        {
            return new(AdfsDiskFormat.Name, [AdfsVolume.Read(image, isFloppy: true, InOrder)], []);
        }

        // The map and the root directory are on the first track, which both orders start with: the right one is that in which
        // more of the other directories read. When that does not tell, the extension does. A disk that may have been read in
        // the wrong order is not changed, as what is free in one order is another file's in the other.
        AdfsVolume ordered = Ordered(doubt: null);
        AdfsVolume inTurn = InTurn(doubt: null);
        int more = Directories(ordered) - Directories(inTurn);
        bool isOrdered = more > 0 || (more == 0 && kind == AdfsDiskFormat.Name);
        if (more == 0 && kind != AdfsDiskFormat.InterleavedName && ordered.HasFilesPast(AdfsDiskFormat.SectorsPerTrack))
        {
            const string Doubt = "Nothing on the disk says in which order its image has the two sides, so it is not changed. "
                + "If the image has the two sides of each track in turn, give it the extension .adl.";

            ordered = Ordered(Doubt);
            inTurn = InTurn(Doubt);
        }

        return isOrdered
            ? new(AdfsDiskFormat.Name, [ordered], [])
            : new(AdfsDiskFormat.InterleavedName, [inTurn], []);

        AdfsVolume Ordered(string? doubt) =>
            AdfsVolume.Read(image, isFloppy: true, changed => Same(With(changed), AdfsDiskFormat.Name), doubt: doubt);

        AdfsVolume InTurn(string? doubt) => AdfsVolume.Read(
            AdfsDiskFormat.Reorder(Whole(image), toImage: false),
            isFloppy: true,
            changed => Same(With(AdfsDiskFormat.Reorder(changed, toImage: true)), AdfsDiskFormat.InterleavedName),
            isCut: IsCut,
            doubt: doubt);

        // A change can take away the directory that told the order.
        byte[] Same(byte[] changed, string format) => Read(changed, kind)?.Format is { } now && now != format
            ? throw new IOException("Without this directory nothing on the disk would say which order its image has the sides in. Convert it to another format to make this change.")
            : changed;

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
    ///  Says what an image lacks that another format would have as zeros.
    /// </summary>
    /// <param name="reading">The image's reading.</param>
    /// <returns>What it lacks.</returns>
    internal static IReadOnlyList<string> Losses(MediaReading reading) =>
        reading.Volumes[0] is AdfsVolume volume && volume.CutFile is { } cut
            ? [$"The image ends before {cut} does: what it lacks would be zeros."]
            : [];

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

    // How many directories read besides the root, or none when it does not, which is the same in both orders.
    private static int Directories(AdfsVolume volume)
    {
        if (!volume.HasRoot) { return 0; }
        int count = 0;
        Queue<string> directories = new([""]);
        while (directories.TryDequeue(out string? directory))
        {
            foreach (MediaFile file in volume.List(directory).Where(file => file.IsDirectory && file.Problem is null))
            {
                directories.Enqueue(file.Path);
                count++;
            }
        }

        return count;
    }
}
