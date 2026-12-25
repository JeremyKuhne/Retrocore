// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;

namespace Retrocore.Media.Volumes;

/// <summary>
///  The TRS-80's LDOS-family and TRSDOS 1.3 disks and the Color Computer's RS-DOS disks as volumes.
/// </summary>
internal static class Trs80Volumes
{
    private const string OtherSystem = "TRS-80 DOS";

    /// <summary>
    ///  What is said of a file that the hash index table does not have.
    /// </summary>
    internal const string NoHash = "The hash index table does not have its name's hash, so the system cannot find it.";

    /// <summary>
    ///  The Model I's TRSDOS 2 and NEWDOS/80, which nothing on a disk of files tells apart.
    /// </summary>
    internal const string OlderSystem = "TRSDOS 2 or NEWDOS/80";

    /// <summary>
    ///  The Model III's TRSDOS 1.3.
    /// </summary>
    internal const string Trsdos13System = "TRSDOS 1.3";

    /// <summary>
    ///  Reads an LDOS, TRSDOS 6 or LS-DOS disk, or one of the Model I's TRSDOS 2 or NEWDOS/80.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="image">Makes the image of the disk with a change, or null when the image is only read.</param>
    /// <returns>The volume, or null when the disk is not one of theirs that Retrocore reads.</returns>
    internal static IMediaVolume? Ldos(FloppyDisk disk, Func<Action<FloppyDisk>, byte[]>? image)
    {
        LdosLayout layout;
        byte[] table;
        IReadOnlyList<LdosFile> files;
        try
        {
            layout = Layout(disk);
            table = layout.Read(layout.Directory, 0);
            files = LdosDisk.Entries(layout);
        }
        catch (Exception exception) when (exception is ArgumentException or InvalidDataException)
        {
            return null;
        }

        // Any disk's boot sector can name a cylinder; only a directory's names have the hashes its table gives.
        int fits = files.Count(file => file.HashFits);
        if (fits == 0 || fits * 2 < files.Count) { return null; }

        // The cylinders that LDOS's table counts, as its DIR does, though the image may leave off the last ones; the
        // table has room for 203. Another system's table counts them its own way, so its room is not known.
        int cylinders = layout.IsOlder ? layout.Cylinders : Math.Min(table[0xCC] + 35, 203);
        int free = 0;
        int total = 0;
        for (int cylinder = 0; cylinder < cylinders; cylinder++)
        {
            for (int granule = 0; granule < layout.GranulesPerCylinder; granule++)
            {
                if (layout.IsOlder && !layout.Exists(cylinder, granule)) { continue; }
                total++;
                if ((table[cylinder] & (1 << granule)) == 0) { free++; }
            }
        }

        VolumeSpace space = new(
            free,
            total,
            layout.SectorsPerGranule * LdosDisk.SectorSize,
            "granules");

        string system = layout.IsOlder ? OlderSystem : SystemName(table[0xCB]);
        FlatVolume volume = new(
            system,
            Encoding.ASCII.GetString(table, 0xD0, 8).TrimEnd(' ', '\0', '\r'),
            system == OtherSystem ? null : space)
        {
            Listing = LdosFiles.Listing,
            Own = ["DIR/SYS"]
        };

        foreach (LdosFile file in files)
        {
            byte[]? contents = null;
            string? problem = file.HashFits ? null : NoHash;
            try
            {
                contents = LdosDisk.Contents(layout, file);
            }
            catch (InvalidDataException exception)
            {
                problem = exception.Message;
            }

            Add(volume, file, contents, (file.Sectors + layout.SectorsPerGranule - 1) / layout.SectorsPerGranule, problem);
        }

        // Another system's table and directory may have more in them than Retrocore keeps.
        return image is null || system == OtherSystem ? volume : new LdosFiles(volume, files, layout, image);
    }

    /// <summary>
    ///  Reads a disk of the Model III's TRSDOS 1.3.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="make">Makes the image of the disk with a change, or null when the image is only read.</param>
    /// <returns>The volume, or null when the disk is not TRSDOS 1.3's.</returns>
    internal static IMediaVolume? Trsdos13(FloppyDisk disk, Func<Action<FloppyDisk>, byte[]>? make)
    {
        (byte[] image, IReadOnlyList<int> missing) =
            NumberedSectors.Read(disk, Trsdos13Disk.Tracks, Trsdos13Disk.SectorsPerTrack, LdosDisk.SectorSize);

        if (Trsdos13Disk.DirectoryOf(image) is not { } directory
            || missing.Any(sector => sector == 0 || sector / Trsdos13Disk.SectorsPerTrack == directory))
        {
            return null;
        }

        IReadOnlyList<LdosFile> files = Trsdos13Disk.Entries(image);
        ReadOnlySpan<byte> table = Trsdos13Disk.Table(image);
        IReadOnlySet<int> reserved = Trsdos13Disk.Reserved(image);
        int free = 0;
        for (int granule = 0; granule < Trsdos13Disk.Granules; granule++)
        {
            bool isTaken = Trsdos13Disk.IsUsed(table, granule) || Trsdos13Disk.IsFlawed(table, granule) || reserved.Contains(granule);
            if (!isTaken) { free++; }
        }

        FlatVolume volume = new(
            Trsdos13System,
            Encoding.ASCII.GetString(table.Slice(0xD0, 8)).TrimEnd(),
            new(free, Trsdos13Disk.Granules, Trsdos13Disk.SectorsPerGranule * LdosDisk.SectorSize, "granules"))
        {
            Listing = LdosFiles.Listing
        };

        ReportMissing(volume, missing);
        foreach (LdosFile file in files)
        {
            byte[]? contents = null;
            string? problem = file.HashFits ? null : NoHash;
            try
            {
                contents = Trsdos13Disk.Contents(image, file);
            }
            catch (InvalidDataException exception)
            {
                problem = exception.Message;
            }

            Add(volume, file, contents, Trsdos13Disk.GranulesOf(image, file).Count, problem);
        }

        return make is null ? volume : new Trsdos13Files(volume, files, image, make);
    }

