// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Commodore;

namespace Retrocore.Media.Volumes;

/// <summary>
///  A Commodore 1541 or 4040 disk as a volume.
/// </summary>
internal static class CommodoreVolumes
{
    /// <summary>
    ///  Reads a disk.
    /// </summary>
    /// <param name="image">The disk, as a D64 image.</param>
    /// <returns>The volume, or null when track 18 has no DOS 2 header.</returns>
    internal static IMediaVolume? Read(ReadOnlySpan<byte> image)
    {
        // The header names the directory's track and the DOS's format, A.
        int header = GcrLayout.FirstSector(CbmDosDisk.DirectoryTrack) * GcrLayout.SectorSize;
        if (image[header] != CbmDosDisk.DirectoryTrack || image[header + 2] != 'A') { return null; }

        CbmDosDisk disk = CbmDosDisk.FromD64(image);
        int blocks = GcrLayout.Sectors - GcrLayout.SectorsOn(CbmDosDisk.DirectoryTrack);
        FlatVolume volume = new("Commodore DOS 2", disk.Name, new(disk.BlocksFree, blocks, CbmDosDisk.BlockData, "blocks"));
        if (disk.DirectoryProblem is { } broken) { volume.Report(broken); }
        foreach (CbmDosFile file in disk.Files)
        {
            byte[]? contents = null;
            string? problem = file.IsClosed ? null : "It was never closed, so its end may be missing.";
            try
            {
                contents = file.Type == CbmDosFileType.Deleted && file.Track == 0 ? [] : disk.ReadFile(file);
            }
            catch (InvalidDataException exception)
            {
                problem = exception.Message;
            }

            string type = file.Type switch
            {
                CbmDosFileType.Deleted => "DEL",
                CbmDosFileType.Sequential => "SEQ",
                CbmDosFileType.Program => "PRG",
                CbmDosFileType.User => "USR",
                CbmDosFileType.Relative => "REL",
                _ => $"${(int)file.Type:X2}"
            };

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

        return volume;
    }
}
