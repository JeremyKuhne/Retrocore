// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

// What the menus do to a library itself, and taking titles out of one.
internal sealed partial class MediaWindow
{
    /// <summary>
    ///  Edits what a library says of itself.
    /// </summary>
    /// <param name="library">The library.</param>
    /// <returns>When it is done.</returns>
    internal Task EditLibrary(MediaLibrary library) => InTurn(() => Edit(library, library.Name, () => Of(library), mustHaveName: false));

    /// <summary>
    ///  Checks a library's images and titles, and lists what is wrong.
    /// </summary>
    /// <param name="library">The library.</param>
    /// <returns>When the list is closed, or nothing is wrong.</returns>
    internal async Task CheckLibrary(MediaLibrary library)
    {
        if (_overlay.Children.Count != 0 || IsWorking()) { return; }
        LibraryCheck? check = null;
        await Work(async () =>
        {
            Task<LibraryCheck> checking = Task.Run(() => new LibraryEditor(library).Check(RetrocorePlaces.Current.LocalData));
            if (await Task.WhenAny(checking, Task.Delay(1000)) != checking)
            {
                Notify($"Checking {library.Name}. A large library takes a while.", "info");
            }

            check = await checking;
        });

        if (check is null) { return; }
        string rest = $"{check.ToReview:N0} {(check.ToReview == 1 ? "detail" : "details")} to review, and "
            + $"{check.Untitled:N0} {(check.Untitled == 1 ? "image" : "images")} in no title.";

        if (check.Problems.Count == 0)
        {
            Notify($"Nothing is wrong with {library.Name}. It has {rest}", "info");
            return;
        }

        // Something else can have been opened over the window meanwhile.
        string title = $"{library.Name}: {check.Problems.Count:N0} {(check.Problems.Count == 1 ? "Problem" : "Problems")}";
        if (_overlay.Children.Count != 0)
        {
            Notify($"{title}. Check it again to see them.", "warning");
            return;
        }

        _ = await QuickPick.Show(
            _overlay,
            [.. check.Problems.Select(problem => new QuickPickItem<string>
            {
                Label = problem, Wraps = true, Icon = "warning", Value = problem
            })],
            title,
            $"Find in the problems. It also has {rest}");

        _active.FocusList();
    }

    // Makes a library an archive or shared, which changes where machines save.
    private async Task SetArchive(MediaLibrary library, bool archive)
    {
        bool done = false;
        await Work(async () =>
        {
            try
            {
                await Task.Run(() => LibraryFolders.SetArchive(library, archive));
                done = true;
            }
            catch (InvalidOperationException exception)
            {
                Notify(exception.Message);
            }
        });

        if (!done) { return; }
        LibrariesListed();
        Notification.Show(
            _notifications,
            archive
                ? $"{library.Name} is an archive now. Machines save to copies of their own."
                : $"{library.Name} is shared now. Machines save to its images.",
            "info",
            [("Undo", () => _ = SetArchive(library with { Archive = archive }, !archive))],
            brief: true);
    }

    // Takes a library off the list. Its files stay.
    private async Task RemoveLibrary(MediaLibrary library)
    {
        if (_overlay.Children.Count != 0 || IsWorking()) { return; }
        bool removed = false;
        await Work(async () =>
        {
            RetrocorePlaces places = RetrocorePlaces.Current;
            if (!await Task.Run(() => LibraryFolders.IsListed(Locations.Load(places.LocationsFile), library.Place)))
            {
                Notify($"{library.Name} is in Retrocore's own folder, which is always listed.", "info");
                return;
            }

            if (await Dialog.Ask(
                _overlay,
                $"Remove {library.Name} from the list of libraries?\n\nIts files stay in {library.Place}, and you can add it again.",
                ["Remove from List"]) is null)
            {
                return;
            }

            await Task.Run(() => LibraryFolders.Remove(places, library.Place));
            removed = true;
        });

        if (!removed) { return; }
        LibrariesListed();
        string? shown = _left.Location switch
        {
            TitlesLocation titles => titles.Root,
            LocalLocation local => local.Folder,
            { } location => location.Shown?.Root,
            null => null
        };

        // What waits for review can be of this library alone.
        if (_left.Location is ReviewLocation
            || (shown is not null && (LibraryFile.PathComparer.Equals(shown, library.Root) || MediaLibrary.Inside(library.Root, shown) is not null)))
        {
            ShowTitles();
        }

        await ShowLibraries();
    }

    // Has every window look at the list of libraries again.
    private void LibrariesListed()
    {
        LibraryAdded?.Invoke();
        FindPlaces();
    }

    /// <summary>
    ///  Takes the active pane's selected titles out of their library. Their images' files stay, in no title.
    /// </summary>
    /// <returns>When it is done.</returns>
    internal Task RemoveTitles() => InTurn(async () =>
    {
        if (_overlay.Children.Count != 0 || Movable(_active) is not { } entries || IsWorking()) { return; }
        MediaLibrary library = entries[0].Library;
        if (entries[0].Keys != LibraryTitles.TitleKeys || entries.Any(entry => entry.Library.Root != library.Root))
        {
            Notify("Select titles of one library to remove them.", "info");
            return;
        }

        HashSet<string> ids = [.. entries.Select(entry => LibraryTitles.Text(entry.Entry, "id")).OfType<string>()];
        if (await Arrange(library, () => new LibraryArranger(library).Change(file =>
            file.Titles.RemoveAll(title => LibraryTitles.Text(title, "id") is { } id && ids.Contains(id)))) is { } change)
        {
            string what = entries.Count == 1 ? entries[0].Name : $"{entries.Count:N0} titles";
            Did(new([], library, change), $"Removed {what} from {library.Name}. The images are still in its folder.");
        }
    });

    // Keeps a change as the last one to take back, and says what it was with a button that does.
    private void Did(LibraryStep step, string? message, string icon = "info")
    {
        _detailsDone.Push(step);
        _detailsUndone.Clear();
        if (message is null) { return; }
        Notification.Show(_notifications, message, icon, [("Undo", Undo)], brief: true);

        void Undo()
        {
            // The button is for what its message says, which another change can have been made after.
            if (_detailsDone.TryPeek(out LibraryStep? last) && ReferenceEquals(last, step))
            {
                _ = UndoDetails(redo: false);
                return;
            }

            if (!_detailsDone.Contains(step))
            {
                Notify("That was taken back already.", "info");
                return;
            }

            Notify("Something was changed after that. Ctrl+Z takes back the last change first.", "info");
        }
    }

    // A library's own details as its file has them now. They are of no entry, though the library has an id.
    private static LibraryDetail[] Of(MediaLibrary library)
    {
        JsonObject details = new LibraryEditor(library).Read().Details;
        return [.. LibraryEditor.LibraryKeys.Select(key => LibraryEditor.DetailOf(details, id: null, key))];
    }
}
