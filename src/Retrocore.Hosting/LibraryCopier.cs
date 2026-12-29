// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Media.Floppy;

namespace Retrocore.Hosting;

/// <summary>
///  Copies titles from one library to another with their releases, starts, details and images, or moves them.
/// </summary>
/// <remarks>
///  <para>
///   A title keeps its id in the other library, and so do its releases, images and starts, so one copied again is known.
///   One with another id is the same when it has the same name and neither library says another publisher.
///  </para>
///  <para>
///   An image that the other library has already is not copied again. One whose file is not there is only described, as in
///   a pack of details.
///  </para>
/// </remarks>
/// <param name="from">The library to copy from.</param>
/// <param name="to">The library to copy to.</param>
/// <param name="localData">Local data's folder, where the libraries' indexes are kept.</param>
internal sealed class LibraryCopier(MediaLibrary from, MediaLibrary to, string localData)
{
    private readonly LibraryEditor _from = new(from);
    private readonly LibraryEditor _to = new(to);

    /// <summary>
    ///  Gets the library that titles are copied from.
    /// </summary>
    internal MediaLibrary From => from;

    /// <summary>
    ///  Gets the library that titles are copied to.
    /// </summary>
    internal MediaLibrary To => to;

    /// <summary>
    ///  Finds what the other library has of titles, before they are copied.
    /// </summary>
    /// <param name="titles">The titles' ids.</param>
    /// <returns>The titles, in the order given. Each is to be copied with what the other library has kept.</returns>
    /// <exception cref="ArgumentException">A title is not in the library any more.</exception>
    /// <exception cref="InvalidDataException">A library's file cannot be understood.</exception>
    /// <exception cref="IOException">A library's file cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal IReadOnlyList<TitleCopy> Plan(IReadOnlyList<string> titles)
    {
        Dictionary<string, JsonObject> theirs = _from.Read().Titles.ToDictionary(title => Id(title));
        List<JsonObject> mine = _to.Read().Titles;
        return
        [
            .. titles.Distinct().Select(id =>
            {
                JsonObject title = theirs.GetValueOrDefault(id) ?? throw Gone(from);
                string name = LibraryTitles.Text(title, "name") ?? "";
                if (Same(title, mine) is not { } same)
                {
                    return new TitleCopy(id, name, Same: null, LibraryTitles.Releases(title).Count(), []);
                }

                Dictionary<JsonObject, JsonObject> releases = Releases(title, same);
                return new TitleCopy(
                    id,
                    name,
                    Id(same),
                    LibraryTitles.Releases(title).Count() - releases.Count,
                    [
                        .. Differences(title, same, LibraryTitles.TitleKeys),
                        .. releases.SelectMany(pair => Differences(pair.Key, pair.Value, LibraryTitles.ReleaseKeys)),
                        .. from pair in releases
                           from image in LibraryTitles.Images(pair.Key)
                           let there = LibraryTitles.Images(pair.Value).FirstOrDefault(each => IsHash(HashOf(each), HashOf(image)))
                           where there is not null
                           from difference in Differences(image, there, LibraryTitles.ImageKeys)
                           select difference,
                        .. from pair in releases.Append(new(title, same))
                           from extra in LibraryTitles.Extras(pair.Key)
                           let file = HashOfExtra(@from, extra).Sha256
                           let there = SameExtra(to, pair.Value, extra, file ?? HashOf(extra), read: file is not null).Extra
                           where there is not null
                           from difference in Differences(extra, there, LibraryTitles.ExtraKeys)
                           select difference
                    ]);
            })
        ];
    }

    /// <summary>
    ///  Copies titles, or none of them when it stops part way. A title with a file that cannot be read is left
    ///  out.
    /// </summary>
    /// <param name="titles">The titles, as <see cref="Plan"/> gave them, with what was chosen for each.</param>
    /// <param name="cancellation">Stops it.</param>
    /// <param name="progress">Told how many images are done, and of how many; or null.</param>
    /// <returns>What was copied.</returns>
    /// <exception cref="ArgumentException">
    ///  A title that the other library had is not in it any more, or an image is none it can have.
    /// </exception>
    /// <exception cref="InvalidOperationException">
    ///  The library is read-only or its file is of a newer format.
    /// </exception>
    /// <exception cref="InvalidDataException">A library's file cannot be understood.</exception>
    /// <exception cref="IOException">A file cannot be read or written.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    /// <exception cref="OperationCanceledException">It was stopped.</exception>
    internal LibraryCopy Copy(IReadOnlyList<TitleCopy> titles, CancellationToken cancellation, Action<int, int>? progress = null) =>
        new LibraryCopyRun(from, to, localData, cancellation, progress).Copy(titles);

