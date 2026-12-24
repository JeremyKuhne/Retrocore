// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Commodore;

namespace Retrocore.Media.Volumes;

/// <summary>
///  A Commodore disk as a volume: a 1541's or 4040's, a 1571's of two sides, or a 2040's.
/// </summary>
internal static class CommodoreVolumes
{
    /// <summary>
    ///  Reads a disk.
    /// </summary>
    /// <param name="image">The disk's sectors in order, and after them any error codes.</param>
    /// <param name="layout">How the sectors are numbered.</param>
    /// <param name="isBad">Whether a sector did not read, or is marked damaged.</param>
    /// <param name="save">Makes the image of the disk from its new sectors.</param>
    /// <returns>The volume, or null when track 18 has no header of the layout's DOS.</returns>
    internal static IMediaVolume? Read(ReadOnlySpan<byte> image, CommodoreLayout layout, Func<int, bool> isBad, Func<byte[], byte[]> save)
    {
        // The header names the directory's track and the DOS's format.
        if (CbmDosDisk.HeaderDos(image) != layout.Dos) { return null; }
        CbmDosDisk disk = CbmDosDisk.From(image, layout);
        int blocks = layout.Dos == CommodoreDos.Dos1 ? 670 : 664 * (disk.Tracks / GcrLayout.Tracks);
        string system = layout.Dos == CommodoreDos.Dos1 ? "Commodore DOS 1" : "Commodore DOS 2";
        FlatVolume volume = new(system, disk.Name, new(disk.BlocksFree, blocks, CbmDosDisk.BlockData, "blocks"));
        if (disk.DirectoryProblem is { } broken) { volume.Report(broken); }
        if (disk.DirectorySectors.Any(isBad))
        {
            volume.Report("A sector of the directory did not read, so files can be missing.");
        }

        IReadOnlyList<CbmDosFile> entries = disk.Files;
        foreach (CbmDosFile file in entries)
        {
            byte[]? contents = null;
            string? problem = file.IsClosed ? null : "It was never closed, so its end may be missing.";
            if (disk.SectorsOf(file).Sectors.Any(isBad))
            {
                problem = "A sector of it did not read, so what it has is damaged or cut short.";
            }

            try
            {
                contents = file.IsLine ? [] : disk.ReadFile(file);
            }
            catch (InvalidDataException exception)
            {
                problem = exception.Message;
            }

            string type = CommodoreFiles.TypeName(file.Type);
            volume.Add(
                new(
                    file.Name,
                    file.Name,
                    type,
                    contents?.Length,
                    Locked: file.IsLocked,
                    Address: file.Type == CbmDosFileType.Program && contents is [byte low, byte high, ..] ? low | (high << 8) : null,
                    Sectors: file.Blocks,
                    TypeCode: (int)file.Type,
                    Problem: problem),
                contents,
                $"{file.Name}.{type.TrimStart('$').ToLowerInvariant()}");
        }

        return new CommodoreFiles(volume, entries, disk.ToD64(), layout, isBad, save);
    }
}
