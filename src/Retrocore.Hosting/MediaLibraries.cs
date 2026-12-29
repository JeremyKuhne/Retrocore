// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  The libraries on this PC as the hosts use them: which one holds an image, and so whether it is read-only or loads
///  its disks locked; the libraries' images the language server offers a drive; and a saved image's hash kept in its
///  library's <c>library.retrocore</c>.
/// </summary>
/// <remarks>
///  <para>
///   The libraries are found as <see cref="MediaLibrary.Find"/> finds them, from <see cref="RetrocorePlaces.Current"/>,
///   and kept until <c>locations.json</c> changes, or for a few seconds, so a library made or changed meanwhile is
///   found soon after. A drive's state, which the views ask for often, asks none of this: its disk's source answers as
///   the disk was read or saved, or as a refused save left it (<see cref="DiskSource.InReadOnlyLibrary"/>). An image in
///   libraries one inside another is in the innermost.
///  </para>
///  <para>
///   A read-only library, as <c>locations.json</c> marks one, has nothing written into it: its images load locked and
///   save only as new files elsewhere. That holds for every image under its folder, even
///   one in a writable library inside it, and even when the library is not used because another has its name; a save or
///   recording to a file whose own link leads into it is refused too (<see cref="WritesIntoReadOnly"/>), as a save
///   follows that link; links to folders are not followed. Only while <c>locations.json</c> cannot be read is no
///   library known to be read-only. A library whose <c>library.retrocore</c> says <c>"loadLocked": true</c> loads its
///   disks locked, as master disks would be, though the machine can unlock one.
///  </para>
///  <para>
///   A library whose <c>library.retrocore</c> says <c>"archive": true</c> is an archive: machines use its images, and
///   write none. A file marked read-only is no reason for a disk from one to load locked, and the machine's save makes a copy
///   of its own (<see cref="MachineHome"/>), which it uses from then on. A person or an agent can still change the
///   archive outside a machine, unless it is read-only too. This also holds when the library is not used because
///   another has its name, and for a file reached through links that lead into one. A library that is a .zip file
///   (<see cref="LibraryPack"/>) is both an archive and read-only.
///  </para>
/// </remarks>
internal static class MediaLibraries
{
    // How long the libraries found are kept while nothing they were found from changes.
    private static readonly TimeSpan s_kept = TimeSpan.FromSeconds(5);

    private static readonly Lock s_finding = new();
    private static FoundLibraries? s_found;

    /// <summary>
    ///  Has the libraries looked for again the next time they are asked about, as one was just changed.
    /// </summary>
    internal static void LookAgain()
    {
        lock (s_finding) { s_found = null; }
    }

    /// <summary>
    ///  Gets the library of a name.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <returns>The library, or null when none has it.</returns>
    internal static MediaLibrary? Named(string name) =>
        Found().Libraries.FirstOrDefault(library => string.Equals(library.Name, name, StringComparison.OrdinalIgnoreCase));

    /// <summary>
    ///  Gets the library an image is in.
    /// </summary>
    /// <param name="path">The image's full path.</param>
    /// <returns>The library, or null for an image in none.</returns>
    internal static MediaLibrary? Of(string path)
    {
        if (FullPath(path) is not { } full) { return null; }
        if (ArchivedImages.LibraryImageOf(full, Found().Everything) is { } image) { full = image; }

        // Of libraries one inside another, the innermost.
        return Found().Libraries
            .Where(library => library.PathOf(full) is not null)
            .MaxBy(library => Path.TrimEndingDirectorySeparator(library.Root).Length);
    }

    /// <summary>
    ///  Gets whether an image is in a read-only library, into which nothing is written.
    /// </summary>
    /// <param name="path">The image's full path.</param>
    /// <returns>True when it is.</returns>
    internal static bool IsReadOnly(string path)
    {
        if (FullPath(path) is not { } full) { return false; }
        if (ArchivedImages.LibraryImageOf(full, Found().Everything) is { } image) { full = image; }
        return Found().ReadOnlyRoots.Any(root => MediaLibrary.Inside(root, full) is not null);
    }

