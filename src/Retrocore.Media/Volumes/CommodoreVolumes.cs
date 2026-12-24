// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Commodore;

namespace Retrocore.Media.Volumes;

/// <summary>
///  A Commodore disk as a volume: a 1541's or 4040's, a 1571's of two sides, a 2040's, an 8050's, an 8250's or a 1581's,
///  which can have partitions with files of their own.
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
    /// <returns>
    ///  The disk's volume, and one for each partition that has a directory, or none when the disk has no header of the
    ///  layout's DOS.
    /// </returns>
    internal static IReadOnlyList<IMediaVolume> Read(ReadOnlySpan<byte> image, CommodoreLayout layout, Func<int, bool> isBad, Func<byte[], byte[]>? save)
    {
        if (!layout.HasHeader(image)) { return []; }
        CbmDosDisk disk = CbmDosDisk.From(image, layout);
        List<IMediaVolume> volumes = [Read(disk, layout, isBad, save)];

        // A partition can have partitions. Each is smaller than what it is in, so there is an end to them.
        foreach (CbmDosFile file in disk.Files)
        {
            if ((layout as Drive1581Layout)?.Partition(file) is { } inner)
            {
                volumes.AddRange(Read(image, inner, isBad, save));
            }
        }

        return volumes;
    }

    private static CommodoreFiles Read(CbmDosDisk disk, CommodoreLayout layout, Func<int, bool> isBad, Func<byte[], byte[]>? save)
    {
        FlatVolume volume = new(layout.System, disk.Name, new(disk.BlocksFree, disk.Blocks, CbmDosDisk.BlockData, "blocks"));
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
