// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Text.Json;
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
    internal override string TypeHeading => "Platform";

    /// <inheritdoc/>
    internal override string SizeHeading => "Year";

    /// <inheritdoc/>
    internal override string DetailHeading => "To Review";

    /// <inheritdoc/>
    internal override bool IsLibrary => true;

    /// <inheritdoc/>
    internal override string? ColumnsFor(double width) => width switch
    {
        >= 560 => "*,150,60,90",
        >= 400 => "*,120,50,80",
        _ => "*,0,0,70",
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
                    items.AddRange(Row(
                        library,
                        entry: null,
                        library.Name,
                        release: null,
                        [.. Details(library, file.Details, library.Name, entry: null, LibraryEditor.LibraryKeys)],
                        [file.Details]));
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

        int details = items.Sum(item => item.Reviews.Count);
        string count = $"{details:N0} {(details == 1 ? "detail" : "details")}";
        if (titles != 0) { count += $" of {titles:N0} {(titles == 1 ? "title" : "titles")}"; }
        PlaceHeader header = new(
            Title,
            items.Count == 0
                ? "Nothing waits. What an agent or Add Images fills in shows here."
                : "Accept what is right, and correct or clear the rest.",
            Shown: items.Count != 0);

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

    // A row for the title and one for each release that has something to review. A title's only release is in its row.
    private static MediaItem[] InTitle(MediaLibrary library, JsonObject title)
    {
        string name = LibraryTitles.Text(title, "name") ?? "";
        List<JsonObject> releases = [.. LibraryTitles.Releases(title)];
        List<ReviewItem> whole =
        [
            .. Details(library, title, name, title, LibraryTitles.TitleKeys),
            .. LibraryTitles.Extras(title).SelectMany(extra => OfExtra(library, extra, name))
        ];

        if (releases is [{ } only])
        {
            string? part = whole.Count == 0 ? null : "Release";
            return Row(library, title, NameOf(only), only, [.. whole, .. InRelease(library, only, NameOf(only), part)], LibraryEditor.Within(title));
        }

        return
        [
            .. Row(library, title, name, release: null, whole, [title, .. LibraryTitles.Extras(title)]),
            .. releases.SelectMany(release =>
                Row(library, release, NameOf(release), release, [.. InRelease(library, release, NameOf(release), part: null)], LibraryEditor.Within(release)))
        ];

        string NameOf(JsonObject release) => $"{name} {LibraryTitles.Text(release, "name")}".Trim();
    }

    private static IEnumerable<ReviewItem> InRelease(MediaLibrary library, JsonObject release, string of, string? part)
    {
        List<JsonObject> images = [.. LibraryTitles.Images(release)];
        List<JsonObject> starts = [.. LibraryTitles.Starts(release)];
        return
        [
            .. Details(library, release, of, release, LibraryTitles.ReleaseKeys, "Release", part),
            .. images.SelectMany(image =>
            {
                string file = System.IO.Path.GetFileName(LibraryTitles.Text(image, "path") ?? "image");
                return Details(library, image, $"{of}, {file}", image, LibraryTitles.ImageKeys, part: file);
            }),
            .. starts.SelectMany(start =>
            {
                string? called = LibraryTitles.Text(start, "name");
                string starting = starts.Count == 1 || called is null ? "How it starts" : $"How it starts: {called}";
                return Details(library, start, $"{of}, {called ?? "start"}", start, LibraryTitles.StartKeys, "Start", starting)
                    .Select(WithImages);
            }),
            .. LibraryTitles.Extras(release).SelectMany(extra => OfExtra(library, extra, of))
        ];

        // A start has its images by their ids, which say nothing to a person.
        ReviewItem WithImages(ReviewItem item)
        {
            if (item.Detail.Key != "images") { return item; }
            string says = string.Join(", ", LibraryTitles.Texts(item.Detail.Value).Select(NameOf));
            return item with { Says = says };
        }

        string NameOf(string id) => images.Find(image => LibraryTitles.Text(image, "id") == id) is { } image
            ? LibraryTitles.Place(image) ?? System.IO.Path.GetFileName(LibraryTitles.Text(image, "path") ?? id)
            : id;
    }

    private static IEnumerable<ReviewItem> OfExtra(MediaLibrary library, JsonObject extra, string of)
    {
        string file = System.IO.Path.GetFileName(LibraryTitles.Text(extra, "path") ?? "extra");
        return Details(library, extra, $"{of}, {file}", extra, LibraryTitles.ExtraKeys, part: file);
    }

    private static MediaItem[] Row(
        MediaLibrary library,
        JsonObject? entry,
        string name,
        JsonObject? release,
        List<ReviewItem> items,
        IEnumerable<JsonObject> within)
    {
        if (items.Count == 0) { return []; }

        // One that was begun says that what is listed is what was left.
        bool isBegun = within.Any(each =>
            (each["sources"] as JsonObject ?? []).Any(source => (source.Value as JsonObject)?["reviewed"]?.GetValueKind() == JsonValueKind.True));

        string? year = (release?["year"] ?? entry?["year"])?.ToString();
        string words = string.Join("\n", items.Select(item => $"{item.Name}\n{item.Heading}\n{item.Says}\n{item.Detail.From}"));
        string listed = string.Join(Environment.NewLine, items.Select(item => $"{item.Heading}: {item.Says}  ({item.Detail.From ?? "a program"})"));
        string whole = entry is null ? "The library itself" : "The title itself";
        string type = release is null ? whole : LibraryTitles.Text(release, "platform") ?? "";
        long? order = int.TryParse(year, CultureInfo.InvariantCulture, out int number) ? number : null;
        MediaItem row = new(MediaItemKind.Detail, name, type, order)
        {
            Amount = year ?? "",
            Detail = isBegun ? $"{items.Count:N0} left" : $"{items.Count:N0}",
            DetailOrder = items.Count,
            Reviews = items,
            ReviewKey = $"review/{library.Root}/{LibraryTitles.Text(entry ?? [], "id")}",
            Words = $"{library.Name}\n{words}",
            Describe = () => string.Join(Environment.NewLine, name, "", listed, $"Library: {library.Name}")
        };

        return [row];
    }

    private static IEnumerable<ReviewItem> Details(
        MediaLibrary library,
        JsonObject from,
        string name,
        JsonObject? entry,
        IReadOnlyList<string> keys,
        string? named = null,
        string? part = null)
    {
        string? id = entry is null ? null : LibraryTitles.Text(entry, "id");

        // One with no id can't be told from others, so it can't be changed here.
        if (entry is not null && id is null) { return []; }
        return LibraryEditor.Unreviewed(from).Select(each =>
        {
            LibraryDetail detail = LibraryEditor.DetailOf(from, id, each.Key);
            return new ReviewItem(library, detail, name, DetailNames.Of(each.Key, named), keys.Contains(each.Key))
            {
                MustStay = named is null && part is null && each.Key == "name",
                Part = part,
                Says = Says(detail.Value)
            };
        });
    }

    // A value as a person reads it: settings as their names and values.
    private static string Says(JsonNode? value) => value switch
    {
        null => "None",
        JsonObject several => string.Join(", ", several.Select(each => $"{each.Key} {Says(each.Value)}")),
        JsonArray list => string.Join(", ", list.Select(Says)),
        _ => value.ToString()
    };
}
