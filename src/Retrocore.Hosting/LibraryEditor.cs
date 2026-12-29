// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.IO.Compression;
using System.Text.Json;
using System.Text.Json.Nodes;
using Retrocore.Hosting.Catalog;
using Retrocore.Media.Floppy;

namespace Retrocore.Hosting;

/// <summary>
///  Changes what a library holds and says: adds images to its titles, sets details, accepts the ones an agent filled in,
///  checks the library, and packs it to give to someone. Each change reads and writes <c>library.retrocore</c> under
///  its lock, so two programs that change one library do not lose each other's changes.
/// </summary>
/// <param name="library">The library.</param>
internal sealed class LibraryEditor(MediaLibrary library)
{
    /// <summary>
    ///  How many characters of an id the commands show, which name the entry, and the fewest that name a title to add to,
    ///  as fewer are more likely a new title's name.
    /// </summary>
    internal const int ShortId = 8;

    private string FilePath => Path.Join(library.Root, MediaLibrary.FileName);

    /// <summary>
    ///  Gets whether the library has a file.
    /// </summary>
    internal bool Exists => File.Exists(FilePath);

    /// <summary>
    ///  Reads the library's file, or a new one for a library that has none.
    /// </summary>
    /// <returns>The file.</returns>
    /// <exception cref="InvalidDataException">The file cannot be understood.</exception>
    /// <exception cref="IOException">The file cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">The file cannot be read.</exception>
    internal LibraryFile Read() => LibraryFile.Load(FilePath) ?? new(library.Name);

    /// <summary>
    ///  Adds images to a release of a title, making either when the library has none. An image outside the library is
    ///  copied into it, unless the library has the same image already, which is used.
    /// </summary>
    /// <param name="files">The images' full paths.</param>
    /// <param name="to">What they are of.</param>
    /// <param name="localData">Local data's folder, where the library's index is kept.</param>
    /// <returns>What was added.</returns>
    /// <exception cref="ArgumentException">
    ///  The title or release named could be more than one, or an image is none that a library can have.
    /// </exception>
    /// <exception cref="InvalidOperationException">
    ///  The library is read-only or its file is of a newer format.
    /// </exception>
    /// <exception cref="InvalidDataException">The library's file cannot be understood.</exception>
    /// <exception cref="IOException">A file cannot be read or written.</exception>
    /// <exception cref="UnauthorizedAccessException">A file cannot be read or written.</exception>
    internal AddedImages Add(IReadOnlyList<string> files, ImageOf to, string localData)
    {
        LibraryFolders.RefuseReadOnly(library.Root);
        if (files.Count != 1 && (to.Label is not null || to.Side is not null))
        {
            throw new ArgumentException("A label or side is for one image at a time.");
        }

        LibraryIndex index = LibraryIndex.Refresh(library, localData);
        List<KeyValuePair<string, IndexedImage>> own = Own(index);
        Dictionary<string, string> paths = [with(StringComparer.OrdinalIgnoreCase)];
        foreach ((string path, IndexedImage image) in own)
        {
            if (image.Sha256 is { } known) { paths.TryAdd(known, path); }
        }

        List<string> copied = [];
        try
        {
            return Change(file =>
            {
                JsonObject says = Says(files[0]);
                string name = to.Title?.Trim() ?? LibraryTitles.Text(says, "title") ?? Path.GetFileNameWithoutExtension(PackedImage.PlainPath(files[0]));
                if (string.IsNullOrWhiteSpace(name)) { throw new ArgumentException("A title must have a name."); }
                JsonObject title = TitleFor(file, name, to, says);
                JsonObject release = ReleaseFor(title, to, says);
                bool namesFiles = to.NamesFiles ?? library.Archive;
                string folder = to.Folder ?? FolderFor(LibraryTitles.Text(title, "name") ?? name);
                List<JsonObject> images = [];
                List<string> already = [];
                foreach ((int at, string source) in files.Index())
                {
                    string sha256 = ImageHashes.Of(source) ?? throw new IOException($"{source} cannot be read.");
                    List<JsonObject> there = [.. LibraryTitles.Images(release)];
                    (string? label, string? labelFrom) = to.Labels.Count == 0 ? (to.Label, to.From) : to.Labels[at];
                    string? side = to.Side is null ? null : $"Side {to.Side}";
                    string? disk = files.Count + there.Count == 1 ? null : string.Join(", ", ((string?[])[label, side]).OfType<string>());
                    string? named = namesFiles && !KryoFluxImage.IsTrack(source) && !PackedImage.IsProgram(PackedImage.PlainPath(source)) ? FileNameFor(title, release, disk) : null;
                    int before = copied.Count;
                    string path = PathOf(source)
                        ?? Has(there, sha256)
                        ?? paths.GetValueOrDefault(sha256)
                        ?? Large(source, sha256)
                        ?? Copy(file, source, folder, named, sha256);

                    paths.TryAdd(sha256, path);
                    if ((there.Find(image => LibraryFile.PathComparer.Equals(LibraryTitles.Text(image, "path"), path))
                            ?? there.Find(image => IsMoved(image, sha256))) is { } known)
                    {
                        // One that was moved is now where it is.
                        known["path"] = path;
                        already.Add(path);
                        continue;
                    }

                    JsonObject image = new() { ["id"] = LibraryTitles.NewId(), ["path"] = path };
                    ImageHashes.Keep(image, sha256, ImageHashes.SectorsOf(source));
                    Give(image, "label", label, labelFrom);
                    Give(image, "side", to.Side, to.From);
                    Give(image, "use", to.Use, to.From);
                    if (copied.Count != before
                        && Path.GetFileName(PackedImage.PlainPath(path)) != Path.GetFileName(PackedImage.PlainPath(source)))
                    {
                        // A fact, which needs no review.
                        Give(image, "originalName", Path.GetFileName(source), from: null);
                    }

                    Give(image, "origin", to.Origin, to.From);
                    ListIn(release, "images").Add((JsonNode)image);
                    images.Add(image);
                }

                return new AddedImages(title, release, images, already);
            });
        }
        catch
        {
            // The library does not say what they are, so they are not left in it.
            foreach (string copy in copied) { File.Delete(copy); }
            throw;
        }

        // The path of an image in the library already, which must be one of its own.
        string? PathOf(string source)
        {
            if (library.PathOf(source) is not { } inside) { return null; }
            return own.Exists(image => LibraryFile.PathComparer.Equals(image.Key, inside))
                ? inside
                : throw new ArgumentException($"{source} is not one of the library's images.");
        }

        // An image of one length that the index does not read, as it is so large, is read here.
        string? Large(string source, string sha256)
        {
            long length = new FileInfo(source).Length;
            return own.FirstOrDefault(image => image.Value.Sha256 is null
                && image.Value.Length == length
                && string.Equals(HashOf(image), sha256, StringComparison.OrdinalIgnoreCase)).Key;
        }

        JsonObject Says(string source) =>
            library.PathOf(source) is { } inside && index.Images.TryGetValue(inside, out IndexedImage? indexed)
                ? indexed.Metadata
                : Describe(source);

        // Where a release already has an image, of several places in the library that could have the same one.
        string? Has(List<JsonObject> there, string sha256) => there
            .Where(image => IsOf(image, sha256))
            .Select(image => LibraryTitles.Text(image, "path"))
            .FirstOrDefault(path => path is not null
                && own.Exists(image => LibraryFile.PathComparer.Equals(image.Key, path)
                    && string.Equals(HashOf(image), sha256, StringComparison.OrdinalIgnoreCase)));

        // Whether a title's image is one that is no longer where the title says.
        bool IsMoved(JsonObject image, string sha256) => IsOf(image, sha256)
            && LibraryTitles.Text(image, "path") is { } was
            && !index.Images.ContainsKey(was);

        static bool IsOf(JsonObject described, string sha256) =>
            string.Equals(LibraryTitles.Text(described, "sha256"), sha256, StringComparison.OrdinalIgnoreCase);

        string Copy(LibraryFile file, string source, string folder, string? named, string sha256)
        {
            string first = library.NameFor(source);
            if (named is not null)
            {
                string plain = PackedImage.PlainPath(first);
                first = $"{named}{Path.GetExtension(plain)}{first[plain.Length..]}";
            }

            string name = first;
            for (int number = 2; ; number++)
            {
                string inside = $"{folder.Trim('/')}/{name}";
                string full = library.FullPathOf(inside) ?? throw new ArgumentException($"{folder} is not a folder inside the library.");
                RefuseFolder(Path.GetDirectoryName(full) ?? library.Root);

                // Nor a path at which the library still describes another image, which was moved from there.
                string at = library.PathOf(full) ?? inside;
                bool said = (file.Items.TryGetValue(at, out JsonObject? item) && !IsOf(item, sha256))
                    || LibraryTitles.All(file.Titles).Any(each => !IsOf(each.Image, sha256)
                        && LibraryFile.PathComparer.Equals(LibraryTitles.Text(each.Image, "path"), at));

                if (!said && !Path.Exists(full))
                {
                    Directory.CreateDirectory(Path.GetDirectoryName(full) ?? library.Root);
                    copied.Add(full);
                    PackedImage.CopyAs(source, full);
                    File.SetAttributes(full, File.GetAttributes(full) & ~FileAttributes.ReadOnly);
                    return at;
                }

                name = MediaLibrary.Numbered(first, named is null ? $"{number}" : $"({number})");
            }
        }
    }

