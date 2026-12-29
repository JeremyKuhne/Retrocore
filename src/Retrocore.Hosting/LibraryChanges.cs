// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  How one version of a library differs from another.
/// </summary>
/// <param name="Was">The library's version before, or null when it said none.</param>
/// <param name="Version">Its version now, or null likewise.</param>
/// <param name="Added">The names of the titles that are new.</param>
/// <param name="Changed">The names of those whose details, releases or images differ, each with what does.</param>
/// <param name="Gone">The names of those that it no longer has.</param>
/// <param name="Details">Which of the library's own details differ, such as its notes.</param>
/// <param name="Items">
///  How many images have other details of their own, outside the titles, or have them in one version only.
/// </param>
/// <param name="NewImages">How many images it has that it had not.</param>
/// <param name="GoneImages">The hashes of the images that it no longer has.</param>
internal sealed record LibraryChanges(
    string? Was,
    string? Version,
    IReadOnlyList<string> Added,
    IReadOnlyList<string> Changed,
    IReadOnlyList<string> Gone,
    IReadOnlyList<string> Details,
    int Items,
    int NewImages,
    IReadOnlySet<string> GoneImages)
{
    /// <summary>
    ///  Finds how a library differs from another version of it.
    /// </summary>
    /// <param name="was">The library before.</param>
    /// <param name="now">The library now.</param>
    /// <param name="localData">Local data's folder, where the libraries' indexes are kept.</param>
    /// <returns>The differences.</returns>
    /// <exception cref="InvalidDataException">
    ///  A library's file cannot be understood, or is of a newer format.
    /// </exception>
    /// <exception cref="IOException">A library cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">A library cannot be read.</exception>
    internal static LibraryChanges Between(MediaLibrary was, MediaLibrary now, string localData)
    {
        LibraryFile before = FileOf(was);
        LibraryFile after = FileOf(now);
        Dictionary<string, JsonObject> old = Titles(before, was);
        Dictionary<string, JsonObject> titles = Titles(after, now);
        HashSet<string> images = Hashes(was, localData);
        HashSet<string> there = Hashes(now, localData);
        return new(
            LibraryTitles.Text(before.Details, "version"),
            LibraryTitles.Text(after.Details, "version"),
            [.. titles.Where(title => !old.ContainsKey(title.Key)).Select(title => NameOf(title.Value))],
            [.. titles.Where(title => old.ContainsKey(title.Key)).Select(title => Difference(old[title.Key], title.Value)).OfType<string>()],
            [.. old.Where(title => !titles.ContainsKey(title.Key)).Select(title => NameOf(title.Value))],
            [
                .. was.Name == now.Name ? (string[])[] : ["name"],
                .. before.Kind == after.Kind ? (string[])[] : ["kind"],
                .. before.LoadLocked == after.LoadLocked ? (string[])[] : ["loadLocked"],
                .. LibraryEditor.LibraryKeys.Where(key => key != "version" && !JsonNode.DeepEquals(before.Details[key], after.Details[key]))
            ],
            after.Items.Keys.Union(before.Items.Keys, LibraryFile.PathComparer)
                .Count(path => Differs(before.Items.GetValueOrDefault(path), after.Items.GetValueOrDefault(path))),
            there.Count(image => !images.Contains(image)),
            images.Where(image => !there.Contains(image)).ToHashSet(StringComparer.OrdinalIgnoreCase));
    }

    /// <summary>
    ///  Says the differences, a line for each kind.
    /// </summary>
    /// <returns>The lines, or one that says there are none. No name in them breaks a line.</returns>
    internal IReadOnlyList<string> Lines()
    {
        List<string> lines = [];
        if (Was != Version) { lines.Add($"Version {Version ?? "none"}, was {Was ?? "none"}"); }
        Add(Details, "The library's own details that differ");
        Add(Added, "New");
        Add(Changed, "Changed");
        Add(Gone, "Gone");
        if (Items != 0) { lines.Add($"Images whose own details differ: {Items:N0}"); }
        if (NewImages != 0) { lines.Add($"{Count(NewImages)} new"); }
        if (GoneImages.Count != 0) { lines.Add($"{Count(GoneImages.Count)} gone"); }
        return lines.Count == 0 ? ["Nothing differs."] : [.. lines.Select(OneLine)];

        void Add(IReadOnlyList<string> names, string what)
        {
            if (names.Count == 0) { return; }
            string more = names.Count > MostNamed ? $" and {names.Count - MostNamed:N0} more" : "";
            lines.Add($"{what}: {string.Join(", ", names.Take(MostNamed))}{more}");
        }

        static string Count(int images) => $"{images:N0} {(images == 1 ? "image is" : "images are")}";
    }

    private const int MostNamed = 8;

    /// <summary>
    ///  Gets text from a library, which can be anyone's, without what would break a line, so that it cannot pass for a line
    ///  of Retrocore's own.
    /// </summary>
    /// <param name="text">The text.</param>
    /// <returns>The text on one line.</returns>
    internal static string OneLine(string text) =>
        string.Concat(text.Select(each => char.IsControl(each) || each is '\u2028' or '\u2029' ? ' ' : each));

    private static LibraryFile FileOf(MediaLibrary library)
    {
        LibraryFile file = LibraryFile.Load(Path.Join(library.Root, MediaLibrary.FileName)) ?? new();
        return file.IsNewer
            ? throw new InvalidDataException($"{library.Place} is of a newer format ({file.Format}) than this version of Retrocore reads.")
            : file;
    }

    // The titles by their ids. A cheat sheet has no hash of its own, so it is given one to compare.
    private static Dictionary<string, JsonObject> Titles(LibraryFile file, MediaLibrary library)
    {
        Dictionary<string, JsonObject> titles = [with(StringComparer.OrdinalIgnoreCase)];
        foreach (JsonObject extra in file.Titles.SelectMany(LibraryTitles.AllExtras).Where(extra => extra["sha256"] is null))
        {
            try
            {
                extra["sha256"] = ImageHashes.Of(new LibraryExtras(library).FileOf(extra));
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
            {
                // It is missing, or is not what the library says, and is compared by its details.
            }
        }

        foreach (JsonObject title in file.Titles)
        {
            titles.TryAdd(LibraryTitles.Text(title, "id") ?? NameOf(title), title);
        }

        return titles;
    }

    private static HashSet<string> Hashes(MediaLibrary library, string localData)
    {
        LibraryEditor editor = new(library);
        return new(editor.Own(LibraryIndex.Refresh(library, localData)).Select(editor.HashOf).OfType<string>(), StringComparer.OrdinalIgnoreCase);
    }

    // Whether an image has other details. A hash that only one version gives says nothing, as only packs of details have it.
    private static bool Differs(JsonObject? before, JsonObject? after)
    {
        JsonObject was = Said(before) as JsonObject ?? [];
        JsonObject now = Said(after) as JsonObject ?? [];
        if (was["sha256"] is null || now["sha256"] is null)
        {
            was.Remove("sha256");
            now.Remove("sha256");
        }

        return !JsonNode.DeepEquals(was, now);
    }

    private static string NameOf(JsonObject title) => LibraryTitles.Text(title, "name") ?? "A title with no name";

    // A title's name and which of its details differ, or null when none does.
    private static string? Difference(JsonObject before, JsonObject after)
    {
        JsonObject was = Said(before) as JsonObject ?? [];
        JsonObject now = Said(after) as JsonObject ?? [];
        List<string> differ = [.. now.Select(pair => pair.Key).Union(was.Select(pair => pair.Key)).Where(key => !JsonNode.DeepEquals(was[key], now[key]))];
        return differ.Count == 0 ? null : $"{NameOf(after)} ({string.Join(", ", differ)})";
    }

    // A title without where its details are from, which a review changes, and without the hashes of its disks' sectors, which
    // say nothing that the files' don't and are added when a file is next read.
    private static JsonNode? Said(JsonNode? node) => node switch
    {
        JsonObject entry => new JsonObject(entry.Where(pair => pair.Key is not ("sources" or "sectorsSha256")).Select(pair => new KeyValuePair<string, JsonNode?>(pair.Key, Said(pair.Value)))),
        JsonArray list => new JsonArray([.. list.Select(Said)]),
        _ => node?.DeepClone(),
    };
}