    /// <summary>
    ///  Gets whether a write to a file would go into a read-only library: the file is in one, or it is a link that
    ///  leads into one, as a save follows (<see cref="ImageWriter.Resolve"/>). It reads the link, so it is for a load
    ///  or a write, not a drive's state.
    /// </summary>
    /// <param name="path">The file's full path.</param>
    /// <returns>True when it would.</returns>
    internal static bool WritesIntoReadOnly(string path) =>
        IsReadOnly(path) || (Resolved(path) is { } target && IsReadOnly(target));

    /// <summary>
    ///  Gets the archive a machine's write to a file would go into: the file is in one, or its own link or a
    ///  folder's on the way leads into one. It reads the links, so it is for a load or a write, not a drive's state.
    /// </summary>
    /// <param name="path">The file's full path.</param>
    /// <returns>The archive, or null when the file is in none.</returns>
    internal static MediaLibrary? ArchiveOf(string path) => InArchive(path)?.Archive;

    /// <summary>
    ///  Gets the archive a file is in, as <see cref="ArchiveOf"/> does, and where in it.
    /// </summary>
    /// <param name="path">The file's full path.</param>
    /// <returns>
    ///  The archive, the file's path inside it, and whether the archive's name stands for it, which it does not when
    ///  another library has the name; or null when the file is in none.
    /// </returns>
    internal static (MediaLibrary Archive, string Inside, bool Named)? InArchive(string path)
    {
        if (FullPath(path) is not { } full) { return null; }
        FoundLibraries found = Found();

        // What a machine has of a compressed image is unpacked in local data, and is still the archive's.
        if (ArchivedImages.LibraryImageOf(full, found.Everything) is { } image) { return In(image); }
        return In(full) ?? (RealPath(full) is { } target ? In(target) : null);

        // A zip that is no longer used is known by its name, which the folder it was extracted to has, or the zip when it
        // is back, unless that is now another library's. One with no id is the same when the image is there too.
        bool StandsFor(MediaLibrary library, string inside) => library.Zip is not null
            && !found.Libraries.Exists(other => string.Equals(other.Name, library.Name, StringComparison.OrdinalIgnoreCase)
                && (library.Id is null ? !File.Exists(other.FullPathOf(inside)) : other.Id != library.Id));

        (MediaLibrary Archive, string Inside, bool Named)? In(string file)
        {
            // Of libraries one inside another, the innermost says: the one with the least of the path inside it. A
            // library's folder may itself be reached through a link.
            (MediaLibrary Library, string Inside)? innermost = null;
            foreach (MediaLibrary library in found.Everything)
            {
                string? inside = library.PathOf(file);
                if (inside is null && found.RealRoots.TryGetValue(library.Root, out string? real))
                {
                    inside = MediaLibrary.Inside(real, file);
                }

                if (inside is not null && (innermost is not { } best || inside.Length < best.Inside.Length))
                {
                    innermost = (library, inside);
                }
            }

            return innermost is { Library.Archive: true } archive
                ? (archive.Library, archive.Inside, found.Libraries.Contains(archive.Library) || StandsFor(archive.Library, archive.Inside))
                : null;
        }
    }

    /// <summary>
    ///  Gets whether machines write nothing where a file is: in a read-only library or an archive.
    /// </summary>
    /// <param name="path">The file's full path.</param>
    /// <returns>True when they write nothing there.</returns>
    internal static bool TakesNothing(string path) => WritesIntoReadOnly(path) || ArchiveOf(path) is not null;

    /// <summary>
    ///  Refuses a machine's new file, as a recording or a blank disk, in a library machines write nothing into.
    /// </summary>
    /// <param name="path">The file's full path.</param>
    /// <param name="instead">What to do instead, such as <c>record somewhere else</c>.</param>
    /// <exception cref="ArgumentException">The file is in a read-only library or an archive.</exception>
    internal static void RefuseNew(string path, string instead)
    {
        if (WritesIntoReadOnly(path))
        {
            throw new ArgumentException($"{path} is in a read-only library, into which nothing is written; {instead}.");
        }

        if (ArchiveOf(path) is { } archive)
        {
            throw new ArgumentException($"{path} is in {archive.Name}, an archive, into which machines write nothing; {instead}.");
        }
    }

