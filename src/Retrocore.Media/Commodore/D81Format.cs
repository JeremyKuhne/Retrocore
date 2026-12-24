// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Floppy;

namespace Retrocore.Media.Commodore;

/// <summary>
///  Reads and writes D81 images: a 1581's 3.5-inch disk as its DOS numbers its 3,200 sectors of 256 bytes, 40 on each of
///  tracks 1 to 80 in order, and optionally a byte of error code for each after them (the VICE manual, 17.8).
/// </summary>
/// <remarks>
///  <para>
///   On the disk they are in double density (MFM), two in each of a track's ten 512-byte sectors, 1 to 10 on each
///   side. Sectors 0 to 19 are where the ID field says side 0, and 20 to 39 where it says side 1 (the DOS Reference
///   Guide in The 1581 Toolkit, chapter 2). The drive's head for side 0 is the one that other computers call side 1:
///   its processor's side line goes to the mechanism's pin 32 through a buffer that does not invert it (the service
///   manual, 314982-01, schematic 252380), and the line is low for side 0, where the pin is high for the lower head.
///   So an image that has the sides of the mechanism, as a DMK or IMD does, has the two exchanged. A disk is read by
///   its ID fields, on whichever side they are.
///  </para>
/// </remarks>
public static class D81Format
{
    /// <summary>
    ///  The format's name.
    /// </summary>
    public const string Name = "D81";

    /// <summary>
    ///  The size of an image without error codes.
    /// </summary>
    public const int Size = Cylinders * CylinderSectors * SectorSize;

    /// <summary>
    ///  The size of an image with an error code for each sector.
    /// </summary>
    public const int SizeWithErrors = Size + (Cylinders * CylinderSectors * SectorsPerPhysical);

    private const int Cylinders = 80;
    private const int Sides = 2;
    private const int TrackSectors = 10;
    private const int CylinderSectors = Sides * TrackSectors;
    private const int SectorSize = 512;
    private const int SectorsPerPhysical = SectorSize / GcrLayout.SectorSize;

    /// <summary>
    ///  Gets whether bytes are the size of a D81 image, which other 800K disks' are too.
    /// </summary>
    /// <param name="image">The bytes.</param>
    /// <returns>Whether they are.</returns>
    public static bool IsD81(ReadOnlySpan<byte> image) => image.Length is Size or SizeWithErrors;

    /// <summary>
    ///  Reads an image.
    /// </summary>
    /// <param name="image">
    ///  The file's bytes. A sector that its error code marks damaged has a bad checksum on the disk.
    /// </param>
    /// <returns>The disk, as the drive formats it.</returns>
    /// <exception cref="InvalidDataException">The image is not a D81 image's size.</exception>
    public static FloppyDisk Read(ReadOnlySpan<byte> image)
    {
        if (!IsD81(image))
        {
            throw new InvalidDataException($"A D81 image is {Size} bytes, or {SizeWithErrors} with error codes.");
        }

        ReadOnlySpan<byte> codes = image[Size..];
        FloppyDisk disk = new();
        for (int index = 0; index < Size / SectorSize; index++)
        {
            (int cylinder, int side, int sector) = At(index);
            bool damaged = !codes.IsEmpty && codes.Slice(index * SectorsPerPhysical, SectorsPerPhysical).IndexOfAnyExcept((byte)0, (byte)1) >= 0;
            disk.Add(
                cylinder,
                1 - side,
                new((byte)cylinder, (byte)side, (byte)sector, image.Slice(index * SectorSize, SectorSize), doubleDensity: true)
                {
                    CrcError = damaged
                });
        }

        disk.MarkSaved();
        return disk;
    }

    /// <summary>
    ///  Writes a disk's sectors as an image, listing what it cannot hold.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <returns>The image, without error codes, and its losses.</returns>
    public static EncodedImage Encode(FloppyDisk disk)
    {
        ArgumentNullException.ThrowIfNull(disk);
        FloppyLosses losses = new();
        byte[] image = new byte[Size];
        FloppySector?[] found = Sectors(disk);
        for (int index = 0; index < found.Length; index++)
        {
            int cylinder = At(index).Cylinder;
            if (found[index] is not { } sector)
            {
                losses.Add("Sectors that are missing or have no data, which are written as zeros", cylinder);
                continue;
            }

            sector.Data.CopyTo(image.AsSpan(index * SectorSize));
            if (sector.CrcError) { losses.Add("Bad checksums", cylinder); }
            if (sector.DataAddressMark != 0xFB) { losses.Add("Data address marks other than $FB", cylinder); }
        }

        HashSet<FloppySector> kept = [.. found.OfType<FloppySector>()];
        foreach ((int cylinder, int side, IReadOnlyList<FloppySector> track) in disk.Tracks())
        {
            foreach (FloppySector sector in track)
            {
                if (!kept.Contains(sector)) { losses.Add("Sectors that a 1581's disk does not have", cylinder); }
                else if (sector.Side == side) { losses.Add("Sectors on the other side from a 1581's", cylinder); }
            }
        }

        return new(image, losses.ToList());
    }

