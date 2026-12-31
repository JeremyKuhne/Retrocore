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
///   A file that is still another title's is never deleted, nor one that the title has by its hash since it was moved. Files
///   are deleted only once the library no longer says that they are there, and a converted image is read back first.
///  </para>
/// </remarks>
/// <param name="library">The library.</param>
/// <param name="localData">Local data's folder, where the library's index is kept.</param>
/// <param name="discard">
///  Puts files in the system's trash, or null to delete them for good. A file that it throws an <see cref="IOException"/>
///  for is left where it is.
/// </param>
/// <param name="keep">
///  Says why a file, by its full path, can't be deleted, such as that a machine uses it, or null when it can.
/// </param>
/// <param name="busy">
///  Says why a file, by its full path, can't be converted, such as that it has unsaved changes, or null when it can.
/// </param>
internal sealed class LibraryImages(
    MediaLibrary library,
    string localData,
    Action<IReadOnlyList<string>>? discard,
    Func<string, string?>? keep = null,
    Func<string, string?>? busy = null)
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
        [.. TakeOut(_editor.Read(), ids, LibraryIndex.Refresh(library, localData)).Where(path => library.FullPathOf(path) is { } full && File.Exists(full))];

    /// <summary>
    ///  Takes titles, releases or images out of the library, with a release or title that is left with none. A way to start
    ///  that named only images which went starts what the release has left.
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
        LibraryIndex index = LibraryIndex.Refresh(library, localData);
        IReadOnlyList<string> files = [];
        TitlesChange change = _arranger.Change(file => files = TakeOut(file, ids, index));
        return deleteFiles ? Deleted(change, files, index) : new(change, 0, 0, 0, []);
    }

    /// <summary>
    ///  Deletes files of the library that no title has.
    /// </summary>
    /// <param name="paths">Their paths inside the library.</param>
    /// <returns>What was done.</returns>
    /// <inheritdoc cref="Remove"/>
    internal LibraryImagesChange Delete(IReadOnlyList<string> paths) =>
        Deleted(change: null, paths, LibraryIndex.Refresh(library, localData));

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
                images.Add((full, extension.TrimStart('.').ToLowerInvariant(), [.. Conversions(bytes, extension).Select(each => (each.Format, each.Extension, each.Image.Losses))]));
            }
            catch (Exception exception) when (exception is IOException or InvalidDataException or NotSupportedException or UnauthorizedAccessException)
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

            return new(format?.Format, format?.Extension, compress, changes, already, losses)
            {
                From = [.. images.Select(image => image.Extension).Distinct()]
            };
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
            throw new InvalidOperationException($"{library.Name} is shared, so machines write its files. Only an archive's can be compressed.");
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
                    KeepItem(file, was, now, LibraryTitles.Text(image, "sha256"));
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

        IReadOnlyList<string> deleted = [];
        if (deleteOriginals)
        {
            // The new files are in the index by now, and a compressed one has the hash of its original.
            LibraryImagesChange gone = Deleted(change, [.. made.Keys], LibraryIndex.Refresh(library, localData));
            left.AddRange(gone.Left);
            deleted = gone.Deleted;
        }

        return new(change, made.Count, before, after, left) { Deleted = deleted };

        // What the library says of the file itself is as true of the new one.
        void KeepItem(LibraryFile file, string was, (string Path, string Sha256, string? Sectors) now, string? hash)
        {
            if (file.Items.ContainsKey(now.Path)) { return; }
            JsonObject? item = file.Items.GetValueOrDefault(was) ?? file.Items.FirstOrDefault(each => hash is not null
                && !index.Images.ContainsKey(each.Key)
                && string.Equals(LibraryTitles.Text(each.Value, "sha256"), hash, StringComparison.OrdinalIgnoreCase)).Value;

            if (item is null) { return; }
            JsonObject kept = (JsonObject)item.DeepClone();
            ImageHashes.Keep(kept, now.Sha256, now.Sectors);
            file.Items[now.Path] = kept;
        }

        void Make(LibraryFile file, string was, string full)
        {
            if (KryoFluxImage.Files(full).Select(each => busy?.Invoke(each.FullName)).FirstOrDefault(why => why is not null) is { } used)
            {
                left.Add((was, used));
                return;
            }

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

                before += KryoFluxImage.Files(full).Sum(each => each.Length);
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
            converted = Conversions(bytes, extension).FirstOrDefault(each => each.Format == format);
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

    // The formats that an image converts to, none for one of a kind that isn't converted, such as a cartridge.
    private static IReadOnlyList<ConvertedImage> Conversions(byte[] bytes, string extension)
    {
        try
        {
            return ImageConverter.All(bytes, extension, MediaRecognizer.Read(bytes, extension)[0]);
        }
        catch (Exception exception) when (exception is ArgumentException or InvalidDataException or InvalidOperationException)
        {
            return [];
        }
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

    // Deletes the files among these that no title has now, after a change that is made already, or alone.
    private LibraryImagesChange Deleted(TitlesChange? change, IReadOnlyList<string> paths, LibraryIndex index)
    {
        List<(string File, string Why)> left = [];
        List<(string Path, List<(string Full, long Length)> Files)> going = [];
        Dictionary<string, JsonObject> items = [with(LibraryFile.PathComparer)];
        TitlesChange made;
        try
        {
            made = _arranger.Change(file =>
            {
                HashSet<string> used = Used(file, index);
                foreach (string path in paths)
                {
                    if (library.FullPathOf(path) is not { } full || library.IsInner(path)) { continue; }
                    try
                    {
                        // A disk that is kept as a file for each track goes whole, or stays whole.
                        List<(string Full, long Length)> files = [.. KryoFluxImage.Files(full).Where(each => each.Exists).Select(each => (each.FullName, each.Length))];
                        string? why = files.Exists(each => library.PathOf(each.Full) is { } inside && used.Contains(inside))
                            ? "Another title has it."
                            : files.Select(each => keep?.Invoke(each.Full)).FirstOrDefault(each => each is not null);

                        if (why is not null)
                        {
                            left.Add((path, why));
                            continue;
                        }

                        going.Add((path, files));
                        if (file.Items.Remove(path, out JsonObject? item)) { items[path] = item; }
                    }
                    catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
                    {
                        left.Add((path, exception.Message));
                    }
                }
            });
        }
        catch (Exception exception) when (change is not null
            && exception is IOException or InvalidDataException or InvalidOperationException or UnauthorizedAccessException)
        {
            // What was changed before stands, and is said, with every file left.
            return new(change, 0, 0, 0, [.. paths.Select(path => (path, exception.Message))]);
        }

        // The library is not held meanwhile, as the system can ask about a file.
        int deleted = 0;
        long length = 0;
        List<string> went = [];
        List<string> stay = [];
        foreach ((string path, List<(string Full, long Length)> files) in going)
        {
            try
            {
                if (discard is not null)
                {
                    discard([.. files.Select(each => each.Full)]);
                }
                else
                {
                    foreach ((string full, _) in files)
                    {
                        File.SetAttributes(full, File.GetAttributes(full) & ~FileAttributes.ReadOnly);
                        File.Delete(full);
                    }
                }

                deleted += files.Count;
                length += files.Sum(each => each.Length);

                // One that was not there is not deleted.
                if (files.Count != 0) { went.Add(path); }
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
            {
                // A disk of several files can be left without some of them.
                int gone = files.Count(each => !File.Exists(each.Full));
                deleted += gone;
                if (gone != 0) { went.Add(path); }
                if (gone == files.Count) { continue; }
                left.Add((path, gone == 0 ? exception.Message : $"Only {gone:N0} of its {files.Count:N0} files went. {exception.Message}"));
                if (items.ContainsKey(path)) { stay.Add(path); }
            }
        }

        if (stay.Count != 0) { PutBack(stay); }

        // Deleting is not taken back, so what the second change did is not said.
        return new(change ?? made, deleted, length, 0, left) { Deleted = went };

        // Says again what was said of files that could not be deleted.
        void PutBack(List<string> stay)
        {
            try
            {
                _arranger.Change(file =>
                {
                    foreach (string path in stay) { file.Items.TryAdd(path, items[path]); }
                });
            }
            catch (Exception exception) when (exception is IOException or InvalidDataException or InvalidOperationException or UnauthorizedAccessException)
            {
                // The files are left, which is said, without what was said of them.
            }
        }
    }

    // Takes entries out, and gives the files that only they had.
    private List<string> TakeOut(LibraryFile file, IReadOnlyCollection<string> ids, LibraryIndex index)
    {
        List<JsonObject> images = [.. LibraryTitles.All(file.Titles).Select(each => each.Image)];
        HashSet<string> had = [with(LibraryFile.PathComparer), .. ExtrasOf(file)];
        foreach (JsonObject title in file.Titles.ToList())
        {
            if (Is(title))
            {
                file.Titles.Remove(title);
                continue;
            }

            bool changed = false;
            foreach (JsonObject release in LibraryTitles.Releases(title).ToList())
            {
                bool goes = Is(release);
                if (!goes)
                {
                    List<JsonObject> gone = [.. LibraryTitles.Images(release).Where(Is)];
                    if (gone.Count == 0) { continue; }
                    foreach (JsonObject image in gone) { LibraryEditor.ListIn(release, "images").Remove(image); }
                    goes = !LibraryTitles.Images(release).Any();
                    if (!goes) { KeepStarts(release); }
                }

                if (!goes) { continue; }
                LibraryEditor.ListIn(title, "releases").Remove(release);
                changed = true;
            }

            if (changed && !LibraryTitles.Releases(title).Any()) { file.Titles.Remove(title); }
        }

        HashSet<JsonObject> stay = [.. LibraryTitles.All(file.Titles).Select(each => each.Image)];
        foreach (JsonObject image in images.Where(image => !stay.Contains(image)))
        {
            // One that was moved is where its hash is.
            if (Located(image, index).Full is { } full && library.PathOf(full) is { } path) { had.Add(path); }
        }

        had.ExceptWith(Used(file, index));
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

    // The files that titles have: those they name, and for an image that is not where it was, every file with its hash.
    private HashSet<string> Used(LibraryFile file, LibraryIndex index)
    {
        HashSet<string> used = [with(LibraryFile.PathComparer), .. ExtrasOf(file)];
        HashSet<string> hashes = [with(StringComparer.OrdinalIgnoreCase)];
        foreach ((_, _, JsonObject image) in LibraryTitles.All(file.Titles))
        {
            string? path = LibraryTitles.Text(image, "path");
            if (path is not null) { used.Add(path); }
            if ((path is null || !index.Images.ContainsKey(path)) && LibraryTitles.Text(image, "sha256") is { } sha256)
            {
                hashes.Add(sha256);
            }
        }

        if (hashes.Count != 0)
        {
            used.UnionWith(_editor.Own(index).Where(each => _editor.HashOf(each) is { } hash && hashes.Contains(hash)).Select(each => each.Key));
        }

        return used;
    }

    private static IEnumerable<string> ExtrasOf(LibraryFile file) => file.Titles
        .SelectMany(LibraryTitles.AllExtras)
        .Select(extra => LibraryTitles.Text(extra, "path"))
        .OfType<string>();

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
