// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;

namespace Retrocore.Desktop;

/// <summary>
///  One title of a library: its releases, and the machine each starts on.
/// </summary>
/// <param name="root">The library's folder.</param>
/// <param name="library">The library's name.</param>
/// <param name="id">The title's id.</param>
/// <param name="name">The title's name.</param>
internal sealed class TitleLocation(string root, string library, string id, string name) : MediaLocation
{
    /// <inheritdoc/>
    internal override string Title => name;

    /// <inheritdoc/>
    internal override string Path => $"Libraries › {library} › {name}";

    /// <inheritdoc/>
    internal override string Key => TitleEntry.KeyOf(root, id);

    /// <inheritdoc/>
    internal override string Icon => "play";

    /// <inheritdoc/>
    internal override string TypeHeading => "Images";

    /// <inheritdoc/>
    internal override string SizeHeading => "";

    /// <inheritdoc/>
    internal override string DetailHeading => "Starts on";

    /// <inheritdoc/>
    internal override bool IsLibrary => true;

    /// <inheritdoc/>
    internal override (string Root, string Id)? Shown => (root, id);

    /// <inheritdoc/>
    internal override string? SearchPath => root;

    /// <inheritdoc/>
    internal override (MediaLocation Location, string Name)? Parent => (new TitlesLocation(root, library), name);

    /// <inheritdoc/>
    internal override MediaListing List(CancellationToken cancellation)
    {
        List<string> problems = [];
        (MediaLibrary from, JsonObject title) = Read(problems);
        cancellation.ThrowIfCancellationRequested();
        Dictionary<string, (LibraryStart? Start, string? Problem)> starts = new LibraryEditor(from).StartsOf(id, RetrocorePlaces.Current.LocalData);
        List<MediaItem> items = [];
        TitleEntry whole = new(from, title, Release: null) { Machines = [.. StartedMachine.Find()[id]] };
        foreach (JsonObject release in LibraryTitles.Releases(title))
        {
            (LibraryStart? start, string? problem) = starts.GetValueOrDefault(LibraryTitles.Text(release, "id") ?? "");
            int images = LibraryTitles.Images(release).Count();
            TitleEntry entry = (whole.ReleaseOf(LibraryTitles.Text(release, "id") ?? "")
                ?? new(from, title, release)) with
            {
                Start = start
            };

            items.Add(new(MediaItemKind.Release, LibraryTitles.Edition(release), $"{images:N0} {(images == 1 ? "image" : "images")}")
            {
                Entry = entry,
                Described = new(from, release, LibraryTitles.ReleaseKeys, $"{LibraryTitles.Text(title, "name")}, {LibraryTitles.Edition(release)}"),
                Describe = entry.Describe,
                Detail = start is null ? "Can't start" : start.Machine.Label,
                Problem = start is null ? problem ?? "It is not in the library any more." : null,
                Words = LibrarySearch.Words(release),
                Open = () => new ReleaseLocation(this, entry)
            });
        }

        string by = LibraryTitles.By(title);
        PlaceHeader header = new(name, $"{(by.Length == 0 ? "" : $"{by}. ")}From {from.Name}.", from.Root, Starts: true, from.Archive
            ? "Starting uses the library's image, which never changes. The first save makes the machine a copy of its own."
            : LibraryFolders.IsReadOnly(from.Root)
                ? "Starting uses the library's image, which is read-only, so saving to it is refused."
                : "Starting uses the library's image, and saving writes to it.");

        header = header with
        {
            Title = name, Entry = whole, Edits = new(from, title, LibraryTitles.TitleKeys, name), Extras = TitleExtra.Of(from, title)
        };

        return new(items, $"{items.Count:N0} {(items.Count == 1 ? "release" : "releases")}", problems)
        {
            Header = header
        };
    }

    /// <summary>
    ///  Reads the title as the library has it now.
    /// </summary>
    /// <param name="problems">Where to say what cannot be read.</param>
    /// <returns>The library and the title.</returns>
    /// <exception cref="IOException">The library or the title is gone.</exception>
    internal (MediaLibrary Library, JsonObject Title) Read(List<string> problems)
    {
        List<MediaLibrary> libraries = TitlesLocation.Libraries(root, problems);
        JsonObject title = (new LibrarySearch().Find(libraries, RetrocorePlaces.Current.LocalData, problems)["titles"] as JsonArray ?? [])
            .OfType<JsonObject>()
            .FirstOrDefault(each => LibraryTitles.Text(each, "id") == id)
            ?? throw new IOException($"{name} is not in {library} any more.");

        // It can have been given another name since.
        name = LibraryTitles.Text(title, "name") ?? name;
        return (libraries[0], title);
    }
}
