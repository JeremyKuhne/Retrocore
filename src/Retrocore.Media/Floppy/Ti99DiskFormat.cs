// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media.Floppy;

/// <summary>
///  Reads and writes TI-99/4A sector dumps (<c>.dsk</c>): a disk's 256-byte sectors in the order TI numbers them, with
///  no header.
/// </summary>
/// <remarks>
///  <para>
///   The TI disk controller writes single density (FM), 9 sectors of 256 bytes a track, numbered 0-8, on 40 tracks a
///   side, or 35 on some disks (<i>Software Specification for the 99/4 Disk Peripheral</i> V2.0, §6; PHP1240 Disk
///   Memory System manual). TI numbers a disk's sectors as if it were linear: sector 0 is track 0's sector 0 and sector
///   359 track 39's sector 8 (§6), and a second side's go on outward from its last track, sector 360 on side 1's last
///   track and sector 719 on its first (PHP1240 manual). The image holds them in that order: 92,160 bytes for a
///   single-sided disk of 40 tracks, 184,320 for a double-sided one, and 80,640 and 161,280 for 35 tracks.
///  </para>
///  <para>
///   The later controllers write double density (MFM) too, of the same sectors numbered the same way: 18 a track
///   (<i>9900 Disk Controller Card</i> manual; <i>Myarc Disk Controller CRU Informations</i>) or, on Myarc's and TI's
///   own double-density card, 16 (Myarc's <i>Disk Memory System</i> manual, DDCC-1, which calls it TI's standard).
///   Drives with 80 tracks a side take either density.
///  </para>
///  <para>
///   A length alone may be more than one disk's: 184,320 bytes are a double-sided disk or a double-density one. The
///   first sector tells them apart, as a formatted disk's has the disk's geometry: its sectors in bytes 10-11, its
///   sectors a track in 12, <c>DSK</c> in 13-15, and its tracks a side, sides and density in 17-19. Without one that
///   fits the length, a disk is taken as single density with 40 tracks or 35, else as one of 40 tracks, else as double
///   density of 80.
///  </para>
///  <para>
///   Each sector's ID names the cylinder, the side and its number from 0. The order the sectors pass the head in, which
///   the image doesn't hold, is taken as their numbers'. Every track must save as its sectors, of the disk's density
///   with the <c>$FB</c> mark, no CRC errors and IDs naming where they are; anything else is listed as lost.
///  </para>
/// </remarks>
public static class Ti99DiskFormat
{
    /// <summary>
    ///  The format's name.
    /// </summary>
    public const string Name = "TI99";

    /// <summary>
    ///  The sectors on each single-density track.
    /// </summary>
    public const int SectorsPerTrack = 9;

    /// <summary>
    ///  The sectors on each double-density track.
    /// </summary>
    public const int DoubleDensitySectorsPerTrack = 18;

    /// <summary>
    ///  The sectors on each double-density track as TI's own double-density card has them, and Myarc's may.
    /// </summary>
    public const int ShortDoubleDensitySectorsPerTrack = 16;

    /// <summary>
    ///  The sector size.
    /// </summary>
    public const int SectorSize = 256;

    /// <summary>
    ///  The tracks on each side of a disk with 40.
    /// </summary>
    public const int Tracks = 40;

    /// <summary>
    ///  The tracks on each side of a disk with 35.
    /// </summary>
    public const int ShortTracks = 35;

    /// <summary>
    ///  The tracks on each side of a disk with 80.
    /// </summary>
    public const int LongTracks = 80;

    // The tracks past 39 that a disk may have something on and still be taken as one of 40, by this model's choice.
    private const int SpareTracks = 3;

    // Every disk an image may be, those an image without a telling first sector is taken for first.
    private static readonly (int SectorsPerTrack, int Tracks, int Sides)[] s_geometries =
    [
        (SectorsPerTrack, Tracks, 1),
        (SectorsPerTrack, Tracks, 2),
        (SectorsPerTrack, ShortTracks, 1),
        (SectorsPerTrack, ShortTracks, 2),
        (DoubleDensitySectorsPerTrack, Tracks, 2),
        (DoubleDensitySectorsPerTrack, Tracks, 1),
        (ShortDoubleDensitySectorsPerTrack, Tracks, 1),
        (ShortDoubleDensitySectorsPerTrack, Tracks, 2),
        (DoubleDensitySectorsPerTrack, LongTracks, 2),
        (DoubleDensitySectorsPerTrack, LongTracks, 1),
        (ShortDoubleDensitySectorsPerTrack, LongTracks, 2),
        (ShortDoubleDensitySectorsPerTrack, LongTracks, 1),
        (SectorsPerTrack, LongTracks, 1),
        (SectorsPerTrack, LongTracks, 2),
    ];

