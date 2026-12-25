// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media.Floppy;

namespace Retrocore.Media.Acorn;

/// <summary>
///  Reads and writes the images of the floppy disks of Acorn's Advanced Disc Filing System (ADFS): <c>.adf</c>, the
///  sectors in the file system's order, and <c>.adl</c>, a two-sided disk's with the two sides of each track in turn.
/// </summary>
/// <remarks>
///  <para>
///   A track is 16 sectors of 256 bytes in double density (MFM), numbered 0-15, with the track and the side in each ID, as
///   the <em>Advanced Reference Manual for the BBC Master</em>, "ADFS", gives it. The <em>Advanced Disc Filing System User
///   Guide</em> (Acorn, 1985), "AFORM", has the three shapes: 40 tracks on one side, 80 on one, and 80 on both. The file
///   system numbers a two-sided disk's sectors over all of side 0 and then all of side 1.
///  </para>
///  <para>
///   No document describes the image formats. That an <c>.adl</c> has the sides in turn is what the directories of real
///   disks' images say, whose sectors are found only so.
///  </para>
/// </remarks>
public static class AdfsDiskFormat
{
    /// <summary>
    ///  The format of an image that has its sectors in the file system's order, as a reading names it.
    /// </summary>
    public const string Name = "ADF";

    /// <summary>
    ///  The format of a two-sided disk's image with the sides of each track in turn, as a reading names it.
    /// </summary>
    public const string InterleavedName = "ADL";

    /// <summary>
    ///  The sectors on a track.
    /// </summary>
    public const int SectorsPerTrack = 16;

    /// <summary>
    ///  The bytes in a sector.
    /// </summary>
    public const int SectorSize = 256;

    /// <summary>
    ///  The sectors of the largest disk, of 80 tracks on two sides.
    /// </summary>
    internal const int LargestSectors = 2 * 80 * SectorsPerTrack;

    // Where the free space map counts the disk's sectors, in three bytes.
    private const int CountAt = 252;
    private const int TrackSize = SectorsPerTrack * SectorSize;

    /// <summary>
    ///  Gets the shape of a floppy disk.
    /// </summary>
    /// <param name="sectors">How many sectors the disk's free space map counts.</param>
    /// <returns>Its tracks on a side and its sides, or null when no floppy disk has so many.</returns>
    internal static (int Tracks, int Sides)? Shape(int sectors) => sectors switch
    {
        40 * SectorsPerTrack => (40, 1),
        80 * SectorsPerTrack => (80, 1),
        LargestSectors => (80, 2),
        _ => null
    };

    /// <summary>
    ///  Gets how many sectors an image's free space map says that its disk has.
    /// </summary>
    /// <param name="image">The image, or the start of it.</param>
    /// <returns>The count.</returns>
    internal static int Sectors(ReadOnlySpan<byte> image) =>
        BinaryPrimitives.ReadInt32LittleEndian(image[(CountAt - 1)..]) >>> 8;

    /// <summary>
    ///  Puts the sectors of an image in the file system's order, or back.
    /// </summary>
    /// <param name="sectors">The sectors, of a whole two-sided disk.</param>
    /// <param name="toImage">Whether they go to an <c>.adl</c> image's order, rather than from it.</param>
    /// <returns>The sectors in the other order.</returns>
    internal static byte[] Reorder(ReadOnlySpan<byte> sectors, bool toImage)
    {
        byte[] result = new byte[LargestSectors * SectorSize];
        for (int track = 0; track < 160; track++)
        {
            int inImage = ((track % 80) * 2) + (track / 80);
            (int from, int to) = toImage ? (track, inImage) : (inImage, track);
            sectors.Slice(from * TrackSize, TrackSize).CopyTo(result.AsSpan(to * TrackSize));
        }

        return result;
    }

