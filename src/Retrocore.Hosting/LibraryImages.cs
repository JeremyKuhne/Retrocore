// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using System.Text.Json.Nodes;
using Retrocore.Media.Floppy;
using Retrocore.Media.Volumes;

namespace Retrocore.Hosting;

/// <summary>
///  Takes images out of a library, with their files or without, and stores them in another format.
/// </summary>
/// <remarks>
///  <para>
///   A file that is still another title's is never deleted. Files are deleted only once the library no longer says that they
///   are there, and a converted image is read back first.
///  </para>
/// </remarks>
/// <param name="library">The library.</param>
/// <param name="localData">Local data's folder, where the library's index is kept.</param>
/// <param name="discard">
///  Puts files in the system's trash, or null to delete them for good. A file that it throws an <see cref="IOException"/>
///  for is left where it is.
/// </param>
internal sealed class LibraryImages(MediaLibrary library, string localData, Action<IReadOnlyList<string>>? discard)
{
    private readonly LibraryEditor _editor = new(library);
    private readonly LibraryArranger _arranger = new(library);

    /// <summary>
    ///  Lists the files that only some entries have: their images, and what goes with them, such as a manual.
    /// </summary>
    /// <param name="ids">The ids of titles, releases or images.</param>
    /// <returns>The files that are there, by their paths inside the library.</returns>
    /// <exception cref="InvalidDataException">The library's file cannot be understood.</exception>
    /// <exception cref="IOException">The library cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal IReadOnlyList<string> FilesOf(IReadOnlyCollection<string> ids) =>
        [.. TakeOut(_editor.Read(), ids).Where(path => library.FullPathOf(path) is { } full && File.Exists(full))];

    /// <summary>
    ///  Takes titles, releases or images out of the library. A way to start that named only images which went starts what
    ///  the release has left.
    /// </summary>
    /// <param name="ids">Their ids.</param>
    /// <param name="deleteFiles">Whether to delete the files that <see cref="FilesOf"/> lists.</param>
    /// <returns>What was done.</returns>
    /// <exception cref="InvalidOperationException">
    ///  The library is read-only or its file is of a newer format.
    /// </exception>
    /// <inheritdoc cref="FilesOf"/>
    internal LibraryImagesChange Remove(IReadOnlyCollection<string> ids, bool deleteFiles)
    {
        IReadOnlyList<string> files = [];
        TitlesChange change = _arranger.Change(file => files = TakeOut(file, ids));
        return deleteFiles ? Deleted(change, files) : new(change, 0, 0, 0, []);
    }

    /// <summary>
    ///  Deletes files of the library that no title has.
    /// </summary>
    /// <param name="paths">Their paths inside the library.</param>
    /// <returns>What was done.</returns>
    /// <inheritdoc cref="Remove"/>
    internal LibraryImagesChange Delete(IReadOnlyList<string> paths) => Deleted(change: null, paths);

