// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  Finds titles in the libraries, and the images that are in none.
/// </summary>
/// <param name="Text">Words that must each be in what the library says of it, or null for all.</param>
/// <param name="Platform">The platform one of its releases is for, such as <c>Apple II</c>, or null for any.</param>
/// <param name="Kind">The title's kind, such as <c>system</c>, or null for any.</param>
internal sealed record LibrarySearch(string? Text = null, string? Platform = null, string? Kind = null)
{
    /// <summary>
    ///  Searches libraries.
    /// </summary>
    /// <param name="libraries">The libraries.</param>
    /// <param name="localData">Local data's folder, where the libraries' indexes are kept.</param>
    /// <param name="problems">Where to say what cannot be read.</param>
    /// <returns>
    ///  <c>titles</c>, each as its library's file has it, with <c>library</c>, its library's name, and for each image
    ///  <c>file</c>, its full path, or <c>missing</c>; and <c>images</c>, those in no title, as
    ///  <see cref="MediaLibrary.Browse"/> gives them. A search by platform or kind gives no such images.
    /// </returns>
    internal JsonObject Find(IReadOnlyList<MediaLibrary> libraries, string localData, List<string> problems)
    {
        JsonArray titles = [];
        JsonArray images = [];
        foreach (MediaLibrary library in libraries)
        {
            List<JsonObject> browsed = library.Browse(localData, problems);
            Dictionary<string, string> files = [];
            foreach (JsonObject image in browsed)
            {
                if (image.String("imageId") is { } id && image.String("file") is { } file) { files.TryAdd(id, file); }
            }

            foreach (JsonObject title in Titles(library))
            {
                if (!Fits(title)) { continue; }
                title["library"] = library.Name;
                foreach (JsonObject image in LibraryTitles.Releases(title).SelectMany(LibraryTitles.Images))
                {
                    // One that another release has too is found by its path.
                    if ((files.GetValueOrDefault(LibraryTitles.Text(image, "id") ?? "") ?? At(library, image)) is { } file)
                    {
                        image["file"] = file;
                    }
                    else
                    {
                        image["missing"] = true;
                    }
                }

                titles.Add((JsonNode)title);
            }

            if (Platform is not null || Kind is not null) { continue; }
            foreach (JsonObject image in browsed)
            {
                bool inner = image.String("file") is { } file
                    && libraries.Any(other => other != library && library.PathOf(other.Root) is not null && other.PathOf(file) is not null);

                if (!inner && image["titleId"] is null && HasWords([image])) { images.Add((JsonNode)image); }
            }
        }

        return new JsonObject { ["titles"] = titles, ["images"] = images };
    }

    private static List<JsonObject> Titles(MediaLibrary library)
    {
        try
        {
            return LibraryFile.Load(Path.Join(library.Root, MediaLibrary.FileName))?.Titles ?? [];
        }
        catch (Exception exception) when (exception is InvalidDataException or IOException or UnauthorizedAccessException)
        {
            // Browsing the library said so.
            return [];
        }
    }

    private static string? At(MediaLibrary library, JsonObject image) =>
        LibraryTitles.Text(image, "path") is { } path && library.FullPathOf(path) is { } full && File.Exists(full) ? full : null;

    private bool Fits(JsonObject title) =>
        (Kind is null || Same(title, "kind", Kind))
            && (Platform is null || LibraryTitles.Releases(title).Any(release => Same(release, "platform", Platform)))
            && HasWords(LibraryEditor.Within(title));

    private bool HasWords(IEnumerable<JsonObject> entries)
    {
        if (string.IsNullOrWhiteSpace(Text)) { return true; }
        string said = string.Join('\n', entries.SelectMany(Said));
        return Text
            .Split(' ', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries)
            .All(word => said.Contains(word, StringComparison.CurrentCultureIgnoreCase));
    }

    // What can be searched for: the texts and numbers a person sees, not ids and hashes.
    private static IEnumerable<string> Said(JsonObject entry)
    {
        foreach (string key in (string[])["title", "subtitle", "name", "publisher", "developer", "year", "kind", "system", "platform", "version", "label", "sideName", "use", "path"])
        {
            if (entry[key] is JsonValue value) { yield return value.ToString(); }
        }

        foreach (string tag in LibraryTitles.Texts(entry["tags"])) { yield return tag; }
    }

    private static bool Same(JsonObject entry, string key, string wanted) =>
        string.Equals(LibraryTitles.Text(entry, key), wanted, StringComparison.OrdinalIgnoreCase);
}
