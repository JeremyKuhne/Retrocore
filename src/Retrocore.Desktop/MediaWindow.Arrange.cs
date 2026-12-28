// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

internal sealed partial class MediaWindow
{
    // What is picked to make a new release or title, in place of one's id.
    private const string NewPlace = "";

    /// <summary>
    ///  Asks where the active pane's selected titles, releases or images go in their library, and moves them there.
    /// </summary>
    /// <returns>When it is done.</returns>
    internal Task MoveEntries() => InTurn(async () =>
    {
        if (_overlay.Children.Count != 0 || Movable(_active) is not { } entries || IsWorking()) { return; }
        MediaLibrary library = entries[0].Library;
        if (entries.Any(entry => entry.Library.Root != library.Root))
        {
            Notify("Select titles of one library to move them into another title.", "info");
            return;
        }

        if (LibraryFolders.IsReadOnly(library.Root))
        {
            Notify($"{library.Name} is read-only, so nothing in it can be moved. F5 copies titles from it.", "info");
            return;
        }

        string[] ids = [.. entries.Select(entry => LibraryTitles.Text(entry.Entry, "id")).OfType<string>()];
        IReadOnlyList<string> keys = entries[0].Keys;
        List<QuickPickItem<string>> places;
        try
        {
            places = await Task.Run(() => PlacesFor(library, keys, ids));
        }
        catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
        {
            Notify(exception.Message);
            return;
        }

        if (_overlay.Children.Count != 0) { return; }
        bool titles = keys == LibraryTitles.TitleKeys;
        if (titles)
        {
            // The library in the other pane is likely where they go. The others come last.
            List<QuickPickItem<string>> libraries = LibrariesBut(library.Root);
            places.InsertRange(0, libraries.Where(place => place.Value == OtherLibrary(library.Root)));
            places.AddRange(libraries.Where(place => place.Value != OtherLibrary(library.Root)));
        }

        if (places.Count == 0)
        {
            Notify($"{library.Name} has no other title to move this into.", "info");
            return;
        }

        bool images = keys == LibraryTitles.ImageKeys;
        string what = entries.Count == 1 ? entries[0].Name : $"{entries.Count:N0} {(titles ? "Titles" : images ? "Images" : "Releases")}";
        if ((await QuickPick.Show(
            _overlay,
            places,
            $"Move {what} To",
            titles ? entries.Count == 1 ? "Select the title it becomes part of, or another library" : "Select the title they become part of, or another library" : images ? "Select the release" : "Select the title"))?.Value is not { } into)
        {
            return;
        }

        if (titles && _libraries.Exists(place => place.Path == into))
        {
            await CopyTitles(entries, into, move: true);
            return;
        }

        string? name = null;
        if (into == NewPlace)
        {
            name = await InputBox.Show(
                _overlay,
                images ? "New Release" : "New Title",
                images ? "The release's name, such as 1.1 or Side B" : "The title's name",
                "",
                typed => typed.Trim().Length == 0 ? "Type a name." : null);

            if (name is null) { return; }
        }

        string? to = into == NewPlace ? null : into;
        LibraryArranger arranger = new(library);
        if (await Arrange(library, () => titles
            ? arranger.MoveTitles(ids, into)
            : images ? arranger.MoveImages(ids, to, name?.Trim()) : arranger.MoveReleases(ids, to, name?.Trim())) is { } change)
        {
            _detailsDone.Push(new([], library, change));
            _detailsUndone.Clear();
        }
    });

    // The titles, releases or images of a library that a pane has selected, all of one kind.
    private static List<LibraryEntry>? Movable(MediaPane pane)
    {
        List<LibraryEntry> entries = [.. pane.Selected.Select(item => item.Described).OfType<LibraryEntry>()];
        return entries.Count != 0 && entries.Count == pane.Selected.Count && entries.TrueForAll(entry => entry.Keys == entries[0].Keys)
            ? entries
            : null;
    }

