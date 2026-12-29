// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.IO.Compression;
using System.Security.Cryptography;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  Finds the images that a library describes and does not have, as one made from a pack of only details, in the user's own
///  files, and copies them into it.
/// </summary>
/// <remarks>
///  <para>
///   An image is known by its SHA-256 alone, whatever its file is called, so what is copied is what the library's maker
///   had. It goes to the first place where the library says it is, which is enough, as the library finds an image by its hash
///   too. In a folder, files that are not images by their names, and those in the cloud only, are not read.
///  </para>
/// </remarks>
/// <param name="library">The library.</param>
/// <param name="localData">Local data's folder, where the library's index is kept.</param>
internal sealed class MissingImages(MediaLibrary library, string localData)
{
    // More than any image a machine here takes.
    private const long Longest = 512 * 1024 * 1024;

    /// <summary>
    ///  Looks for the images in files, folders, and .zip and gzip files, and copies those found into the library.
    /// </summary>
    /// <param name="paths">The files, folders and compressed files.</param>
    /// <param name="cancellation">Stops it. What was copied until then stays.</param>
    /// <param name="progress">Says how many files are read, and of how many, or null.</param>
    /// <returns>What was found.</returns>
    /// <exception cref="InvalidOperationException">The library is read-only.</exception>
    /// <exception cref="InvalidDataException">The library's file cannot be understood.</exception>
    /// <exception cref="IOException">The library cannot be read, or a path is not there.</exception>
    /// <exception cref="UnauthorizedAccessException">The library cannot be read.</exception>
    internal FoundMissing Find(IReadOnlyList<string> paths, CancellationToken cancellation, Action<int, int>? progress = null)
    {
        LibraryFolders.RefuseReadOnly(library.Root);
        Dictionary<string, List<string>> missing = Missing();
        List<string> copied = [];
        List<(string File, string Why)> left = [];
        HashSet<string> extensions = new(missing.Values.SelectMany(places => places).Select(PackedImage.KindOf), StringComparer.OrdinalIgnoreCase);
        List<string> files = [];
        foreach (string path in paths) { files.AddRange(FilesIn(path, extensions)); }
        for (int at = 0; at < files.Count && missing.Count != 0 && !cancellation.IsCancellationRequested; at++)
        {
            progress?.Invoke(at, files.Count);
            string file = files[at];
            try
            {
                if (LibraryPack.IsPack(file)) { LookInZip(file); }
                else if (PackedImage.IsGzip(file)) { LookInGzip(file, file); }
                else if (ImageHashes.Of(file) is not { } sha256) { left.Add((file, "It cannot be read.")); }
                else if (missing.TryGetValue(sha256, out List<string>? places))
                {
                    Copy(sha256, places, file, () => File.OpenRead(file));
                }
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or InvalidDataException or NotSupportedException)
            {
                left.Add((file, exception.Message));
            }
        }

        return new(copied, missing.Count, left);

        void LookInZip(string zip)
        {
            using ZipArchive archive = ZipFile.OpenRead(zip);
            foreach (ZipArchiveEntry entry in archive.Entries.Where(entry => entry.Length is > 0 and <= Longest && IsImage(entry.FullName, extensions)))
            {
                if (cancellation.IsCancellationRequested) { return; }
                string from = $"{zip}/{entry.FullName}";
                try
                {
                    using Stream stream = entry.Open();
                    string sha256 = Convert.ToHexStringLower(SHA256.HashData(stream));
                    if (missing.TryGetValue(sha256, out List<string>? places))
                    {
                        Copy(sha256, places, from, entry.Open);
                    }
                    else if (PackedImage.IsGzip(entry.FullName))
                    {
                        // Aside, as a gzip file says its length at its end, which a .zip file's entry can't be moved to.
                        string packed = Path.Join(Path.GetTempPath(), $"retrocore-found-{Guid.NewGuid():N}.gz");
                        try
                        {
                            entry.ExtractToFile(packed);
                            LookInGzip(packed, from);
                        }
                        finally
                        {
                            File.Delete(packed);
                        }
                    }
                }
                catch (Exception exception) when (exception is IOException or InvalidDataException or NotSupportedException)
                {
                    // The archive's other images can still be right.
                    left.Add((from, exception.Message));
                }
            }
        }

        void LookInGzip(string file, string from)
        {
            // A library can have the compressed file itself, when its name doesn't say that it is an image.
            if (!PackedImage.IsCompressed(file) && ImageHashes.Of(file) is { } own && missing.TryGetValue(own, out List<string>? compressed))
            {
                Copy(own, compressed, from, () => File.OpenRead(file));
                return;
            }

            // Unpacked aside first, as what it says of its length need not be so.
            string unpacked = Path.Join(Path.GetTempPath(), $"retrocore-found-{Guid.NewGuid():N}");
            try
            {
                using (FileStream to = File.Create(unpacked)) { PackedImage.Unpack(file, to, Longest); }
                string sha256;
                using (FileStream image = File.OpenRead(unpacked))
                {
                    sha256 = Convert.ToHexStringLower(SHA256.HashData(image));
                }

                if (missing.TryGetValue(sha256, out List<string>? places))
                {
                    Copy(sha256, places, from, () => File.OpenRead(unpacked));
                }
            }
            finally
            {
                File.Delete(unpacked);
            }
        }

        // To the first place that the library gives it where it can be.
        void Copy(string sha256, List<string> places, string from, Func<Stream> open)
        {
            string why = "";
            foreach (string place in places)
            {
                try
                {
                    Put(place, sha256, open);
                    copied.Add(place);
                    missing.Remove(sha256);
                    return;
                }
                catch (Exception exception) when (exception is ArgumentException or IOException or UnauthorizedAccessException)
                {
                    why = exception.Message;
                }
            }

            left.Add((from, why));
        }
    }