    /// <summary>
    ///  Gets whether an image's length is a TI disk's.
    /// </summary>
    /// <param name="length">The image's length.</param>
    /// <returns>Whether it is.</returns>
    public static bool IsImage(int length) => s_geometries.Any(geometry => Length(geometry) == length);

    /// <summary>
    ///  Reads an image.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>The disk.</returns>
    /// <exception cref="InvalidDataException">The image is not a TI disk's length.</exception>
    public static FloppyDisk Read(ReadOnlySpan<byte> image)
    {
        if (Geometry(image) is not { } geometry)
        {
            IEnumerable<string> lengths = s_geometries.Select(Length).Distinct().Order().Select(length => $"{length:N0}");
            throw new InvalidDataException($"A TI disk image is one of {string.Join("; ", lengths)} bytes.");
        }

        (int sectors, int tracks, int sides) = geometry;
        bool doubleDensity = sectors != SectorsPerTrack;
        FloppyDisk disk = new();
        for (int side = 0; side < sides; side++)
        {
            for (int cylinder = 0; cylinder < tracks; cylinder++)
            {
                int track = TrackIndex(cylinder, side, tracks) * sectors * SectorSize;
                for (int sector = 0; sector < sectors; sector++)
                {
                    ReadOnlySpan<byte> data = image.Slice(track + (sector * SectorSize), SectorSize);
                    disk.Add(cylinder, side, new((byte)cylinder, (byte)side, (byte)sector, data, doubleDensity));
                }
            }
        }

        return disk;
    }

    /// <summary>
    ///  Writes a disk as an image, listing what it cannot hold.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The image has the sectors a track and the density of the disk's track 0, 35 tracks a side if a single-density
    ///   disk has no more, else 40, or 80 if the disk has more than 43, and two sides if the disk has sectors on the
    ///   second.
    ///  </para>
    /// </remarks>
    /// <param name="disk">The disk.</param>
    /// <returns>The image and its losses.</returns>
    public static EncodedImage Encode(FloppyDisk disk)
    {
        ArgumentNullException.ThrowIfNull(disk);
        (int SectorsPerTrack, int Tracks, int Sides) geometry = GeometryOf(disk);
        (int sectors, int tracks, _) = geometry;
        FloppyLosses losses = new();
        for (int cylinder = tracks; cylinder < disk.Cylinders; cylinder++)
        {
            losses.Add($"Tracks past {tracks - 1}", cylinder);
        }

        byte[] image = new byte[Length(geometry)];
        int trackLength = sectors * SectorSize;
        for (int side = 0; side < disk.Sides; side++)
        {
            for (int cylinder = 0; cylinder < tracks; cylinder++)
            {
                Span<byte> track = image.AsSpan(TrackIndex(cylinder, side, tracks) * trackLength, trackLength);
                Track(disk, cylinder, side, track, losses);
            }
        }

        if (Geometry(image) != geometry)
        {
            losses.Add(
                $"The disk's {sectors} sectors a track and {tracks} tracks, which its first sector doesn't tell, as a "
                    + "formatted disk's does.");
        }

        return new(image, losses.ToList());
    }

    /// <summary>
    ///  Gets the geometry that a disk's image has.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <returns>Its sectors a track, its tracks a side and its sides.</returns>
    internal static (int SectorsPerTrack, int Tracks, int Sides) GeometryOf(FloppyDisk disk)
    {
        int sectors = SectorsOn(disk);
        int tracks = disk.Cylinders > Tracks + SpareTracks ? LongTracks : Tracks;
        if (sectors == SectorsPerTrack && disk.Cylinders <= ShortTracks) { tracks = ShortTracks; }
        return (sectors, tracks, disk.Sides);
    }

