// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  A library's <c>library.retrocore</c>, at its root: the library's name and id, whether it is an archive, stores its images compressed and loads
///  its disks locked, and what the user adds to or corrects of its images' own metadata, keyed by each image's path inside the library.
/// </summary>
/// <remarks>
///  <code>
///   {
///     "format": 1,
///     "name": "Software",
///     "id": "5d2c…",
///     "archive": true,
///     "compress": true,
///     "loadLocked": true,
///     "items": {
///       "Apple II/Games/Lode Runner.woz": {
///         "sha256": "…",
///         "title": "Lode Runner", "publisher": "Brøderbund", "year": 1983,
///         "hardware": { "machines": ["apple2-ii", "apple2-iiplus", "apple2-iie"], "memory": 48 },
///         "boots": true,
///         "tags": ["game"]
///       }
///     }
///   }
///  </code>
///  <para>
///   What a later version writes and this one does not know, at the top or in an item, is kept as it was when the file is
///   written again. What it knows it writes as it holds it: the <c>format</c>; <c>name</c>, trimmed, and <c>id</c>
///   and <c>kind</c>, each left out when it was not text or the name was blank; <c>archive</c>, <c>compress</c> and <c>loadLocked</c> only when true; and the
///   items, where two keys name one path on this system, only the first. An item's <c>sha256</c> is its image's when the
///   item was last written, so an item can follow its image when the image moves within the library. Images keep their
///   own metadata (<see cref="ImageMetadata"/>); an item holds only what the user gives, which wins over the image's.
///  </para>
///  <para>
///   Format 2 adds <c>titles</c> (<see cref="LibraryTitles"/>), which say what the images are. A file with none is
///   format 1, which earlier versions of Retrocore write too.
///  </para>
/// </remarks>
internal sealed class LibraryFile
{
    /// <summary>
    ///  The newest <c>format</c> this version reads and writes.
    /// </summary>
    internal const int CurrentFormat = 2;

    private static readonly JsonSerializerOptions s_indented = new() { WriteIndented = true };

    // Refuses an object that names a key twice, anywhere in the file, as JsonObject would throw for it later.
    private static readonly JsonDocumentOptions s_strict = new() { AllowDuplicateProperties = false };

    // The file as it was read, for the keys this version does not know.
    private readonly JsonObject _read;

    /// <summary>
    ///  Initializes a new library's file, with no items.
    /// </summary>
    /// <param name="name">The library's name, or null to leave it named by its folder.</param>
    internal LibraryFile(string? name = null) : this([])
    {
        Format = 1;
        Name = name;
        Id = Guid.NewGuid().ToString("N");
    }

    private LibraryFile(JsonObject read) => _read = read;

    /// <summary>
    ///  Gets the file's format, its version.
    /// </summary>
    internal int Format { get; private init; }

    /// <summary>
    ///  Gets or sets the library's name, which machine files refer to it by, or null when the file gives none.
    /// </summary>
    internal string? Name { get; set; }

    /// <summary>
    ///  Gets the library's id, made when the file is, or null when the file gives none.
    /// </summary>
    internal string? Id { get; private set; }

    /// <summary>
    ///  Gets or sets whether the library is an archive, whose images no machine writes: a machine that saves one gets a
    ///  copy of its own. Without it the library is shared, and a machine's save writes its image in place.
    /// </summary>
    internal bool Archive { get; set; }

    /// <summary>
    ///  Gets or sets whether the library's disks load locked, as master disks would, though a machine can unlock one.
    /// </summary>
    internal bool LoadLocked { get; set; }

    /// <summary>
    ///  Gets or sets whether an archive stores the images that are added to it compressed, such as <c>dos33.dsk.gz</c>.
    /// </summary>
    internal bool Compress { get; set; }

    /// <summary>
    ///  Gets or sets what the library holds: <c>roms</c> for ROM dumps, or null for disk and tape images.
    /// </summary>
    internal string? Kind { get; set; }

    /// <summary>
    ///  Gets the items, by each image's path inside the library with <c>/</c> between folders, which compare as the
    ///  system compares names.
    /// </summary>
    internal Dictionary<string, JsonObject> Items { get; } = [with(PathComparer)];

    /// <summary>
    ///  Gets the titles, which say what the images are; none for a library that only has images.
    /// </summary>
    internal List<JsonObject> Titles { get; private init; } = [];

    /// <summary>
    ///  Gets the file's object, with the texts that say what the library is and where it is from:
    ///  <see cref="LibraryEditor.LibraryKeys"/>, and their <c>sources</c>. The keys that have a property here are
    ///  written from it.
    /// </summary>
    internal JsonObject Details => _read;

    /// <summary>
    ///  Gets whether the file is of a newer format than this version knows, which it reads but does not write.
    /// </summary>
    internal bool IsNewer => Format > CurrentFormat;

