// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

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
///   Each sector's ID names the cylinder, the side and its number 0-8. The order the sectors pass the head in, which
///   the image doesn't hold, is taken as their numbers'. Every track must save as those nine sectors, single density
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
    ///  The sectors on each track.
    /// </summary>
    public const int SectorsPerTrack = 9;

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

    private const int TrackLength = SectorsPerTrack * SectorSize;

    /// <summary>
    ///  Gets whether an image's length is a TI disk's: 35 or 40 tracks, one side or two.
    /// </summary>
    /// <param name="length">The image's length.</param>
    /// <returns>Whether it is.</returns>
    public static bool IsImage(int length) => Geometry(length) is not null;

    /// <summary>
    ///  Reads an image.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>The disk.</returns>
    /// <exception cref="InvalidDataException">The image is not a TI disk's length.</exception>
    public static FloppyDisk Read(ReadOnlySpan<byte> image)
    {
        if (Geometry(image.Length) is not (int tracks, int sides))
        {
            throw new InvalidDataException(
                $"A TI disk image is {Length(Tracks, 1):N0} or {Length(Tracks, 2):N0} bytes (40 tracks, one side or "
                    + $"two) or {Length(ShortTracks, 1):N0} or {Length(ShortTracks, 2):N0} (35 tracks).");
        }

        FloppyDisk disk = new();
        for (int side = 0; side < sides; side++)
        {
            for (int cylinder = 0; cylinder < tracks; cylinder++)
            {
                int track = TrackIndex(cylinder, side, tracks) * TrackLength;
                for (int sector = 0; sector < SectorsPerTrack; sector++)
                {
                    ReadOnlySpan<byte> data = image.Slice(track + (sector * SectorSize), SectorSize);
                    disk.Add(cylinder, side, new((byte)cylinder, (byte)side, (byte)sector, data, doubleDensity: false));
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
    ///   The image has 35 tracks a side if the disk has no more, else 40, and two sides if the disk has sectors on
    ///   the second.
    ///  </para>
    /// </remarks>
    /// <param name="disk">The disk.</param>
    /// <returns>The image and its losses.</returns>
    public static EncodedImage Encode(FloppyDisk disk)
    {
        ArgumentNullException.ThrowIfNull(disk);
        int sides = disk.Sides;
        int tracks = disk.Cylinders <= ShortTracks ? ShortTracks : Tracks;
        FloppyLosses losses = new();
        if (disk.Cylinders > Tracks) { losses.Add($"Tracks past {Tracks - 1}", Tracks); }
        byte[] image = new byte[Length(tracks, sides)];
        for (int side = 0; side < sides; side++)
        {
            for (int cylinder = 0; cylinder < tracks; cylinder++)
            {
                Span<byte> track = image.AsSpan(TrackIndex(cylinder, side, tracks) * TrackLength, TrackLength);
                Track(disk, cylinder, side, track, losses);
            }
        }

        return new(image, losses.ToList());
    }

    // The tracks a side and the sides of an image of a length.
    private static (int Tracks, int Sides)? Geometry(int length) => length switch
    {
        Tracks * TrackLength => (Tracks, 1),
        2 * Tracks * TrackLength => (Tracks, 2),
        ShortTracks * TrackLength => (ShortTracks, 1),
        2 * ShortTracks * TrackLength => (ShortTracks, 2),
        _ => null
    };

    private static int Length(int tracks, int sides) => sides * tracks * TrackLength;

    // The track's place in TI's numbering: side 0 from the outside in, then side 1 from the inside out.
    private static int TrackIndex(int cylinder, int side, int tracks) =>
        side == 0 ? cylinder : (2 * tracks) - 1 - cylinder;

    private static void Track(FloppyDisk disk, int cylinder, int side, Span<byte> track, FloppyLosses losses)
    {
        bool[] seen = new bool[SectorsPerTrack];
        foreach (FloppySector sector in disk.Track(cylinder, side))
        {
            int index = sector.Sector;
            if (index >= SectorsPerTrack || seen[index])
            {
                losses.Add($"Sectors other than 0-{SectorsPerTrack - 1}, or repeated", cylinder);
                continue;
            }

            if (sector.Data.Length != SectorSize)
            {
                losses.Add($"Sectors of other than {SectorSize} bytes", cylinder);
                continue;
            }

            seen[index] = true;
            if (sector.DoubleDensity) { losses.Add("Double-density sectors", cylinder); }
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
            losses.Add($"Sectors 0-{SectorsPerTrack - 1} missing, which the image writes as zeros", cylinder);
        }
    }
}