    /// <summary>
    ///  Copies titles as <see cref="Copy"/> does, and takes those copied out of the library that they were in, with the files
    ///  of theirs that no other title there has.
    /// </summary>
    /// <param name="titles">The titles, likewise.</param>
    /// <param name="keep">
    ///  Says why a file has to stay where it is, such as that a machine uses it, or gives null.
    /// </param>
    /// <param name="cancellation">Stops it while the images are copied.</param>
    /// <param name="progress">Told how many images are copied, and of how many; or null.</param>
    /// <returns>What was moved.</returns>
    /// <inheritdoc cref="Copy"/>
    internal LibraryCopy Move(
        IReadOnlyList<TitleCopy> titles,
        Func<string, string?> keep,
        CancellationToken cancellation,
        Action<int, int>? progress = null)
    {
        LibraryFolders.RefuseReadOnly(from.Root);
        LibraryCopyRun run = new(from, to, localData, cancellation, progress);
        LibraryCopy copy = run.Copy(titles);
        List<(string, string)> left = [.. copy.Left];
        HashSet<string> used = [with(LibraryFile.PathComparer)];
        HashSet<string> moved = [];
        TitlesChange change;
        try
        {
            change = new LibraryArranger(from).Change(file =>
            {
                foreach ((TitleCopy title, JsonObject was, _) in run.Ready)
                {
                    int at = file.Titles.FindIndex(each => Id(each) == title.Id);
                    if (at >= 0 && JsonNode.DeepEquals(file.Titles[at], was))
                    {
                        file.Titles.RemoveAt(at);
                        moved.Add(title.Id);
                    }
                    else if (at >= 0)
                    {
                        left.Add((title.Name, $"It changed in {from.Name} as it was copied, so it is still there."));
                    }
                }

                foreach ((_, _, JsonObject image) in LibraryTitles.All(file.Titles))
                {
                    if (run.FileOf(image) is { } full) { used.Add(full); }
                }

                used.UnionWith(file.Titles
                    .SelectMany(LibraryTitles.AllExtras)
                    .Select(extra => from.FullPathOf(LibraryTitles.Text(extra, "path") ?? ""))
                    .OfType<string>());
            });
        }
        catch
        {
            _ = TakeBack(copy, keep: _ => null);
            throw;
        }

        List<(string, string, string)> deleted = [];
        foreach (CopiedImage image in run.Ready.Where(each => moved.Contains(each.Copy.Id)).SelectMany(each => each.Files.Values).OfType<CopiedImage>())
        {
            // Another title there has it, or it was seen to already, as two releases can share it.
            if (image.Files.Any(used.Contains)) { continue; }
            used.UnionWith(image.Files);
            int before = deleted.Count;
            try
            {
                // The tracks of a disk go together or not at all.
                if (Stays(image) is { } why)
                {
                    left.Add((image.Files[0], why));
                    continue;
                }

                foreach (string path in image.Files)
                {
                    string copied = run.Placed[path];
                    string sha256 = ImageHashes.Of(copied) ?? "";
                    if (!ImageSorter.Remove(path, copied))
                    {
                        throw new IOException($"{to.Name} uses this file itself.");
                    }

                    deleted.Add((path, copied, sha256));
                }
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
            {
                left.Add((image.Files[0], exception.Message));
                for (int at = deleted.Count - 1; at >= before; at--)
                {
                    try
                    {
                        PackedImage.CopyAs(deleted[at].Item2, deleted[at].Item1);
                        deleted.RemoveAt(at);
                    }
                    catch (Exception again) when (again is IOException or UnauthorizedAccessException)
                    {
                        // Undo brings it back.
                    }
                }
            }
        }

        return copy with { Titles = moved.Count, From = change, Deleted = deleted, Left = left };

        string? Stays(CopiedImage image)
        {
            if (from.IsInner(image.Inside)) { return $"It is of a library inside {from.Name}."; }
            foreach (string path in image.Files)
            {
                if (keep(path) is { } why) { return why; }
                if (!run.Placed.TryGetValue(path, out string? copied) || !IsHash(ImageHashes.Of(copied), ImageHashes.Of(path)))
                {
                    return $"The one in {to.Name} is not the same as it.";
                }
            }

            return null;
        }
    }

    /// <summary>
    ///  Takes back what was copied or moved: puts both libraries' titles back, and the files that were deleted, and deletes
    ///  those that were made.
    /// </summary>
    /// <param name="copy">What was copied or moved.</param>
    /// <param name="keep">
    ///  Says why a file that was made has to stay, such as that a machine uses it, or gives null.
    /// </param>
    /// <returns>
    ///  Whether it was taken back. It is not when the titles, or a file that was deleted, changed since.
    /// </returns>
    /// <exception cref="InvalidOperationException">A library is read-only or its file is of a newer format.</exception>
    /// <exception cref="InvalidDataException">A library's file cannot be understood.</exception>
    /// <exception cref="IOException">A file cannot be read or written.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal bool TakeBack(LibraryCopy copy, Func<string, string?> keep)
    {
        LibraryArranger into = new(to);
        List<string> restored = [];
        bool done = false;
        try
        {
            if (copy.From is not null) { LibraryFolders.RefuseReadOnly(from.Root); }
            foreach ((string file, string of, string sha256) in copy.Deleted)
            {
                if (Path.Exists(file) || !IsHash(ImageHashes.Of(of), sha256)) { return false; }
                Directory.CreateDirectory(Path.GetDirectoryName(file) ?? from.Root);
                restored.Add(file);
                PackedImage.CopyAs(of, file);
            }

            if (!into.Put(copy.Into.Back)) { return false; }
            try
            {
                done = copy.From is not { } change || new LibraryArranger(from).Put(change.Back);
            }
            finally
            {
                if (!done) { _ = into.Put(copy.Into); }
            }
        }
        finally
        {
            if (!done)
            {
                foreach (string file in restored) { TryDelete(file); }
            }
        }

        if (!done) { return false; }
        LibraryFile now = _to.Read();

        // Titles that were there before can have said that an image was where the copy put it.
        HashSet<string> before = [.. copy.Into.OrderWas];
        HashSet<string> used =
        [
            with(LibraryFile.PathComparer),
            .. now.Items.Keys.Where(path => !copy.Supplied.Contains(path)),
            .. LibraryTitles.All(now.Titles)
                .Select(each => (Path: LibraryTitles.Text(each.Image, "path") ?? "", IsBefore: before.Contains(Id(each.Title))))
                .Where(each => !each.IsBefore || !copy.Supplied.Contains(each.Path))
                .Select(each => each.Path),
            .. now.Titles.SelectMany(title => LibraryTitles.AllExtras(title)
                .Select(extra => LibraryTitles.Text(extra, "path"))
                .OfType<string>()
                .Where(path => !before.Contains(Id(title)) || !copy.Supplied.Contains(path)))
        ];

        // One that a machine has written since is that machine's work. The tracks of a disk stay together.
        Dictionary<string, string> made = copy.Copied.ToDictionary(each => each.File, each => each.Sha256, LibraryFile.PathComparer);
        HashSet<string> staying =
        [
            with(LibraryFile.PathComparer),
            .. made.Keys.Where(file => to.PathOf(file) is not { } inside || used.Contains(inside) || keep(file) is not null || !IsHash(ImageHashes.Of(file), made[file]))
        ];

        List<string> going = [.. made.Keys.Where(File.Exists).Where(file => !KryoFluxImage.Files(file).Any(each => staying.Contains(each.FullName)))];
        foreach (string file in going) { TryDelete(file); }
        return true;
    }

    /// <summary>
    ///  Deletes a file that was made, or leaves it, as an image of no title, when it can't be deleted.
    /// </summary>
    /// <param name="file">The file.</param>
    internal static void TryDelete(string file)
    {
        try
        {
            File.Delete(file);
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
        }
    }

    // The title that a library has of one from another.
    private static JsonObject? Same(JsonObject title, List<JsonObject> among) =>
        among.Find(each => Id(each) == Id(title))
            ?? among.Find(each => IsText(each, title, "name") && (each["publisher"] is null || title["publisher"] is null || IsText(each, title, "publisher")));

    /// <summary>
    ///  Finds the releases that a title has of another library's: the same by id, or with all of its images and not for another platform.
    /// </summary>
    /// <param name="title">The other library's title.</param>
    /// <param name="same">The title.</param>
    /// <returns>The title's releases, by the other library's.</returns>
    internal static Dictionary<JsonObject, JsonObject> Releases(JsonObject title, JsonObject same)
    {
        Dictionary<JsonObject, JsonObject> found = [];
        List<JsonObject> left = [.. LibraryTitles.Releases(same)];
        foreach (JsonObject release in LibraryTitles.Releases(title))
        {
            Take(release, left.Find(each => Id(each) == Id(release)));
        }

        foreach (JsonObject release in LibraryTitles.Releases(title).Where(release => !found.ContainsKey(release)))
        {
            List<string?> images = [.. LibraryTitles.Images(release).Select(HashOf)];
            if (images.Count == 0 || images.Contains(item: null)) { continue; }
            List<JsonObject> alike =
            [
                .. left.Where(each => (each["platform"] is null || release["platform"] is null || IsText(each, release, "platform"))
                    && images.All(image => LibraryTitles.Images(each).Any(there => IsHash(HashOf(there), image))))
            ];

            Take(release, alike.Find(each => IsText(each, release, "name")) ?? alike.FirstOrDefault());
        }

        return found;

        void Take(JsonObject release, JsonObject? of)
        {
            if (of is null) { return; }
            found[release] = of;
            left.Remove(of);
        }
    }

    private static IEnumerable<DetailDifference> Differences(JsonObject there, JsonObject here, IEnumerable<string> keys) => keys
        .Where(key => IsOther(there, here, key))
        .Select(key => new DetailDifference(key, Said(there[key]), Said(here[key])));

    /// <summary>
    ///  Gets whether two entries give a detail differently.
    /// </summary>
    /// <param name="there">One entry.</param>
    /// <param name="here">The other.</param>
    /// <param name="key">The detail's key.</param>
    /// <returns>False too when either does not give it.</returns>
    internal static bool IsOther(JsonObject there, JsonObject here, string key) =>
        there[key] is not null && here[key] is not null && Said(there[key]) != Said(here[key]);

    private static string Said(JsonNode? value) => value is JsonArray list ? string.Join(", ", LibraryTitles.Texts(list)) : value?.ToString() ?? "";

    private static bool IsText(JsonObject one, JsonObject other, string key) =>
        string.Equals(LibraryTitles.Text(one, key)?.Trim(), LibraryTitles.Text(other, key)?.Trim(), StringComparison.OrdinalIgnoreCase);

    /// <summary>
    ///  Gets whether two hashes are known and the same.
    /// </summary>
    /// <param name="one">One hash, or null.</param>
    /// <param name="other">The other, or null.</param>
    /// <returns>Whether they are.</returns>
    internal static bool IsHash(string? one, string? other) => one is not null && string.Equals(one, other, StringComparison.OrdinalIgnoreCase);

    /// <summary>
    ///  Gets the hash that a release gives of an image.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>The SHA-256, or null.</returns>
    internal static string? HashOf(JsonObject image) => LibraryTitles.Text(image, "sha256");

    /// <summary>
    ///  Finds the extra of an entry that one to be copied is the same as: the same file, as the same kind of thing or under
    ///  the same id.
    /// </summary>
    /// <param name="library">The library that the entry is in.</param>
    /// <param name="has">The entry, a title or a release.</param>
    /// <param name="extra">The extra to be copied.</param>
    /// <param name="sha256">The hash of its file, or the one that it is described with, or null.</param>
    /// <param name="read">Whether there is a file of it to copy.</param>
    /// <returns>
    ///  The extra and its file. The file is null when the library only describes the extra, and both are null when it has
    ///  none, or one whose file was changed since.
    /// </returns>
    internal static (JsonObject? Extra, string? File) SameExtra(MediaLibrary library, JsonObject has, JsonObject extra, string? sha256, bool read)
    {
        List<JsonObject> all = [.. LibraryTitles.Extras(has)];
        foreach (JsonObject each in all)
        {
            if (IsAs(each) && HashOfExtra(library, each) is
                {
                File: { } file
            } there && IsHash(there.Sha256, sha256))
            {
                return (each, file);
            }
        }

        // One that is described only, by its hash or as the same one. A cheat sheet that was changed since is another.
        JsonObject? same = all.FirstOrDefault(each => IsAs(each) && IsHash(HashOf(each), sha256))
            ?? all.FirstOrDefault(each => Id(each) == Id(extra) && (sha256 is null || HashOf(each) is null));

        bool kept = same is not null && library.FullPathOf(LibraryTitles.Text(same, "path") ?? "") is { } full && Path.Exists(full);
        return (read && kept ? null : same, null);

        bool IsAs(JsonObject each) => LibraryTitles.Text(each, "kind") == LibraryTitles.Text(extra, "kind") || Id(each) == Id(extra);
    }

    // An extra's file and the file's hash, or nulls when it cannot be read.
    private static (string? File, string? Sha256) HashOfExtra(MediaLibrary library, JsonObject extra)
    {
        try
        {
            string full = new LibraryExtras(library).FileOf(extra);
            return (full, ImageHashes.Of(full));
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            return default;
        }
    }

    /// <summary>
    ///  Gets an entry's id.
    /// </summary>
    /// <param name="entry">The entry.</param>
    /// <returns>The id.</returns>
    internal static string Id(JsonObject entry) => LibraryTitles.Text(entry, "id") ?? "";

    /// <summary>
    ///  Makes the exception for a title that a library no longer has.
    /// </summary>
    /// <param name="library">The library.</param>
    /// <returns>The exception.</returns>
    internal static ArgumentException Gone(MediaLibrary library) => new($"A title is not in {library.Name} any more.");
}