    /// <summary>
    ///  Finds how images can be stored: each format that holds any of them, as it is and, in an archive, compressed.
    /// </summary>
    /// <param name="ids">The ids of titles, releases or images.</param>
    /// <param name="cancellation">Stops it.</param>
    /// <returns>The ways that change an image, those that change the most first.</returns>
    /// <exception cref="OperationCanceledException">It was stopped.</exception>
    /// <inheritdoc cref="FilesOf"/>
    internal IReadOnlyList<LibraryFormat> Formats(IReadOnlyCollection<string> ids, CancellationToken cancellation)
    {
        LibraryIndex index = LibraryIndex.Refresh(library, localData);
        List<(string Full, string Extension, List<(string Format, string Extension, IReadOnlyList<string> Losses)> Kinds)> images = [];
        foreach (JsonObject image in Chosen(_editor.Read(), ids))
        {
            cancellation.ThrowIfCancellationRequested();
            string? full = Located(image, index).Full;
            if (full is null || images.Exists(each => each.Full == full)) { continue; }
            try
            {
                (byte[] bytes, string extension) = ReadWhole(full);
                IReadOnlyList<ConvertedImage> all = ImageConverter.All(bytes, extension, MediaRecognizer.Read(bytes, extension)[0]);
                images.Add((full, extension.TrimStart('.').ToLowerInvariant(), [.. all.Select(each => (each.Format, each.Extension, each.Image.Losses))]));
            }
            catch (Exception exception) when (exception is IOException or InvalidDataException or UnauthorizedAccessException)
            {
                // Converting it would say why.
            }
        }

        bool[] ways = library.Archive ? [true, false] : [false];
        IEnumerable<(string Format, string Extension)> formats = images
            .SelectMany(image => image.Kinds.Select(kind => (kind.Format, kind.Extension)))
            .Distinct();

        List<LibraryFormat> found = [.. formats.SelectMany(format => ways.Select(compress => Way(format, compress)))];
        found.AddRange(ways.Select(compress => Way(format: null, compress)));

        return [.. found.Where(way => way.Changes != 0).OrderByDescending(way => way.Changes + way.Already)];

        LibraryFormat Way((string Format, string Extension)? format, bool compress)
        {
            int changes = 0;
            int already = 0;
            List<string> losses = [];
            foreach ((string full, string extension, List<(string Format, string Extension, IReadOnlyList<string> Losses)> kinds) in images)
            {
                int at = format is null ? -1 : kinds.FindIndex(each => each.Format == format.Value.Format);
                if (at >= 0)
                {
                    changes++;
                    losses.AddRange(images.Count == 1 ? kinds[at].Losses : kinds[at].Losses.Select(loss => $"{Path.GetFileName(full)}: {loss}"));
                }
                else if (format is null || extension == format.Value.Extension)
                {
                    if (PackedImage.IsCompressed(full) == compress) { already++; }
                    else if (Repacked(full, compress) is not null) { changes++; }
                }
            }

            return new(format?.Format, format?.Extension, compress, changes, already, losses);
        }
    }

    /// <summary>
    ///  Stores images in another format, beside where they are, and has the library use those.
    /// </summary>
    /// <param name="ids">The ids of titles, releases or images.</param>
    /// <param name="to">How to store them, one of <see cref="Formats"/>.</param>
    /// <param name="deleteOriginals">
    ///  Whether to delete the files that they had. Otherwise they stay in the library, in no title.
    /// </param>
    /// <param name="cancellation">Stops it before the library is changed.</param>
    /// <returns>What was done.</returns>
    /// <exception cref="OperationCanceledException">It was stopped.</exception>
    /// <inheritdoc cref="Remove"/>
    internal LibraryImagesChange Convert(
        IReadOnlyCollection<string> ids,
        LibraryFormat to,
        bool deleteOriginals,
        CancellationToken cancellation)
    {
        LibraryFolders.RefuseReadOnly(library.Root);
        if (to.Compress && !library.Archive)
        {
            throw new InvalidOperationException($"{library.Name} is shared, so machines write its images. Only an archive's can be compressed.");
        }

        LibraryIndex index = LibraryIndex.Refresh(library, localData);
        Dictionary<string, (string Path, string Sha256, string? Sectors)> made = [with(LibraryFile.PathComparer)];
        List<(string File, string Why)> left = [];
        long before = 0;
        long after = 0;
        TitlesChange change;
        try
        {
            change = _arranger.Change(file =>
            {
                HashSet<string> tried = [with(LibraryFile.PathComparer)];
                foreach (JsonObject image in Chosen(file, ids).ToList())
                {
                    cancellation.ThrowIfCancellationRequested();
                    (string? full, string why) = Located(image, index);
                    if (full is null || library.PathOf(full) is not { } was)
                    {
                        left.Add((LibraryTitles.Text(image, "path") ?? "", why));
                        continue;
                    }

                    if (tried.Add(was)) { Make(file, was, full); }
                    if (!made.TryGetValue(was, out (string Path, string Sha256, string? Sectors) now)) { continue; }
                    image["path"] = now.Path;
                    ImageHashes.Keep(image, now.Sha256, now.Sectors);
                }
            });
        }
        catch
        {
            // The library does not say what they are, so they are not left in it.
            foreach ((string path, _, _) in made.Values)
            {
                if (library.FullPathOf(path) is { } full) { LibraryCopier.TryDelete(full); }
            }

            throw;
        }

        if (deleteOriginals) { left.AddRange(Deleted(change, [.. made.Keys]).Left); }
        return new(change, made.Count, before, after, left);

        void Make(LibraryFile file, string was, string full)
        {
            string? written = null;
            try
            {
                (byte[] Bytes, string Path)? stored = Stored(full, to);
                if (stored is null) { return; }
                string now = FreePath(file, stored.Value.Path, full);
                written = Write(now, stored.Value.Bytes);
                string sha256 = ImageHashes.Of(written) ?? "";
                if (!string.Equals(sha256, System.Convert.ToHexString(SHA256.HashData(stored.Value.Bytes)), StringComparison.OrdinalIgnoreCase))
                {
                    throw new IOException("The new file does not read back as it was written.");
                }

                before += new FileInfo(full).Length;
                after += new FileInfo(written).Length;
                made[was] = (library.PathOf(written) ?? throw new IOException("It is not in the library."), sha256, ImageHashes.SectorsOf(written));
            }
            catch (Exception exception) when (exception is IOException or InvalidDataException or NotSupportedException or UnauthorizedAccessException)
            {
                if (written is not null) { LibraryCopier.TryDelete(written); }
                left.Add((was, exception.Message));
            }
        }
    }

