// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Floppy;

/// <summary>
///  Reads and writes images of 8-inch single-density disks in IBM's 3740 format, by their sectors alone: 77 tracks of
///  sectors 1-26 in order, 128 bytes each, with no header.
/// </summary>
/// <remarks>
///  <para>
///   The format is the one CP/M was distributed on. IMSAI's <i>Floppy Disk System</i> manual (1977, pp. 1-10 and 1-11)
///   describes it.
///  </para>
///  <para>
///   Every track must save as those 26 sectors, in single density with the <c>$FB</c> mark, no CRC errors and IDs
///   naming where they are; anything else is listed as lost.
///  </para>
/// </remarks>
public static class Ibm3740Format
{
    /// <summary>
    ///  The format's name.
    /// </summary>
    public const string Name = "3740";

    /// <summary>
    ///  The tracks.
    /// </summary>
    public const int Tracks = 77;

    /// <summary>
    ///  The sectors on each track.
    /// </summary>
    public const int SectorsPerTrack = 26;

    /// <summary>
    ///  The sector size.
    /// </summary>
    public const int SectorSize = 128;

    /// <summary>
    ///  An image's length.
    /// </summary>
    public const int Length = Tracks * TrackLength;

    private const int TrackLength = SectorsPerTrack * SectorSize;

    /// <summary>
    ///  Gets whether a file has the length of such an image.
    /// </summary>
    /// <param name="length">The file's length.</param>
    /// <returns>Whether it does.</returns>
    public static bool IsImage(long length) => length == Length;

    /// <summary>
    ///  Reads an image.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>The disk.</returns>
    /// <exception cref="InvalidDataException">The image is not an 8-inch single-density disk's length.</exception>
    public static FloppyDisk Read(ReadOnlySpan<byte> image)
    {
        if (image.Length != Length)
        {
            throw new InvalidDataException($"An 8-inch single-density disk image is {Length:N0} bytes.");
        }

        FloppyDisk disk = new();
        for (int cylinder = 0; cylinder < Tracks; cylinder++)
        {
            foreach (FloppySector sector in Sectors(cylinder, image.Slice(cylinder * TrackLength, TrackLength)))
            {
                disk.Add(cylinder, side: 0, sector);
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
        FloppyLosses losses = new();
        if (disk.Cylinders > Tracks) { losses.Add($"Tracks past {Tracks - 1}", Tracks); }
        if (disk.Sides > 1) { losses.Add("The second side."); }
        byte[] image = new byte[Length];
        for (int cylinder = 0; cylinder < Tracks; cylinder++)
        {
            Track(disk, cylinder, image.AsSpan(cylinder * TrackLength, TrackLength), losses);
        }

        return new(image, losses.ToList());
    }

    private static List<FloppySector> Sectors(int cylinder, ReadOnlySpan<byte> track)
    {
        List<FloppySector> sectors = [];
        for (int index = 0; index < SectorsPerTrack; index++)
        {
            ReadOnlySpan<byte> data = track.Slice(index * SectorSize, SectorSize);
            sectors.Add(new((byte)cylinder, side: 0, (byte)(index + 1), data, doubleDensity: false));
        }

        return sectors;
    }

    private static void Track(FloppyDisk disk, int cylinder, Span<byte> track, FloppyLosses losses)
    {
        bool[] seen = new bool[SectorsPerTrack];
        foreach (FloppySector sector in disk.Track(cylinder, side: 0))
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
            if (sector.DoubleDensity) { losses.Add("Double-density sectors", cylinder); }
            if (sector.DataAddressMark != 0xFB) { losses.Add("Data address marks other than $FB", cylinder); }
            if (sector.CrcError) { losses.Add("Sectors with CRC errors", cylinder); }
            if (sector.Track != cylinder || sector.Side != 0)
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