    /// <summary>
    ///  Sets details of a title, a release or an image, or of the library itself.
    /// </summary>
    /// <param name="what">
    ///  The entry's id, the first characters of one, a title's name or an image's path; or null for the library.
    /// </param>
    /// <param name="details">The details by key, each null to take it out.</param>
    /// <param name="from">
    ///  Where an agent or a program found them, which then wait to be reviewed; or null for a person's own.
    /// </param>
    /// <returns>The entry as it is now; for the library, its details.</returns>
    /// <exception cref="ArgumentException">
    ///  Nothing or more than one entry is named so, or a detail is none it can have.
    /// </exception>
    /// <exception cref="InvalidOperationException">
    ///  The library is read-only or its file is of a newer format.
    /// </exception>
    /// <exception cref="InvalidDataException">The library's file cannot be understood.</exception>
    /// <exception cref="IOException">The file cannot be read or written.</exception>
    /// <exception cref="UnauthorizedAccessException">The file cannot be read or written.</exception>
    internal JsonObject Set(string? what, IReadOnlyDictionary<string, JsonNode?> details, string? from)
    {
        LibraryFolders.RefuseReadOnly(library.Root);
        return Change(file =>
        {
            if (what is null)
            {
                foreach ((string key, JsonNode? value) in details)
                {
                    Refuse(key, LibraryKeys, "the library");
                    Give(file.Details, key, value is null ? null : Said(key, value), from);
                }

                return Describe(file);
            }

            (JsonObject entry, IReadOnlyList<string> keys, string kind) = Find(file, what);
            foreach ((string key, JsonNode? value) in details)
            {
                Refuse(key, keys, kind);
                if (value is null && key == "name" && kind == "a title")
                {
                    throw new ArgumentException("A title must have a name.");
                }

                Give(entry, key, value is null ? null : Checked(key, value), from);
            }

            return (JsonObject)entry.DeepClone();
        });
    }

    /// <summary>
    ///  Accepts details that an agent or a program filled in.
    /// </summary>
    /// <param name="what">
    ///  The entry, as <see cref="Set"/> takes it, with all in it; or null for the whole library.
    /// </param>
    /// <returns>How many details were accepted.</returns>
    /// <exception cref="ArgumentException">Nothing or more than one entry is named so.</exception>
    /// <exception cref="InvalidOperationException">
    ///  The library is read-only or its file is of a newer format.
    /// </exception>
    /// <exception cref="InvalidDataException">The library's file cannot be understood.</exception>
    /// <exception cref="IOException">The file cannot be read or written.</exception>
    /// <exception cref="UnauthorizedAccessException">The file cannot be read or written.</exception>
    internal int Accept(string? what)
    {
        LibraryFolders.RefuseReadOnly(library.Root);
        return Change(file =>
        {
            int accepted = 0;
            IEnumerable<JsonObject> entries = what is null ? Everything(file) : Within(Find(file, what).Entry);
            foreach (JsonObject source in entries.SelectMany(Unreviewed).Select(each => each.Source))
            {
                source["reviewed"] = true;
                accepted++;
            }

            return accepted;
        });
    }

    /// <summary>
    ///  Puts details in place of others, such as those a person accepts, corrects or clears, or puts back.
    /// </summary>
    /// <param name="details">The details as they were seen, and as they are to be, of one entry and key each.</param>
    /// <param name="restore">
    ///  Whether they were in the file before and go back just as they were. Otherwise a value with no source is one that
    ///  someone typed, which is made what its key has.
    /// </param>
    /// <returns>
    ///  Those that were changed. One that is not as it was seen, or whose entry is gone, as another program changed it, is
    ///  left as it is.
    /// </returns>
    /// <exception cref="ArgumentException">
    ///  A detail is none its entry can have, or a title or the library would have no name.
    /// </exception>
    /// <exception cref="InvalidOperationException">
    ///  The library is read-only or its file is of a newer format.
    /// </exception>
    /// <exception cref="InvalidDataException">The library's file cannot be understood.</exception>
    /// <exception cref="IOException">The file cannot be read or written.</exception>
    /// <exception cref="UnauthorizedAccessException">The file cannot be read or written.</exception>
    internal IReadOnlyList<(LibraryDetail Was, LibraryDetail Now)> Replace(
        IReadOnlyList<(LibraryDetail Was, LibraryDetail Now)> details,
        bool restore = false)
    {
        LibraryFolders.RefuseReadOnly(library.Root);

        // A file that is gone has none of them, and is not made again.
        if (!Exists) { return []; }
        return Change(file =>
        {
            List<(LibraryDetail Was, LibraryDetail Now)> changed = [];
            foreach ((LibraryDetail was, LibraryDetail now) in details)
            {
                // Only the entry of that very id, as Find also takes names and the start of an id.
                string? id = now.Entry;
                if (id is not null && !file.Titles.SelectMany(Within).Any(each => LibraryTitles.Text(each, "id") == id))
                {
                    continue;
                }

                (JsonObject entry, IReadOnlyList<string> keys, string kind) = id is null
                    ? (file.Details, LibraryKeys, "a library")
                    : Find(file, id);

                if (!DetailOf(entry, id, now.Key).IsAs(was)) { continue; }

                JsonNode? value = now.Value?.DeepClone();
                if (!restore && now is { Value: not null, Source: null } && !JsonNode.DeepEquals(value, was.Value))
                {
                    Refuse(now.Key, keys, kind);
                    value = Checked(now.Key, now.Value);
                    if (value is JsonArray { Count: 0 }) { value = null; }
                }

                if (value is null && now.Key == "name" && kind is ("a title" or "a library"))
                {
                    throw new ArgumentException($"{char.ToUpperInvariant(kind[0])}{kind[1..]} must have a name, so it can be changed but not cleared.");
                }

                Give(entry, now.Key, value, now.Source?.DeepClone());
                changed.Add((was, DetailOf(entry, now.Entry, now.Key)));
            }

            return changed;
        });
    }

    /// <summary>
    ///  Gets a detail of an entry.
    /// </summary>
    /// <param name="entry">The entry.</param>
    /// <param name="id">Its id, or null for the library itself.</param>
    /// <param name="key">The detail's key.</param>
    /// <returns>The detail, whose value is null when the entry has none.</returns>
    internal static LibraryDetail DetailOf(JsonObject entry, string? id, string key) =>
        new(id, key, entry[key]?.DeepClone(), (entry["sources"] as JsonObject)?[key]?.DeepClone());