    // An image's bytes as they are to be stored, and the path they would have, or null for one that is stored so already.
    private static (byte[] Bytes, string Path)? Stored(string full, LibraryFormat to)
    {
        (byte[] bytes, string extension) = ReadWhole(full);
        bool isFormat = to.Format is null || extension.TrimStart('.').Equals(to.Extension, StringComparison.OrdinalIgnoreCase);
        ConvertedImage? converted = null;
        if (to.Format is { } format)
        {
            converted = ImageConverter.All(bytes, extension, MediaRecognizer.Read(bytes, extension)[0]).FirstOrDefault(each => each.Format == format);
            if (converted is null && !isFormat) { throw new NotSupportedException($"{format} can't hold it."); }
        }

        if (converted is not null)
        {
            string path = Path.ChangeExtension(PackedImage.PlainPath(full), converted.Extension);
            return (converted.Image.Bytes, to.Compress ? $"{path}.gz" : path);
        }

        if (PackedImage.IsCompressed(full) == to.Compress) { return null; }
        return Repacked(full, to.Compress) is { } repacked ? (bytes, repacked) : throw new NotSupportedException("It is of a kind that is not compressed.");
    }

    // The path of an image compressed, or as it is, or null for one that is not stored so.
    private static string? Repacked(string full, bool compress) => compress ? PackedImage.CompressedPath(full) : PackedImage.PlainPath(full);

    // An image's bytes, but for one so large that the library doesn't read it either.
    private static (byte[] Bytes, string Extension) ReadWhole(string full) =>
        (PackedImage.LengthOf(full) ?? new FileInfo(full).Length) <= LibraryIndex.MostRead
            ? PackedImage.ReadFile(full)
            : throw new NotSupportedException("It is too large to convert here.");

    // A path that no file has, compressed or not, but the image itself, and at which the library says nothing is.
    private string FreePath(LibraryFile file, string wanted, string own)
    {
        for (int number = 1; ; number++)
        {
            string path = number == 1 ? wanted : MediaLibrary.Numbered(wanted, $"({number})");
            string? other = PackedImage.OtherForm(path);
            bool isFree = !Path.Exists(path) && (other is null || LibraryFile.PathComparer.Equals(other, own) || !Path.Exists(other));
            if (isFree
                && library.PathOf(path) is { } inside
                && !file.Items.ContainsKey(inside)
                && !LibraryTitles.All(file.Titles).Any(each => LibraryFile.PathComparer.Equals(LibraryTitles.Text(each.Image, "path"), inside)))
            {
                return path;
            }
        }
    }

    // Writes an image whole or not at all.
    private static string Write(string path, byte[] bytes)
    {
        string making = $"{path}.{Guid.NewGuid():N}.saving";
        try
        {
            using (FileStream to = new(making, FileMode.CreateNew))
            {
                if (PackedImage.IsCompressed(path))
                {
                    using MemoryStream from = new(bytes);
                    PackedImage.Compress(from, to);
                }
                else
                {
                    to.Write(bytes);
                }
            }

            File.Move(making, path);
            return path;
        }
        finally
        {
            File.Delete(making);
        }
    }

