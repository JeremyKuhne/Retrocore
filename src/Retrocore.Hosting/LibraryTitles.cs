// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  The titles of a <c>library.retrocore</c>: what its images are, each title a work such as ProDOS, with its releases,
///  each an edition for one platform, with the release's images in order.
/// </summary>
/// <remarks>
///  <code>
///   "titles": [
///     {
///       "id": "…", "name": "ProDOS", "publisher": "Apple Computer", "year": 1983, "kind": "system", "tags": ["dos"],
///       "releases": [
///         {
///           "id": "…", "name": "2.0.3", "platform": "Apple II", "machines": ["apple2-iie", "apple2-iie-enhanced"],
///           "images": [
///             { "id": "…", "path": "ProDOS/203.po", "sha256": "…", "label": "Disk 1", "side": "A", "use": "startup" }
///           ]
///         }
///       ],
///       "sources": { "year": { "from": "https://…", "reviewed": true } }
///     }
///   ]
///  </code>
///  <para>
///   Each title, release and image has an <c>id</c> of its own, so what refers to one still does after a new name. An
///   image is named by its path inside the library and followed by its hash when it moves, unless it is too large for
///   the library's index to read (<see cref="LibraryIndex.MostRead"/>); one that two releases share is in both. An image in no title is still the library's, under its file's name.
///  </para>
///  <para>
///   A detail with an entry in its object's <c>sources</c> was filled in by a program or an agent, from what
///   <c>from</c> names; until <c>reviewed</c> is true nobody has accepted it. One with no entry is a person's own.
///  </para>
///  <para>
///   A release's <c>starts</c> say how it starts (<see cref="Catalog.LibraryStart"/>).
///  </para>
///  <para>
///   The <c>extras</c> of a title or a release are the cheat sheets, manuals and pictures that go with it, each with a
///   <c>kind</c> and a <c>path</c> (<see cref="LibraryExtras"/>).
///  </para>
///  <para>
///   Keys this version does not know are kept, at every level.
///  </para>
/// </remarks>
internal static class LibraryTitles
{
    /// <summary>
    ///  Gets the details a title can be given, by <see cref="LibraryEditor.Set"/>.
    /// </summary>
    internal static IReadOnlyList<string> TitleKeys { get; } =
        ["name", "publisher", "developer", "year", "kind", "system", "tags", "notes", "origin", "rights"];

    /// <summary>
    ///  Gets the details a release can be given.
    /// </summary>
    internal static IReadOnlyList<string> ReleaseKeys { get; } =
        ["name", "platform", "machines", "version", "publisher", "year", "language", "tags", "notes", "origin", "rights"];

    /// <summary>
    ///  Gets the details an image can be given.
    /// </summary>
    internal static IReadOnlyList<string> ImageKeys { get; } =
        ["label", "side", "use", "originalName", "notes", "origin"];

    /// <summary>
    ///  Gets the details a start can be given by <see cref="LibraryEditor.Set"/>; <see cref="LibraryEditor.Start"/> gives the rest.
    /// </summary>
    internal static IReadOnlyList<string> StartKeys { get; } = ["name", "notes"];

    /// <summary>
    ///  Gets the details an extra can be given by <see cref="LibraryEditor.Set"/>; <see cref="LibraryExtras.Add"/> gives the rest.
    /// </summary>
    internal static IReadOnlyList<string> ExtraKeys { get; } = ["name", "notes", "origin"];

    /// <summary>
    ///  Reads the titles, checking that they have the shape above.
    /// </summary>
    /// <param name="node">The file's <c>titles</c>, or null.</param>
    /// <returns>The titles, each a copy of its own.</returns>
    /// <exception cref="InvalidDataException">
    ///  A title, release, image, start or extra is not an object, has no id or one that another has, or an image or extra
    ///  names no path inside the library.
    /// </exception>
    internal static List<JsonObject> Read(JsonNode? node)
    {
        HashSet<string> ids = [with(StringComparer.OrdinalIgnoreCase)];
        List<JsonObject> titles = [.. Children(node, "titles")];
        foreach (JsonObject title in titles)
        {
            Identify(title, "title");
            if (Text(title, "name") is null)
            {
                throw new InvalidDataException($"Its title {Text(title, "id")} has no name.");
            }

            foreach (JsonObject extra in Children(title["extras"], "extras")) { IdentifyFile(extra, "extra"); }
            foreach (JsonObject release in Children(title["releases"], "releases"))
            {
                Identify(release, "release");
                foreach (JsonObject extra in Children(release["extras"], "extras")) { IdentifyFile(extra, "extra"); }
                foreach (JsonObject start in Children(release["starts"], "starts")) { Identify(start, "start"); }
                foreach (JsonObject image in Children(release["images"], "images")) { IdentifyFile(image, "image"); }
            }
        }

        return [.. titles.Select(title => (JsonObject)title.DeepClone())];

        void IdentifyFile(JsonObject entry, string what)
        {
            Identify(entry, what);
            if (Text(entry, "path") is not { } path || !IsInside(path))
            {
                throw new InvalidDataException($"Its {what} {Text(entry, "id")} must have a path inside the library.");
            }
        }

        void Identify(JsonObject entry, string what)
        {
            if (Text(entry, "id") is not { } id) { throw new InvalidDataException($"One {what} has no id."); }
            if (!ids.Add(id)) { throw new InvalidDataException($"Its id {id} is given twice."); }
        }
    }

