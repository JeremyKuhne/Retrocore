// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.IO.Enumeration;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;

namespace Retrocore.Hosting;

/// <summary>
///  A library of disk and tape images: a folder, organized however its owner likes, which a machine file's media refer
///  to by the library's name and the path inside it, so the machine works on a PC whose library is somewhere else.
/// </summary>
/// <remarks>
///  <para>
///   Each data folder's <c>Software</c> is one, and so is each folder <c>locations.json</c>'s <c>libraries</c> names. A
///   library is named by its <c>library.retrocore</c>'s <c>name</c>; without one, the default data folder's is
///   <c>Software</c>, or where another data folder's has that name in its file, its data folder's name, or full path if
///   that is taken too; another data folder's is named for that data folder, and any other for its own folder, or by its
///   full path for a drive's root. Names compare without case, and two
///   libraries of one name are reported, the second not used until one is renamed.
///  </para>
///  <para>
///   Its images are browsed through its index in local data (<see cref="LibraryIndex"/>), which reads an image only
///   when it is new or changed, with what each says of itself (<see cref="ImageMetadata"/>) under what the user gives in
///   <c>library.retrocore</c> (<see cref="LibraryFile"/>).
///  </para>
/// </remarks>
/// <param name="Name">The library's name, which machine files refer to it by.</param>
/// <param name="Id">Its <c>library.retrocore</c>'s id, or null.</param>
/// <param name="Root">Its folder, a full path.</param>
/// <param name="ReadOnly">Whether <c>locations.json</c> marks it read-only.</param>
/// <param name="LoadLocked">Whether its <c>library.retrocore</c> loads its disks locked.</param>
/// <param name="Archive">
///  Whether its <c>library.retrocore</c> makes it an archive, whose images no machine writes: each machine saves to a
///  copy of its own. Otherwise it is shared, and a machine writes its images in place.
/// </param>
/// <param name="Zip">
///  The .zip file it is, a full path, of which <paramref name="Root"/> has what it holds (<see cref="LibraryPack"/>), or null
///  for a folder.
/// </param>
/// <param name="Compress">Whether images added to it are stored compressed, as only an archive's can be.</param>
internal sealed partial record MediaLibrary(
    string Name,
    string? Id,
    string Root,
    bool ReadOnly = false,
    bool LoadLocked = false,
    bool Archive = false,
    string? Zip = null,
    bool Compress = false)
{
    /// <summary>
    ///  The file at a library's root that names it.
    /// </summary>
    internal const string FileName = "library.retrocore";

    /// <summary>
    ///  The folder of a data folder that is its library.
    /// </summary>
    internal const string DataFolderLibrary = "Software";

    /// <summary>
    ///  The attributes of a file whose bytes are in the cloud only, as OneDrive's files-on-demand keeps them, which
    ///  reading would download: FILE_ATTRIBUTE_RECALL_ON_OPEN and FILE_ATTRIBUTE_RECALL_ON_DATA_ACCESS, with Offline.
    /// </summary>
    internal const FileAttributes InTheCloud = FileAttributes.Offline | (FileAttributes)0x40000 | (FileAttributes)0x400000;

    /// <summary>
    ///  Gets where the library is, as <c>locations.json</c> lists it: its folder, or its .zip file.
    /// </summary>
    internal string Place => Zip ?? Root;

    /// <summary>
    ///  Finds the libraries on this PC: each data folder's <c>Software</c> that is there, the default data folder's
    ///  first, then those <c>locations.json</c> names.
    /// </summary>
    /// <param name="places">The user's places.</param>
    /// <param name="problems">
    ///  Where to say what is wrong: a <c>locations.json</c> or <c>library.retrocore</c> that cannot be read, or two
    ///  libraries of one name.
    /// </param>
    /// <param name="unused">Where to put the libraries not used because another has their name, or null.</param>
    /// <returns>The libraries, each name once.</returns>
    internal static List<MediaLibrary> Find(RetrocorePlaces places, List<string> problems, List<MediaLibrary>? unused = null)
    {
        Locations locations;
        try
        {
            locations = Locations.Load(places.LocationsFile);
        }
        catch (Exception exception) when (exception is InvalidDataException or IOException or UnauthorizedAccessException)
        {
            problems.Add($"locations.json cannot be read, so only the default data folder's library is found: {exception.Message}");
            locations = new Locations();
        }

        List<(string Root, string Name, bool ReadOnly)> candidates = [];
        List<string> zips = [];
        string defaultFolder = FullPath(places.DefaultDataFolder(locations)) ?? "";
        if (defaultFolder.Length != 0)
        {
            candidates.Add((Path.Join(defaultFolder, DataFolderLibrary), DataFolderLibrary, false));
        }

        // A folder's name, or all of a drive's root.
        static string FolderName(string full)
        {
            string name = Path.GetFileName(Path.TrimEndingDirectorySeparator(full));
            return name.Length == 0 ? full : name;
        }

        foreach (DataFolderLocation folder in locations.DataFolders)
        {
            if (FullPath(folder.Path) is not { } full) { continue; }
            candidates.Add((Path.Join(full, DataFolderLibrary), FolderName(full), false));
        }

        // A data folder's library that kept the name Software when another folder became the default (KeepName) has it still.
        // The default's is then named for its folder, or by its full path where another data folder's goes by that name.
        if (defaultFolder.Length != 0)
        {
            List<(string? Given, string Fallback)> others =
            [
                .. candidates.Skip(1)
                    .Where(other => !Same(other.Root, candidates[0].Root))
                    .Select(other => (NameOf(Path.Join(other.Root, FileName)).Name, other.Name)),
            ];

            if (others.Any(other => string.Equals(other.Given, DataFolderLibrary, StringComparison.OrdinalIgnoreCase)))
            {
                string name = FolderName(defaultFolder);
                bool taken = others.Any(other => string.Equals(other.Given ?? other.Fallback, name, StringComparison.OrdinalIgnoreCase));
                candidates[0] = candidates[0] with { Name = taken ? defaultFolder : name };
            }
        }

        foreach (LibraryLocation library in locations.Libraries)
        {
            if (FullPath(library.Path) is not { } full) { continue; }
            if (LibraryPack.IsPack(full))
            {
                zips.Add(full);
                continue;
            }

            candidates.Add((full, FolderName(full), library.ReadOnly));
        }

        List<MediaLibrary> found = [];
        foreach ((string root, string fallback, bool readOnly) in candidates)
        {
            if (found.Any(library => Same(library.Root, root)) || !Directory.Exists(root)) { continue; }
            Use(Read(root, fallback, readOnly, problems));
        }

        // After the folders, as one that a zip was extracted to is used in its place.
        foreach (string zip in zips)
        {
            if (found.Any(library => Same(library.Place, zip)) || ReadZip(zip, places.LocalData, problems) is not { } library)
            {
                continue;
            }

            if (library.Id is not null && found.Any(other => other.Zip is null && other.Id == library.Id))
            {
                unused?.Add(library);
                continue;
            }

            Use(library);
        }

        return found;

        void Use(MediaLibrary library)
        {
            MediaLibrary? first = found.FirstOrDefault(other => string.Equals(other.Name, library.Name, StringComparison.OrdinalIgnoreCase));
            if (first is not null)
            {
                problems.Add($"Two libraries are named {library.Name}: {first.Place} and {library.Place}. "
                    + $"Machines refer to a library by its name, so {library.Place} is not used until one is renamed.");

                unused?.Add(library);
                return;
            }

            found.Add(library);
        }
    }

    /// <summary>
    ///  Reads a library that is a .zip file, unpacking it when that was not done yet. It is an archive whatever it says,
    ///  as nothing is written into the zip.
    /// </summary>
    /// <param name="zip">The zip's full path.</param>
    /// <param name="localData">Local data's folder, where it is unpacked.</param>
    /// <param name="problems">Where to say what is wrong with it.</param>
    /// <param name="wait">Whether to wait until a zip that changed is unpacked again.</param>
    /// <returns>The library, or null when the zip is not there or cannot be used.</returns>
    internal static MediaLibrary? ReadZip(string zip, string localData, List<string> problems, bool wait = false) =>
        LibraryPack.Unpacked(zip, localData, problems, wait) is { } root
            ? Read(root, Path.GetFileNameWithoutExtension(zip), readOnly: true, problems) with
            {
                Archive = true, Zip = zip
            }

            : null;

    /// <summary>
    ///  Gets the person's own library, the default data folder's.
    /// </summary>
    /// <param name="places">The user's places.</param>
    /// <returns>Its folder, which need not be there yet.</returns>
    internal static string Own(RetrocorePlaces places)
    {
        Locations locations;
        try
        {
            locations = Locations.Load(places.LocationsFile);
        }
        catch (Exception exception) when (exception is InvalidDataException or IOException or UnauthorizedAccessException)
        {
            locations = new Locations();
        }

        return Path.GetFullPath(Path.Join(places.DefaultDataFolder(locations), DataFolderLibrary));
    }

    /// <summary>
    ///  Writes the name a data folder's library goes by into its <c>library.retrocore</c> when that gives none, so machines
    ///  still find their disks in it when another data folder becomes the default one.
    /// </summary>
    /// <param name="places">The user's places.</param>
    /// <param name="dataFolder">The data folder. One without a <c>Software</c> folder is left alone.</param>
    /// <exception cref="InvalidDataException">The library's file cannot be understood.</exception>
    /// <exception cref="IOException">
    ///  The library's file cannot be read or written, or is of a newer format, or the library is not used, as another has
    ///  its name.
    /// </exception>
    /// <exception cref="UnauthorizedAccessException">The library's file cannot be read or written.</exception>
    internal static void KeepName(RetrocorePlaces places, string dataFolder)
    {
        string root = Path.Join(Path.GetFullPath(dataFolder), DataFolderLibrary);
        if (!Directory.Exists(root)) { return; }
        if (Find(places, []).FirstOrDefault(library => Same(library.Root, root)) is not { } found)
        {
            throw new IOException($"Another library has the same name as {root}. Give it a name of its own in its {FileName} first.");
        }

        string path = Path.Join(root, FileName);
        using FileStream _ = ImageWriter.Lock(MediaLibraries.RealPath(path) ?? path);
        LibraryFile file = LibraryFile.Load(path) ?? new();
        if (file.Name is not null) { return; }
        file.Name = found.Name;
        try
        {
            file.Save(path);
        }
        catch (InvalidOperationException exception)
        {
            throw new IOException(exception.Message, exception);
        }
    }

    /// <summary>
    ///  Reads a library's name and id from its <c>library.retrocore</c>, keeping the name given when it has none.
    /// </summary>
    /// <param name="root">The library's folder.</param>
    /// <param name="name">Its name when its file gives none.</param>
    /// <param name="readOnly">Whether it is read-only.</param>
    /// <param name="problems">Where to say a file that cannot be read.</param>
    /// <returns>The library.</returns>
    internal static MediaLibrary Read(string root, string name, bool readOnly, List<string> problems)
    {
        string file = Path.Join(root, FileName);
        try
        {
            return LibraryFile.Load(file) is { } read
                ? new(read.Name ?? name, read.Id, root, readOnly, read.LoadLocked, read.Archive, Compress: read.Archive && read.Compress)
                : new(name, Id: null, root, readOnly);
        }
        catch (InvalidDataException exception)
        {
            // A file whose format, loadLocked or items are wrong still names the library, as machines refer to it by that
            // name, and still makes it an archive, so no machine writes over its images meanwhile.
            (string? given, string? id, bool archive) = NameOf(file);
            problems.Add($"{file} cannot be read, so the library is named {given ?? name}: {exception.Message}");
            return new(given ?? name, id, root, readOnly, Archive: archive);
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            // It may be an archive's, whose images a save over them would lose; a machine's own copy loses nothing.
            problems.Add($"{file} cannot be read, so the library is named {name} and is an archive until it can: {exception.Message}");
            return new(name, Id: null, root, readOnly, Archive: true);
        }
    }

    // The name and id of a library.retrocore that is JSON, whatever else it holds, and whether it is an archive, which
    // one that is not JSON, as after a slip while editing it, still says.
    private static (string? Name, string? Id, bool Archive) NameOf(string file)
    {
        string contents = "";
        try
        {
            contents = File.ReadAllText(file);
            JsonDocumentOptions strict = new() { AllowDuplicateProperties = false };
            if (JsonNode.Parse(contents, documentOptions: strict) is not JsonObject read)
            {
                return (null, null, false);
            }

            string? name = read["name"] is JsonValue value && value.TryGetValue(out string? text) && !string.IsNullOrWhiteSpace(text)
                ? text.Trim()
                : null;

            return (name, read["id"] is JsonValue id && id.TryGetValue(out string? idText) ? idText : null,
                read["archive"] is JsonValue archive && archive.TryGetValue(out bool flag) && flag);
        }
        catch (JsonException)
        {
            return (null, null, SaysArchive().IsMatch(contents));
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            return (null, null, true);
        }
    }

    [GeneratedRegex(@"""archive""\s*:\s*true")]
    private static partial Regex SaysArchive();

    /// <summary>
    ///  Browses the library's images: each file in it, with what it says of itself and what the user gives in
    ///  <c>library.retrocore</c>, from the library's index, which reads only the images new or changed since it last
    ///  did.
    /// </summary>
    /// <param name="localData">Local data's folder, where the index is kept.</param>
    /// <param name="problems">Where to say a <c>library.retrocore</c> that cannot be read.</param>
    /// <param name="open">Opens a file to read it; by default, the file itself.</param>
    /// <returns>
    ///  Each image, by its path inside the library: <c>library</c>, <c>path</c>, <c>file</c> (its full path),
    ///  <c>length</c>, <c>title</c> (its file's name without its extension when nothing gives one), the metadata's keys, <c>sha256</c> and <c>sectorsSha256</c> when
    ///  it was read, and <c>inCloud</c> when its bytes are in the cloud only.
    /// </returns>
    internal List<JsonObject> Browse(string localData, List<string> problems, Func<string, Stream>? open = null)
    {
        LibraryIndex index = LibraryIndex.Refresh(this, localData, open);
        Dictionary<string, JsonObject> items = [with(LibraryFile.PathComparer)];
        List<JsonObject> titles = [];
        try
        {
            if (LibraryFile.Load(Path.Join(Root, FileName)) is { } file)
            {
                items = file.Items;
                titles = file.Titles;
            }
        }
        catch (Exception exception) when (exception is InvalidDataException or IOException or UnauthorizedAccessException)
        {
            problems.Add($"{Path.Join(Root, FileName)} cannot be read, so the library's images show only what they say of themselves: {exception.Message}");
        }

        // An item whose image moved within the library follows it by its hash, when no other item names the image.
        Dictionary<string, JsonObject> moved = [with(StringComparer.OrdinalIgnoreCase)];
        foreach ((string path, JsonObject item) in items)
        {
            if (!index.Images.ContainsKey(path) && item["sha256"] is JsonValue value && value.TryGetValue(out string? sha256))
            {
                moved.TryAdd(sha256, item);
            }
        }

        Dictionary<string, List<(JsonObject Title, JsonObject Release, JsonObject Image)>> titled = Titled(titles, index);
        List<JsonObject> images = [];
        foreach ((string path, IndexedImage image) in index.Images.OrderBy(pair => pair.Key, StringComparer.OrdinalIgnoreCase))
        {
            JsonObject entry = (JsonObject)image.Metadata.DeepClone();
            JsonObject? item = items.GetValueOrDefault(path)
                ?? (image.Sha256 is { } hash ? moved.GetValueOrDefault(hash) : null);

            if (titled.TryGetValue(path, out List<(JsonObject Title, JsonObject Release, JsonObject Image)>? of))
            {
                LibraryTitles.Over(entry, of[0].Title, of[0].Release, of[0].Image);
                if (of.Count > 1) { LibraryTitles.Share(entry, [.. of.Select(each => each.Release)]); }
            }

            if (item is not null) { Over(entry, item); }
            if (entry["title"] is not JsonValue title || !title.TryGetValue(out string? text) || text.Length == 0)
            {
                entry["title"] = Path.GetFileNameWithoutExtension(PackedImage.PlainPath(path));
            }

            entry["library"] = Name;
            entry["path"] = path;
            entry["file"] = FullPathOf(path);
            entry["length"] = image.Length;
            if (image.Sha256 is not null) { entry["sha256"] = image.Sha256; } else { entry.Remove("sha256"); }
            if (image.SectorsSha256 is not null) { entry["sectorsSha256"] = image.SectorsSha256; }
            if (image.InCloud) { entry["inCloud"] = true; }
            images.Add(entry);
        }

        return images;
    }

    /// <summary>
    ///  Gets what each image is of: the titles' images that name its path, else those that name its hash at a path where
    ///  there is no image, as after the image was moved.
    /// </summary>
    /// <param name="titles">The titles.</param>
    /// <param name="index">The library's index.</param>
    /// <returns>
    ///  What each image is of, by the image's path, one for each release that has it; an image of no title is left out.
    /// </returns>
    internal static Dictionary<string, List<(JsonObject Title, JsonObject Release, JsonObject Image)>> Titled(
        IReadOnlyList<JsonObject> titles,
        LibraryIndex index)
    {
        Dictionary<string, List<(JsonObject Title, JsonObject Release, JsonObject Image)>> found = [with(LibraryFile.PathComparer)];
        List<(string Sha256, (JsonObject Title, JsonObject Release, JsonObject Image) Of)> moved = [];
        foreach ((JsonObject Title, JsonObject Release, JsonObject Image) of in LibraryTitles.All(titles))
        {
            if (LibraryTitles.Text(of.Image, "path") is { } path && index.Images.ContainsKey(path))
            {
                Add(path, of);
            }
            else if (LibraryTitles.Text(of.Image, "sha256") is { } sha256)
            {
                moved.Add((sha256, of));
            }
        }

        HashSet<string> named = [with(LibraryFile.PathComparer), .. found.Keys];
        ILookup<string?, string> hashes = index.Images
            .Where(image => !IsInner(index.Root, image.Key))
            .ToLookup(image => image.Value.Sha256, image => image.Key, StringComparer.OrdinalIgnoreCase);

        foreach ((string sha256, (JsonObject Title, JsonObject Release, JsonObject Image) of) in moved)
        {
            // One that no title names, when there is one, as that is where the image went.
            if ((hashes[sha256].FirstOrDefault(path => !named.Contains(path)) ?? hashes[sha256].FirstOrDefault()) is { } path)
            {
                Add(path, of);
            }
        }

        return found;

        void Add(string path, (JsonObject Title, JsonObject Release, JsonObject Image) of)
        {
            if (!found.TryGetValue(path, out List<(JsonObject Title, JsonObject Release, JsonObject Image)>? all))
            {
                found[path] = all = [];
            }

            all.Add(of);
        }
    }

    /// <summary>
    ///  Gets whether an image is in another library inside this one, whose image it then is.
    /// </summary>
    /// <param name="inside">The image's path inside this library.</param>
    /// <returns>True when a folder on its way has a <c>library.retrocore</c>.</returns>
    internal bool IsInner(string inside) => IsInner(Root, inside);

    private static bool IsInner(string root, string inside)
    {
        for (int slash = inside.LastIndexOf('/'); slash > 0; slash = inside.LastIndexOf('/', slash - 1))
        {
            if (File.Exists(Path.Join(root, inside[..slash], FileName))) { return true; }
        }

        return false;
    }

    // Puts what the user gives over what the image says, key by key, and the hardware's keys one by one.
    private static void Over(JsonObject entry, JsonObject item)
    {
        foreach ((string key, JsonNode? value) in item)
        {
            if (key is "sha256" or "sectorsSha256") { continue; }
            if (key == "hardware" && value is JsonObject hardware && entry["hardware"] is JsonObject own)
            {
                foreach ((string part, JsonNode? given) in hardware) { own[part] = given?.DeepClone(); }
                continue;
            }

            entry[key] = value?.DeepClone();
        }
    }

    /// <summary>
    ///  Lists the library's files without reading them, but for those that <see cref="Extras"/> lists: not past a link or junction, which can loop, nor hidden or
    ///  system files, <c>library.retrocore</c>, or a save's temporary files.
    /// </summary>
    /// <returns>Each file, in no order.</returns>
    internal List<LibraryEntry> Entries() => Entries(extras: false);

    /// <summary>
    ///  Lists the library's files that are Markdown, PDFs or pictures, which are not images.
    /// </summary>
    /// <returns>The files, in no order.</returns>
    internal List<LibraryEntry> Extras() => Entries(extras: true);

    private List<LibraryEntry> Entries(bool extras)
    {
        List<LibraryEntry> entries = [];
        try
        {
            FileSystemEnumerable<LibraryEntry?> files = new(
                Root,
                (ref FileSystemEntry entry) => PathOf(entry.ToFullPath()) is { } inside
                    ? new LibraryEntry(inside, entry.Length, entry.LastWriteTimeUtc.UtcDateTime, (entry.Attributes & InTheCloud) != 0)
                    : null,
                new EnumerationOptions
                {
                    RecurseSubdirectories = true,
                    IgnoreInaccessible = true,

                    // A link of a kind .NET does not report as one, which is followed, is followed no deeper than this.
                    MaxRecursionDepth = 32,
                    AttributesToSkip = FileAttributes.Hidden | FileAttributes.System,
                })
            {
                ShouldIncludePredicate = (ref FileSystemEntry entry) => !entry.IsDirectory
                    && IsLibraryFile(entry.FileName)
                    && LibraryExtras.TypeOf(entry.FileName) is not null == extras,

                // OneDrive's folders are reparse points too, with no target, and are followed.
                ShouldRecursePredicate = (ref FileSystemEntry entry) =>
                    (entry.Attributes & FileAttributes.ReparsePoint) == 0 || !IsLink(entry.ToFullPath()),
            };

            foreach (LibraryEntry? entry in files)
            {
                if (entry is not null) { entries.Add(entry); }
            }
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            // A library that cannot be listed now lists what was found before it stopped; an index made from it reads
            // the rest again once they are listed.
        }

        return entries;
    }

    // Whether a file in the library's folder is one of its images: not its library.retrocore, nor a temporary file a
    // save or an atomic write makes beside a file.
    private static bool IsLibraryFile(ReadOnlySpan<char> name) =>
        !name.Equals(FileName, StringComparison.OrdinalIgnoreCase)
            && !name.EndsWith(".saving", StringComparison.OrdinalIgnoreCase);

    /// <summary>
    ///  Gets the name that an image has in the library when it is copied there. An archive can have it compressed. A shared
    ///  library has it unpacked, as machines write it.
    /// </summary>
    /// <param name="image">The image's path.</param>
    /// <returns>The file name.</returns>
    internal string NameFor(string image) =>
        Path.GetFileName(!Archive ? PackedImage.PlainPath(image) : (Compress ? PackedImage.CompressedPath(image) : null) ?? image);

    /// <summary>
    ///  Gets a name or path with a number, or what else tells it apart, before its extension, which is that of the image in a compressed one.
    /// </summary>
    /// <param name="name">The name or path.</param>
    /// <param name="number">The number.</param>
    /// <returns>The name with it.</returns>
    internal static string Numbered(string name, string number)
    {
        string plain = PackedImage.PlainPath(name);
        string extension = Path.GetExtension(plain);
        return $"{plain[..^extension.Length]} {number}{extension}{name[plain.Length..]}";
    }

    /// <summary>
    ///  Gets an image's path inside the library, as a machine file refers to it: relative to its folder, with
    ///  <c>/</c> between folders.
    /// </summary>
    /// <param name="path">The image's full path.</param>
    /// <returns>Its path inside the library, or null when it is not in the library.</returns>
    internal string? PathOf(string path) => Inside(Root, path);

    /// <summary>
    ///  Gets the full path of an image a machine file names in the library.
    /// </summary>
    /// <param name="inside">The path inside the library, with <c>/</c> or <c>\</c> between folders.</param>
    /// <returns>The full path, or null when the path is not one inside the library.</returns>
    internal string? FullPathOf(string inside)
    {
        if (inside.Length == 0 || !MediaReferences.IsRelative(inside)) { return null; }
        try
        {
            string full = Path.GetFullPath(Path.Join(Root, MediaReferences.Separated(inside)));
            return Inside(Root, full) is null ? null : full;
        }
        catch (Exception exception) when (exception is ArgumentException or NotSupportedException or PathTooLongException)
        {
            return null;
        }
    }

    /// <summary>
    ///  Finds the library's images with a SHA-256, as an image moved within the library is found again. Only images
    ///  named with the same extension are read, and none whose bytes are in the cloud only, so finding one does not
    ///  download the library.
    /// </summary>
    /// <param name="sha256">The image's SHA-256, in hexadecimal.</param>
    /// <param name="extension">The extension the image had, such as <c>.woz</c>.</param>
    /// <returns>Each image found, by its path inside the library, in order.</returns>
    internal List<string> FindByHash(string sha256, string extension)
    {
        List<string> found = [];
        foreach (LibraryEntry entry in Entries())
        {
            if (entry.InCloud || !string.Equals(PackedImage.KindOf(entry.Path), extension, StringComparison.OrdinalIgnoreCase))
            {
                continue;
            }

            if (FullPathOf(entry.Path) is { } file && string.Equals(ImageHashes.Of(file), sha256, StringComparison.OrdinalIgnoreCase))
            {
                found.Add(entry.Path);
            }
        }

        found.Sort(StringComparer.Ordinal);
        return found;
    }

    /// <summary>
    ///  Whether a folder is a link or junction to another, which a search does not follow. One that cannot be read is
    ///  taken as one.
    /// </summary>
    /// <param name="folder">The folder's path.</param>
    /// <returns>Whether it is one.</returns>
    internal static bool IsLink(string folder)
    {
        try
        {
            return new DirectoryInfo(folder).LinkTarget is not null;
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            return true;
        }
    }

    /// <summary>
    ///  Gets a path relative to a folder it is inside, with <c>/</c> between folders.
    /// </summary>
    /// <param name="folder">The folder, a full path.</param>
    /// <param name="path">The path, a full path.</param>
    /// <returns>The relative path, or null when the path is not inside the folder.</returns>
    internal static string? Inside(string folder, string path)
    {
        // A drive's root, as E:\ or /, ends in its separator already.
        string root = Path.EndsInDirectorySeparator(folder) ? folder : folder + Path.DirectorySeparatorChar;
        string normalized = path.Replace(Path.AltDirectorySeparatorChar, Path.DirectorySeparatorChar);
        string normalizedRoot = root.Replace(Path.AltDirectorySeparatorChar, Path.DirectorySeparatorChar);
        if (normalized.Length <= normalizedRoot.Length || !normalized.StartsWith(normalizedRoot, LaunchMedia.PathComparison))
        {
            return null;
        }

        return normalized[normalizedRoot.Length..].Replace(Path.DirectorySeparatorChar, '/');
    }

    // Whether two full paths name one folder, as the system compares names.
    private static bool Same(string one, string other) => string.Equals(
        Path.TrimEndingDirectorySeparator(one),
        Path.TrimEndingDirectorySeparator(other),
        LaunchMedia.PathComparison);

    // A folder's full path, or null for one no folder can have.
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