    /// <summary>
    ///  Gets whether a disk is formatted as a 1581's: its directory's track has the ten sectors, on the side that the drive
    ///  puts them, or on the other with the DOS's header in the first.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsDisk(FloppyDisk disk)
    {
        const int DirectoryCylinder = 39;
        FloppySector[] directory =
        [
            .. Sectors(disk).Skip(DirectoryCylinder * CylinderSectors).Take(TrackSectors).OfType<FloppySector>()
        ];

        return directory.Length == TrackSectors
            && (disk.Track(DirectoryCylinder, 1).Contains(directory[0])
                || directory[0].Data is [DirectoryCylinder + 1, _, (byte)'D', ..]);
    }

    /// <summary>
    ///  Reads the sectors of a disk as the DOS numbers them.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <returns>Their bytes, and for each whether it did not read.</returns>
    internal static (byte[] Sectors, bool[] Lost) SectorsOf(FloppyDisk disk)
    {
        byte[] sectors = new byte[Size];
        bool[] lost = new bool[Size / GcrLayout.SectorSize];
        FloppySector?[] found = Sectors(disk);
        for (int index = 0; index < found.Length; index++)
        {
            found[index]?.Data.CopyTo(sectors.AsSpan(index * SectorSize));
            lost.AsSpan(index * SectorsPerPhysical, SectorsPerPhysical).Fill(found[index]?.CrcError != false);
        }

        return (sectors, lost);
    }

    /// <summary>
    ///  Writes the sectors of a disk that differ.
    /// </summary>
    /// <param name="disk">The disk, which is changed.</param>
    /// <param name="before">Its sectors, as <see cref="SectorsOf"/> gives them.</param>
    /// <param name="after">What they are to be.</param>
    /// <exception cref="InvalidDataException">The disk lacks a sector that is to change.</exception>
    internal static void Write(FloppyDisk disk, ReadOnlySpan<byte> before, ReadOnlySpan<byte> after)
    {
        FloppySector?[] found = Sectors(disk);
        for (int index = 0; index < found.Length; index++)
        {
            ReadOnlySpan<byte> data = after.Slice(index * SectorSize, SectorSize);
            if (data.SequenceEqual(before.Slice(index * SectorSize, SectorSize))) { continue; }
            (int cylinder, int side, int number) = At(index);
            FloppySector sector = found[index]
                ?? throw new InvalidDataException($"The change needs sector {number} of track {cylinder}, side {1 - side}, which the image lacks, so it is not made.");

            disk.Write(sector, data, sector.DataAddressMark);
        }
    }

    // Each of the drive's sectors in the DOS's order, or null for one that the disk lacks.
    private static FloppySector?[] Sectors(FloppyDisk disk)
    {
        FloppySector?[] sectors = new FloppySector?[Size / SectorSize];
        for (int cylinder = 0; cylinder < Cylinders; cylinder++)
        {
            foreach (FloppySector sector in disk.Track(cylinder, 1).Concat(disk.Track(cylinder, 0)))
            {
                if (!IsDrives(sector) || sector.Track != cylinder) { continue; }
                ref FloppySector? place = ref sectors[(((cylinder * Sides) + sector.Side) * TrackSectors) + sector.Sector - 1];
                place ??= sector;
            }
        }

        return sectors;
    }

    // Whether the drive writes sectors like this one.
    private static bool IsDrives(FloppySector sector) => sector.DoubleDensity
        && sector.HasData
        && !sector.IdCrcError
        && sector.Data.Length == SectorSize
        && sector.Side < Sides
        && sector.Sector is >= 1 and <= TrackSectors;

    // A sector's cylinder, the side in its ID field, and its number there.
    private static (int Cylinder, int Side, int Sector) At(int index) =>
        (index / CylinderSectors, index / TrackSectors % Sides, (index % TrackSectors) + 1);
}