    /// <summary>
    ///  Reads an image. Sectors that it leaves off its end read as zeros, and what follows the disk is not read.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <param name="format"><see cref="Name"/> or <see cref="InterleavedName"/>.</param>
    /// <returns>The disk.</returns>
    /// <exception cref="InvalidDataException">The image is not of a disk of one of the three shapes.</exception>
    public static FloppyDisk Read(ReadOnlySpan<byte> image, string format)
    {
        int sectors = image.Length < 2 * SectorSize ? 0 : Sectors(image);
        if (Shape(sectors) is not { } shape)
        {
            // Its size says it, when it has no file system: the smallest disk that holds it.
            int count = (image.Length + SectorSize - 1) / SectorSize;
            sectors = format == InterleavedName || count > 1280 ? LargestSectors : count > 640 ? 1280 : 640;
            shape = Shape(sectors) ?? (0, 0);
            if (image.IsEmpty || image.Length > sectors * SectorSize)
            {
                throw new InvalidDataException("An ADFS floppy disk's image is of 160K, 320K or 640K.");
            }
        }

        byte[] whole = new byte[sectors * SectorSize];
        image[..Math.Min(image.Length, whole.Length)].CopyTo(whole);
        if (shape.Sides == 2 && format == InterleavedName) { whole = Reorder(whole, toImage: false); }
        FloppyDisk disk = new();
        for (int index = 0; index < sectors; index++)
        {
            (int track, int side, int sector) = Place(index, shape.Tracks);
            disk.Add(track, side, new((byte)track, (byte)side, (byte)sector, whole.AsSpan(index * SectorSize, SectorSize), doubleDensity: true));
        }

        return disk;
    }

    /// <summary>
    ///  Gets where a sector is on a disk.
    /// </summary>
    /// <param name="index">The file system's number for it.</param>
    /// <param name="tracks">The tracks on a side.</param>
    /// <returns>Its track, side and number.</returns>
    internal static (int Track, int Side, int Sector) Place(int index, int tracks)
    {
        (int track, int sector) = Math.DivRem(index, SectorsPerTrack);
        return (track % tracks, track / tracks, sector);
    }

    /// <summary>
    ///  Finds a sector on a disk.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="index">The file system's number for it.</param>
    /// <param name="tracks">The tracks on a side.</param>
    /// <returns>The sector, or null when the disk lacks it.</returns>
    internal static FloppySector? Find(FloppyDisk disk, int index, int tracks)
    {
        (int track, int side, int number) = Place(index, tracks);
        return disk.Track(track, side).FirstOrDefault(sector => sector.Sector == number && IsAdfs(sector));
    }

    /// <summary>
    ///  Writes a disk as an image, listing what it cannot hold.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="format">
    ///  <see cref="Name"/> or <see cref="InterleavedName"/>, which has two sides whatever the disk has.
    /// </param>
    /// <returns>The image.</returns>
    public static EncodedImage Encode(FloppyDisk disk, string format)
    {
        ArgumentNullException.ThrowIfNull(disk);
        bool interleaved = format == InterleavedName;
        int sides = interleaved ? 2 : disk.Sides;
        int tracks = sides == 1 && disk.Cylinders <= 40 ? 40 : 80;
        List<string> losses = [];
        byte[] sectors = new byte[tracks * sides * TrackSize];
        foreach ((int track, int side, IReadOnlyList<FloppySector> on) in disk.Tracks())
        {
            if (track >= tracks)
            {
                losses.Add($"Track {track} side {side}, past the {tracks} that the image holds.");
                continue;
            }

            bool[] found = new bool[SectorsPerTrack];
            foreach (FloppySector sector in on)
            {
                string name = $"Track {track} side {side}: sector {sector.Sector}";
                if (!IsAdfs(sector)) { losses.Add($"{name} of {sector.Data.Length} bytes, not an ADFS one."); }
                else if (found[sector.Sector]) { losses.Add($"{name}, a second one."); }
                else
                {
                    found[sector.Sector] = true;
                    sector.Data.CopyTo(sectors.AsSpan((((((side * tracks) + track) * SectorsPerTrack) + sector.Sector) * SectorSize)));
                    if (sector.DataAddressMark != 0xFB) { losses.Add($"{name}'s deleted data mark."); }
                    if (sector.CrcError) { losses.Add($"{name}'s CRC error."); }
                    if (sector.Track != track || sector.Side != side)
                    {
                        losses.Add($"{name}'s ID of track {sector.Track} side {sector.Side}.");
                    }
                }
            }
        }

        for (int track = 0; track < tracks * sides; track++)
        {
            int missing = Enumerable.Range(track * SectorsPerTrack, SectorsPerTrack).Count(index => Find(disk, index, tracks) is null);
            if (missing != 0)
            {
                losses.Add($"Track {track % tracks} side {track / tracks}: {missing} missing sectors, written as zeros.");
            }
        }

        return new(interleaved ? Reorder(sectors, toImage: true) : sectors, losses);
    }

    private static bool IsAdfs(FloppySector sector) =>
        sector.Sector < SectorsPerTrack && sector.DoubleDensity && sector.Data.Length == SectorSize;
}
