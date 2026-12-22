// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Floppy;

namespace Retrocore.Media.Trs80;

/// <summary>
///  Where an LDOS, TRSDOS 6 or LS-DOS disk keeps what (<see cref="LdosDisk"/>): its directory's cylinder, its tracks'
///  sectors and its granules, and its sectors by cylinder and number.
/// </summary>
internal sealed class LdosLayout
{
    private readonly FloppyDisk _disk;

    private LdosLayout(FloppyDisk disk, int directory, int sectorsPerTrack, int granulesPerCylinder, int cylinders, byte configuration)
    {
        _disk = disk;
        Directory = directory;
        SectorsPerTrack = sectorsPerTrack;
        GranulesPerCylinder = granulesPerCylinder;
        SectorsPerGranule = sectorsPerTrack / granulesPerCylinder;
        Cylinders = cylinders;
        HasTimes = (configuration & 0x08) != 0;
        IsData = (configuration & 0x80) != 0;
    }

    /// <summary>
    ///  Gets the directory's cylinder, which the boot sector's third byte gives.
    /// </summary>
    internal int Directory { get; }

    /// <summary>
    ///  Gets the sectors on a track, as the directory's has.
    /// </summary>
    internal int SectorsPerTrack { get; }

    /// <summary>
    ///  Gets the granules on a cylinder, which the GAT's byte <c>$CD</c> gives.
    /// </summary>
    internal int GranulesPerCylinder { get; }

    /// <summary>
    ///  Gets the sectors of a granule.
    /// </summary>
    internal int SectorsPerGranule { get; }

    /// <summary>
    ///  Gets the cylinders the disk has, as the GAT gives them, no more than its image has.
    /// </summary>
    internal int Cylinders { get; }

    /// <summary>
    ///  Gets whether an entry has the time and year of its file's date where others have the user's password, as the GAT's
    ///  byte <c>$CD</c> says from LS-DOS 6.3 (<i>LS-DOS 6.3 Update for TRSDOS 6.2.X</i>, changes to directory structure).
    /// </summary>
    internal bool HasTimes { get; }

    /// <summary>
    ///  Gets whether the disk is a data disk, whose directory keeps places only for <c>BOOT/SYS</c> and <c>DIR/SYS</c>,
    ///  as the GAT's byte <c>$CD</c> says.
    /// </summary>
    internal bool IsData { get; }

    /// <summary>
    ///  Gets the directory's sectors past the GAT and HIT, at most 32, as the HIT's positions number them.
    /// </summary>
    internal int DirectorySectors => Math.Min(SectorsPerTrack - 2, 32);

    /// <summary>
    ///  Finds a disk's layout from its boot sector and GAT.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <returns>Its layout.</returns>
    /// <exception cref="ArgumentException">
    ///  The disk is not a single-sided LDOS disk of 256-byte sectors: it has no boot sector, no directory where the
    ///  boot sector says, two sides, or tracks that are not a whole number of granules.
    /// </exception>
    internal static LdosLayout Of(FloppyDisk disk)
    {
        const string Kind = "The SDK reads and writes single-sided LDOS, TRSDOS 6 and LS-DOS disks of 256-byte sectors";
        FloppySector? boot = disk.Track(0, 0).FirstOrDefault(sector => sector.Sector == 0);
        if (boot is null || boot.Data.Length != LdosDisk.SectorSize)
        {
            throw new ArgumentException($"{Kind}; this one has no boot sector.");
        }

        int directory = boot.Data[2];
        IReadOnlyList<FloppySector> track = directory < disk.Cylinders ? disk.Track(directory, 0) : [];
        HashSet<int> numbers = [.. track.Where(sector => sector.Data.Length == LdosDisk.SectorSize).Select(sector => (int)sector.Sector)];
        bool whole = track.Count >= 3 && numbers.Count == track.Count && numbers.Max() == track.Count - 1;
        if (!whole)
        {
            throw new ArgumentException($"{Kind}; this one's boot sector names no directory on cylinder {directory}.");
        }

        byte[] gat = track.First(sector => sector.Sector == 0).Data.ToArray();
        if ((gat[0xCD] & 0x20) != 0) { throw new ArgumentException($"{Kind}; this one is two-sided."); }

        int granules = (gat[0xCD] & 0x07) + 1;
        if (track.Count % granules != 0)
        {
            throw new ArgumentException($"{Kind}; this one's {track.Count} sectors a track are not {granules} granules.");
        }

        return new(disk, directory, track.Count, granules, Math.Min(disk.Cylinders, gat[0xCC] + 35), gat[0xCD]);
    }

