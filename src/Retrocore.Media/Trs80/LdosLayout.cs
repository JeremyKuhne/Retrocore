// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Floppy;

namespace Retrocore.Media.Trs80;

/// <summary>
///  Where an LDOS, TRSDOS 6 or LS-DOS disk keeps what (<see cref="LdosDisk"/>): its directory's cylinder, its tracks'
///  sectors and its granules, and its sectors by cylinder and number.
/// </summary>
/// <remarks>
///  <para>
///   The Model I's TRSDOS 2 and NEWDOS/80 have the directory that LDOS's came from. Theirs counts the disk in lumps of 2
///   to 8 granules of 5 sectors, whatever a track has, so on such a disk (<see cref="IsOlder"/>) a cylinder here is a
///   lump. A lump is a track where a track has 10 sectors, as TRSDOS's do (<i>NEWDOS/80 Version 2.0</i>, Apparat,
///   sections 2.37 and 5.6 to 5.8).
///  </para>
/// </remarks>
internal sealed class LdosLayout
{
    private const int OlderGranule = 5;

    private readonly FloppyDisk _disk;

    private LdosLayout(FloppyDisk disk, int directory, int trackSectors, int sides, int granulesPerCylinder, int cylinders, byte configuration)
    {
        _disk = disk;
        Directory = directory;
        TrackSectors = trackSectors;
        SectorsPerTrack = sides * trackSectors;
        GranulesPerCylinder = granulesPerCylinder;
        SectorsPerGranule = SectorsPerTrack / granulesPerCylinder;
        Cylinders = cylinders;
        Sectors = cylinders * SectorsPerTrack;
        HasTimes = (configuration & 0x08) != 0;
        IsData = (configuration & 0x80) != 0;
        DirectorySectors = Math.Min(SectorsPerTrack - 2, 32);
        DirectoryLength = SectorsPerTrack;
    }

    private LdosLayout(FloppyDisk disk, int directory, int trackSectors, int granules)
    {
        _disk = disk;
        Directory = directory;
        SectorsPerTrack = granules * OlderGranule;
        GranulesPerCylinder = granules;
        SectorsPerGranule = OlderGranule;
        TrackSectors = trackSectors;
        IsOlder = true;

        // The table has room for 192 lumps, of which the last may have only some of its granules.
        Sectors = Math.Min(disk.Cylinders * trackSectors / OlderGranule * OlderGranule, 192 * SectorsPerTrack);
        Cylinders = (Sectors + SectorsPerTrack - 1) / SectorsPerTrack;

        // Past TRSDOS's eight, a NEWDOS/80 directory has as many more as the hash table's 32nd byte says.
        int more = Read(Directory, 1)[0x1F];
        DirectorySectors = 8 + (more is 5 or 10 or 15 or 20 ? more : 0);
        DirectoryLength = DirectorySectors + 2;

        // The places kept for the system's files are any file's where the disk has no SYS0/SYS.
        byte[] system = Entry(2);
        IsData = (system[0] & (LdosDisk.InUse | 0x40)) != (LdosDisk.InUse | 0x40);
    }

    /// <summary>
    ///  Gets whether the disk is one of TRSDOS 2 or NEWDOS/80, whose cylinders here are lumps, and whose files have no
    ///  dates.
    /// </summary>
    internal bool IsOlder { get; }

    /// <summary>
    ///  Gets the directory's cylinder, which the boot sector's third byte gives.
    /// </summary>
    internal int Directory { get; }

    /// <summary>
    ///  Gets the sectors on a cylinder, with both sides', as the directory's has.
    /// </summary>
    internal int SectorsPerTrack { get; }

    /// <summary>
    ///  Gets the sectors on one side of a track. A cylinder has twice as many on a disk of two sides, and can have more or
    ///  fewer on an older disk.
    /// </summary>
    internal int TrackSectors { get; }

    /// <summary>
    ///  Gets the granules on a cylinder, with both sides'. The GAT's byte <c>$CD</c> gives those of one side. On an older
    ///  disk it is the number that puts the directory where the boot sector says.
    /// </summary>
    internal int GranulesPerCylinder { get; }

    /// <summary>
    ///  Gets the sectors of a granule.
    /// </summary>
    internal int SectorsPerGranule { get; }

    /// <summary>
    ///  Gets the cylinders the disk has, as the GAT gives them, no more than its image has; on an older disk, whose GAT
    ///  need not say, those that its image has. The last of those can have only some of its granules
    ///  (<see cref="Exists"/>).
    /// </summary>
    internal int Cylinders { get; }

    /// <summary>
    ///  Gets the disk's sectors, those of an older disk's last, partial cylinder included.
    /// </summary>
    internal int Sectors { get; }