    /// <summary>
    ///  Refuses a folder a machine's drive would write into, as <see cref="RefuseNew"/> does a file, wherever the
    ///  folder's own links lead.
    /// </summary>
    /// <param name="folder">The folder's full path.</param>
    /// <exception cref="ArgumentException">The folder is, or is in, a read-only library or an archive.</exception>
    internal static void RefuseServed(string folder)
    {
        RefuseNewIn(folder, "use a copy of the folder, as the drive writes into it");
    }

    /// <summary>
    ///  Refuses a folder that new files are to go in, as <see cref="RefuseNew"/> does a file, wherever the folder's own
    ///  links lead.
    /// </summary>
    /// <param name="folder">The folder's full path.</param>
    /// <param name="instead">What to do instead, such as <c>choose another folder</c>.</param>
    /// <exception cref="ArgumentException">The folder is, or is in, a read-only library or an archive.</exception>
    internal static void RefuseNewIn(string folder, string instead)
    {
        RefuseNew(Path.Join(folder, "file"), instead);
        if (RealPath(folder) is { } real) { RefuseNew(Path.Join(real, "file"), instead); }
    }

    /// <summary>
    ///  Gets the file a launch gives for memory that a battery keeps, which the machine writes.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <param name="name">The option, such as <c>batteryRam</c>.</param>
    /// <returns>The file's full path, or null when the launch gives none.</returns>
    /// <exception cref="ArgumentException">The file is in a read-only library or an archive.</exception>
    internal static string? MemoryFile(JsonObject args, string name)
    {
        string? path = args.FullPath(name);
        if (path is not null) { RefuseNew(path, $"keep {name} somewhere else"); }
        return path;
    }

    /// <summary>
    ///  Gets whether an image is in a library that loads its disks locked.
    /// </summary>
    /// <param name="path">The image's full path.</param>
    /// <returns>True when it is.</returns>
    internal static bool LoadsLocked(string path) =>
        Of(path)?.LoadLocked == true || ArchiveOf(path)?.LoadLocked == true;

    /// <summary>
    ///  Keeps a saved image's hash in its library's <c>library.retrocore</c>, when the library has an item or a title for
    ///  it, so that still follows the image by its hash: the one at the image's path, or else the one with the hash the
    ///  image had, as browsing matches an item to an image moved within the library. A save follows an image's own link,
    ///  so when the path is one, the file it leads to keeps its hash in its library too.
    /// </summary>
    /// <param name="path">The image's full path, just saved.</param>
    /// <param name="was">The image's SHA-256 before the save, or null for a new image.</param>
    /// <param name="sha256">Its SHA-256 now.</param>
    /// <returns>Why the hash could not be kept, or null.</returns>
    internal static string? Saved(string path, string? was, string sha256)
    {
        string? note = KeepHash(path, was, sha256);
        if (Resolved(path) is not { } target || string.Equals(target, Path.GetFullPath(path), LaunchMedia.PathComparison))
        {
            return note;
        }

        // The target has the links of its folders followed, which a library's folder, as it is written, may not.
        string there = Of(target) is null ? Found().Libraries.Select(In).FirstOrDefault(full => full is not null) ?? target : target;
        string? other = KeepHash(there, was, sha256);
        return note ?? other;

        string? In(MediaLibrary library)
        {
            string? root = RealPath(library.Root);
            string? inside = root is null ? null : MediaLibrary.Inside(root, target);
            return inside is null ? null : library.FullPathOf(inside);
        }
    }

