// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Collections.Concurrent;
using System.IO.Compression;
using System.Security.Cryptography;

namespace Retrocore.Hosting.Roms;

/// <summary>
///  A <c>.zip</c> that a ROM was published in: its catalog, and the files it is built from when it has them.
/// </summary>
/// <param name="Catalog">The text of its <c>roms.retrocore</c>.</param>
/// <param name="HasSource">Whether it has a <c>retrocore.json</c>.</param>
internal sealed record RomPackage(string Catalog, bool HasSource)
{
    private const int MostFiles = 1000;
    private const long MostBytes = 16 * 1024 * 1024;
    private const int HashDigits = 12;

    // Each file's, as long as its size and date stay the same. Null for one that isn't a package.
    private static readonly ConcurrentDictionary<string, (long Length, DateTime Written, RomPackage? Package)> s_read = new();

    /// <summary>
    ///  Gets the folder that the sources in packages are unpacked in, each in one of its own, so that the debugger can show
    ///  them.
    /// </summary>
    internal static string Folder { get; set; } = Path.Join(RetrocorePlaces.Current.LocalData, "Published ROMs");

    /// <summary>
    ///  Gets the folder that a file was unpacked in from a package.
    /// </summary>
    /// <param name="path">The file's full path.</param>
    /// <returns>The folder, or null for a file that wasn't.</returns>
    internal static string? FolderOf(string path)
    {
        if (!IsUnpacked(path)) { return null; }
        string root = Path.GetFullPath(Folder);
        int end = path.IndexOf(Path.DirectorySeparatorChar, root.Length + 1);
        return end < 0 ? null : path[..end];
    }

    /// <summary>
    ///  Gets whether a folder is one that a package was unpacked in, so that someone else may have written what is in it.
    /// </summary>
    /// <param name="folder">The folder's full path.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsUnpacked(string folder) =>
        folder.StartsWith(Path.GetFullPath(Folder) + Path.DirectorySeparatorChar, LaunchMedia.PathComparison);

    /// <summary>
    ///  Gets the catalog of ROMs that a place has, in a package or as a file in a folder.
    /// </summary>
    /// <param name="place">The place's path.</param>
    /// <returns>Its text, or null for none.</returns>
    internal static string? CatalogIn(string place)
    {
        try
        {
            string file = Path.Join(place, RomSetFile.FileName);
            return At(place)?.Catalog ?? (File.Exists(file) ? File.ReadAllText(file) : null);
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            return null;
        }
    }

    /// <summary>
    ///  Gets the package that a file is.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <returns>The package, or null when it isn't one.</returns>
    internal static RomPackage? At(string path)
    {
        if (!Path.GetExtension(path).Equals(".zip", StringComparison.OrdinalIgnoreCase)) { return null; }
        FileInfo file = new(path);
        if (!file.Exists) { return null; }
        if (s_read.TryGetValue(path, out (long Length, DateTime Written, RomPackage? Package) known)
            && (known.Length, known.Written) == (file.Length, file.LastWriteTimeUtc))
        {
            return known.Package;
        }

        RomPackage? package = Read(path);
        s_read[path] = (file.Length, file.LastWriteTimeUtc, package);
        return package;
    }