    /// <summary>
    ///  Gets a title's releases.
    /// </summary>
    /// <param name="title">The title.</param>
    /// <returns>The releases, in order.</returns>
    internal static IEnumerable<JsonObject> Releases(JsonObject title) => Objects(title["releases"]);

    /// <summary>
    ///  Gets a release's images.
    /// </summary>
    /// <param name="release">The release.</param>
    /// <returns>The images, in order.</returns>
    internal static IEnumerable<JsonObject> Images(JsonObject release) => Objects(release["images"]);

    /// <summary>
    ///  Gets how a release starts.
    /// </summary>
    /// <param name="release">The release.</param>
    /// <returns>The starts, in order.</returns>
    internal static IEnumerable<JsonObject> Starts(JsonObject release) => Objects(release["starts"]);

    /// <summary>
    ///  Gets what goes with a title or a release beside its images.
    /// </summary>
    /// <param name="entry">The title or release.</param>
    /// <returns>The extras, in order.</returns>
    internal static IEnumerable<JsonObject> Extras(JsonObject entry) => Objects(entry["extras"]);

    /// <summary>
    ///  Gets what goes with a title and each of its releases.
    /// </summary>
    /// <param name="title">The title.</param>
    /// <returns>The title's extras, then its releases'.</returns>
    internal static IEnumerable<JsonObject> AllExtras(JsonObject title) => Extras(title).Concat(Releases(title).SelectMany(Extras));

    /// <summary>
    ///  Gets every image of the titles, with what each is of.
    /// </summary>
    /// <param name="titles">The titles.</param>
    /// <returns>The images, in order; one that two releases share, once for each.</returns>
    internal static IEnumerable<(JsonObject Title, JsonObject Release, JsonObject Image)> All(IEnumerable<JsonObject> titles) =>
        from title in titles
        from release in Releases(title)
        from image in Images(release)
        select (title, release, image);

    /// <summary>
    ///  Gets a key's text.
    /// </summary>
    /// <param name="entry">The title, release or image.</param>
    /// <param name="key">The key.</param>
    /// <returns>The text, or null when it has none or is not text.</returns>
    internal static string? Text(JsonObject entry, string key) =>
        entry[key] is JsonValue value && value.TryGetValue(out string? text) && !string.IsNullOrWhiteSpace(text) ? text : null;

    /// <summary>
    ///  Makes an id for a new title, release, image or start.
    /// </summary>
    /// <returns>The id, which no other has.</returns>
    internal static string NewId() => Guid.NewGuid().ToString("N");

