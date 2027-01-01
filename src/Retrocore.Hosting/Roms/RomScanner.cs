// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Collections.Concurrent;
using System.IO.Compression;

namespace Retrocore.Hosting.Roms;

/// <summary>
///  Finds known ROMs in folders by their bytes, whatever their files are called.
/// </summary>
/// <remarks>
///  <para>
///   It looks in a folder's subfolders and inside <c>.zip</c> files, and changes nothing. Only a file of a known ROM's
///   size is read. What it reads is remembered by the file's size and date, so looking again reads only what changed.
///  </para>
/// </remarks>
/// <param name="sizes">The sizes a known ROM's file can have.</param>
internal sealed class RomScanner(IReadOnlySet<int> sizes)
{
    private const int DeepestFolder = 16;

    private static readonly EnumerationOptions s_everything = new()
    {
        RecurseSubdirectories = true,
        MaxRecursionDepth = DeepestFolder,
        IgnoreInaccessible = true,
    };

    private readonly int _largest = sizes.Count == 0 ? 0 : sizes.Max();
    private readonly ConcurrentDictionary<string, ScannedFile> _files = [];
    private readonly ConcurrentDictionary<string, Dictionary<RomKey, RomFile>> _folders = [];

    /// <summary>
    ///  Gets the scanner for the ROMs of Retrocore's own catalog.
    /// </summary>
    internal static RomScanner BuiltIn { get; } = new(RomCatalog.BuiltIn.Sizes);

    /// <summary>
    ///  Finds a ROM's file in a folder.
    /// </summary>
    /// <param name="folder">The folder's full path, or a file's.</param>
    /// <param name="key">The bytes to find.</param>
    /// <returns>The file, or null when none there has them.</returns>
    internal RomFile? Find(string folder, RomKey key)
    {
        // What the last look found is still right while its file is the same. Otherwise the folder is looked through again,
        // as the file may have been added since.
        if (_folders.TryGetValue(folder, out Dictionary<RomKey, RomFile>? last)
            && last.TryGetValue(key, out RomFile? file)
            && Read(new(file.Path)).Contains(file))
        {
            return file;
        }

        return Scan(folder).GetValueOrDefault(key);
    }

    /// <summary>
    ///  Looks through a folder.
    /// </summary>
    /// <param name="folder">The folder's full path, or a file's.</param>
    /// <returns>The files of known sizes, the first of each by its path.</returns>
    internal IReadOnlyDictionary<RomKey, RomFile> Scan(string folder)
    {
        Dictionary<RomKey, RomFile> found = [];
        IEnumerable<FileInfo> files = File.Exists(folder)
            ? [new(folder)]
            : Directory.Exists(folder)
                ? new DirectoryInfo(folder).EnumerateFiles("*", s_everything)
                : [];

        List<FileInfo> candidates = [];
        bool isWhole = true;
        try
        {
            foreach (FileInfo file in files)
            {
                if (IsCandidate(file)) { candidates.Add(file); }
            }
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            // One on a drive that went away has what was found until then, and is looked through again the next time.
            isWhole = false;
        }

        // Only the reading is parallel: the native compiler takes tens of gigabytes over a parallel SelectMany and OrderBy.
        foreach (RomFile file in candidates
            .AsParallel()
            .Select(Read)
            .ToArray()
            .SelectMany(files => files)
            .OrderBy(file => file.Path, StringComparer.OrdinalIgnoreCase)
            .ThenBy(file => file.Entry, StringComparer.OrdinalIgnoreCase))
        {
            found.TryAdd(file.Key, file);
        }

        if (isWhole) { _folders[folder] = found; }
        return found;
    }

    /// <summary>
    ///  Reads a file's bytes.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <returns>The bytes.</returns>
    /// <exception cref="IOException">The file cannot be read, or changed since it was found.</exception>
    internal static byte[] ReadBytes(RomFile file)
    {
        byte[] bytes;
        if (file.Entry is null)
        {
            bytes = File.ReadAllBytes(file.Path);
        }
        else
        {
            using ZipArchive zip = ZipFile.OpenRead(file.Path);
            ZipArchiveEntry entry = zip.GetEntry(file.Entry) ?? throw new IOException($"{file.Path} no longer has {file.Entry}.");
            bytes = Unpack(entry);
        }

        return RomKey.Of(bytes) == file.Key ? bytes : throw new IOException($"{file.Display} changed while it was being read.");
    }

    private static bool IsZip(FileInfo file) => file.Extension.Equals(".zip", StringComparison.OrdinalIgnoreCase);

    private bool IsCandidate(FileInfo file) => IsZip(file) || (file.Length <= _largest && sizes.Contains((int)file.Length));

    private IReadOnlyList<RomFile> Read(FileInfo file)
    {
        try
        {
            if (!file.Exists) { return []; }
            (long Length, DateTime Written) stamp = (file.Length, file.LastWriteTimeUtc);
            bool isSame = _files.TryGetValue(file.FullName, out ScannedFile? known) && (known.Length, known.Written) == stamp;
            if (isSame && known is not null) { return known.Files; }
            IReadOnlyList<RomFile> read = IsZip(file)
                ? ReadZip(file.FullName)
                : IsCandidate(file) ? [new(file.FullName, Entry: null, RomKey.Of(File.ReadAllBytes(file.FullName)))] : [];

            _files[file.FullName] = new(stamp.Length, stamp.Written, read);
            return read;
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException or NotSupportedException)
        {
            // One that cannot be read holds no ROM that could be used.
            return [];
        }
    }

    private List<RomFile> ReadZip(string path)
    {
        List<RomFile> read = [];
        using ZipArchive zip = ZipFile.OpenRead(path);
        foreach (ZipArchiveEntry entry in zip.Entries.Where(entry => entry.Length <= _largest && sizes.Contains((int)entry.Length)))
        {
            read.Add(new(path, entry.FullName, RomKey.Of(Unpack(entry))));
        }

        return read;
    }

    private static byte[] Unpack(ZipArchiveEntry entry)
    {
        // The length is the archive's word for it, so no more than that is read.
        byte[] bytes = new byte[entry.Length];
        using Stream stream = entry.Open();
        stream.ReadExactly(bytes);
        return bytes;
    }
}