    /// <summary>
    ///  Takes a title, a release or an image out of the library's file. The images' files stay in the library, as images
    ///  of no title.
    /// </summary>
    /// <param name="what">The entry, as <see cref="Set"/> takes it.</param>
    /// <returns>What was taken out.</returns>
    /// <exception cref="ArgumentException">Nothing or more than one entry is named so.</exception>
    /// <exception cref="InvalidOperationException">
    ///  The library is read-only or its file is of a newer format.
    /// </exception>
    /// <exception cref="InvalidDataException">The library's file cannot be understood.</exception>
    /// <exception cref="IOException">The file cannot be read or written.</exception>
    /// <exception cref="UnauthorizedAccessException">The file cannot be read or written.</exception>
    internal JsonObject Remove(string what)
    {
        LibraryFolders.RefuseReadOnly(library.Root);
        return Change(file =>
        {
            JsonObject entry = Find(file, what).Entry;
            if (!file.Titles.Remove(entry)) { (entry.Parent as JsonArray)?.Remove(entry); }
            return entry;
        });
    }

    /// <summary>
    ///  Says how a release starts: adds a start, or changes the one of that name.
    /// </summary>
    /// <param name="what">The release, its title when it has only one, or the start to change.</param>
    /// <param name="to">How it starts.</param>
    /// <param name="localData">Local data's folder, where the library's index is kept.</param>
    /// <returns>The start as it is now.</returns>
    /// <exception cref="ArgumentException">
    ///  The entry is none that starts, there is no such machine, image or setting, the machine does not take the image, or
    ///  the script cannot be understood.
    /// </exception>
    /// <exception cref="InvalidOperationException">
    ///  The library is read-only or its file is of a newer format.
    /// </exception>
    /// <exception cref="InvalidDataException">The library's file cannot be understood.</exception>
    /// <exception cref="IOException">The file cannot be read or written.</exception>
    /// <exception cref="UnauthorizedAccessException">The file cannot be read or written.</exception>
    internal JsonObject Start(string what, StartOf to, string localData)
    {
        LibraryFolders.RefuseReadOnly(library.Root);
        LibraryIndex index = LibraryIndex.Refresh(library, localData);
        return Change(file =>
        {
            (JsonObject release, JsonObject? start, JsonObject? named) = StartIn(file, what, to.Name);
            if (named is not null) { throw new ArgumentException($"{what} is an image. Name its release."); }
            if (to.Name is not null && LibraryTitles.Starts(release).Any(each => each != start && IsNamed(each, to.Name)))
            {
                throw new ArgumentException($"The release has another start {to.Name}.");
            }

            if (start is null)
            {
                start = new JsonObject { ["id"] = LibraryTitles.NewId(), ["name"] = "Start" };
                ListIn(release, "starts").Add((JsonNode)start);
            }

            // Naming a start to change it is not a new name for it.
            if (to.Name is not null && LibraryTitles.Text(start, "name") != to.Name)
            {
                Give(start, "name", to.Name, to.From);
            }

            if (to.Machine is not null) { Give(start, "machine", LibraryStart.MachineNamed(to.Machine).Id, to.From); }
            if (to.Images is not null)
            {
                IEnumerable<JsonNode> ids = to.Images.Select(image => (JsonNode)(LibraryTitles.Text(ImageOf(release, image), "id") ?? ""));
                Give(start, "images", new JsonArray([.. ids]), to.From);
            }

            CatalogMachine? machine = MachineOf(release, start, index);
            if (to.Settings is not null)
            {
                CatalogMachine on = machine ?? throw WhichMachine();
                JsonObject settings = start["settings"]?.DeepClone() as JsonObject ?? [];
                foreach ((string option, string value) in to.Settings)
                {
                    settings.Remove(option);
                    if (value.Length != 0)
                    {
                        settings[option] = MachineCatalog.Node(LibraryStart.Setting(on, option, value).Value);
                    }
                }

                Give(start, "settings", settings.Count == 0 ? null : settings, to.From);
            }

            if (to.Startup is not null) { Give(start, StartupScript.Option, to.Startup.DeepClone(), to.From); }

            // What it had before must suit the machine it has now.
            if (machine is null)
            {
                return start["settings"] is null && start[StartupScript.Option] is null ? start : throw WhichMachine();
            }

            LibraryStart.Configure(machine, MachineCatalog.Configuration(machine), start);
            return start;
        });

        static ArgumentException WhichMachine() => new("Say which machine the settings or the script are for.");
    }

    /// <summary>
    ///  Gives a release other starts in place of all it has.
    /// </summary>
    /// <param name="file">The library's file, which is changed.</param>
    /// <param name="release">The release's id.</param>
    /// <param name="starts">The starts, each as the library has them; none for what Retrocore chooses.</param>
    /// <param name="index">The library's index.</param>
    /// <param name="was">The release as it was read for this, or null to replace whatever starts it has.</param>
    /// <exception cref="ArgumentException">
    ///  There is no such release, its starts are no longer those it was read with, two starts have one name, or one cannot be: there is no such machine, image or setting,
    ///  the machine does not take the image, or the script cannot be understood.
    /// </exception>
    internal void PutStarts(LibraryFile file, string release, IReadOnlyList<JsonObject> starts, LibraryIndex index, JsonObject? was = null)
    {
        JsonObject of = file.Titles.SelectMany(LibraryTitles.Releases).FirstOrDefault(each => LibraryTitles.Text(each, "id") == release)
            ?? throw new ArgumentException("The release is not in the library any more.");

        if (was is not null && !JsonNode.DeepEquals(of["starts"], was["starts"]))
        {
            throw new ArgumentException("How it starts was changed elsewhere since this was opened. Close this and open it again to see that.");
        }

        HashSet<string> names = [with(StringComparer.OrdinalIgnoreCase)];
        foreach (JsonObject start in starts)
        {
            string name = LibraryTitles.Text(start, "name") ?? "";
            if (name.Length == 0) { throw new ArgumentException("Each start must have a name."); }
            if (!names.Add(name)) { throw new ArgumentException($"Two starts are named {name}."); }
            CatalogMachine? machine = MachineOf(of, start, index);
            if (machine is not null) { LibraryStart.Configure(machine, MachineCatalog.Configuration(machine), start); }
            else if (start["settings"] is not null || start[StartupScript.Option] is not null)
            {
                throw new ArgumentException($"Say which machine the settings or the script of {name} are for.");
            }
        }

        of.Remove("starts");
        if (starts.Count != 0) { of["starts"] = new JsonArray([.. starts.Select(start => start.DeepClone())]); }
    }

    // The machine a start is for, which must take its images; or without them, as in a library that has only details, the
    // one it names.
    private CatalogMachine? MachineOf(JsonObject release, JsonObject start, LibraryIndex index)
    {
        JsonObject only = new()
        {
            ["machine"] = start["machine"]?.DeepClone(), ["images"] = start["images"]?.DeepClone()
        };

        try
        {
            return LibraryStart.Of(release, only, first: null, image => FileOf(image, index)).Machine;
        }
        catch (FileNotFoundException)
        {
            return LibraryTitles.Text(start, "machine") is { } id ? LibraryStart.MachineNamed(id) : null;
        }
    }

    // An image of a release, by its id or the start of one, its path, its file's name or its label.
    private static JsonObject ImageOf(JsonObject release, string named)
    {
        List<JsonObject> images = [.. LibraryTitles.Images(release)];
        foreach (Func<JsonObject, bool> matches in (Func<JsonObject, bool>[])
            [
                image => string.Equals(LibraryTitles.Text(image, "id"), named, StringComparison.OrdinalIgnoreCase),
                image => LibraryFile.PathComparer.Equals(LibraryTitles.Text(image, "path"), named),
                image => LibraryFile.PathComparer.Equals(Path.GetFileName(LibraryTitles.Text(image, "path")), named),
                image => string.Equals(LibraryTitles.Text(image, "label"), named, StringComparison.OrdinalIgnoreCase),
                image => named.Length >= 4 && LibraryTitles.Text(image, "id")?.StartsWith(named, StringComparison.OrdinalIgnoreCase) == true,
            ])
        {
            List<JsonObject> found = [.. images.Where(matches)];
            if (found.Count == 1) { return found[0]; }
            if (found.Count > 1)
            {
                throw new ArgumentException($"{named} is more than one image of the release. Give the id of one.");
            }
        }

        throw new ArgumentException($"{named} is not an image of the release.");
    }

