// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Retrocore.Media.Floppy;

namespace Retrocore.Media.Volumes;

/// <summary>
///  A machine's CP/M disk as a volume.
/// </summary>
internal static class CpmVolumes
{
    private const byte Blank = 0xE5;

    /// <summary>
    ///  Reads a disk.
    /// </summary>
    /// <param name="machine">The machine whose disk it is, such as <c>SoftCard</c>.</param>
    /// <param name="records">The disk's records, in CP/M's order.</param>
    /// <param name="geometry">The disk's geometry.</param>
    /// <returns>
    ///  The volume, or null when the directory is not CP/M's, or has never had a file though the disk is not blank. A
    ///  file of a user other than 0 has the user's number and a colon before its name in its path.
    /// </returns>
    internal static IMediaVolume? Read(string machine, byte[] records, CpmGeometry geometry)
    {
        if (!CpmDisk.IsDirectory(records, geometry)) { return null; }

        // A formatted sector is all $E5, and so is a directory no file was ever in: another system's disk can have both
        // where CP/M's directory goes, but not hold nothing else.
        ReadOnlySpan<byte> data = records.AsSpan(geometry.ReservedTracks * geometry.TrackBytes);
        bool neverUsed = !data[..(geometry.DirectoryEntries * 32)].ContainsAnyExcept(Blank);
        if (neverUsed && data.ContainsAnyExcept(Blank)) { return null; }

        int free = CpmDisk.FreeBytes(records, geometry) / geometry.BlockSize;
        FlatVolume volume = new($"CP/M ({machine})", "", new(free, geometry.Blocks, geometry.BlockSize, "blocks"));
        foreach (MediaFile file in CpmDisk.List(records, geometry))
        {
            int user = file.Path.Length == file.Name.Length
                ? 0
                : int.Parse(file.Path.AsSpan(0, file.Path.Length - file.Name.Length - 1), CultureInfo.InvariantCulture);

            string name = file.Type.Length == 0 ? file.Name : file.Name[..^(file.Type.Length + 1)];
            byte[]? contents = null;
            string? problem = null;
            try
            {
                contents = CpmDisk.Read(records, geometry, name, file.Type, user);
            }
            catch (InvalidDataException exception)
            {
                problem = exception.Message;
            }

            volume.Add(file with { Problem = problem }, contents, file.Path);
        }

        return volume;
    }
}