    // Deletes the files among these that no title has now.
    private LibraryImagesChange Deleted(TitlesChange? change, IReadOnlyList<string> paths)
    {
        LibraryFolders.RefuseReadOnly(library.Root);
        List<(string File, string Why)> left = [];
        int deleted = 0;
        long length = 0;
        TitlesChange items = _arranger.Change(file =>
        {
            HashSet<string> used = Used(file);
            foreach (string path in paths)
            {
                if (library.FullPathOf(path) is not { } full || library.IsInner(path)) { continue; }
                if (used.Contains(path))
                {
                    left.Add((path, "Another title has it."));
                    continue;
                }

                try
                {
                    // A disk that is kept as a file for each track goes whole.
                    List<(FileInfo File, long Length)> files = [.. KryoFluxImage.Files(full).Where(each => each.Exists).Select(each => (each, each.Length))];
                    if (discard is not null)
                    {
                        discard([.. files.Select(each => each.File.FullName)]);
                    }
                    else
                    {
                        foreach ((FileInfo each, _) in files)
                        {
                            each.IsReadOnly = false;
                            each.Delete();
                        }
                    }

                    deleted += files.Count;
                    length += files.Sum(each => each.Length);

                    file.Items.Remove(path);
                }
                catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
                {
                    left.Add((path, exception.Message));
                }
            }
        });

        return new(change ?? items, deleted, length, 0, left);
    }

    // Takes entries out, and gives the files that only they had.
    private static List<string> TakeOut(LibraryFile file, IReadOnlyCollection<string> ids)
    {
        HashSet<string> had = Used(file);
        foreach (JsonObject title in file.Titles.ToList())
        {
            if (Is(title))
            {
                file.Titles.Remove(title);
                continue;
            }

            foreach (JsonObject release in LibraryTitles.Releases(title).ToList())
            {
                if (Is(release))
                {
                    LibraryEditor.ListIn(title, "releases").Remove(release);
                    continue;
                }

                List<JsonObject> gone = [.. LibraryTitles.Images(release).Where(Is)];
                foreach (JsonObject image in gone) { LibraryEditor.ListIn(release, "images").Remove(image); }
                if (gone.Count != 0) { KeepStarts(release); }
            }
        }

        had.ExceptWith(Used(file));
        return [.. had];

        bool Is(JsonObject entry) => LibraryTitles.Text(entry, "id") is { } id && ids.Contains(id);

        void KeepStarts(JsonObject release)
        {
            foreach (JsonObject start in LibraryTitles.Starts(release))
            {
                List<string> uses = [.. LibraryTitles.Texts(start["images"])];
                if (uses.RemoveAll(ids.Contains) == 0) { continue; }
                if (uses.Count != 0)
                {
                    start["images"] = new JsonArray([.. uses.Select(id => (JsonNode)id)]);
                    continue;
                }

                start.Remove("images");
                (start["sources"] as JsonObject)?.Remove("images");
            }
        }
    }

    // The files that titles have.
    private static HashSet<string> Used(LibraryFile file) => new(
        LibraryTitles.All(file.Titles).Select(each => each.Image)
            .Concat(file.Titles.SelectMany(LibraryTitles.AllExtras))
            .Select(entry => LibraryTitles.Text(entry, "path"))
            .OfType<string>(),
        LibraryFile.PathComparer);

    private static IEnumerable<JsonObject> Chosen(LibraryFile file, IReadOnlyCollection<string> ids) => LibraryTitles.All(file.Titles)
        .Where(each => ((JsonObject[])[each.Title, each.Release, each.Image]).Any(entry => LibraryTitles.Text(entry, "id") is { } id && ids.Contains(id)))
        .Select(each => each.Image);

    private (string? Full, string Why) Located(JsonObject image, LibraryIndex index)
    {
        try
        {
            return (_editor.FileOf(image, index, cloud: false), "");
        }
        catch (IOException exception)
        {
            return (null, exception.Message);
        }
    }
}