    /// <summary>
    ///  Finds a sector of a disk by its number in the disk's image.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="geometry">Its geometry (<see cref="GeometryOf"/>).</param>
    /// <param name="index">The sector's number in the image.</param>
    /// <returns>The sector, or null when the disk lacks it.</returns>
    internal static FloppySector? SectorAt(FloppyDisk disk, (int SectorsPerTrack, int Tracks, int Sides) geometry, int index)
    {
        (int track, int number) = Math.DivRem(index, geometry.SectorsPerTrack);
        (int cylinder, int side) = track < geometry.Tracks ? (track, 0) : ((2 * geometry.Tracks) - 1 - track, 1);
        return disk.Track(cylinder, side).FirstOrDefault(sector => sector.Sector == number && sector.Data.Length == SectorSize);
    }

    // The sectors a track of the disk, by its first: 9 in single density, and in double 16, or 18 with sectors past 15.
    private static int SectorsOn(FloppyDisk disk)
    {
        IReadOnlyList<FloppySector> track = disk.Track(0, 0);
        if (!track.Any(sector => sector.DoubleDensity)) { return SectorsPerTrack; }
        return track.Any(sector => sector.Sector >= ShortDoubleDensitySectorsPerTrack)
            ? DoubleDensitySectorsPerTrack
            : ShortDoubleDensitySectorsPerTrack;
    }

    // The disk an image is of: the one its first sector tells, else the first of its length.
    private static (int SectorsPerTrack, int Tracks, int Sides)? Geometry(ReadOnlySpan<byte> image)
    {
        (int SectorsPerTrack, int Tracks, int Sides)? found = null;
        foreach ((int SectorsPerTrack, int Tracks, int Sides) geometry in s_geometries)
        {
            if (Length(geometry) != image.Length) { continue; }
            if (IsTold(image, geometry)) { return geometry; }
            found ??= geometry;
        }

        return found;
    }

    // Whether the first sector is a formatted disk's of a geometry; a 0 for the tracks, sides or density is taken as left
    // out.
    private static bool IsTold(ReadOnlySpan<byte> image, (int SectorsPerTrack, int Tracks, int Sides) geometry)
    {
        int density = geometry.SectorsPerTrack == SectorsPerTrack ? 1 : 2;
        return BinaryPrimitives.ReadUInt16BigEndian(image[10..]) == image.Length / SectorSize
            && image[12] == geometry.SectorsPerTrack
            && image[13..16].SequenceEqual("DSK"u8)
            && (image[17] == 0 || image[17] == geometry.Tracks)
            && (image[18] == 0 || image[18] == geometry.Sides)
            && (image[19] == 0 || image[19] == density);
    }

    private static int Length((int SectorsPerTrack, int Tracks, int Sides) geometry) =>
        geometry.SectorsPerTrack * geometry.Tracks * geometry.Sides * SectorSize;

    // The track's place in TI's numbering: side 0 from the outside in, then side 1 from the inside out.
    private static int TrackIndex(int cylinder, int side, int tracks) =>
        side == 0 ? cylinder : (2 * tracks) - 1 - cylinder;

    private static void Track(FloppyDisk disk, int cylinder, int side, Span<byte> track, FloppyLosses losses)
    {
        int sectors = track.Length / SectorSize;
        bool doubleDensity = sectors != SectorsPerTrack;
        bool[] seen = new bool[sectors];
        foreach (FloppySector sector in disk.Track(cylinder, side))
        {
            int index = sector.Sector;
            if (index >= sectors || seen[index])
            {
                losses.Add($"Sectors other than 0-{sectors - 1}, or repeated", cylinder);
                continue;
            }

            if (sector.Data.Length != SectorSize)
            {
                losses.Add($"Sectors of other than {SectorSize} bytes", cylinder);
                continue;
            }

            seen[index] = true;
            if (sector.DoubleDensity != doubleDensity)
            {
                losses.Add($"{(sector.DoubleDensity ? "Double" : "Single")}-density sectors", cylinder);
            }

            if (sector.DataAddressMark != 0xFB) { losses.Add("Data address marks other than $FB", cylinder); }
            if (sector.CrcError) { losses.Add("Sectors with CRC errors", cylinder); }
            if (sector.Track != cylinder || sector.Side != side)
            {
                losses.Add("Sector IDs naming another track or side", cylinder);
            }

            sector.Data.CopyTo(track[(index * SectorSize)..]);
        }

        if (seen.Contains(value: false))
        {
            losses.Add($"Sectors 0-{sectors - 1} missing, which the image writes as zeros", cylinder);
        }
    }
}
