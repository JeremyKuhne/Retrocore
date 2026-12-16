// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Floppy;

/// <summary>
///  Reads and writes Coleco Adam disk images (<c>.dsk</c>): 40 tracks of eight 512-byte sectors, each track's sectors
///  1-8 in order, with no header.
/// </summary>
/// <remarks>
///  <para>
///   As MAME 0.289's <c>adam_dsk.cpp</c> (BSD-3-Clause, copyright holder AJR), whose license THIRD-PARTY-NOTICES
///   carries, lays them: a 160K image is one side, 163,840 bytes; a 320K image is two, all of side 0's tracks then all
///   of side 1's, 327,680 bytes. The sectors are in their numbers' order on each track, in double density; the disk
///   drive's firmware interleaves EOS's blocks over them (1, 6, 3, 8, 5, 2, 7, 4), so the image holds a block's two
///   halves where the firmware put them.
///  </para>
///  <para>
///   Every track must save as those eight sectors, in double density with the <c>$FB</c> mark, no CRC errors and IDs
///   naming where they are; anything else is listed as lost.
///  </para>
/// </remarks>
public static class AdamDiskFormat
{
    /// <summary>
    ///  The format's name.
    /// </summary>
    public const string Name = "ADAM";

    /// <summary>
    ///  The sectors on each track.
    /// </summary>
    public const int SectorsPerTrack = 8;

    /// <summary>
    ///  The sector size.
    /// </summary>
    public const int SectorSize = 512;

    /// <summary>
    ///  The tracks on each side.
    /// </summary>
    public const int Tracks = 40;

    /// <summary>
    ///  A single-sided (160K) disk's length.
    /// </summary>
    public const int SingleSidedLength = Tracks * SectorsPerTrack * SectorSize;

    /// <summary>
    ///  A double-sided (320K) disk's length.
    /// </summary>
    public const int DoubleSidedLength = 2 * SingleSidedLength;

    /// <summary>
    ///  The byte of a track's first ID field after the index hole, as the Adam formats a disk: 100 gap bytes, 12
    ///  zeros and three sync bytes (MAME's track description).
    /// </summary>
    public const int FirstIdByte = 115;

    /// <summary>
    ///  The bytes from one ID field to the next: the ID field, a 22-byte gap, 12 zeros, three sync bytes, the data
    ///  field (mark, 512 bytes and CRC), then the next sector's 100-byte gap, 12 zeros and three sync bytes.
    /// </summary>
    public const int SectorPitch = 674;

    private const int TrackLength = SectorsPerTrack * SectorSize;

    /// <summary>
    ///  Gets whether an image's length is an Adam disk's.
    /// </summary>
    /// <param name="length">The image's length.</param>
    /// <returns>Whether it is.</returns>
    public static bool IsImage(int length) => length is SingleSidedLength or DoubleSidedLength;

    /// <summary>
    ///  Reads an image.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>The disk.</returns>
    /// <exception cref="InvalidDataException">The image is not an Adam disk's length.</exception>
    public static FloppyDisk Read(ReadOnlySpan<byte> image)
    {
        if (!IsImage(image.Length))
        {
            throw new InvalidDataException(
                $"An Adam disk image is {SingleSidedLength:N0} bytes (160K) or {DoubleSidedLength:N0} (320K).");
        }

        int sides = image.Length == DoubleSidedLength ? 2 : 1;
        FloppyDisk disk = new();
        for (int cylinder = 0; cylinder < Tracks; cylinder++)
        {
            for (int side = 0; side < sides; side++)
            {
                int track = Offset(cylinder, side);
                for (int sector = 0; sector < SectorsPerTrack; sector++)
                {
                    ReadOnlySpan<byte> data = image.Slice(track + (sector * SectorSize), SectorSize);
                    disk.Add(
                        cylinder,
                        side,
                        new((byte)cylinder, (byte)side, (byte)(sector + 1), data, doubleDensity: true));
                }
            }
        }

        return disk;
    }

    /// <summary>
    ///  Writes a disk as an image, listing what it cannot hold.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <returns>The image and its losses.</returns>
    public static EncodedImage Encode(FloppyDisk disk)
    {
        ArgumentNullException.ThrowIfNull(disk);
        int sides = Math.Min(disk.Sides, 2);
        FloppyLosses losses = new();
        if (disk.Cylinders > Tracks) { losses.Add($"Tracks past {Tracks - 1}", Tracks); }
        if (disk.Sides > 2) { losses.Add("Sides past the second."); }
        byte[] image = new byte[sides * Tracks * TrackLength];
        for (int cylinder = 0; cylinder < Tracks; cylinder++)
        {
            for (int side = 0; side < sides; side++)
            {
                Track(disk, cylinder, side, image.AsSpan(Offset(cylinder, side), TrackLength), losses);
            }
        }

        return new(image, losses.ToList());
    }

    // Where a track starts in an image: each side's tracks in turn.
    private static int Offset(int cylinder, int side) => ((side * Tracks) + cylinder) * TrackLength;

    private static void Track(FloppyDisk disk, int cylinder, int side, Span<byte> track, FloppyLosses losses)
    {
        bool[] seen = new bool[SectorsPerTrack];
        foreach (FloppySector sector in disk.Track(cylinder, side))
        {
            int index = sector.Sector - 1;
            if (index is < 0 or >= SectorsPerTrack || seen[index])
            {
                losses.Add($"Sectors other than 1-{SectorsPerTrack}, or repeated", cylinder);
                continue;
            }

            if (sector.Data.Length != SectorSize)
            {
                losses.Add($"Sectors of other than {SectorSize} bytes", cylinder);
                continue;
            }

            seen[index] = true;
            if (!sector.DoubleDensity) { losses.Add("Single-density sectors", cylinder); }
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
            losses.Add($"Sectors 1-{SectorsPerTrack} missing, which the image writes as zeros", cylinder);
        }
    }
}
