// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Retrocore.Media.Altair;
using Retrocore.Media.Floppy;

namespace Retrocore.Media.Volumes;

/// <summary>
///  A machine's CP/M disk as a volume.
/// </summary>
internal static class CpmVolumes
{
    private const byte Blank = 0xE5;

    /// <summary>
    ///  Gets what a CP/M 2.2b disk of the Altair's is called, and its geometry.
    /// </summary>
    /// <param name="layout">The disk's layout.</param>
    /// <returns>The machine, as <see cref="Read"/> takes it, and the geometry.</returns>
    internal static (string Machine, CpmGeometry Geometry) Altair(AltairDiskLayout layout) =>
        layout == AltairDiskLayout.Minidisk ? ("Altair Minidisk", CpmGeometry.AltairMinidisk) : ("Altair", CpmGeometry.Altair);

    /// <summary>
    ///  Reads a disk.
    /// </summary>
    /// <param name="machine">The machine whose disk it is, such as <c>SoftCard</c>.</param>
    /// <param name="records">The disk's records, in CP/M's order.</param>
    /// <param name="geometry">The disk's geometry.</param>
    /// <param name="image">Makes the image of a disk with changed records, or null when the image is only read.</param>
    /// <param name="outside">What the disk has outside its records to start its system, or null for nothing.</param>
    /// <param name="isBad">Whether a block did not read, or is marked damaged, or null when all are good.</param>
    /// <param name="isFixed">Whether no new file goes in a block though it read, or null for none.</param>
    /// <returns>
    ///  The volume, or null when the directory is not CP/M's, or has never had a file though the disk is not blank. A
    ///  file of a user other than 0 has the user's number and a colon before its name in its path.
    /// </returns>
    internal static IMediaVolume? Read(
        string machine,
        byte[] records,
        CpmGeometry geometry,
        Func<byte[], byte[]>? image,
        CpmOutside? outside = null,
        Func<int, bool>? isBad = null,
        Func<int, bool>? isFixed = null)
    {
        if (!CpmDisk.IsDirectory(records, geometry)) { return null; }

        // A formatted sector is all $E5, and so is a directory no file was ever in. Another system's disk can have such
        // sectors where CP/M's directory goes, but then has something in the blocks CP/M's files would have.
        int start = geometry.ReservedTracks * geometry.TrackBytes;
        ReadOnlySpan<byte> blocks = records.AsSpan(start, geometry.Blocks * geometry.BlockSize);
        bool neverUsed = !Directory(records, geometry).ContainsAnyExcept(Blank);
        if (neverUsed && blocks[(geometry.DirectoryBlocks * geometry.BlockSize)..].ContainsAnyExcept(Blank))
        {
            return null;
        }

        int free = CpmDisk.FreeBytes(records, geometry) / geometry.BlockSize;
        FlatVolume volume = new($"CP/M ({machine})", "", new(free, geometry.Blocks, geometry.BlockSize, "blocks"))
        {
            Listing = CpmFiles.Listing
        };

        if (isBad is not null && Enumerable.Range(0, geometry.DirectoryBlocks).Any(isBad))
        {
            volume.Report("A sector of the directory did not read, so files can be missing.");
        }

        List<(int User, string Name, string Type)> names = [];
        foreach (MediaFile file in CpmDisk.List(records, geometry))
        {
            int user = file.Path.Length == file.Name.Length
                ? 0
                : int.Parse(file.Path.AsSpan(0, file.Path.Length - file.Name.Length - 1), CultureInfo.InvariantCulture);

            string name = file.Type.Length == 0 ? file.Name : file.Name[..^(file.Type.Length + 1)];
            names.Add((user, name, file.Type));
            byte[]? contents = null;
            string? problem = null;
            if (file.Length > (geometry.Blocks + geometry.ReservedBlocks) * geometry.BlockSize)
            {
                // Left unread, as a damaged directory could ask for gigabytes.
                const string TooLong = "Its directory entry makes it longer than the disk, so it is damaged or mostly never written.";
                volume.Add(file with { Problem = TooLong }, contents: null, file.Path);
                continue;
            }

            try
            {
                contents = CpmDisk.Read(records, geometry, name, file.Type, user);
            }
            catch (InvalidDataException exception)
            {
                problem = exception.Message;
            }

            IEnumerable<int> own = CpmDisk.BlocksOf(records, geometry, name, file.Type, user);
            if (problem is null && isBad is not null && own.Any(isBad))
            {
                problem = "A sector of it did not read, so what it has is damaged.";
            }

            volume.Add(file with { Problem = problem }, contents, file.Path);
        }

        return image is null
            ? volume
            : new CpmFiles(volume, names, records, geometry, image)
            {
                Outside = outside,
                IsBad = isFixed is null ? isBad : block => isFixed(block) || (isBad is not null && isBad(block))
            };
    }

    /// <summary>
    ///  Gets whether a directory has a 256-byte sector that no file was ever in before one that has had a file. CP/M
    ///  gives a file the first unused entry, so its own directory has none.
    /// </summary>
    /// <param name="records">The disk's records, in the order to try.</param>
    /// <param name="geometry">The disk's geometry.</param>
    /// <returns>Whether it has such a gap.</returns>
    internal static bool HasGap(byte[] records, CpmGeometry geometry)
    {
        ReadOnlySpan<byte> directory = Directory(records, geometry);
        int used = directory.LastIndexOfAnyExcept(Blank) / 256;
        for (int sector = 0; sector < used; sector++)
        {
            if (!directory.Slice(sector * 256, 256).ContainsAnyExcept(Blank)) { return true; }
        }

        return false;
    }

    private static ReadOnlySpan<byte> Directory(byte[] records, CpmGeometry geometry) =>
        records.AsSpan(geometry.ReservedTracks * geometry.TrackBytes, geometry.DirectoryEntries * 32);
}