    /// <summary>
    ///  Gets whether an entry has the time and year of its file's date where others have the user's password, as the GAT's
    ///  byte <c>$CD</c> says from LS-DOS 6.3 (<i>LS-DOS 6.3 Update for TRSDOS 6.2.X</i>, changes to directory structure).
    /// </summary>
    internal bool HasTimes { get; }

    /// <summary>
    ///  Gets whether the disk is a data disk, whose directory keeps places only for <c>BOOT/SYS</c> and <c>DIR/SYS</c>,
    ///  as the GAT's byte <c>$CD</c> says, or on an older disk an entry for <c>SYS0/SYS</c> that is not there.
    /// </summary>
    internal bool IsData { get; }

    /// <summary>
    ///  Gets the directory's sectors past the GAT and HIT, at most 32, as the HIT's positions number them.
    /// </summary>
    internal int DirectorySectors { get; }

    /// <summary>
    ///  Gets the sectors that are the directory's, from the first of its cylinder.
    /// </summary>
    internal int DirectoryLength { get; }

    /// <summary>
    ///  Gets whether the GAT says which granules were locked out as the disk was made, past what it says of 96
    ///  cylinders. On an older disk with more, it says what is free there.
    /// </summary>
    internal bool HasLockout => !IsOlder || Cylinders <= 0x60;

    /// <summary>
    ///  Finds a disk's layout from its boot sector and GAT.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <returns>Its layout.</returns>
    /// <exception cref="ArgumentException">
    ///  The disk is not an LDOS disk of 256-byte sectors: it has no boot sector, no directory where the boot sector
    ///  says, on both sides where its table says that it has two, or tracks that are not a whole number of granules.
    /// </exception>
    internal static LdosLayout Of(FloppyDisk disk)
    {
        const string Kind = "The SDK reads and writes LDOS, TRSDOS 6 and LS-DOS disks of 256-byte sectors";
        FloppySector? boot = disk.Track(0, 0).FirstOrDefault(sector => sector.Sector == 0);
        if (boot is null || boot.Data.Length != LdosDisk.SectorSize)
        {
            throw new ArgumentException($"{Kind}; this one has no boot sector.");
        }

        int directory = boot.Data[2];
        IReadOnlyList<FloppySector> track = directory < disk.Cylinders ? disk.Track(directory, 0) : [];
        if (track.Count < 3 || !HasEvery(track, track.Count))
        {
            throw new ArgumentException($"{Kind}; this one's boot sector names no directory on cylinder {directory}.");
        }

        byte[] gat = track.First(sector => sector.Sector == 0).Data.ToArray();
        int sides = (gat[0xCD] & 0x20) == 0 ? 1 : 2;
        if (sides == 2 && !HasEvery(disk.Track(directory, 1), track.Count))
        {
            throw new ArgumentException($"{Kind}; this one's directory is not on the second side that its table says it has.");
        }

        int granules = (gat[0xCD] & 0x07) + 1;
        const int MostGranules = 8;
        if (sides * granules > MostGranules)
        {
            throw new ArgumentException($"{Kind}; this one's {sides * granules} granules a cylinder are more than its table can have.");
        }

        if (track.Count % granules != 0)
        {
            throw new ArgumentException($"{Kind}; this one's {track.Count} sectors a track are not {granules} granules.");
        }

        return new(disk, directory, track.Count, sides, sides * granules, Math.Min(disk.Cylinders, gat[0xCC] + 35), gat[0xCD]);
    }

    // Whether a track's sectors are those numbered from 0 to one less than so many.
    private static bool HasEvery(IReadOnlyList<FloppySector> track, int count) =>
        track.Count == count
            && track.All(sector => sector.Data.Length == LdosDisk.SectorSize && sector.Sector < count)
            && track.Select(sector => sector.Sector).Distinct().Count() == count;

    /// <summary>
    ///  Finds the layout of a disk of the Model I's TRSDOS 2 or NEWDOS/80.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <returns>
    ///  Its layout, or null when it is not one: it has two sides, a first track of another length than the second, or no
    ///  directory with <c>BOOT/SYS</c> and <c>DIR/SYS</c> where the boot sector says, in lumps of any size; or its
    ///  entries have more in their second and third bytes than NEWDOS/80's three flags, such as LDOS's dates.
    /// </returns>
    internal static LdosLayout? OfOlder(FloppyDisk disk)
    {
        if (disk.Cylinders < 2 || Enumerable.Range(0, disk.Cylinders).Any(cylinder => disk.Track(cylinder, 1).Count != 0))
        {
            return null;
        }

        if (disk.Track(0, 0).FirstOrDefault(sector => sector.Sector == 0) is not { } boot || boot.Data.Length != LdosDisk.SectorSize)
        {
            return null;
        }

        // NEWDOS/80 can also keep a first track of another density, which its files and lumps leave out. Such a disk is
        // not read.
        int sectors = disk.Track(0, 0).Count;
        if (sectors != disk.Track(1, 0).Count) { return null; }
        for (int granules = 2; granules <= 8; granules++)
        {
            try
            {
                LdosLayout layout = new(disk, boot.Data[2], sectors, granules);
                byte[] table = layout.Read(layout.Directory, 0);
                IReadOnlyList<LdosFile> files = LdosDisk.Entries(layout);
                if (layout.Directory < layout.Cylinders
                    && files.Take(2).Select(file => file.FullName).SequenceEqual(["BOOT/SYS", "DIR/SYS"])
                    && files.Count(file => file.HashFits) * 2 >= files.Count
                    && (table[layout.Directory] & 3) == 3
                    && files.All(file => layout.Entry(file.Position) is [_, byte flags, 0, ..] && (flags & 0x1F) == 0))
                {
                    return layout;
                }
            }
            catch (InvalidDataException)
            {
                // Lumps of this size put the directory past the disk's end.
            }
        }

        return null;
    }

