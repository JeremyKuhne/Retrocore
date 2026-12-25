// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media.Floppy;

/// <summary>
///  The shape of an Atari ST's or IBM PC's disk: 512-byte sectors, numbered from 1, the same number on every track.
/// </summary>
/// <param name="Cylinders">The cylinders.</param>
/// <param name="Sides">The sides, 1 or 2.</param>
/// <param name="SectorsPerTrack">The sectors on each track.</param>
internal readonly record struct StGeometry(int Cylinders, int Sides, int SectorsPerTrack)
{
    /// <summary>
    ///  The size of a sector.
    /// </summary>
    public const int SectorSize = 512;

    /// <summary>
    ///  The fewest sectors a track has in an image with no header.
    /// </summary>
    public const int FewestSectors = 8;

    /// <summary>
    ///  The most sectors a double-density track holds.
    /// </summary>
    public const int MostSectors = 11;

    /// <summary>
    ///  The sectors TOS 2 formats a high-density track with.
    /// </summary>
    public const int HighDensitySectors = 18;

    /// <summary>
    ///  The most sectors a high-density track holds.
    /// </summary>
    public const int MostHighDensitySectors = 22;

    // The fewest that make a track a high-density one, as an IBM PC's 1.2 MB disk has.
    private const int FewestHighDensitySectors = 15;

    /// <summary>
    ///  The cylinders TOS formats.
    /// </summary>
    public const int UsualCylinders = 80;

    /// <summary>
    ///  The most cylinders of a disk.
    /// </summary>
    public const int MostCylinders = 86;

    // The boot sector's parameters: all the disk's sectors, a track's, and the sides.
    private const int TotalSectors = 0x13;
    private const int TrackSectors = 0x18;
    private const int Heads = 0x1A;

    /// <summary>
    ///  Gets a track's bytes.
    /// </summary>
    public int TrackLength => SectorsPerTrack * SectorSize;

    /// <summary>
    ///  Gets the disk's bytes.
    /// </summary>
    public int Length => Cylinders * Sides * TrackLength;

    /// <summary>
    ///  Gets whether a track can have a number of sectors, in either density.
    /// </summary>
    /// <param name="sectors">The sectors.</param>
    /// <returns>Whether it can.</returns>
    public static bool FitsTrack(int sectors) =>
        sectors is (>= 1 and <= MostSectors) or (>= FewestHighDensitySectors and <= MostHighDensitySectors);

    /// <summary>
    ///  Finds the geometry of sectors with no header: what the disk's boot sector says if that is their length, and
    ///  otherwise the one whose length it is, of 80 to 86 cylinders with 8 to 11 sectors on a track, or on two sides
    ///  18.
    /// </summary>
    /// <param name="image">The sectors.</param>
    /// <returns>The geometry, or null if there is none.</returns>
    public static StGeometry? Find(ReadOnlySpan<byte> image)
    {
        if (InBootSector(image) is { } said && said.Length == image.Length) { return said; }

        // No two of these are the same length, which a single-sided high-density disk's would be.
        for (int cylinders = UsualCylinders; cylinders <= MostCylinders; cylinders++)
        {
            for (int sectors = FewestSectors; sectors <= MostSectors; sectors++)
            {
                for (int sides = 1; sides <= 2; sides++)
                {
                    StGeometry geometry = new(cylinders, sides, sectors);
                    if (geometry.Length == image.Length) { return geometry; }
                }
            }

            StGeometry highDensity = new(cylinders, Sides: 2, HighDensitySectors);
            if (highDensity.Length == image.Length) { return highDensity; }
        }

        return null;
    }

    /// <summary>
    ///  Finds the geometry that holds a disk: its own cylinders, up to 86, and as many sectors to a track as its
    ///  fullest track has in order, up to 11, or 22 in high density.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <returns>
    ///  The geometry, with 80 cylinders if the disk has none, and 9 sectors if no track has any in order.
    /// </returns>
    public static StGeometry Of(FloppyDisk disk)
    {
        int sectors = 0;
        foreach ((_, _, IReadOnlyList<FloppySector> track) in disk.Tracks())
        {
            int inOrder = 0;
            while (track.Any(sector => sector.Sector == inOrder + 1 && sector.Data.Length == SectorSize)) { inOrder++; }
            sectors = Math.Max(sectors, inOrder);
        }

        int most = sectors >= FewestHighDensitySectors ? MostHighDensitySectors : MostSectors;
        sectors = sectors == 0 ? 9 : Math.Min(sectors, most);
        return new(disk.Cylinders == 0 ? UsualCylinders : Math.Min(disk.Cylinders, MostCylinders), disk.Sides, sectors);
    }

    /// <summary>
    ///  Finds the geometry that holds a disk in an image with no header, whose length <see cref="Find"/> knows: the
    ///  disk's own (<see cref="Of"/>) with at least 8 sectors to a track. A disk of fewer than 80 cylinders, or in high
    ///  density, has its boot sector's geometry if that holds it. Otherwise it has at least 80 cylinders, and in high
    ///  density two sides of 18 sectors, however many it has.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <returns>The geometry.</returns>
    public static StGeometry WithoutHeader(FloppyDisk disk)
    {
        StGeometry geometry = Of(disk);
        geometry = geometry with { SectorsPerTrack = Math.Max(geometry.SectorsPerTrack, FewestSectors) };
        bool isHighDensity = geometry.SectorsPerTrack >= FewestHighDensitySectors;
        if (geometry.Cylinders >= UsualCylinders && !isHighDensity) { return geometry; }
        FloppySector? boot = disk.Track(0, 0).FirstOrDefault(sector => sector.Sector == 1);
        if (boot?.Data.Length == SectorSize && InBootSector(boot.Data) is { } said && said.Holds(geometry))
        {
            return said;
        }

        geometry = geometry with { Cylinders = Math.Max(geometry.Cylinders, UsualCylinders) };
        return isHighDensity ? geometry with { Sides = 2, SectorsPerTrack = HighDensitySectors } : geometry;
    }

    /// <summary>
    ///  Gives the geometry that a disk's boot sector counts its volume's sectors by: its sectors to a track and its
    ///  sides, whatever others the disk has, and the cylinders that hold all its sectors.
    /// </summary>
    /// <param name="boot">The boot sector.</param>
    /// <returns>The geometry, or null when no disk has it.</returns>
    public static StGeometry? OfVolume(ReadOnlySpan<byte> boot)
    {
        if (boot.Length < SectorSize) { return null; }
        int total = BinaryPrimitives.ReadUInt16LittleEndian(boot[TotalSectors..]);
        int sectors = BinaryPrimitives.ReadUInt16LittleEndian(boot[TrackSectors..]);
        int sides = BinaryPrimitives.ReadUInt16LittleEndian(boot[Heads..]);
        if (total == 0 || sides is not (1 or 2) || !FitsTrack(sectors)) { return null; }
        int cylinders = (total + (sides * sectors) - 1) / (sides * sectors);
        return cylinders <= MostCylinders ? new(cylinders, sides, sectors) : null;
    }

    /// <summary>
    ///  Makes a disk of sectors in order: each cylinder's side 0, then its side 1.
    /// </summary>
    /// <param name="image">The sectors.</param>
    /// <returns>The disk.</returns>
    public FloppyDisk Read(ReadOnlySpan<byte> image)
    {
        FloppyDisk disk = new();
        for (int track = 0; track < Cylinders * Sides; track++)
        {
            AddTrack(disk, track / Sides, track % Sides, image.Slice(track * TrackLength, TrackLength));
        }

        return disk;
    }

    /// <summary>
    ///  Adds a track to a disk.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="cylinder">The cylinder.</param>
    /// <param name="side">The side.</param>
    /// <param name="data">The track's sectors.</param>
    public void AddTrack(FloppyDisk disk, int cylinder, int side, ReadOnlySpan<byte> data)
    {
        for (int sector = 0; sector < SectorsPerTrack; sector++)
        {
            ReadOnlySpan<byte> bytes = data.Slice(sector * SectorSize, SectorSize);
            disk.Add(cylinder, side, new((byte)cylinder, (byte)side, (byte)(sector + 1), bytes, doubleDensity: true));
        }
    }

    /// <summary>
    ///  Gets a disk's sectors in order, listing what they leave out.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="losses">Receives what is lost.</param>
    /// <returns>The sectors, those the disk hasn't as zeros.</returns>
    public byte[] Write(FloppyDisk disk, FloppyLosses losses)
    {
        if (disk.Cylinders > Cylinders) { losses.Add($"Tracks past {Cylinders - 1}", Cylinders); }
        byte[] image = new byte[Length];
        for (int track = 0; track < Cylinders * Sides; track++)
        {
            WriteTrack(disk, track / Sides, track % Sides, image.AsSpan(track * TrackLength, TrackLength), losses);
        }

        return image;
    }

    /// <summary>
    ///  Finds the sectors of this geometry that a disk hasn't, which <see cref="Write"/> gives as zeros.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <returns>Their places in the image, counted in sectors.</returns>
    public IReadOnlyList<int> Missing(FloppyDisk disk)
    {
        List<int> missing = [];
        for (int track = 0; track < Cylinders * Sides; track++)
        {
            IReadOnlyList<FloppySector> sectors = disk.Track(track / Sides, track % Sides);
            for (int number = 1; number <= SectorsPerTrack; number++)
            {
                if (!sectors.Any(sector => sector.Sector == number && sector.Data.Length == SectorSize))
                {
                    missing.Add((track * SectorsPerTrack) + number - 1);
                }
            }
        }

        return missing;
    }

    /// <summary>
    ///  Writes sectors in order to a disk, those that are not what it has.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="image">The sectors, as <see cref="Write"/> gives them.</param>
    /// <exception cref="InvalidDataException">The disk hasn't one that changes.</exception>
    public void Change(FloppyDisk disk, ReadOnlySpan<byte> image)
    {
        byte[] now = Write(disk, new());
        for (int offset = 0; offset < image.Length; offset += SectorSize)
        {
            ReadOnlySpan<byte> data = image.Slice(offset, SectorSize);
            if (data.SequenceEqual(now.AsSpan(offset, SectorSize))) { continue; }
            int track = offset / TrackLength;
            int number = (offset % TrackLength / SectorSize) + 1;
            FloppySector sector = disk.Track(track / Sides, track % Sides)
                .FirstOrDefault(sector => sector.Sector == number && sector.Data.Length == SectorSize)
                ?? throw new InvalidDataException(
                    $"The change needs sector {number} of track {track / Sides}, side {track % Sides}, which the disk doesn't have.");

            disk.Write(sector, data, sector.DataAddressMark);
        }
    }

    /// <summary>
    ///  Gets whether this has at least another's cylinders, sides and sectors to a track.
    /// </summary>
    /// <param name="other">The other.</param>
    /// <returns>Whether it does.</returns>
    public bool Holds(StGeometry other) =>
        Cylinders >= other.Cylinders && Sides >= other.Sides && SectorsPerTrack >= other.SectorsPerTrack;

    /// <summary>
    ///  Gives the geometry that a boot sector says its whole disk has.
    /// </summary>
    /// <param name="sector">The boot sector, or more.</param>
    /// <returns>The geometry, or null when it is no disk's of 8 or more sectors to a track.</returns>
    public static StGeometry? InBootSector(ReadOnlySpan<byte> sector)
    {
        if (sector.Length < SectorSize) { return null; }
        int total = BinaryPrimitives.ReadUInt16LittleEndian(sector[TotalSectors..]);
        int sectors = BinaryPrimitives.ReadUInt16LittleEndian(sector[TrackSectors..]);
        int sides = BinaryPrimitives.ReadUInt16LittleEndian(sector[Heads..]);
        if (sides is not (1 or 2) || sectors < FewestSectors || !FitsTrack(sectors)) { return null; }
        int cylinders = total / (sides * sectors);
        return total % (sides * sectors) == 0 && cylinders is > 0 and <= MostCylinders
            ? new(cylinders, sides, sectors)
            : null;
    }

    private void WriteTrack(FloppyDisk disk, int cylinder, int side, Span<byte> track, FloppyLosses losses)
    {
        bool[] seen = new bool[SectorsPerTrack];
        foreach (FloppySector sector in disk.Track(cylinder, side))
        {
            int index = sector.Sector - 1;
            if (index < 0 || index >= SectorsPerTrack || seen[index])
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