    private static bool IsNamed(JsonObject start, string name) =>
        string.Equals(LibraryTitles.Text(start, "name"), name, StringComparison.OrdinalIgnoreCase);

    /// <summary>
    ///  Finds how something in a library starts.
    /// </summary>
    /// <param name="file">The library's file.</param>
    /// <param name="what">A start, a release, one of its images, or a title with one release.</param>
    /// <param name="name">The start's name, or null for the release's first.</param>
    /// <returns>
    ///  The release; its start, null when it has none, or none of that name, or for an image none that begins with it; and
    ///  the image when that is what was named.
    /// </returns>
    /// <exception cref="ArgumentException">
    ///  Nothing or more than one entry is named so, or the title has not one release.
    /// </exception>
    internal static (JsonObject Release, JsonObject? Start, JsonObject? Image) StartIn(LibraryFile file, string what, string? name)
    {
        (JsonObject entry, _, string kind) = Find(file, what);
        List<JsonObject> releases = [.. kind == "a title"
            ? LibraryTitles.Releases(entry)
            : file.Titles.SelectMany(LibraryTitles.Releases).Where(release => Within(release).Contains(entry))];

        if (releases is not [JsonObject release])
        {
            throw new ArgumentException(releases.Count == 0
                ? $"{what} has no releases."
                : $"{what} has more than one release. Give the id of one: {string.Join(", ", releases.Select(each => LibraryTitles.Text(each, "id")))}.");
        }

        JsonObject? image = kind == "an image" ? entry : null;
        JsonObject? start = kind == "a start"
            ? entry
            : LibraryTitles.Starts(release).FirstOrDefault(each => (name is null || IsNamed(each, name)) && Begins(each));

        return (release, start, image);

        // Whether the image is what a start begins with, which it is when the start names none.
        bool Begins(JsonObject each) => image is null
            || LibraryTitles.Texts(each["images"]).FirstOrDefault() is not { } first
            || string.Equals(first, LibraryTitles.Text(image, "id"), StringComparison.OrdinalIgnoreCase);
    }

    /// <summary>
    ///  Works out how something in the library starts.
    /// </summary>
    /// <param name="what">A start, a release, one of its images, or a title with one release.</param>
    /// <param name="name">
    ///  The start's name, or null for the release's first, or what Retrocore chooses when it has none.
    /// </param>
    /// <param name="localData">Local data's folder, where the library's index is kept.</param>
    /// <param name="use">Gets the file to start with from an image's own, such as a copy of it.</param>
    /// <returns>The machine and what to type.</returns>
    /// <exception cref="ArgumentException">Nothing is named so, or it cannot start.</exception>
    /// <exception cref="InvalidDataException">The library's file cannot be understood.</exception>
    /// <exception cref="IOException">A file is gone or cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">A file cannot be read.</exception>
    internal LibraryStart Starting(string what, string? name, string localData, Func<string, string> use)
    {
        LibraryFile file = Read();
        (JsonObject release, JsonObject? start, JsonObject? image) = StartIn(file, what, name);
        if (start is null && name is not null) { throw new ArgumentException($"{what} has no start {name}."); }
        LibraryIndex index = LibraryIndex.Refresh(library, localData);
        return LibraryStart.Of(release, start, image, each => use(FileOf(each, index)));
    }

    /// <summary>
    ///  Works out how a release would start with a start that the library need not have.
    /// </summary>
    /// <param name="release">The release's id.</param>
    /// <param name="start">The start.</param>
    /// <param name="localData">Local data's folder, where the library's index is kept.</param>
    /// <param name="use">Gets the file to start with from an image's own, such as a copy of it.</param>
    /// <returns>The machine and what to type.</returns>
    /// <inheritdoc cref="Starting(string, string?, string, Func{string, string})" path="/exception"/>
    internal LibraryStart Starting(string release, JsonObject start, string localData, Func<string, string> use)
    {
        JsonObject of = Find(Read(), release).Entry;
        LibraryIndex index = LibraryIndex.Refresh(library, localData);
        return LibraryStart.Of(of, start, first: null, each => use(FileOf(each, index)));
    }

    /// <summary>
    ///  Works out how each release of a title starts.
    /// </summary>
    /// <param name="title">The title's id.</param>
    /// <param name="localData">Local data's folder, where the library's index is kept.</param>
    /// <returns>By each release's id, how it starts, or why it cannot.</returns>
    /// <exception cref="ArgumentException">There is no such title.</exception>
    /// <exception cref="InvalidDataException">The library's file cannot be understood.</exception>
    /// <exception cref="IOException">The library cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">The library cannot be read.</exception>
    internal Dictionary<string, (LibraryStart? Start, string? Problem)> StartsOf(string title, string localData)
    {
        return StartsOf(LibraryTitles.Releases(Find(Read(), title).Entry), LibraryIndex.Refresh(library, localData), cloud: true);
    }

    /// <summary>
    ///  Works out how every release in the library starts, without those whose images are in the cloud only, as reading
    ///  them would download them all.
    /// </summary>
    /// <param name="localData">Local data's folder, where the library's index is kept.</param>
    /// <returns>By each release's id, how it starts, or why it cannot.</returns>
    /// <exception cref="InvalidDataException">The library's file cannot be understood.</exception>
    /// <exception cref="IOException">The library cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">The library cannot be read.</exception>
    internal Dictionary<string, (LibraryStart? Start, string? Problem)> EveryStart(string localData) =>
        StartsOf(Read().Titles.SelectMany(LibraryTitles.Releases), LibraryIndex.Refresh(library, localData), cloud: false);

    private Dictionary<string, (LibraryStart? Start, string? Problem)> StartsOf(IEnumerable<JsonObject> releases, LibraryIndex index, bool cloud)
    {
        Dictionary<string, (LibraryStart? Start, string? Problem)> starts = [];
        foreach (JsonObject release in releases)
        {
            string id = LibraryTitles.Text(release, "id") ?? "";
            try
            {
                starts[id] = (LibraryStart.Of(release, LibraryTitles.Starts(release).FirstOrDefault(), first: null, image => FileOf(image, index, cloud)), null);
            }
            catch (Exception exception) when (exception is ArgumentException or IOException or InvalidDataException or UnauthorizedAccessException)
            {
                starts[id] = (null, exception.Message);
            }
        }

        return starts;
    }

    /// <summary>
    ///  Finds the files of a release's images, to copy or insert them: one for each disk that is kept as a file per
    ///  track, which stands for them all.
    /// </summary>
    /// <param name="release">The release's id.</param>
    /// <param name="localData">Local data's folder, where the library's index is kept.</param>
    /// <returns>
    ///  The files, in the release's order, and why each other image cannot be copied, such as that it is not there.
    /// </returns>
    /// <exception cref="ArgumentException">There is no such release.</exception>
    /// <exception cref="InvalidDataException">The library's file cannot be understood.</exception>
    /// <exception cref="IOException">The library cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">The library cannot be read.</exception>
    internal (IReadOnlyList<string> Files, IReadOnlyList<string> Problems) ImagesOf(string release, string localData)
    {
        LibraryIndex index = LibraryIndex.Refresh(library, localData);
        List<string> files = [];
        List<string> problems = [];
        foreach (JsonObject image in LibraryTitles.Images(Find(Read(), release).Entry))
        {
            try
            {
                files.Add(FileOf(image, index));
            }
            catch (IOException exception)
            {
                problems.Add(exception.Message);
            }
        }

        return ([.. KryoFluxImage.OnePerDisk(files)], problems);
    }