    /// <summary>
    ///  Gets the layout of the same disk as it is changed.
    /// </summary>
    /// <param name="disk">The disk to change, which is as this one is.</param>
    /// <returns>Its layout.</returns>
    internal LdosLayout On(FloppyDisk disk) => IsOlder
        ? new(disk, Directory, TrackSectors, GranulesPerCylinder)
        : Of(disk);

    /// <summary>
    ///  Gets every granule a file may take, in order: all but the directory's cylinder's, and those of tracks without
    ///  all their sectors.
    /// </summary>
    /// <returns>Each granule's cylinder and number on it.</returns>
    internal IEnumerable<(int Cylinder, int Granule)> Granules()
    {
        for (int cylinder = 0; cylinder < Cylinders; cylinder++)
        {
            if (!IsOlder && (cylinder == Directory || !Whole(cylinder, 0, SectorsPerTrack)))
            {
                continue;
            }

            for (int granule = 0; granule < GranulesPerCylinder; granule++)
            {
                // An older disk's directory can take a part of its cylinder, or more than one.
                int past = ((cylinder - Directory) * SectorsPerTrack) + (granule * SectorsPerGranule);
                if (!IsOlder || ((past < 0 || past >= DirectoryLength) && Whole(cylinder, granule * SectorsPerGranule, SectorsPerGranule)))
                {
                    yield return (cylinder, granule);
                }
            }
        }
    }

    /// <summary>
    ///  Gets whether a granule is one of the disk's.
    /// </summary>
    /// <param name="cylinder">The granule's cylinder.</param>
    /// <param name="granule">Its number on the cylinder.</param>
    /// <returns>Whether it is.</returns>
    internal bool Exists(int cylinder, int granule) =>
        granule < GranulesPerCylinder && (cylinder * SectorsPerTrack) + (granule * SectorsPerGranule) < Sectors;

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
    /// <param name="sector">Its number on the cylinder, from 0.</param>
    /// <returns>A copy of its bytes.</returns>
    /// <exception cref="InvalidDataException">The track has no such sector of 256 bytes.</exception>
    internal byte[] Read(int cylinder, int sector) => Sector(cylinder, sector).Data.ToArray();

    /// <summary>
    ///  Writes a sector, keeping its data mark: the directory's deleted mark, <c>$F8</c>, or a file's <c>$FB</c>.
    /// </summary>
    /// <param name="cylinder">Its cylinder.</param>
    /// <param name="sector">Its number on the cylinder, from 0.</param>
    /// <param name="data">Its 256 bytes.</param>
    /// <exception cref="InvalidDataException">The track has no such sector of 256 bytes.</exception>
    internal void Write(int cylinder, int sector, byte[] data)
    {
        FloppySector target = Sector(cylinder, sector);
        _disk.Write(target, data, target.DataAddressMark);
    }

    private FloppySector Sector(int cylinder, int sector) => Found(cylinder, sector)
        ?? throw new InvalidDataException($"The disk has no sector {sector} on cylinder {cylinder}.");

    private FloppySector? Found(int cylinder, int sector)
    {
        // The second side's sectors follow the first's. They have the first's numbers on the disk.
        (int track, int number) = Math.DivRem(IsOlder ? (cylinder * SectorsPerTrack) + sector : sector, TrackSectors);
        int side = IsOlder ? 0 : track;
        track = IsOlder ? track : cylinder;
        return track >= _disk.Cylinders
            ? null
            : _disk.Track(track, side).FirstOrDefault(found => found.Sector == number && found.Data.Length == LdosDisk.SectorSize);
    }

    // Whether the disk has some of a cylinder's sectors that follow each other.
    private bool Whole(int cylinder, int first, int count) =>
        Enumerable.Range(first, count).All(sector => Found(cylinder, sector) is not null);
}