    // Keeps the hash of the image at a path, as the path is written.
    private static string? KeepHash(string path, string? was, string sha256)
    {
        if (WritesIntoReadOnly(path) || Of(path) is not { } library || library.PathOf(Path.GetFullPath(path)) is not { } inside)
        {
            return null;
        }

        string file = Path.Join(library.Root, MediaLibrary.FileName);
        try
        {
            // Under its lock in local data, as another host may be keeping another image's hash in it.
            using FileStream _ = ImageWriter.Lock(RealPath(file) ?? file);
            if (LibraryFile.Load(file) is not { } read) { return null; }
            List<JsonObject> items = [.. ItemsFor(library, read, inside, was)
                .Where(item => !string.Equals(HashOf(item), sha256, StringComparison.OrdinalIgnoreCase))];

            if (items.Count == 0) { return null; }
            if (read.IsNewer) { return $"{file} is of a newer format, so its item for {inside} keeps its older hash."; }
            foreach (JsonObject item in items) { ImageHashes.Keep(item, sha256, ImageHashes.SectorsOf(path)); }
            read.Save(file);
            return null;
        }
        catch (Exception exception) when (exception is InvalidDataException or IOException or UnauthorizedAccessException)
        {
            return $"{file} could not be updated with {inside}'s new hash: {exception.Message}";
        }
    }

    /// <summary>
    ///  Answers the language server's <c>retrocore/libraries/list</c>: the libraries on this PC.
    /// </summary>
    /// <param name="parameters">None are needed.</param>
    /// <returns>
    ///  <c>{ "libraries": [{ "name", "id", "root", "readOnly", "loadLocked", "archive", "compress", "zip" }], "problems": [...] }</c>,
    ///  with <c>zip</c> only for one that is a .zip file, whose <c>root</c> is the folder it was unpacked to.
    /// </returns>
    internal static JsonObject List(JsonObject parameters)
    {
        _ = parameters;
        List<string> problems = [];
        JsonArray libraries = [];
        List<string> readOnlyRoots = Found().ReadOnlyRoots;
        foreach (MediaLibrary library in MediaLibrary.Find(RetrocorePlaces.Current, problems))
        {
            // Marked so, or inside a read-only library's folder.
            bool readOnly = library.ReadOnly || InReadOnly(library.Root, readOnlyRoots);

            JsonObject entry = new()
            {
                ["name"] = library.Name,
                ["id"] = library.Id,
                ["root"] = library.Root,
                ["readOnly"] = readOnly,
                ["loadLocked"] = library.LoadLocked,
                ["archive"] = library.Archive,
                ["compress"] = library.Compress,
            };

            if (library.Zip is not null) { entry["zip"] = library.Zip; }
            libraries.Add((JsonNode)entry);
        }

        return new JsonObject { ["libraries"] = libraries, ["problems"] = problems.ToJsonArray() };
    }

    /// <summary>
    ///  Answers the language server's <c>retrocore/libraries/images</c>: the libraries' images a drive takes and a
    ///  machine runs, from each library's index (<see cref="MediaLibrary.Browse"/>), which reads only images new or
    ///  changed since it last did.
    /// </summary>
    /// <param name="parameters">
    ///  <c>formats</c>, the extensions the drive takes without their dot, all when left out; <c>machine</c>, the
    ///  catalog machine, which an image that names the machines it runs on must name; and <c>library</c>, one library's
    ///  name, every library when left out.
    /// </param>
    /// <returns>
    ///  <c>{ "images": [...], "problems": [...] }</c>, each image as <see cref="MediaLibrary.Browse"/> gives it, by
    ///  library and then path.
    /// </returns>
    internal static JsonObject Images(JsonObject parameters)
    {
        HashSet<string>? extensions = parameters["formats"] is JsonArray list
            ? [with(StringComparer.OrdinalIgnoreCase), .. list.Select(Extension).OfType<string>()]
            : null;

        string? machine = parameters.String("machine");
        string? only = parameters.String("library");
        List<string> problems = [];
        JsonArray images = [];
        string localData = RetrocorePlaces.Current.LocalData;
        List<MediaLibrary> found = MediaLibrary.Find(RetrocorePlaces.Current, problems);
        foreach (MediaLibrary library in found)
        {
            if (only is not null && !string.Equals(only, library.Name, StringComparison.OrdinalIgnoreCase))
            {
                continue;
            }

            // An image in a library inside this one is that library's, the innermost, and is given once, there.
            List<MediaLibrary> inner = [.. found.Where(other => other != library && library.PathOf(other.Root) is not null)];
            foreach (JsonObject image in library.Browse(localData, problems))
            {
                if (image.String("file") is { } file && inner.Any(other => other.PathOf(file) is not null))
                {
                    continue;
                }

                string? path = image.String("path");
                if (extensions is not null && (path is null || !extensions.Contains(PackedImage.KindOf(path))))
                {
                    continue;
                }

                if (machine is not null && !Runs(image, machine)) { continue; }
                images.Add((JsonNode)image);
            }
        }

        return new JsonObject { ["images"] = images, ["problems"] = problems.ToJsonArray() };
    }

