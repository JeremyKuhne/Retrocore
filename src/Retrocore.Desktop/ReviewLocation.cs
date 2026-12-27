// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  The details that programs filled in and nobody has accepted, of every library that can be changed, or of one title.
/// </summary>
/// <param name="root">The folder of the title's library, or null for every library.</param>
/// <param name="id">The title's id, or null likewise.</param>
/// <param name="name">The title's name, or null likewise.</param>
internal sealed class ReviewLocation(string? root = null, string? id = null, string? name = null) : MediaLocation
{
    /// <summary>
    ///  What the place is called.
    /// </summary>
    internal const string Name = "To Review";

    /// <inheritdoc/>
    internal override string Title => name is null ? Name : $"{Name}: {name}";

    /// <inheritdoc/>
    internal override string Path => name is null ? $"Libraries › {Name}" : $"Libraries › {Name} › {name}";

    /// <inheritdoc/>
    internal override string Key => $"to-review/{root}/{id}";

    /// <inheritdoc/>
    internal override string Icon => "checklist";

    /// <inheritdoc/>
    internal override string TypeHeading => "Detail";

    /// <inheritdoc/>
    internal override string SizeHeading => "";

    /// <inheritdoc/>
    internal override string DetailHeading => "Value and where it is from";

    /// <inheritdoc/>
    internal override bool IsLibrary => true;

    /// <inheritdoc/>
    internal override string? ColumnsFor(double width) => width switch
    {
        >= 560 => "*,90,0,300",
        >= 400 => "*,80,0,170",
        _ => "*,70,0,110",
    };

    /// <inheritdoc/>
    internal override MediaListing List(CancellationToken cancellation)
    {
        List<string> problems = [];
        List<MediaItem> items = [];
        int titles = 0;
        foreach (MediaLibrary library in TitlesLocation.Libraries(root, problems).Where(library => !LibraryFolders.IsReadOnly(library.Root)))
        {
            cancellation.ThrowIfCancellationRequested();
            try
            {
                LibraryFile file = new LibraryEditor(library).Read();
                if (id is null)
                {
                    items.AddRange(Rows(library, file.Details, library.Name, entry: null, LibraryEditor.LibraryKeys));
                }

                foreach (JsonObject title in file.Titles.Where(title => id is null || LibraryTitles.Text(title, "id") == id))
                {
                    // It can have been given another name since.
                    if (id is not null) { name = LibraryTitles.Text(title, "name") ?? name; }
                    int before = items.Count;
                    items.AddRange(InTitle(library, title));
                    if (items.Count != before) { titles++; }
                }
            }
            catch (Exception exception) when (IsReadFailure(exception))
            {
                problems.Add($"{library.Name}: {exception.Message}");
            }
        }

        string count = $"{items.Count:N0} {(items.Count == 1 ? "detail" : "details")}";
        if (titles != 0) { count += $" of {titles:N0} {(titles == 1 ? "title" : "titles")}"; }
        PlaceHeader header = new(
            Title,
            items.Count == 0
                ? "Nothing waits. What an agent or Add Images fills in shows here."
                : "Accept what is right, and correct or clear the rest.",
            Reviews: items.Count != 0);

        return new(items, count, problems) { Header = header };
    }

    /// <summary>
    ///  Counts the details that wait in libraries.
    /// </summary>
    /// <param name="libraries">The libraries. One that is read-only or cannot be read has none.</param>
    /// <returns>How many.</returns>
    internal static int Count(IEnumerable<MediaLibrary> libraries)
    {
        int count = 0;
        foreach (MediaLibrary library in libraries.Where(library => !LibraryFolders.IsReadOnly(library.Root)))
        {
            try
            {
                LibraryFile file = new LibraryEditor(library).Read();
                count += LibraryEditor.Unreviewed(file.Details).Count()
                    + file.Titles.SelectMany(LibraryEditor.Within).Sum(entry => LibraryEditor.Unreviewed(entry).Count());
            }
            catch (Exception exception) when (IsReadFailure(exception))
            {
                // Its own list says why.
            }
        }

        return count;
    }

    private static IEnumerable<MediaItem> InTitle(MediaLibrary library, JsonObject title)
    {
        string name = LibraryTitles.Text(title, "name") ?? "";
        List<JsonObject> releases = [.. LibraryTitles.Releases(title)];
        return
        [
            .. Rows(library, title, name, title, LibraryTitles.TitleKeys),
            .. LibraryTitles.Extras(title).SelectMany(extra => OfExtra(extra, name)),
            .. releases.SelectMany(release =>
            {
                // A title's only release needs no telling from others.
                string of = releases.Count == 1 ? name : $"{name}, {LibraryTitles.Edition(release)}";
                return (IEnumerable<MediaItem>)
                [
                    .. Rows(library, release, of, release, LibraryTitles.ReleaseKeys, "Release"),
                    .. LibraryTitles.Images(release).SelectMany(image =>
                        Rows(library, image, $"{of}, {System.IO.Path.GetFileName(LibraryTitles.Text(image, "path") ?? "image")}", image, LibraryTitles.ImageKeys)),
                    .. LibraryTitles.Starts(release).SelectMany(start =>
                        Rows(library, start, $"{of}, {LibraryTitles.Text(start, "name") ?? "start"}", start, LibraryTitles.StartKeys, "Start")),
                    .. LibraryTitles.Extras(release).SelectMany(extra => OfExtra(extra, of))
                ];
            })
        ];

        IEnumerable<MediaItem> OfExtra(JsonObject extra, string of) =>
            Rows(library, extra, $"{of}, {System.IO.Path.GetFileName(LibraryTitles.Text(extra, "path") ?? "extra")}", extra, LibraryTitles.ExtraKeys, "Extra");
    }

    private static IEnumerable<MediaItem> Rows(MediaLibrary library, JsonObject from, string name, JsonObject? entry, IReadOnlyList<string> keys, string? named = null)
    {
        string? id = entry is null ? null : LibraryTitles.Text(entry, "id");

        // One with no id can't be told from others, so it can't be changed here.
        if (entry is not null && id is null) { return []; }
        return LibraryEditor.Unreviewed(from).Select(each =>
        {
            LibraryDetail detail = LibraryEditor.DetailOf(from, id, each.Key);
            string heading = DetailNames.Of(each.Key, named);
            string source = detail.From ?? "a program";
            return new MediaItem(MediaItemKind.Detail, name, heading)
            {
                Detail = $"{string.Join(' ', detail.Text.Split(['\r', '\n'], StringSplitOptions.RemoveEmptyEntries))}  ({source})",
                Review = new(library, detail, name, heading, keys.Contains(each.Key))
                {
                    MustStay = named is null && each.Key == "name"
                },
                Words = $"{heading}\n{detail.Text}\n{source}\n{library.Name}",
                Describe = () => string.Join(
                    Environment.NewLine,
                    [name, "", $"{heading}: {detail.Text}", $"Found in: {source}", $"Library: {library.Name}"])
            };
        });
    }
}
