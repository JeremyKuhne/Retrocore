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
            Dictionary<string, string> files = [with(LibraryFile.PathComparer)];
            Dictionary<string, string> hashes = [with(StringComparer.OrdinalIgnoreCase)];
            foreach (JsonObject image in browsed)
            {
                if (image.String("file") is not { } file) { continue; }
                if (image.String("path") is not { } path) { continue; }
                files[path] = file;
                if (!library.IsInner(path) && image.String("sha256") is { } sha256) { hashes.TryAdd(sha256, file); }
            }

            foreach (JsonObject title in Titles(library))
            {
                if (!Fits(title)) { continue; }
                title["library"] = library.Name;
                foreach (JsonObject image in LibraryTitles.Releases(title).SelectMany(LibraryTitles.Images))
                {
                    // Only what is found here says where an image is, not the library's own file.
                    image.Remove("file");
                    image.Remove("missing");
                    if ((files.GetValueOrDefault(LibraryTitles.Text(image, "path") ?? "")
                            ?? hashes.GetValueOrDefault(LibraryTitles.Text(image, "sha256") ?? "")) is { } file)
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
                bool inner = image.String("path") is { } path && library.IsInner(path);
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

    private bool Fits(JsonObject title) =>
        (Kind is null || Same(title, "kind", Kind))
            && (Platform is null || LibraryTitles.Releases(title).Any(release => Same(release, "platform", Platform)))
            && HasWords(LibraryEditor.Within(title));

    private bool HasWords(IEnumerable<JsonObject> entries) =>
        string.IsNullOrWhiteSpace(Text) || HasWords(string.Join('\n', entries.SelectMany(Said)), Text);

    /// <summary>
    ///  Gets what an entry of a library is found by, with those in it.
    /// </summary>
    /// <param name="entry">A title or a release.</param>
    /// <returns>Its texts, such as names, publisher, platforms and tags.</returns>
    internal static string Words(JsonObject entry) => string.Join('\n', LibraryEditor.Within(entry).SelectMany(Said));

    /// <summary>
    ///  Gets whether each word sought is in what an entry is found by.
    /// </summary>
    /// <param name="said">What <see cref="Words"/> gives.</param>
    /// <param name="text">The words sought.</param>
    /// <returns>Whether each is.</returns>
    internal static bool HasWords(string said, string text)
    {
        return text
            .Split(' ', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries)
            .All(word => said.Contains(word, StringComparison.CurrentCultureIgnoreCase));
    }

    // What can be searched for: the texts and numbers a person sees, not ids and hashes.
    private static IEnumerable<string> Said(JsonObject entry)
    {
        foreach (string key in (string[])["title", "subtitle", "name", "publisher", "developer", "year", "kind", "system", "platform", "version", "label", "sideName", "use", "path", "originalName"])
        {
            if (entry[key] is JsonValue value) { yield return value.ToString(); }
        }

        foreach (string tag in LibraryTitles.Texts(entry["tags"])) { yield return tag; }
    }

    private static bool Same(JsonObject entry, string key, string wanted) =>
        string.Equals(LibraryTitles.Text(entry, key), wanted, StringComparison.OrdinalIgnoreCase);
}
