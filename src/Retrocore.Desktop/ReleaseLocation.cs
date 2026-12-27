// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  The images of one release of a library's title.
/// </summary>
/// <param name="title">The title's place.</param>
/// <param name="entry">The release, as its title was read.</param>
internal sealed class ReleaseLocation(TitleLocation title, TitleEntry entry) : MediaLocation
{
    private JsonObject Release => entry.Release ?? [];

    /// <inheritdoc/>
    internal override string Title => $"{entry.Name}, {LibraryTitles.Edition(Release)}";

    /// <inheritdoc/>
    internal override string Path => $"{title.Path} › {LibraryTitles.Edition(Release)}";

    /// <inheritdoc/>
    internal override string Key => entry.Key;

    /// <inheritdoc/>
    internal override string Icon => "save";

    /// <inheritdoc/>
    internal override string TypeHeading => "Label";

    /// <inheritdoc/>
    internal override string DetailHeading => "Use";

    /// <inheritdoc/>
    internal override bool IsLibrary => true;

    /// <inheritdoc/>
    internal override (string Root, string Id)? Shown => title.Shown is { } of ? (of.Root, $"{of.Id}/{LibraryTitles.Text(Release, "id")}") : null;

    /// <inheritdoc/>
    internal override string? SearchPath => entry.Library.Root;

    /// <inheritdoc/>
    internal override (MediaLocation Location, string Name)? Parent => (title, LibraryTitles.Edition(Release));

    /// <inheritdoc/>
    internal override MediaListing List(CancellationToken cancellation)
    {
        List<string> problems = [];
        List<MediaItem> items = [];
        (MediaLibrary library, JsonObject now) = title.Read(problems);
        JsonObject release = LibraryTitles.Releases(now).FirstOrDefault(each => LibraryTitles.Text(each, "id") == LibraryTitles.Text(Release, "id"))
            ?? throw new IOException($"{Title} is not in {library.Name} any more.");

        // The title or the release can have been given another name since.
        TitleEntry read = entry = new(library, now, release) { Machines = entry.Machines };
        foreach (JsonObject image in LibraryTitles.Images(release))
        {
            cancellation.ThrowIfCancellationRequested();
            string? file = image.String("file");
            string name = System.IO.Path.GetFileName(file ?? LibraryTitles.Text(image, "path") ?? "");
            items.Add(new(file is null ? MediaItemKind.File : MediaItemKind.Image, name, LibraryTitles.Place(image) ?? "", Length(file))
            {
                // A missing one still has what the library says of it.
                Describe = file is null ? read.Describe : null,
                Detail = LibraryTitles.Text(image, "use") ?? "",
                Problem = file is null ? "The library does not have this image." : null,
                LocalPath = file,
                Described = new(library, image, LibraryTitles.ImageKeys, name),
                Open = file is null ? null : () => Of(file)
            });
        }

        return new(items, $"{items.Count:N0} {(items.Count == 1 ? "image" : "images")}", problems);
    }

    private static long? Length(string? file)
    {
        FileInfo? there = file is null ? null : new(file);
        return there is { Exists: true } ? there.Length : null;
    }
}