    /// <summary>
    ///  Gets every granule a file may take, in order: all but the directory's cylinder's, and those of tracks without
    ///  all their sectors.
    /// </summary>
    /// <returns>Each granule's cylinder and number on it.</returns>
    internal IEnumerable<(int Cylinder, int Granule)> Granules()
    {
        for (int cylinder = 0; cylinder < Cylinders; cylinder++)
        {
            if (cylinder == Directory || !Whole(cylinder)) { continue; }
            for (int granule = 0; granule < GranulesPerCylinder; granule++) { yield return (cylinder, granule); }
        }
    }

    /// <summary>
    ///  Gets whether a granule has a sector whose checksum is bad.
    /// </summary>
    /// <param name="cylinder">The granule's cylinder.</param>
    /// <param name="granule">Its number on the cylinder.</param>
    /// <returns>Whether it does.</returns>
    internal bool IsBad(int cylinder, int granule) => Enumerable.Range(granule * SectorsPerGranule, SectorsPerGranule)
        .Any(sector => Sector(cylinder, sector).CrcError);

    /// <summary>
    ///  Gets the granule after one, as an extent runs on into the next cylinder.
    /// </summary>
    /// <param name="cylinder">The granule's cylinder.</param>
    /// <param name="granule">Its number on the cylinder.</param>
    /// <returns>The next granule's cylinder and number.</returns>
    internal (int Cylinder, int Granule) Next(int cylinder, int granule) =>
        granule + 1 < GranulesPerCylinder ? (cylinder, granule + 1) : (cylinder + 1, 0);

    /// <summary>
    ///  Gets a directory entry by its HIT position: entry <c>position >> 5</c> of the directory's sector
    ///  <c>(position &amp; $1F) + 2</c>.
    /// </summary>
    /// <param name="position">The position.</param>
    /// <returns>A copy of the entry's 32 bytes.</returns>
    internal byte[] Entry(int position) =>
        Read(Directory, (position & 0x1F) + 2).AsSpan((position >> 5) * 32, 32).ToArray();

    /// <summary>
    ///  Writes a directory entry by its HIT position.
    /// </summary>
    /// <param name="position">The position.</param>
    /// <param name="entry">Its 32 bytes.</param>
    internal void WriteEntry(int position, ReadOnlySpan<byte> entry)
    {
        int sector = (position & 0x1F) + 2;
        byte[] directory = Read(Directory, sector);
        entry.CopyTo(directory.AsSpan((position >> 5) * 32, 32));
        Write(Directory, sector, directory);
    }

    /// <summary>
    ///  Reads a sector.
    /// </summary>
    /// <param name="cylinder">Its cylinder.</param>
    /// <param name="sector">Its number on the track, from 0.</param>
    /// <returns>A copy of its bytes.</returns>
    /// <exception cref="InvalidDataException">The track has no such sector of 256 bytes.</exception>
    internal byte[] Read(int cylinder, int sector) => Sector(cylinder, sector).Data.ToArray();

    /// <summary>
    ///  Writes a sector, keeping its data mark: the directory's deleted mark, <c>$F8</c>, or a file's <c>$FB</c>.
    /// </summary>
    /// <param name="cylinder">Its cylinder.</param>
    /// <param name="sector">Its number on the track, from 0.</param>
    /// <param name="data">Its 256 bytes.</param>
    /// <exception cref="InvalidDataException">The track has no such sector of 256 bytes.</exception>
    internal void Write(int cylinder, int sector, byte[] data)
    {
        FloppySector target = Sector(cylinder, sector);
        _disk.Write(target, data, target.DataAddressMark);
    }

    private FloppySector Sector(int cylinder, int sector) =>
        _disk.Track(cylinder, 0).FirstOrDefault(found => found.Sector == sector && found.Data.Length == LdosDisk.SectorSize)
            ?? throw new InvalidDataException($"The disk has no sector {sector} on cylinder {cylinder}.");

    // Whether a cylinder's track has all its sectors.
    private bool Whole(int cylinder)
    {
        IReadOnlyList<FloppySector> track = _disk.Track(cylinder, 0);
        return Enumerable.Range(0, SectorsPerTrack)
            .All(number => track.Any(sector => sector.Sector == number && sector.Data.Length == LdosDisk.SectorSize));
    }
}