    /// <summary>
    ///  Gets the comparer of paths inside a library: without case where the file system ignores it.
    /// </summary>
    internal static StringComparer PathComparer { get; } =
        LaunchMedia.PathComparison == StringComparison.OrdinalIgnoreCase ? StringComparer.OrdinalIgnoreCase : StringComparer.Ordinal;

    /// <summary>
    ///  Reads a library's file.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <returns>The file, or null when there is none.</returns>
    /// <exception cref="InvalidDataException">
    ///  The file is not JSON, names a key twice in an object, or is not of the shape above.
    /// </exception>
    /// <exception cref="IOException">The file cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">The file cannot be read.</exception>
    internal static LibraryFile? Load(string path)
    {
        if (!File.Exists(path)) { return null; }
        JsonObject read;
        try
        {
            read = JsonNode.Parse(File.ReadAllText(path), documentOptions: s_strict) as JsonObject
                ?? throw new InvalidDataException("It is not a JSON object.");
        }
        catch (JsonException exception)
        {
            throw new InvalidDataException($"It is not JSON: {exception.Message}", exception);
        }

        int format = read["format"] switch
        {
            null => 1,
            JsonValue value when value.TryGetValue(out int number) && number >= 1 => number,
            _ => throw new InvalidDataException("Its format must be a whole number, 1 or more."),
        };

        LibraryFile file = new(read)
        {
            Format = format,
            Name = Text(read, "name")?.Trim() is { Length: > 0 } name ? name : null,
            Id = Text(read, "id"),
            Archive = Flag(read, "archive"),
            LoadLocked = Flag(read, "loadLocked"),
            Compress = Flag(read, "compress"),
            Kind = Text(read, "kind"),
            Titles = format > CurrentFormat ? [] : LibraryTitles.Read(read["titles"]),
        };

        switch (read["items"])
        {
            case null:
                break;
            case JsonObject items:
                foreach ((string key, JsonNode? item) in items)
                {
                    if (item is not JsonObject entry)
                    {
                        throw new InvalidDataException($"Its item {key} must be an object.");
                    }

                    // Two keys one name on this system, as A.dsk and a.dsk on Windows, keep the first.
                    file.Items.TryAdd(key, (JsonObject)entry.DeepClone());
                }

                break;
            default:
                throw new InvalidDataException("Its items must be an object of items by path.");
        }

        return file;
    }

    /// <summary>
    ///  Gives the library an id when it has none, by which its packs are known as versions of one library.
    /// </summary>
    internal void GiveId() => Id ??= Guid.NewGuid().ToString("N");

    /// <summary>
    ///  Writes the file atomically: to a file of its own beside it, then moved over it, so a write that fails leaves the
    ///  file as it was.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <exception cref="InvalidOperationException">
    ///  The file is of a newer format, which this version does not write.
    /// </exception>
    /// <exception cref="IOException">The file cannot be written.</exception>
    /// <exception cref="UnauthorizedAccessException">The file cannot be written.</exception>
    internal void Save(string path)
    {
        if (IsNewer)
        {
            throw new InvalidOperationException($"{path} is of a newer format ({Format}) than this version of Retrocore writes.");
        }

        JsonObject root = (JsonObject)_read.DeepClone();
        root["format"] = Titles.Count == 0 ? 1 : CurrentFormat;
        Set(root, "name", Name);
        Set(root, "id", Id);
        Set(root, "kind", Kind);
        if (Archive) { root["archive"] = true; } else { root.Remove("archive"); }
        if (LoadLocked) { root["loadLocked"] = true; } else { root.Remove("loadLocked"); }
        if (Compress) { root["compress"] = true; } else { root.Remove("compress"); }
        JsonObject items = [];
        foreach ((string key, JsonObject item) in Items.OrderBy(pair => pair.Key, StringComparer.Ordinal))
        {
            items[key] = item.DeepClone();
        }

        root["items"] = items;
        root.Remove("titles");
        if (Titles.Count != 0)
        {
            root["titles"] = new JsonArray([.. Titles.Select(title => title.DeepClone())]);
        }

        AtomicFile.WriteAllText(path, root.ToJsonString(s_indented));
    }

    // A key's text, or null when it has none or it is not text.
    private static string? Text(JsonObject read, string name) =>
        read[name] is JsonValue value && value.TryGetValue(out string? text) ? text : null;

    // Whether a key is true: false when it is not there.
    private static bool Flag(JsonObject read, string name) => read[name] switch
    {
        null => false,
        JsonValue value when value.TryGetValue(out bool flag) => flag,
        _ => throw new InvalidDataException($"Its {name} must be true or false."),
    };

    // Sets a key to text, or removes it for none.
    private static void Set(JsonObject root, string name, string? value)
    {
        if (value is null) { root.Remove(name); } else { root[name] = value; }
    }
}