    /// <summary>
    ///  Puts what the titles say of an image over what the image says of itself, with the keys an item has, so a host
    ///  that lists images shows its title without knowing of titles: <c>title</c>, the release's name as
    ///  <c>subtitle</c>, the label and side as <c>sideName</c>, and the release's machines as the hardware's; and the
    ///  ids, <c>titleId</c>, <c>releaseId</c> and <c>imageId</c>.
    /// </summary>
    /// <param name="entry">The image's entry.</param>
    /// <param name="title">Its title.</param>
    /// <param name="release">Its release.</param>
    /// <param name="image">The release's image.</param>
    internal static void Over(JsonObject entry, JsonObject title, JsonObject release, JsonObject image)
    {
        foreach (JsonObject from in (JsonObject[])[title, release])
        {
            foreach (string key in (string[])["publisher", "developer", "year", "kind", "system", "platform", "version", "language"])
            {
                if (from[key] is { } value) { entry[key] = value.DeepClone(); }
            }
        }

        entry["title"] = Text(title, "name");
        if (Text(release, "name") is { } name) { entry["subtitle"] = name; }
        if (Place(image) is { } place)
        {
            entry["sideName"] = place;
            entry.Remove("side");
        }

        if (Text(image, "use") is { } use) { entry["use"] = use; }
        List<string> tags = [.. Texts(title["tags"]).Concat(Texts(release["tags"])).Distinct(StringComparer.OrdinalIgnoreCase)];
        if (tags.Count != 0) { entry["tags"] = new JsonArray([.. tags.Select(tag => (JsonNode)tag)]); }
        if (release["machines"] is JsonArray { Count: > 0 } machines)
        {
            if (entry["hardware"] is not JsonObject hardware) { entry["hardware"] = hardware = []; }
            hardware["machines"] = machines.DeepClone();
        }

        entry["titleId"] = Text(title, "id");
        entry["releaseId"] = Text(release, "id");
        entry["imageId"] = Text(image, "id");
    }

    /// <summary>
    ///  Lets an image that several releases share run on the machines of each: on any, when one names none.
    /// </summary>
    /// <param name="entry">The image's entry.</param>
    /// <param name="releases">The releases, two or more.</param>
    internal static void Share(JsonObject entry, IReadOnlyList<JsonObject> releases)
    {
        if (entry["hardware"] is not JsonObject hardware) { return; }
        if (releases.Any(release => release["machines"] is not JsonArray { Count: > 0 }))
        {
            hardware.Remove("machines");
            return;
        }

        IEnumerable<string> machines = releases.SelectMany(release => Texts(release["machines"])).Distinct(StringComparer.OrdinalIgnoreCase);
        hardware["machines"] = new JsonArray([.. machines.Select(machine => (JsonNode)machine)]);
    }

    /// <summary>
    ///  Gets which of its release's images one is, such as <c>Disk 1, side B</c>.
    /// </summary>
    /// <param name="image">The release's image.</param>
    /// <returns>Its label and side, or null when it has neither.</returns>
    internal static string? Place(JsonObject image) => (Text(image, "label"), Text(image, "side")) switch
    {
        ({ } label, { } side) => $"{label}, side {side}",
        ({ } label, null) => label,
        (null, { } side) => $"Side {side}",
        _ => null,
    };

    /// <summary>
    ///  Gets the texts of a list.
    /// </summary>
    /// <param name="node">The list, or null.</param>
    /// <returns>Its texts; none for what is not a list.</returns>
    internal static IEnumerable<string> Texts(JsonNode? node) =>
        (node as JsonArray ?? []).Select(each => each is JsonValue value && value.TryGetValue(out string? text) ? text : null).OfType<string>();

    // Whether a path is relative and stays inside the library, wherever the file is read.
    private static bool IsInside(string path) => MediaReferences.IsRelative(path)
        && !path.Contains('\\')
        && !path.Split('/').Any(part => part is "" or "." or "..");

    private static IEnumerable<JsonObject> Objects(JsonNode? node) => (node as JsonArray ?? []).OfType<JsonObject>();

    private static List<JsonObject> Children(JsonNode? node, string key) => node switch
    {
        null => [],
        JsonArray list => [.. list.Select(each => each as JsonObject ?? throw new InvalidDataException($"Its {key} must be objects."))],
        _ => throw new InvalidDataException($"Its {key} must be a list."),
    };

    /// <summary>
    ///  Gets a release's name as a person knows it, such as <c>Commodore 64, 1.1</c>.
    /// </summary>
    /// <param name="release">The release.</param>
    /// <returns>Its platform and its own name, of which it can lack either.</returns>
    internal static string Edition(JsonObject release)
    {
        string edition = string.Join(", ", new[]
        {
            Text(release, "platform"), Text(release, "name")
        }

            .Where(part => !string.IsNullOrEmpty(part)));

        return edition.Length == 0 ? "Release" : edition;
    }

    /// <summary>
    ///  Gets who published a title and when, such as <c>Infocom, 1980</c>.
    /// </summary>
    /// <param name="title">The title.</param>
    /// <returns>What is known of the two; empty for neither.</returns>
    internal static string By(JsonObject title) => string.Join(", ", new[]
    {
        Text(title, "publisher") ?? Text(title, "developer"),
        title["year"]?.ToString()
    }.Where(part => !string.IsNullOrEmpty(part)));
}
