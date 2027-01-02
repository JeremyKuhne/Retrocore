// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Floppy;

/// <summary>
///  Reads and writes an IBM PC disk's sectors as <c>.img</c> and <c>.ima</c> files have them: each cylinder's side 0, then
///  its side 1, every track's 512-byte sectors from 1 up, with no header.
/// </summary>
/// <remarks>
///  <para>
///   The disks are those of 160K, 180K, 320K and 360K, of 40 tracks, and of 720K, 1.2 MB and 1.44 MB, of 80. The file
///   doesn't say which it is. The disk's boot sector does from MS-DOS 2 on, in the fields that an Atari ST's has too
///   (<see cref="StDiskFormat"/>), and is believed when the length agrees, which lets other shapes in, such as one side
///   of 80 tracks. Otherwise the length decides, as each of the disks has its own.
///  </para>
///  <para>
///   A save lists what isn't such sectors as lost, in double density with the <c>$FB</c> mark, no CRC errors and IDs
///   naming their own track and side.
///  </para>
/// </remarks>
public static class PcDiskFormat
{
    /// <summary>
    ///  The format's name.
    /// </summary>
    public const string Name = "PC";

    // The first cylinder that is past what a 40-track drive reaches.
    private const int PastFortyTracks = 43;

    /// <summary>
    ///  Gets whether an image is as long as an IBM PC's disk.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>Whether it is.</returns>
    public static bool IsImage(ReadOnlySpan<byte> image) => Find(image) is not null;

    /// <summary>
    ///  Reads an image.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>The disk.</returns>
    /// <exception cref="InvalidDataException">The image's length is no IBM PC disk's.</exception>
    public static FloppyDisk Read(ReadOnlySpan<byte> image)
    {
        StGeometry geometry = Find(image) ?? throw new InvalidDataException(
            $"An IBM PC disk's image holds 160K, 180K, 320K, 360K, 720K, 1.2 MB or 1.44 MB, and {image.Length:N0} bytes are no "
                + "such disk.");

        return geometry.Read(image);
    }

    /// <summary>
    ///  Writes a disk as an image, listing what it cannot hold.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <returns>The image and its losses.</returns>
    public static EncodedImage Encode(FloppyDisk disk)
    {
        ArgumentNullException.ThrowIfNull(disk);
        FloppyLosses losses = new();
        StGeometry geometry = GeometryFor(disk);
        byte[] image = geometry.Write(disk, losses);
        if (Find(image) is { } found && found != geometry)
        {
            losses.Add(
                $"The disk's shape: it has {geometry.Cylinders} tracks on {geometry.Sides} side(s), and its boot "
                    + $"sector makes this image one of {found.Cylinders} tracks on {found.Sides}.");
        }

        return new(image, losses.ToList());
    }

    /// <summary>
    ///  Finds the geometry of sectors with no header: what the disk's boot sector says if that is their length, and
    ///  otherwise the disk whose length it is.
    /// </summary>
    /// <param name="image">The sectors.</param>
    /// <returns>The geometry, or null if there is none.</returns>
    internal static StGeometry? Find(ReadOnlySpan<byte> image)
    {
        if (StGeometry.InBootSector(image) is { } said && said.Length == image.Length) { return said; }
        foreach (PcDiskShape shape in PcDiskShape.All)
        {
            if (shape.Disk.Length == image.Length) { return shape.Disk; }
        }

        return null;
    }

    /// <summary>
    ///  Gets whether an extension is one of an IBM PC disk's images. Other computers' disks have the first too.
    /// </summary>
    /// <param name="kind">The extension, in capitals and without its dot.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsPcExtension(string kind) => kind is "IMG" or "IMA";

    /// <summary>
    ///  Gets whether a disk's tracks are an IBM PC's more than a Kaypro's: 512-byte sectors from 1 to 8 or more, and none
    ///  numbered 0.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <returns>Whether they are.</returns>
    public static bool HasTracks(FloppyDisk disk)
    {
        ArgumentNullException.ThrowIfNull(disk);
        bool isFromZero = disk.Tracks().Any(track => track.Sectors.Any(
            sector => sector.Sector == 0 && sector.Data.Length == StGeometry.SectorSize));

        bool isFull = disk.Tracks().Any(track => Enumerable.Range(1, StGeometry.FewestSectors).All(
            number => track.Sectors.Any(sector => sector.Sector == number && sector.Data.Length == StGeometry.SectorSize)));

        return isFull && !isFromZero;
    }

    /// <summary>
    ///  Gets whether a disk's sectors look like an IBM PC's and not an Atari ST's, which can have the same file system:
    ///  the boot sector starts with a jump of the 8088's and ends with the PC's mark, or the tables are those of a 40-track
    ///  disk, as MS-DOS 1's are, whose boot sector has no mark.
    /// </summary>
    /// <param name="image">The sectors, of which the start is enough for the boot sector's mark.</param>
    /// <returns>Whether they do.</returns>
    internal static bool IsPc(ReadOnlySpan<byte> image) =>
        (image.Length >= StGeometry.SectorSize && image[0] is 0xEB or 0xE9 && image[510] == 0x55 && image[511] == 0xAA)
            || PcDiskShape.OfTables(image) is not null;

    // The disk that holds another's tracks: the boot sector's own shape when that holds them. A disk with as many
    // cylinders as its boot sector says keeps its own shape, though, if FORMAT makes that one too.
    private static StGeometry GeometryFor(FloppyDisk disk)
    {
        StGeometry own = StGeometry.Of(disk);
        FloppySector? boot = disk.Track(0, 0).FirstOrDefault(sector => sector.Sector == 1);
        if (boot is not null && StGeometry.InBootSector(boot.Data) is { } said && said.Holds(own))
        {
            return said.Cylinders == own.Cylinders && PcDiskShape.All.Any(shape => shape.Disk == own) ? own : said;
        }

        // A copy-protected disk can have a track or two more than FORMAT makes, or a track with a sector more.
        int cylinders = own.Cylinders < PastFortyTracks && own.SectorsPerTrack <= StGeometry.MostSectors ? 40 : 80;
        int sides = cylinders == 40 ? own.Sides : 2;
        int sectors = own.SectorsPerTrack switch
        {
            <= 8 when cylinders == 40 => 8,
            <= StGeometry.MostSectors => 9,
            <= 15 => 15,
            _ => 18
        };

        return new(cylinders, sides, sectors);
    }
}
