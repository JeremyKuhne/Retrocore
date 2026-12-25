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
    /// <param name="save">
    ///  Makes the image of the disk from its new sectors, or null for a format that is only read.
    /// </param>
    /// <returns>
    ///  The disk's volume, and one for each partition that has a directory, or none when the disk has no header of the
    ///  layout's DOS. A Commodore 64's or 128's CP/M disk has its CP/M volume first, and then the drive's own, if any.
    /// </returns>
    internal static IReadOnlyList<IMediaVolume> Read(ReadOnlySpan<byte> image, CommodoreLayout layout, Func<int, bool> isBad, Func<byte[], byte[]>? save)
    {
        byte[] sectors = image.ToArray();
        List<IMediaVolume> volumes = [];
        if (Cpm(sectors, layout, isBad, save) is { } cpm) { volumes.Add(cpm); }
        HashSet<int> seen = [];
        Add(layout);
        return volumes;

        // A partition can have partitions. Each is read once, however many entries of a damaged disk lead to it.
        void Add(CommodoreLayout part)
        {
            if (!seen.Add(part.DirectoryTrack) || !part.HasHeader(sectors)) { return; }
            CbmDosDisk disk = CbmDosDisk.From(sectors, part);
            volumes.Add(Read(disk, part, isBad, save));
            foreach (CbmDosFile file in disk.Files)
            {
                if ((part as Drive1581Layout)?.Partition(file) is { } inner) { Add(inner); }
            }
        }
    }

    private static IMediaVolume? Cpm(byte[] sectors, CommodoreLayout layout, Func<int, bool> isBad, Func<byte[], byte[]>? save)
    {
        // Error codes, which can follow the sectors, are kept by whoever saves them.
        byte[] own = sectors[..layout.Size];
        return CommodoreCpmLayout.Of(own, layout) is not { } cpm
            ? null
            : CpmVolumes.Read(
                cpm.Machine,
                cpm.Records(own),
                cpm.Geometry,
                save is null ? null : records => save(Whole(records, system: null)),
                save is null
                    ? null
                    : new(cpm.System(own), (records, system) => save(Whole(records, system)), cpm.TakesSystem),
                block => cpm.SectorsOf(block).Any(isBad));

        // A one-sided disk in a two-sided image has nothing of its own on the other side.
        byte[] Whole(byte[] records, byte[]? system) => cpm.With(own, records, system);
    }

    private static IMediaVolume Read(CbmDosDisk disk, CommodoreLayout layout, Func<int, bool> isBad, Func<byte[], byte[]>? save)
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

            string type = file.IsPartition ? "CBM" : CommodoreFiles.TypeName(file.Type);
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

        return save is null ? volume : new CommodoreFiles(volume, entries, disk.ToD64(), layout, isBad, save);
    }
}