    // A format as the extension of its images, as dsk is .dsk; null for one that is not text.
    private static string? Extension(JsonNode? format) =>
        format is JsonValue value && value.TryGetValue(out string? text) && text.TrimStart('.') is { Length: > 0 } bare
            ? "." + bare
            : null;

    // Whether an image runs on a catalog machine.
    private static bool Runs(JsonObject image, string machine) =>
        image["hardware"] is not JsonObject hardware || RunsOn(hardware["machines"], machine);

    /// <summary>
    ///  Gets whether what names the machines it is for runs on one: it names none, or names the machine, or the
    ///  Apple III for the Apple III Plus, which runs all its software.
    /// </summary>
    /// <param name="named">The machines' ids, or null for any.</param>
    /// <param name="machine">The catalog's machine.</param>
    /// <returns>Whether it does.</returns>
    internal static bool RunsOn(JsonNode? named, string machine) =>
        named is not JsonArray { Count: > 0 } machines
            || machines.Any(each => each is JsonValue value
                && value.TryGetValue(out string? id)
                && (string.Equals(id, machine, StringComparison.OrdinalIgnoreCase)
                    || (string.Equals(id, "apple3", StringComparison.OrdinalIgnoreCase)
                        && string.Equals(machine, "apple3-plus", StringComparison.OrdinalIgnoreCase))));

    // What the library says of an image: its item and its titles' images.
    private static IEnumerable<JsonObject> ItemsFor(MediaLibrary library, LibraryFile read, string inside, string? was)
    {
        if (ItemFor(library, read, inside, was) is { } item) { yield return item; }
        List<JsonObject> images = [.. LibraryTitles.All(read.Titles).Select(each => each.Image)];
        List<JsonObject> named = [.. images.Where(image => LibraryFile.PathComparer.Equals(LibraryTitles.Text(image, "path"), inside))];
        if (named.Count == 0 && was is not null)
        {
            named = [.. images.Where(image => string.Equals(HashOf(image), was, StringComparison.OrdinalIgnoreCase)
                && (LibraryTitles.Text(image, "path") is not { } path
                    || library.FullPathOf(path) is not { } other
                    || !File.Exists(other)))];
        }

        foreach (JsonObject image in named) { yield return image; }
    }

    // An image's item: the one at its path, else one with the hash it had whose own path names no file, as browsing
    // finds a moved image's item.
    private static JsonObject? ItemFor(MediaLibrary library, LibraryFile read, string inside, string? was)
    {
        if (read.Items.TryGetValue(inside, out JsonObject? item)) { return item; }
        if (was is null) { return null; }
        return read.Items
            .Where(pair => string.Equals(HashOf(pair.Value), was, StringComparison.OrdinalIgnoreCase)
                && (library.FullPathOf(pair.Key) is not { } other || !File.Exists(other)))
            .Select(pair => pair.Value)
            .FirstOrDefault();
    }

    // An item's SHA-256, or null.
    private static string? HashOf(JsonObject item) =>
        item["sha256"] is JsonValue value && value.TryGetValue(out string? sha256) ? sha256 : null;

