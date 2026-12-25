// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Atari;

namespace Retrocore.Media.Volumes;

/// <summary>
///  A disk of Atari DOS as a volume.
/// </summary>
internal static class AtariVolumes
{
    /// <summary>
    ///  How the name of each of Atari's file systems starts.
    /// </summary>
    internal const string FileSystem = "Atari DOS";

    /// <summary>
    ///  The name of MyDOS's file system.
    /// </summary>
    internal const string MyDos = "MyDOS";

    /// <summary>
    ///  Reads the volume of a disk image.
    /// </summary>
    /// <param name="image">The image, an ATR, XFD or ATX.</param>
    /// <returns>The volume, or null when the disk is not one of Atari DOS or MyDOS.</returns>
    /// <exception cref="InvalidDataException">The image does not read.</exception>
    internal static IMediaVolume? Read(byte[] image)
    {
        AtariDisk disk = AtariDisk.Load(image);
        if (AtariDosDisk.Read(disk) is not { } dos) { return null; }
        string system = dos switch
        {
            { IsMyDos: true } => MyDos,
            { IsDos1: true } => $"{FileSystem} 1",
            { IsEnhanced: true } => $"{FileSystem} 2.5",
            _ => $"{FileSystem} 2"
        };

        FlatVolume volume = new(system, "", new(Math.Min(dos.FreeSectors, dos.Total), dos.Total, dos.DataSize, "sectors"))
        {
            Listing = AtariFiles.Listing,
            HasDirectories = dos.IsMyDos
        };

        if (dos.IsEnhanced ? IsBad(AtariDosDisk.SecondTableSector) || HasBadDirectory() : HasBadDirectory())
        {
            volume.Report("A sector of the directory or of the table of what is free did not read, so files can be missing.");
        }

        IReadOnlyList<AtariDosFile> entries = dos.Files;
        if (entries.Any(file => file.IsOther || (file.IsDirectory && dos.SectorsOf(file).Problem is not null)))
        {
            volume.Report("It has files or directories that are not as Atari's DOS or MyDOS makes them.");
        }

        foreach (AtariDosFile file in entries)
        {
            (IReadOnlyList<int> sectors, string? problem) = dos.SectorsOf(file);
            byte[]? contents = problem is null && !file.IsDirectory ? dos.ReadFile(file) : null;
            if (problem is null && !file.IsClosed)
            {
                problem = "It was never closed, so its end may be missing.";
            }

            if (sectors.Any(IsBad))
            {
                problem = "A sector of it did not read, so what it has is damaged or cut short.";
            }

            volume.Add(
                new(
                    file.Name,
                    file.Path,
                    file.IsDirectory ? "DIR" : "",
                    contents?.Length,
                    file.IsDirectory,
                    file.IsLocked,
                    Sectors: file.Count,
                    Problem: problem),
                contents);
        }

        // An ATX's sectors have places and timing on their tracks, which a change would have to keep.
        if (dos.IsDos1 || disk.Tracks is not null) { return volume; }
        return dos.IsMyDos
            ? new MyDosFiles(volume, entries, Again, changed => Save(image, changed))
            : new AtariFiles(volume, entries, Again, changed => Save(image, changed));

        bool HasBadDirectory() => Enumerable
            .Range(dos.FirstTableSector, AtariDosDisk.FirstDirectorySector + AtariDosDisk.DirectorySectors - dos.FirstTableSector)
            .Any(IsBad);

        // Only an ATX has sectors that do not read.
        bool IsBad(int sector) =>
            disk.Tracks is not null
                && disk.PhysicalSector(sector) is null
                    or { HasData: false }
                    or { CrcError: true }
                    or { IdCrcError: true };

        AtariDosDisk Again()
        {
            AtariDisk again = AtariDisk.Load(image);
            again.IsWriteProtected = false;
            return AtariDosDisk.Read(again) ?? throw new InvalidOperationException("The disk reads as another kind.");
        }
    }

    // The image with the sectors that were changed, and all else as it is.
    private static byte[] Save(byte[] image, AtariDisk changed)
    {
        AtariDisk before = AtariDisk.Load(image);
        if (before.IsWriteProtected)
        {
            throw new IOException("The ATR image is locked, so it is not changed.");
        }

        byte[] result = [.. image];
        int start = AtariDisk.IsAtr(image) ? AtariDisk.HeaderSize : 0;
        bool padded = before.SectorSize == 256 && AtariDisk.IsPadded(image);
        byte[] old = new byte[before.SectorSize];
        byte[] data = new byte[before.SectorSize];
        for (int sector = 1; sector <= before.SectorCount; sector++)
        {
            int size = before.SizeOf(sector);
            before.ReadSector(sector, old);
            changed.ReadSector(sector, data);
            if (!data.AsSpan(0, size).SequenceEqual(old.AsSpan(0, size)))
            {
                data.AsSpan(0, size).CopyTo(result.AsSpan(start + AtariDisk.OffsetOf(sector, before.SectorSize, padded)));
            }
        }

        return result;
    }
}
