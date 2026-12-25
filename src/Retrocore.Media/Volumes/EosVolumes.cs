// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Adam;
using Retrocore.Media.Floppy;

namespace Retrocore.Media.Volumes;

/// <summary>
///  Reads the volumes of the Adam's EOS, on disks and data packs.
/// </summary>
/// <remarks>
///  <para>
///   A pack's image has its blocks in order. A disk's has its sectors in order, and the drive's firmware puts a block's
///   two halves on sectors that are not neighbors, the same way on each track.
///  </para>
///  <para>
///   A two-sided disk's image has the second side's tracks after the first's. Its blocks are read in that order too,
///   160 to a side. That is a reading of the image's layout: no 320K drive's firmware, and no disk one wrote, has been
///   seen.
///  </para>
/// </remarks>
internal static class EosVolumes
{
    /// <summary>
    ///  The file system's name.
    /// </summary>
    internal const string FileSystem = "Adam EOS";

    /// <summary>
    ///  The length of a data pack's image: 256 blocks.
    /// </summary>
    internal const int PackLength = 256 * EosDirectory.BlockSize;

    // Where each of a track's halves of blocks is among its sectors.
    private static ReadOnlySpan<byte> Interleave => [0, 5, 2, 7, 4, 1, 6, 3];

    /// <summary>
    ///  Reads the volume of an image.
    /// </summary>
    /// <param name="image">The image, as long as a data pack's or a disk's of one side or two.</param>
    /// <returns>The volume, or null when it has none.</returns>
    internal static EosFiles? Read(byte[] image)
    {
        bool disk = AdamDiskFormat.IsImage(image.Length);
        if (!disk && image.Length != PackLength) { return null; }
        if (EosDirectory.Read(disk ? Blocks(image, toImage: false) : image) is not { } directory)
        {
            return null;
        }

        FlatVolume volume = new(
            FileSystem,
            directory.Name,
            new(directory.FreeBlocks, directory.Count, EosDirectory.BlockSize, "blocks"));

        foreach (EosEntry file in directory.Files)
        {
            string? problem = directory.ProblemOf(file);
            byte[]? contents = problem is null ? directory.ReadFile(file) : null;
            string type = file.Type;
            string name = file.Name.Length == 0 ? " " : file.Name;

            // SAVE and SmartWriter keep the file that a new one replaces, with a small letter for its type.
            bool isBackup = type is "a" or "h"
                && directory.Files.Any(other => other != file && MediaFileRules.Same(other.Name, file.Name) && other.Type is not ("a" or "h"));

            volume.Add(
                new(
                    name,
                    isBackup ? $"{name} (backup)" : name,
                    type,
                    contents?.Length,
                    Locked: (file.Attributes & EosEntry.Locked) != 0,
                    Address: contents is null ? null : EosFiles.AddressOf(type, contents),
                    Sectors: file.Maximum,
                    Hidden: (file.Attributes & EosEntry.SystemFile) != 0,
                    Problem: problem),
                contents,
                $"{name}.{HostFile.AdamExtension(type)}");
        }

        return new(volume, directory, blocks => disk ? Blocks(blocks, toImage: true) : blocks);
    }

    /// <summary>
    ///  Makes the image of a new disk or data pack.
    /// </summary>
    /// <param name="name">The volume's name.</param>
    /// <param name="length">
    ///  Its length: <see cref="PackLength"/> for a data pack, or that of a disk of one side or two.
    /// </param>
    /// <returns>The image.</returns>
    internal static byte[] Create(string name, int length)
    {
        byte[] blocks = EosDirectory.Format(length / EosDirectory.BlockSize, name).ToBlocks();
        return length == PackLength ? blocks : Blocks(blocks, toImage: true);
    }

    /// <summary>
    ///  Gets a disk's blocks from its image, or the other way.
    /// </summary>
    /// <param name="from">The image, or the blocks.</param>
    /// <param name="toImage">Whether to make the image.</param>
    /// <returns>The other.</returns>
    internal static byte[] Blocks(byte[] from, bool toImage)
    {
        byte[] to = new byte[from.Length];
        for (int half = 0; half < from.Length / AdamDiskFormat.SectorSize; half++)
        {
            (int track, int place) = Math.DivRem(half, AdamDiskFormat.SectorsPerTrack);
            int sector = (track * AdamDiskFormat.SectorsPerTrack) + Interleave[place];
            (int source, int target) = toImage ? (half, sector) : (sector, half);
            from.AsSpan(source * AdamDiskFormat.SectorSize, AdamDiskFormat.SectorSize)
                .CopyTo(to.AsSpan(target * AdamDiskFormat.SectorSize));
        }

        return to;
    }
}