    // The directory leaves out invisible files and the system's.
    private static void Add(FlatVolume volume, LdosFile file, byte[]? contents, int granules, string? problem) => volume.Add(
        new(
            file.FullName,
            file.FullName,
            file.Extension,
            file.Length,
            Locked: file.Locked,
            Sectors: granules,
            Hidden: (file.Attributes & 0x48) != 0,
            Problem: problem),
        contents,
        file.FullName.Replace('/', '.'));

    /// <summary>
    ///  Says how many of a disk's sectors are missing, when any are.
    /// </summary>
    /// <param name="volume">The volume to say it of.</param>
    /// <param name="missing">The sectors.</param>
    internal static void ReportMissing(FlatVolume volume, IReadOnlyList<int> missing)
    {
        if (missing.Count != 0)
        {
            volume.Report($"{missing.Count} of the disk's sectors are missing, and read as zeros.");
        }
    }

    /// <summary>
    ///  Reads an RS-DOS disk's first 35 tracks.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="make">Makes the image of the disk with a change, or null when the image is only read.</param>
    /// <returns>The volume, or null when the disk is not RS-DOS's.</returns>
    internal static IMediaVolume? RsDos(FloppyDisk disk, Func<Action<FloppyDisk>, byte[]>? make)
    {
        (byte[] image, IReadOnlyList<int> missing) =
            NumberedSectors.Read(disk, RsDosDisk.Tracks, RsDosDisk.SectorsPerTrack, RsDosDisk.SectorSize);

        if (missing.Any(sector => sector / RsDosDisk.SectorsPerTrack == RsDosDisk.DirectoryTrack))
        {
            return null;
        }

        ReadOnlySpan<byte> table = RsDosDisk.Table(image);
        int free = 0;
        foreach (byte value in table)
        {
            if (!RsDosDisk.IsTableByte(value)) { return null; }
            if (value == 0xFF) { free++; }
        }

        IReadOnlyList<RsDosEntry> entries = RsDosDisk.Entries(image);
        bool named = entries.Any(entry => IsPrintable(entry.Name) && entry.FirstGranule < RsDosDisk.Granules);
        if (free != RsDosDisk.Granules && !named) { return null; }

        FlatVolume volume = new("RS-DOS", "", new(free, RsDosDisk.Granules, 9 * RsDosDisk.SectorSize, "granules"))
        {
            Listing = RsDosFiles.Listing
        };

        ReportMissing(volume, missing);
        foreach (RsDosEntry entry in entries)
        {
            byte[]? contents = null;
            string? problem = null;
            int? granules = null;
            try
            {
                contents = RsDosDisk.Contents(image, entry, out int used);
                granules = used;
            }
            catch (InvalidDataException exception)
            {
                problem = exception.Message;
            }

            string name = RsDosDisk.Shown(entry.Name, entry.Extension);
            string type = entry.Type switch
            {
                RsDosDisk.Basic => "BASIC",
                RsDosDisk.Data => "data",
                RsDosDisk.MachineLanguage => "machine",
                3 => "text",
                _ => $"${entry.Type:X2}"
            };

            volume.Add(
                new(
                    name,
                    name,
                    entry.Ascii ? $"{type} ASCII" : type,
                    contents?.Length,
                    Sectors: granules,
                    TypeCode: entry.Type,
                    Problem: problem),
                contents);
        }

        return make is null ? volume : new RsDosFiles(volume, entries, image, make);
    }

    private static bool IsPrintable(string name) => name.Length != 0 && name.All(character => character is >= ' ' and <= '~');

    // An older disk can read as LDOS's too, of no version that is, as its table has none of LDOS's versions.
    private static LdosLayout Layout(FloppyDisk disk)
    {
        LdosLayout? newer = null;
        ArgumentException? problem = null;
        try
        {
            newer = LdosLayout.Of(disk);
            if (SystemName(newer.Read(newer.Directory, 0)[0xCB]) != OtherSystem) { return newer; }
        }
        catch (ArgumentException exception)
        {
            problem = exception;
        }

        return LdosLayout.OfOlder(disk) ?? newer ?? throw problem ?? new ArgumentException("The disk has no LDOS directory.");
    }

    // The system that formatted a disk, by the version its allocation table gives, a digit in each half.
    private static string SystemName(byte version) => (version >> 4, version & 0x0F) switch
    {
        (5, int minor) => $"LDOS 5.{minor}",
        (6, >= 3 and int minor) => $"LS-DOS 6.{minor}",
        (6, int minor) => $"TRSDOS 6.{minor}",
        _ => OtherSystem
    };
}