    /// <summary>
    ///  Gets the folder that a package's files are in, unpacking them the first time.
    /// </summary>
    /// <param name="path">The package's file.</param>
    /// <returns>The folder, or null when it has no sources, or they can't be unpacked.</returns>
    internal static string? Unpacked(string path)
    {
        if (At(path) is not { HasSource: true }) { return null; }
        try
        {
            string hash;
            using (FileStream file = File.OpenRead(path))
            {
                hash = Convert.ToHexString(SHA256.HashData(file))[..HashDigits];
            }

            string folder = Path.Join(Path.GetFullPath(Folder), $"{Path.GetFileNameWithoutExtension(path)} {hash}");
            if (Directory.Exists(folder))
            {
                if (IsWhole(path, folder)) { return folder; }

                // Someone's changes to it, perhaps, so it is kept. What was published is what the ROM is built from.
                string changed = $"{folder} changed {DateTime.Now:yyyy-MM-dd HHmmssfff}";
                string kept = changed;

                // Two can be in the same millisecond.
                for (int copy = 2; Directory.Exists(kept); copy++) { kept = $"{changed} {copy}"; }
                Directory.Move(folder, kept);
            }

            // Under another name until it is whole, as two machines can start at once.
            string part = Path.Join(Folder, $"{Guid.NewGuid():N}.part");
            Directory.CreateDirectory(part);
            try
            {
                Unpack(path, part);
                Directory.Move(part, folder);
            }
            catch (IOException) when (Directory.Exists(folder))
            {
                // The other was first.
            }
            finally
            {
                if (Directory.Exists(part)) { Directory.Delete(part, recursive: true); }
            }

            return folder;
        }
        catch (Exception exception) when (exception is NotSupportedException || LaunchRoms.IsUnreadable(exception))
        {
            return null;
        }
    }

    private static RomPackage? Read(string path)
    {
        try
        {
            using ZipArchive zip = ZipFile.OpenRead(path);
            if (zip.GetEntry(RomSetFile.FileName) is not { Length: <= MostBytes } catalog) { return null; }
            using StreamReader reader = new(catalog.Open());
            return new(reader.ReadToEnd(), zip.GetEntry(RomProject.FileName) is not null);
        }
        catch (Exception exception) when (exception is NotSupportedException || LaunchRoms.IsUnreadable(exception))
        {
            return null;
        }
    }

    // Whether a folder still has each of a package's files as they were, and no other in place of one of the SDK's.
    private static bool IsWhole(string path, string folder)
    {
        using ZipArchive zip = ZipFile.OpenRead(path);
        HashSet<string> files = [with(StringComparer.FromComparison(LaunchMedia.PathComparison))];
        foreach (ZipArchiveEntry entry in zip.Entries.Where(entry => entry.Name.Length != 0))
        {
            FileInfo file = new(Path.GetFullPath(entry.FullName, folder));
            files.Add(file.FullName);
            if (!file.Exists || file.Length != entry.Length) { return false; }
            using Stream stream = entry.Open();
            byte[] bytes = new byte[entry.Length];
            stream.ReadExactly(bytes);
            if (!bytes.AsSpan().SequenceEqual(File.ReadAllBytes(file.FullName))) { return false; }
        }

        return !Directory.EnumerateFiles(folder, "*", SearchOption.AllDirectories)
            .Any(file => !files.Contains(file) && SdkFiles.Exists(Path.Join(SdkModules.SdkDirectory, Path.GetRelativePath(folder, file))));
    }

    private static void Unpack(string path, string folder)
    {
        string root = Path.GetFullPath(folder) + Path.DirectorySeparatorChar;
        using ZipArchive zip = ZipFile.OpenRead(path);
        long left = MostBytes;
        HashSet<string> written = [with(StringComparer.FromComparison(LaunchMedia.PathComparison))];
        foreach (ZipArchiveEntry entry in zip.Entries.Where(entry => entry.Name.Length != 0))
        {
            if (zip.Entries.Count > MostFiles || entry.Length < 0 || entry.Length > left)
            {
                throw new InvalidDataException($"{path} is too large for a published ROM.");
            }

            left -= entry.Length;
            string to = Path.GetFullPath(entry.FullName, root);
            if (!to.StartsWith(root, StringComparison.Ordinal))
            {
                throw new InvalidDataException($"{path} has a file outside its folder.");
            }

            if (!written.Add(to)) { throw new InvalidDataException($"{path} has {entry.FullName} twice."); }

            Directory.CreateDirectory(Path.GetDirectoryName(to) ?? root);

            // The length is the archive's word for it, so no more than that is written.
            byte[] bytes = new byte[entry.Length];
            using Stream stream = entry.Open();
            stream.ReadExactly(bytes);
            File.WriteAllBytes(to, bytes);
        }
    }
}