    /// <summary>
    ///  Gets the images that the library describes and does not have.
    /// </summary>
    /// <returns>The places inside the library that it gives each, by the image's SHA-256.</returns>
    /// <exception cref="InvalidDataException">The library's file cannot be understood.</exception>
    /// <exception cref="IOException">The library cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">The library cannot be read.</exception>
    internal Dictionary<string, List<string>> Missing()
    {
        Dictionary<string, List<string>> missing = [with(StringComparer.OrdinalIgnoreCase)];
        if (LibraryFile.Load(Path.Join(library.Root, MediaLibrary.FileName)) is not { } file) { return missing; }
        LibraryIndex index = LibraryIndex.Refresh(library, localData);
        LibraryEditor editor = new(library);
        List<KeyValuePair<string, IndexedImage>> own = editor.Own(index);
        HashSet<string> there = new(own.Select(image => image.Value.Sha256).OfType<string>(), StringComparer.OrdinalIgnoreCase);
        List<(string? Path, JsonObject Says)> described =
        [
            .. LibraryTitles.All(file.Titles).Select(of => (LibraryTitles.Text(of.Image, "path"), of.Image)),
            .. file.Items.Select(item => ((string?)item.Key, item.Value))
        ];

        // One that is too large for the index to hash is taken to be what is said of its place, though it can have changed:
        // reading it takes long, and check does.
        there.UnionWith(described
            .Where(of => of.Path is not null && index.Images.TryGetValue(of.Path, out IndexedImage? image) && image.Sha256 is null)
            .Select(of => LibraryTitles.Text(of.Says, "sha256"))
            .OfType<string>());

        foreach ((string? path, JsonObject says) in described)
        {
            // One that is at its place with another hash was changed there, which is not to be missing.
            if (path is null
                || index.Images.ContainsKey(path)
                || LibraryTitles.Text(says, "sha256") is not { } sha256
                || there.Contains(sha256))
            {
                continue;
            }

            if (!missing.TryGetValue(sha256, out List<string>? places)) { missing[sha256] = places = []; }
            if (!places.Contains(path, LibraryFile.PathComparer)) { places.Add(path); }
        }

        // One that is anywhere else can be one that moved. It takes long to read, so only while something is missing.
        HashSet<string> known = new(described.Select(of => of.Path).OfType<string>(), LibraryFile.PathComparer);
        foreach (KeyValuePair<string, IndexedImage> image in own.Where(image => image.Value.Sha256 is null && !known.Contains(image.Key)))
        {
            if (missing.Count == 0) { break; }
            if (editor.HashOf(image) is { } sha256) { missing.Remove(sha256); }
        }

        return missing;
    }

    private void Put(string place, string sha256, Func<Stream> open)
    {
        if (library.FullPathOf(place) is not { } full || Path.GetDirectoryName(full) is not { } folder)
        {
            throw new ArgumentException($"{place} is not a place in the library.");
        }

        new LibraryEditor(library).RefuseFolder(folder);
        if (Path.Exists(full)) { throw new IOException($"{place} is there already."); }
        Directory.CreateDirectory(folder);
        string making = $"{full}.{Guid.NewGuid():N}.saving";
        try
        {
            using (Stream from = open())
            using (FileStream to = new(making, FileMode.CreateNew))
            {
                if (PackedImage.IsCompressed(full)) { PackedImage.Compress(from, to); }
                else { from.CopyTo(to); }
            }

            // It can have changed since it was read, or its .zip say another length than it has.
            using (FileStream copy = File.OpenRead(making))
            using (Stream image = PackedImage.IsCompressed(full) ? new GZipStream(copy, CompressionMode.Decompress) : copy)
            {
                if (!string.Equals(Convert.ToHexString(SHA256.HashData(image)), sha256, StringComparison.OrdinalIgnoreCase))
                {
                    throw new IOException("It changed while it was copied.");
                }
            }

            File.Move(making, full);
        }
        finally
        {
            File.Delete(making);
        }
    }

    // The files that a path is or has which can be one of the images, by their names.
    private static List<string> FilesIn(string path, HashSet<string> extensions)
    {
        string full = Path.GetFullPath(path);
        if (File.Exists(full)) { return [full]; }
        if (!Directory.Exists(full)) { throw new FileNotFoundException($"{path} is not there."); }

        // As a library lists its files: not past links, nor hidden files.
        MediaLibrary folder = MediaLibrary.Read(full, full, readOnly: true, []);
        return
        [
            .. folder.Entries()
                .Where(entry => !entry.InCloud && (IsImage(entry.Path, extensions) || LibraryPack.IsPack(entry.Path)) && (entry.Length <= Longest || LibraryPack.IsPack(entry.Path)))
                .Select(entry => folder.FullPathOf(entry.Path))
                .OfType<string>()
                .Order(StringComparer.Ordinal)
        ];
    }

    private static bool IsImage(string name, HashSet<string> extensions) =>
        !name.EndsWith('/') && (extensions.Contains(Path.GetExtension(name)) || PackedImage.IsGzip(name) || ArchivedImages.IsImage(name));
}