    // The libraries on this PC and the read-only libraries' folders, found again after a few seconds or when the
    // places they are found from change.
    private static FoundLibraries Found()
    {
        RetrocorePlaces places = RetrocorePlaces.Current;
        // locations.json's length and time are checked each time, so marking a library read-only takes effect at once.
        string where = $"{places.LocationsFile}|{Stamp(places.LocationsFile)}|{places.DataFolder}";
        lock (s_finding)
        {
            if (s_found is { } found && found.Where == where && DateTime.UtcNow - found.When < s_kept)
            {
                return found;
            }

            // What the zips are unpacked to is as they are.
            List<string> readOnly = [Path.Join(places.LocalData, LibraryPack.Folder)];
            if (RealPath(readOnly[0]) is { } packs && packs != readOnly[0]) { readOnly.Add(packs); }
            try
            {
                foreach (LibraryLocation library in Locations.Load(places.LocationsFile).Libraries)
                {
                    if (!library.ReadOnly || FullPath(library.Path) is not { } root) { continue; }

                    // The root as written, and where its links lead, as a linked file's target has every link on its way
                    // followed (ImageWriter.ResolveFully).
                    readOnly.Add(root);
                    if (RealPath(root) is { } real && !string.Equals(real, root, LaunchMedia.PathComparison))
                    {
                        readOnly.Add(real);
                    }
                }
            }
            catch (Exception exception) when (exception is InvalidDataException or IOException or UnauthorizedAccessException)
            {
                // Find says so, in the libraries' list.
            }

            List<MediaLibrary> unused = [];
            List<MediaLibrary> libraries = MediaLibrary.Find(places, [], unused);

            // A machine can still have a disk of a zip that was taken off the list, extracted, or is on a drive that is gone.
            unused.AddRange(LibraryPack.Kept(places.LocalData, [.. libraries, .. unused]));
            Dictionary<string, string> realRoots = [with(LibraryFile.PathComparer)];
            foreach (MediaLibrary library in libraries.Concat(unused))
            {
                if (RealPath(library.Root) is { } leads && !string.Equals(leads, library.Root, LaunchMedia.PathComparison))
                {
                    realRoots[library.Root] = leads;
                }
            }

            s_found = new FoundLibraries(where, DateTime.UtcNow, libraries, unused, readOnly, realRoots);
            return s_found;
        }
    }

    // A file's length and time, or none for one that is not there.
    private static string Stamp(string path) =>
        ImageHashes.Stamp(path) is { } stamp ? $"{stamp.Length}:{stamp.Written.Ticks}" : "";

    // Whether a folder is a read-only library's folder or inside one.
    private static bool InReadOnly(string folder, List<string> readOnlyRoots) => readOnlyRoots.Any(root =>
        MediaLibrary.Inside(root, folder) is not null
            || string.Equals(
                Path.TrimEndingDirectorySeparator(root),
                Path.TrimEndingDirectorySeparator(folder),
                LaunchMedia.PathComparison));

    /// <summary>
    ///  Gets a path with every link on its way followed, to it and its folders.
    /// </summary>
    /// <param name="path">The path.</param>
    /// <returns>The path, or null when the links cannot be read.</returns>
    internal static string? RealPath(string path)
    {
        try
        {
            return ImageWriter.ResolveFully(path);
        }
        catch (Exception exception) when (exception is IOException
            or UnauthorizedAccessException
            or ArgumentException
            or NotSupportedException)
        {
            return null;
        }
    }

    // A path with its own link followed, as a save follows it, or null when it cannot be read.
    private static string? Resolved(string path)
    {
        try
        {
            return ImageWriter.Resolve(path);
        }
        catch (Exception exception) when (exception is IOException
            or UnauthorizedAccessException
            or ArgumentException
            or NotSupportedException)
        {
            return null;
        }
    }

    // A path's full path, or null for one no file can have.
    private static string? FullPath(string path)
    {
        try
        {
            return Path.GetFullPath(path);
        }
        catch (Exception exception) when (exception is ArgumentException or NotSupportedException or PathTooLongException)
        {
            return null;
        }
    }
}