    /// <summary>
    ///  Finds a release's image's file, wherever in the library it is now.
    /// </summary>
    /// <param name="image">The image, as the release has it.</param>
    /// <param name="index">The library's index.</param>
    /// <param name="cloud">Whether it can be one whose bytes are in the cloud only.</param>
    /// <returns>The file's full path.</returns>
    /// <exception cref="FileNotFoundException">It is not in the library.</exception>
    /// <exception cref="IOException">It is a link, or in the cloud only.</exception>
    internal string FileOf(JsonObject image, LibraryIndex index, bool cloud = true)
    {
        string? path = LibraryTitles.Text(image, "path");
        if (path is null || !index.Images.ContainsKey(path))
        {
            path = LibraryTitles.Text(image, "sha256") is { } sha256
                ? Own(index).FirstOrDefault(each => string.Equals(HashOf(each), sha256, StringComparison.OrdinalIgnoreCase)).Key
                : null;
        }

        if (path is null || library.FullPathOf(path) is not { } full)
        {
            throw new FileNotFoundException($"{LibraryTitles.Text(image, "path")} is not in the library.");
        }

        if (!cloud && index.Images[path].InCloud) { throw new IOException($"{path} is in the cloud only."); }

        // A link in someone else's library could lead to any file of the user's.
        return KryoFluxImage.Files(full).All(file => file.LinkTarget is null)
            ? full
            : throw new IOException($"{path} is a link to another file, which is not followed in a library.");
    }

    /// <summary>
    ///  Checks the library: that its images are there and as they were, and that its titles have some.
    /// </summary>
    /// <param name="localData">Local data's folder, where the library's index is kept.</param>
    /// <returns>What is wrong, and how many details wait to be reviewed.</returns>
    /// <exception cref="InvalidDataException">The library's file cannot be understood.</exception>
    /// <exception cref="IOException">The file cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">The file cannot be read.</exception>
    internal LibraryCheck Check(string localData)
    {
        LibraryFile file = Read();
        LibraryIndex index = LibraryIndex.Refresh(library, localData);
        List<KeyValuePair<string, IndexedImage>> own = Own(index);
        List<string> problems = [];

        // Read once, as a large image takes a while.
        Dictionary<string, string> hashes = [with(LibraryFile.PathComparer)];
        foreach (KeyValuePair<string, IndexedImage> image in own)
        {
            if (HashOf(image) is { } hash) { hashes[image.Key] = hash; }
        }

        if (file.IsNewer) { problems.Add($"{FilePath} is of a newer format, so its titles are not checked."); }
        foreach (JsonObject title in file.Titles)
        {
            if (!LibraryTitles.Releases(title).SelectMany(LibraryTitles.Images).Any())
            {
                problems.Add($"{LibraryTitles.Text(title, "name")} has no images.");
            }

            problems.AddRange(new LibraryExtras(library).Problems(title));
        }

        foreach ((JsonObject title, _, JsonObject image) in LibraryTitles.All(file.Titles))
        {
            string name = $"{LibraryTitles.Text(title, "name")}: {LibraryTitles.Text(image, "path")}";
            string? sha256 = LibraryTitles.Text(image, "sha256");
            if (LibraryTitles.Text(image, "path") is { } path && index.Images.TryGetValue(path, out IndexedImage? found))
            {
                string? now = hashes.GetValueOrDefault(path) ?? found.Sha256;
                if (sha256 is null)
                {
                    problems.Add($"{name} has no hash, so it cannot be found again if it moves.");
                }
                else if (now is not null && !string.Equals(now, sha256, StringComparison.OrdinalIgnoreCase))
                {
                    problems.Add($"{name} is not the image it was: its hash is {now}, not {sha256}.");
                }
                else if (now is null && !found.InCloud && PackedImage.IsCompressed(path))
                {
                    problems.Add($"{name} cannot be unpacked: it is damaged, or cannot be read.");
                }
            }
            else if (sha256 is not null
                && hashes.FirstOrDefault(each => string.Equals(each.Value, sha256, StringComparison.OrdinalIgnoreCase)).Key is { } moved)
            {
                problems.Add($"{name} is now at {moved}.");
            }
            else
            {
                problems.Add($"{name} is missing.");
            }
        }

        foreach (JsonObject title in file.Titles)
        {
            foreach (JsonObject release in LibraryTitles.Releases(title))
            {
                foreach (JsonObject start in LibraryTitles.Starts(release))
                {
                    try
                    {
                        LibraryStart.Of(release, start, first: null, image => FileOf(image, index));
                    }
                    catch (Exception exception) when (exception is ArgumentException or IOException or InvalidDataException or UnauthorizedAccessException)
                    {
                        problems.Add($"{LibraryTitles.Text(title, "name")}: {LibraryTitles.Text(start, "name")} cannot start: {exception.Message}");
                    }
                }
            }
        }

        foreach (IGrouping<string, string> same in hashes
            .GroupBy(image => image.Value, image => image.Key, StringComparer.OrdinalIgnoreCase)
            .Where(group => group.Count() > 1))
        {
            problems.Add($"These are one image: {string.Join(", ", same.Order(StringComparer.Ordinal))}.");
        }

        Dictionary<string, List<(JsonObject Title, JsonObject Release, JsonObject Image)>> titled = MediaLibrary.Titled(file.Titles, index);
        return new(
            problems,
            Everything(file).SelectMany(Unreviewed).Count(),
            UntitledImages.Among(titled.Keys, own.Select(image => image.Key).Where(path => !titled.ContainsKey(path))).Count());
    }

    /// <summary>
    ///  Gets what a pack of the library would have in it.
    /// </summary>
    /// <param name="localData">Local data's folder, where the library's index is kept.</param>
    /// <returns>What it would have.</returns>
    /// <exception cref="InvalidDataException">The library's file cannot be understood.</exception>
    /// <exception cref="IOException">The library's file cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">The library's file cannot be read.</exception>
    internal PackContents Contents(string localData)
    {
        LibraryFile file = Read();
        LibraryIndex index = LibraryIndex.Refresh(library, localData);
        List<KeyValuePair<string, IndexedImage>> own = Own(index);
        return new(
            file.Titles.Count,
            own.Count,
            new MissingImages(library, localData).Missing().Count,
            own.Sum(image => image.Value.Length),
            Everything(file).SelectMany(Unreviewed).Count(),
            LibraryTitles.Text(file.Details, "version"));
    }