    // Where entries of one kind can go: titles into another title, releases to another, and images to another release.
    private static List<QuickPickItem<string>> PlacesFor(MediaLibrary library, IReadOnlyList<string> keys, string[] ids)
    {
        List<JsonObject> titles =
        [
            .. new LibraryEditor(library).Read().Titles.OrderBy(title => LibraryTitles.Text(title, "name"), StringComparer.CurrentCultureIgnoreCase)
        ];

        if (keys == LibraryTitles.TitleKeys)
        {
            // Of several selected, one is likely what the others become part of.
            return
            [
                .. titles
                    .Where(title => ids.Length > 1 || Id(title) != ids[0])
                    .OrderBy(title => ids.Contains(Id(title)) ? 0 : 1)
                    .Select(title => Pick(title, LibraryTitles.Text(title, "name") ?? "", LibraryTitles.By(title), "extensions"))
            ];
        }

        if (keys == LibraryTitles.ReleaseKeys)
        {
            return
            [
                New("New Title…"),
                .. titles
                    .Where(title => !Array.TrueForAll(ids, id => LibraryTitles.Releases(title).Any(release => Id(release) == id)))
                    .Select(title => Pick(title, LibraryTitles.Text(title, "name") ?? "", LibraryTitles.By(title), "extensions"))
            ];
        }

        // The releases of the images' own title come first.
        return
        [
            New("New Release…"),
            .. titles
                .SelectMany(title => LibraryTitles.Releases(title).Select(release => (Title: title, Release: release)))
                .Where(each => !Array.TrueForAll(ids, id => LibraryTitles.Images(each.Release).Any(image => Id(image) == id)))
                .OrderBy(each => LibraryTitles.Releases(each.Title).SelectMany(LibraryTitles.Images).Any(image => ids.Contains(Id(image))) ? 0 : 1)
                .Select(each => Pick(each.Release, LibraryTitles.Text(each.Title, "name") ?? "", LibraryTitles.Edition(each.Release), "play"))
        ];

        static QuickPickItem<string> New(string label) => new() { Label = label, Icon = "add", Value = NewPlace };

        static QuickPickItem<string> Pick(JsonObject entry, string label, string description, string icon) => new()
        {
            Label = label, Description = description, Icon = icon, Value = Id(entry)
        };

        static string Id(JsonObject entry) => LibraryTitles.Text(entry, "id") ?? "";
    }

    // Arranges a library's titles and shows them. Gives what changed, or null when it could not be.
    private async Task<TitlesChange?> Arrange(MediaLibrary library, Func<TitlesChange?> arrange)
    {
        TitlesChange? change = null;
        await Work(async () =>
        {
            HashSet<string> kept = [];
            try
            {
                change = await Task.Run(arrange);
                kept = await Task.Run(() => (HashSet<string>)
                [
                    .. new LibraryEditor(library).Read().Titles.SelectMany(title => (IEnumerable<string>)
                    [
                        Id(title), .. LibraryTitles.Releases(title).Select(release => $"{Id(title)}/{Id(release)}")
                    ])
                ]);
            }
            catch (InvalidOperationException exception)
            {
                Notify(exception.Message);
            }

            if (change is null) { return; }
            foreach (MediaPane pane in (MediaPane[])[_left, _right])
            {
                pane.Replace(Kept);
                await pane.TitlesChanged();
            }

            TitlesEdited?.Invoke();
            FindPlaces();

            // The page of a title that went, or of a release that is not in its title any more, shows the place it was in.
            MediaLocation Kept(MediaLocation at)
            {
                while (at.Shown is { } shown && shown.Root == library.Root && !kept.Contains(shown.Id) && at.Parent is { } parent)
                {
                    at = parent.Location;
                }

                return at;
            }
        });

        return change;

        static string Id(JsonObject entry) => LibraryTitles.Text(entry, "id") ?? "";
    }
}
