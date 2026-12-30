// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using System.Text;

namespace Retrocore.Hosting;

/// <summary>
///  The list of a game's disks in an <c>.m3u</c> file, which launchers start a game on several disks by.
/// </summary>
/// <remarks>
///  <para>
///   Each line is a disk's path, in order, from the list's own folder when it isn't a full one. A line that starts with
///   <c>#</c> is a remark, and what follows a <c>|</c> in the line is the disk's label, which isn't used.
///  </para>
/// </remarks>
internal static class DiskList
{
    /// <summary>
    ///  The extension of a list.
    /// </summary>
    internal const string Extension = ".m3u";

    // A list is a few lines of text; anything larger is another kind of file.
    private const long Longest = 64 * 1024;

    /// <summary>
    ///  Gets whether a file is a list, by its extension.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <returns>True when it is.</returns>
    internal static bool IsList(string path) => path.EndsWith(Extension, StringComparison.OrdinalIgnoreCase);

    /// <summary>
    ///  Reads a list.
    /// </summary>
    /// <param name="path">The list.</param>
    /// <returns>Its disks' full paths in order, each once.</returns>
    /// <exception cref="InvalidDataException">It names no disk, or one that isn't there, or isn't a list.</exception>
    /// <exception cref="IOException">It cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal static IReadOnlyList<string> Read(string path)
    {
        string name = Path.GetFileName(path);
        string full = Path.GetFullPath(path);
        if (new FileInfo(full).Length > Longest)
        {
            throw new InvalidDataException($"{name} is too long to be a list.");
        }

        List<string> disks = [];
        foreach (string line in File.ReadAllLines(full))
        {
            string entry = line.Trim();
            if (entry.Length == 0 || entry.StartsWith('#')) { continue; }
            if (entry.Contains('\0')) { throw new InvalidDataException($"{name} isn't a list of disks."); }
            string disk = Resolved(entry);
            int label = entry.IndexOf('|');
            if (label > 0 && !File.Exists(disk)) { disk = Resolved(entry[..label].TrimEnd()); }
            if (!File.Exists(disk))
            {
                throw new InvalidDataException($"{name} lists {Path.GetFileName(disk)}, which isn't there.");
            }

            if (IsList(disk))
            {
                throw new InvalidDataException($"{name} lists another list, {Path.GetFileName(disk)}.");
            }

            if (!disks.Contains(disk, LibraryFile.PathComparer)) { disks.Add(disk); }
        }

        return disks.Count != 0 ? disks : throw new InvalidDataException($"{name} lists no disks.");

        string Resolved(string entry) => Path.GetFullPath(MediaReferences.Separated(entry), Path.GetDirectoryName(full) ?? "");
    }

    /// <summary>
    ///  Gets the hash that tells a game's file from another: of a list, its disks' contents in order, so that neither a
    ///  remark in it nor a new place for its folder makes it another game.
    /// </summary>
    /// <param name="path">The list or image.</param>
    /// <returns>The SHA-256 hash, or null when it, or one of its disks, cannot be read.</returns>
    internal static string? HashOf(string path)
    {
        if (!IsList(path)) { return ImageHashes.Of(path); }
        try
        {
            string?[] hashes = [.. Read(path).Select(ImageHashes.Of)];
            return hashes.Contains(value: null)
                ? null
                : Convert.ToHexStringLower(SHA256.HashData(Encoding.ASCII.GetBytes(string.Join('\n', hashes))));
        }
        catch (Exception exception) when (exception is InvalidDataException or IOException or UnauthorizedAccessException)
        {
            return null;
        }
    }
}