    /// <summary>
    ///  Packs the library as a zip of its folder, with its images or only its details and their hashes. A library that has
    ///  no id yet and can be written gets one first, so that a later pack is known as a version of the same library.
    /// </summary>
    /// <param name="zip">The zip's full path, outside the library.</param>
    /// <param name="detailsOnly">Whether the images are left out.</param>
    /// <param name="overwrite">Whether a file already there is replaced.</param>
    /// <param name="localData">Local data's folder, where the library's index is kept.</param>
    /// <param name="name">The name that the library has in the pack, or null for its own.</param>
    /// <param name="version">Its version there, an empty text for none, or null for its own.</param>
    /// <param name="cancellation">Stops it, with no pack written.</param>
    /// <param name="progress">Says how many of the images are packed, or null.</param>
    /// <returns>How many images it has, or for only details, how many it describes.</returns>
    /// <exception cref="OperationCanceledException">It was stopped.</exception>
    /// <exception cref="ArgumentException">
    ///  The zip would be in the library, or is the one that the library is.
    /// </exception>
    /// <exception cref="InvalidOperationException">
    ///  The zip would be in a read-only library, or only the details are packed, or another name or version, and the
    ///  library's file is of a newer format.
    /// </exception>
    /// <exception cref="InvalidDataException">The library's file cannot be understood.</exception>
    /// <exception cref="IOException">A file cannot be read or written, or the zip is there already.</exception>
    /// <exception cref="UnauthorizedAccessException">A file cannot be read or written.</exception>
    internal int Pack(
        string zip,
        bool detailsOnly,
        bool overwrite,
        string localData,
        string? name = null,
        string? version = null,
        CancellationToken cancellation = default,
        Action<int, int>? progress = null)
    {
        if (library.PathOf(zip) is not null)
        {
            throw new ArgumentException("The pack cannot be in the library it is of.");
        }

        if (library.Zip is { } from && LibraryFile.PathComparer.Equals(from, zip))
        {
            throw new ArgumentException($"{zip} is the library itself.");
        }

        if (MediaLibraries.WritesIntoReadOnly(zip))
        {
            throw new InvalidOperationException($"{zip} is in a read-only library, into which nothing is written.");
        }

        if (!overwrite && Path.Exists(zip)) { throw new IOException($"{zip} is there already."); }
        if (Exists && new FileInfo(FilePath).LinkTarget is not null)
        {
            throw new IOException($"{FilePath} is a link to another file, which is not packed.");
        }

        LibraryFile file = Read();
        cancellation.ThrowIfCancellationRequested();
        if ((!Exists || file.Id is null) && !file.IsNewer && !LibraryFolders.IsReadOnly(library.Root))
        {
            try
            {
                file = Change(current =>
                {
                    current.GiveId();
                    return current;
                });
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
            {
                // It can be packed from a disc or a share that cannot be written.
            }
        }

        LibraryIndex index = LibraryIndex.Refresh(library, localData);
        List<KeyValuePair<string, IndexedImage>> own = Own(index);
        bool changed = detailsOnly || !Exists;
        if (name is not null && name != file.Name)
        {
            file.Name = name;
            changed = true;
        }

        if (version is not null && version != (LibraryTitles.Text(file.Details, "version") ?? ""))
        {
            Give(file.Details, "version", version.Length == 0 ? null : version, from: null);
            changed = true;
        }

        cancellation.ThrowIfCancellationRequested();
        int packed = detailsOnly ? DescribeImages(file, index, own) : own.Count;
        string making = $"{zip}.{Guid.NewGuid():N}.saving";
        try
        {
            using (ZipArchive archive = new(new FileStream(making, FileMode.CreateNew), ZipArchiveMode.Create))
            {
                if (changed)
                {
                    string described = Path.GetTempFileName();
                    try
                    {
                        file.Save(described);
                        archive.CreateEntryFromFile(described, MediaLibrary.FileName);
                    }
                    finally
                    {
                        File.Delete(described);
                    }
                }
                else
                {
                    archive.CreateEntryFromFile(FilePath, MediaLibrary.FileName);
                }

                if (!detailsOnly)
                {
                    int done = 0;
                    foreach (string path in own.Select(image => image.Key).Order(StringComparer.Ordinal))
                    {
                        cancellation.ThrowIfCancellationRequested();
                        progress?.Invoke(done++, own.Count);

                        // A link in someone else's library could lead to any file of the user's.
                        if (library.FullPathOf(path) is not { } full || new FileInfo(full).LinkTarget is not null)
                        {
                            throw new IOException($"{path} is a link, or in a folder that is one. A library with one is not packed.");
                        }

                        archive.CreateEntryFromFile(full, path);
                    }
                }

                // What someone wrote for the library goes with its details. The rest is as large as the images.
                IEnumerable<string> extras = detailsOnly
                    ? file.Titles.SelectMany(LibraryTitles.AllExtras)
                        .Where(extra => LibraryTitles.Text(extra, "kind") == LibraryExtras.CheatSheet)
                        .Select(extra => LibraryTitles.Text(extra, "path"))
                        .OfType<string>()
                    : library.Extras().Select(entry => entry.Path).Where(path => !library.IsInner(path));

                foreach (string path in extras.Distinct(LibraryFile.PathComparer).Order(StringComparer.Ordinal))
                {
                    cancellation.ThrowIfCancellationRequested();
                    if (library.FullPathOf(path) is not { } full || !File.Exists(full)) { continue; }
                    new LibraryExtras(library).RefuseLinks(full, path);
                    archive.CreateEntryFromFile(full, path);
                }
            }

            cancellation.ThrowIfCancellationRequested();
            File.Move(making, zip, overwrite);
        }
        catch
        {
            File.Delete(making);
            throw;
        }

        return packed;
    }

    /// <summary>
    ///  Gets the details that were filled in by an agent or a program and that nobody has accepted.
    /// </summary>
    /// <param name="entry">The title, release or image.</param>
    /// <returns>Each detail's key and its entry in <c>sources</c>.</returns>
    internal static IEnumerable<(string Key, JsonObject Source)> Unreviewed(JsonObject entry)
    {
        if (entry["sources"] is not JsonObject sources) { yield break; }
        foreach ((string key, JsonNode? node) in sources)
        {
            if (node is JsonObject source && source["reviewed"]?.GetValueKind() != JsonValueKind.True)
            {
                yield return (key, source);
            }
        }
    }

    /// <summary>
    ///  Gets a title, a release, an image or a start, with the entries in it.
    /// </summary>
    /// <param name="entry">The entry.</param>
    /// <returns>It and those in it.</returns>
    internal static IEnumerable<JsonObject> Within(JsonObject entry) =>
        [entry, .. LibraryTitles.Releases(entry).SelectMany(Within), .. LibraryTitles.Images(entry), .. LibraryTitles.Starts(entry), .. LibraryTitles.Extras(entry)];

    /// <summary>
    ///  Finds a title, a release, an image, a start or an extra.
    /// </summary>
    /// <param name="file">The library's file.</param>
    /// <param name="what">Its id, the first characters of one, a title's name or an image's path.</param>
    /// <returns>The entry, the details it can have, and what it is.</returns>
    /// <exception cref="ArgumentException">Nothing or more than one entry is named so.</exception>
    internal static (JsonObject Entry, IReadOnlyList<string> Keys, string Kind) Find(LibraryFile file, string what)
    {
        List<(JsonObject Entry, IReadOnlyList<string> Keys, string Kind)> all = [];
        foreach (JsonObject title in file.Titles)
        {
            all.Add((title, LibraryTitles.TitleKeys, "a title"));
            all.AddRange(LibraryTitles.AllExtras(title).Select(extra => (extra, LibraryTitles.ExtraKeys, "an extra")));
            foreach (JsonObject release in LibraryTitles.Releases(title))
            {
                all.Add((release, LibraryTitles.ReleaseKeys, "a release"));
                all.AddRange(LibraryTitles.Images(release).Select(image => (image, LibraryTitles.ImageKeys, "an image")));
                all.AddRange(LibraryTitles.Starts(release).Select(start => (start, LibraryTitles.StartKeys, "a start")));
            }
        }

        // Names first, as a title can be named like the start of an id.
        foreach (Func<(JsonObject Entry, IReadOnlyList<string> Keys, string Kind), bool> named in
            (Func<(JsonObject Entry, IReadOnlyList<string> Keys, string Kind), bool>[])
            [
                each => Is(each.Entry, "id"),
                each => each.Kind == "a title" && Is(each.Entry, "name"),
                each => LibraryFile.PathComparer.Equals(LibraryTitles.Text(each.Entry, "path"), what),
                each => what.Length >= 4 && LibraryTitles.Text(each.Entry, "id")?.StartsWith(what, StringComparison.OrdinalIgnoreCase) == true,
            ])
        {
            List<(JsonObject Entry, IReadOnlyList<string> Keys, string Kind)> found = [.. all.Where(named)];
            if (found.Count == 1) { return found[0]; }
            if (found.Count > 1)
            {
                string ids = string.Join(", ", found.Select(each => LibraryTitles.Text(each.Entry, "id")));
                throw new ArgumentException($"{what} is more than one entry. Give the id of one: {ids}.");
            }
        }

        throw new ArgumentException($"The library has no title, release, image, start or extra {what}.");

        bool Is(JsonObject entry, string key) => string.Equals(LibraryTitles.Text(entry, key), what, StringComparison.OrdinalIgnoreCase);
    }

    /// <summary>
    ///  Gets the details a library itself can be given.
    /// </summary>
    internal static IReadOnlyList<string> LibraryKeys { get; } = ["author", "version", "origin", "rights", "notes"];

    /// <summary>
    ///  Gets the library's images, without those in another library inside it, which are that one's.
    /// </summary>
    /// <param name="index">The library's index.</param>
    /// <returns>The images, by their paths inside the library.</returns>
    internal List<KeyValuePair<string, IndexedImage>> Own(LibraryIndex index) =>
        [.. index.Images.Where(image => !library.IsInner(image.Key))];

    /// <summary>
    ///  Gets an image's hash, reading one that is too large for the index, but none whose bytes are in the cloud only.
    /// </summary>
    /// <param name="image">The image, by its path inside the library.</param>
    /// <returns>Its SHA-256, or null when it is not known.</returns>
    internal string? HashOf(KeyValuePair<string, IndexedImage> image) => image.Value.Sha256
        ?? (image.Value.InCloud || library.FullPathOf(image.Key) is not { } full ? null : ImageHashes.Of(full));

    /// <summary>
    ///  Gets an image's length, unpacked when it is compressed.
    /// </summary>
    /// <param name="image">The image, by its path inside the library.</param>
    /// <returns>The length. One whose bytes are in the cloud only has its file's.</returns>
    internal long LengthOf(KeyValuePair<string, IndexedImage> image) =>
        image.Value.InCloud || !PackedImage.IsCompressed(image.Key) || library.FullPathOf(image.Key) is not { } full
            ? image.Value.Length
            : PackedImage.LengthOf(full) ?? image.Value.Length;

    // Gives each image of no title an item with its hash, by which whoever gets only the details knows it. The count is of
    // the images described: one whose bytes are in the cloud only has no hash.
    private int DescribeImages(LibraryFile file, LibraryIndex index, List<KeyValuePair<string, IndexedImage>> own)
    {
        Dictionary<string, List<(JsonObject Title, JsonObject Release, JsonObject Image)>> titled = MediaLibrary.Titled(file.Titles, index);
        int described = 0;
        foreach (KeyValuePair<string, IndexedImage> image in own)
        {
            if (titled.ContainsKey(image.Key))
            {
                described++;
                continue;
            }

            if (HashOf(image) is not { } sha256) { continue; }
            described++;
            if (!file.Items.TryGetValue(image.Key, out JsonObject? item))
            {
                // One that moved has its item where it was, which browsing finds by its hash.
                string? was = file.Items.FirstOrDefault(each => !index.Images.ContainsKey(each.Key)
                    && string.Equals(LibraryTitles.Text(each.Value, "sha256"), sha256, StringComparison.OrdinalIgnoreCase)).Key;

                if (was is null)
                {
                    item = (JsonObject)image.Value.Metadata.DeepClone();
                }
                else
                {
                    file.Items.Remove(was, out item);
                    item ??= [];
                }

                file.Items[image.Key] = item;
            }

            ImageHashes.Keep(item, sha256, image.Value.SectorsSha256);
        }

        return described;
    }

    /// <summary>
    ///  Refuses a folder whose files would not be this library's images: one in another library, a hidden one, or one
    ///  reached through a link, which listing the library does not follow.
    /// </summary>
    /// <param name="folder">The folder's full path.</param>
    /// <exception cref="ArgumentException">It is such a folder.</exception>
    internal void RefuseFolder(string folder)
    {
        for (string? each = folder; each is not null && library.PathOf(each) is not null; each = Path.GetDirectoryName(each))
        {
            bool hidden = Path.GetFileName(each).StartsWith('.');
            if (hidden
                || File.Exists(Path.Join(each, MediaLibrary.FileName))
                || (Directory.Exists(each) && MediaLibrary.IsLink(each))
                || MediaLibraries.IsReadOnly(each))
            {
                throw new ArgumentException($"{each} is hidden, a link or another library's folder, so images are not put in it.");
            }
        }
    }

    private static IEnumerable<JsonObject> Everything(LibraryFile file) => [file.Details, .. file.Titles.SelectMany(Within)];

    /// <summary>
    ///  Reads the library's file, changes it and writes it, under its lock.
    /// </summary>
    /// <typeparam name="T">What the change gives.</typeparam>
    /// <param name="change">The change.</param>
    /// <returns>What it gave.</returns>
    /// <exception cref="ArgumentException">The library cannot say what it was changed to.</exception>
    /// <exception cref="InvalidOperationException">The file is of a newer format.</exception>
    /// <exception cref="InvalidDataException">The file cannot be understood.</exception>
    /// <exception cref="IOException">The file cannot be read or written.</exception>
    /// <exception cref="UnauthorizedAccessException">The file cannot be read or written.</exception>
    internal T Change<T>(Func<LibraryFile, T> change)
    {
        using FileStream _ = ImageWriter.Lock(MediaLibraries.RealPath(FilePath) ?? FilePath);
        LibraryFile file = Read();
        T result = change(file);

        // What could not be read again is not written.
        try
        {
            LibraryTitles.Read(new JsonArray([.. file.Titles.Select(title => title.DeepClone())]));
        }
        catch (InvalidDataException exception)
        {
            throw new ArgumentException($"The library cannot say that: {exception.Message}", exception);
        }

        file.Save(FilePath);
        MediaLibraries.LookAgain();
        return result;
    }

    private static JsonObject TitleFor(LibraryFile file, string name, ImageOf to, JsonObject says)
    {
        List<JsonObject> found = [.. file.Titles.Where(title =>
            string.Equals(LibraryTitles.Text(title, "name"), name, StringComparison.OrdinalIgnoreCase)
                || (name.Length >= ShortId && LibraryTitles.Text(title, "id")?.StartsWith(name, StringComparison.OrdinalIgnoreCase) == true))];

        if (found.Count > 1)
        {
            throw new ArgumentException($"The library has more than one title named {name}. Give the id of one.");
        }

        if (found.Count == 1)
        {
            // One accepted already is not reviewed again for being given again.
            if (to.Kind is not null && to.Kind != LibraryTitles.Text(found[0], "kind"))
            {
                Give(found[0], "kind", to.Kind, to.From);
            }

            return found[0];
        }

        JsonObject made = new() { ["id"] = LibraryTitles.NewId() };
        Give(made, "name", name, to.Title is null ? LibraryTitles.Text(says, "title") is null ? "file name" : "image" : to.FromOf("name"));
        foreach (string key in (string[])["publisher", "developer", "year"])
        {
            // The image's own publisher and year are passed over when it is exact, as a person can have changed them.
            if (says[key] is { } value && !(to.IsExact && key != "developer"))
            {
                Give(made, key, value.DeepClone(), "image");
            }
        }

        if (made["publisher"] is null) { Give(made, "publisher", to.Publisher, to.FromOf("publisher")); }
        if (made["year"] is null) { Give(made, "year", to.Year, to.FromOf("year")); }

        Give(made, "kind", to.Kind, to.From);
        made["releases"] = new JsonArray();
        file.Titles.Add(made);
        return made;
    }

    // The release named, or the title's only one when none is, or a new one.
    private static JsonObject ReleaseFor(JsonObject title, ImageOf to, JsonObject says)
    {
        List<JsonObject> found = [.. LibraryTitles.Releases(title).Where(release => Fits(release, "name", to.Release) && Fits(release, "platform", to.Platform))];
        if (found.Count > 1)
        {
            throw new ArgumentException($"{LibraryTitles.Text(title, "name")} has more than one such release. Say which with its name and platform.");
        }

        if (found.Count == 1)
        {
            // What a person says of it is not lost, as what a program found is.
            if (to.IsExact && to.Publisher is { } publisher && to.FromOf("publisher") is null)
            {
                Correct("publisher", publisher);
            }

            if (to.IsExact && to.Year is { } given && to.FromOf("year") is null) { Correct("year", given); }
            return found[0];
        }

        JsonObject made = new() { ["id"] = LibraryTitles.NewId() };
        Give(made, "name", to.Release, to.FromOf("release"));
        Give(made, "platform", to.Platform, to.FromOf("platform"));

        // A release for another platform is often another publisher's.
        if (to.Publisher is not null && !string.Equals(LibraryTitles.Text(title, "publisher"), to.Publisher, StringComparison.OrdinalIgnoreCase))
        {
            Give(made, "publisher", to.Publisher, to.FromOf("publisher"));
        }

        if (to.Year is { } year && title["year"]?.ToString() != year.ToString(CultureInfo.InvariantCulture))
        {
            Give(made, "year", year, to.FromOf("year"));
        }

        if ((says["hardware"] as JsonObject)?["machines"] is JsonArray { Count: > 0 } machines)
        {
            Give(made, "machines", machines.DeepClone(), "image");
        }

        made["images"] = new JsonArray();
        ListIn(title, "releases").Add((JsonNode)made);
        return made;

        void Correct(string key, JsonNode value)
        {
            if ((found[0][key] ?? title[key])?.ToString() != value.ToString())
            {
                Give(found[0], key, value, from: null);
            }
        }

        bool Fits(JsonObject release, string key, string? wanted) => wanted is null
            ? !to.IsExact || LibraryTitles.Text(release, key) is null
            : string.Equals(LibraryTitles.Text(release, key), wanted, StringComparison.OrdinalIgnoreCase);
    }

    /// <summary>
    ///  Sets a detail that an agent or a program found, which then waits to be reviewed, or a person's own.
    /// </summary>
    /// <param name="entry">The entry.</param>
    /// <param name="key">The detail's key.</param>
    /// <param name="value">What it is, or null for none.</param>
    /// <param name="from">Where it was found, or null for a person's own.</param>
    internal static void Give(JsonObject entry, string key, JsonNode? value, string? from) =>
        Give(entry, key, value, from is null || value is null ? null : new JsonObject { ["from"] = from });

    /// <summary>
    ///  Sets a detail and its source, or takes both out.
    /// </summary>
    /// <param name="entry">The entry.</param>
    /// <param name="key">The detail's key.</param>
    /// <param name="value">What it is, or null for none.</param>
    /// <param name="source">Its entry in <c>sources</c>, or null for a person's own.</param>
    internal static void Give(JsonObject entry, string key, JsonNode? value, JsonNode? source)
    {
        JsonObject sources = entry["sources"] as JsonObject ?? [];
        if (value is null && source is null && entry[key] is null && !sources.ContainsKey(key)) { return; }
        sources.Remove(key);
        if (value is null)
        {
            entry.Remove(key);
        }
        else
        {
            entry[key] = value;
        }

        if (source is not null) { sources[key] = source; }

        // The details come first in the file, then where they are from, then what is in the entry.
        entry.Remove("sources");
        if (sources.Count != 0) { entry["sources"] = sources; }
        foreach (string inside in (string[])["extras", "releases", "images", "starts"])
        {
            if (entry[inside] is not { } list) { continue; }
            entry.Remove(inside);
            entry[inside] = list;
        }
    }

    /// <summary>
    ///  Gets a list in an entry, such as a title's releases, making it when there is none.
    /// </summary>
    /// <param name="entry">The entry.</param>
    /// <param name="key">The list's key.</param>
    /// <returns>The list.</returns>
    internal static JsonArray ListIn(JsonObject entry, string key)
    {
        if (entry[key] is not JsonArray list) { entry[key] = list = []; }
        return list;
    }

    private static void Refuse(string key, IReadOnlyList<string> keys, string kind)
    {
        if (!keys.Contains(key))
        {
            throw new ArgumentException($"{key} is not a detail of {kind}. It can have {string.Join(", ", keys)}.");
        }
    }

    // A value as its key has it: a year a number, tags and machines lists of text, and the others text.
    private static JsonNode Checked(string key, JsonNode value) => key switch
    {
        "year" => value.GetValueKind() == JsonValueKind.Number || int.TryParse(Said(key, value), out int _)
            ? int.Parse(value.ToString(), System.Globalization.CultureInfo.InvariantCulture)
            : throw new ArgumentException($"A year is a number, not {value}."),
        "tags" or "machines" => value is JsonArray list && list.All(each => each?.GetValueKind() == JsonValueKind.String)
            ? list.DeepClone()
            : new JsonArray([.. Said(key, value).Split(',', StringSplitOptions.TrimEntries | StringSplitOptions.RemoveEmptyEntries).Select(each => (JsonNode)each)]),
        _ => Said(key, value),
    };

    private static string Said(string key, JsonNode value) => value is JsonValue one && one.TryGetValue(out string? text)
        ? text
        : throw new ArgumentException($"{key} must be text.");

    private static JsonObject Describe(LibraryFile file)
    {
        JsonObject described = new() { ["name"] = file.Name, ["id"] = file.Id, ["archive"] = file.Archive };
        if (file.Compress) { described["compress"] = true; }
        foreach (string key in LibraryKeys)
        {
            if (LibraryTitles.Text(file.Details, key) is { } text) { described[key] = text; }
        }

        if (file.Details["sources"] is { } sources) { described["sources"] = sources.DeepClone(); }

        return described;
    }

    /// <summary>
    ///  Reads what an image says of itself. One as large as a hard disk says nothing.
    /// </summary>
    /// <param name="path">The image's full path.</param>
    /// <returns>Its details, as <see cref="ImageMetadata.Read"/> gives them.</returns>
    /// <exception cref="IOException">It cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal static JsonObject Describe(string path)
    {
        if ((PackedImage.LengthOf(path) ?? new FileInfo(path).Length) > LibraryIndex.MostRead) { return []; }
        try
        {
            byte[] image = PackedImage.IsCompressed(path) ? PackedImage.ReadFile(path).Bytes : File.ReadAllBytes(path);
            return ImageMetadata.Read(PackedImage.KindOf(path), image);
        }
        catch (InvalidDataException exception)
        {
            throw new IOException(exception.Message, exception);
        }
    }

    // A file's name without its extension: the title and release, then the platform where another has a release of the name, and
    // which of the release's disks it is where it has several.
    private static string FileNameFor(JsonObject title, JsonObject release, string? disk)
    {
        string? edition = LibraryTitles.Text(release, "name");
        string? platform = LibraryTitles.Text(release, "platform");
        bool isShared = LibraryTitles.Releases(title).Any(other => other != release
            && string.Equals(LibraryTitles.Text(other, "name"), edition, StringComparison.OrdinalIgnoreCase));

        string name = string.Join(' ', new[]
        {
            LibraryTitles.Text(title, "name"),
            edition,
            isShared && platform is not null ? $"({platform})" : null,
            string.IsNullOrEmpty(disk) ? null : $"({disk})"
        }.OfType<string>());

        return FolderFor(name);
    }

    /// <summary>
    ///  Gets a title's folder in a library, with a name that every system allows and that is not hidden.
    /// </summary>
    /// <param name="name">The title's name.</param>
    /// <returns>The folder's name.</returns>
    internal static string FolderFor(string name)
    {
        string folder = new([.. name.Select(each => char.IsControl(each) || "<>:\"/\\|?*".Contains(each) ? '-' : each)]);
        folder = folder.Trim(' ', '.');
        if (folder.Length == 0) { return "Images"; }

        // A device's name on Windows, whatever follows a dot in it.
        string stem = folder.Split('.')[0].TrimEnd().ToUpperInvariant();
        bool device = stem is "CON" or "PRN" or "AUX" or "NUL"
            || (stem.Length == 4 && (stem.StartsWith("COM", StringComparison.Ordinal) || stem.StartsWith("LPT", StringComparison.Ordinal)) && char.IsAsciiDigit(stem[3]));

        return device ? $"{folder[..stem.Length]}-{folder[stem.Length..]}" : folder;
    }
}
