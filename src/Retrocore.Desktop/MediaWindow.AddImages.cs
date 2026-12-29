// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Platform.Storage;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

internal sealed partial class MediaWindow
{
    // Whether the window was to be closed as it asked about the titles that were changed.
    private bool _closeAfterAdding;

    /// <summary>
    ///  Gets the images being added to a library while they are shown, for the tour.
    /// </summary>
    internal AddImagesView? AddingImages { get; private set; }

    /// <summary>
    ///  Adds images to a library: sorts them into titles, shows those to look at, change and choose among, and copies or moves
    ///  them into the library.
    /// </summary>
    /// <param name="root">The library's folder.</param>
    /// <param name="paths">
    ///  The files, folders and archives; none for the library's own images that are in no title.
    /// </param>
    /// <returns>When the images are added or it was canceled.</returns>
    internal async Task AddImages(string root, IReadOnlyList<string> paths)
    {
        if (IsExplorer)
        {
            AddAsked?.Invoke(this, (root, paths));
            return;
        }

        if (_overlay.Children.Count != 0 || IsWorking()) { return; }
        MediaLibrary library;
        List<MediaLibrary> libraries;
        try
        {
            (library, libraries) = await Task.Run(() => (TitlesLocation.Libraries(root, [])[0], TitlesLocation.Libraries(root: null, [])));
            LibraryFolders.RefuseReadOnly(root);
        }
        catch (Exception exception) when (MediaLocation.IsReadFailure(exception) || exception is InvalidOperationException)
        {
            Notify(exception.Message);
            return;
        }

        if (_overlay.Children.Count != 0) { return; }
        using ImageSorter sorter = new(library, RetrocorePlaces.Current.LocalData);
        AddImagesView view = new(_overlay, library.Name);
        _overlay.Children.Add(view);
        AddingImages = view;
        view.TakeFocus();
        try
        {
            await Import(view, sorter, library, libraries, paths);
        }
        catch (OperationCanceledException)
        {
            // It was stopped while the images were read, or the window closed.
        }
        catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
        {
            Notify(exception.Message);
        }
        finally
        {
            _overlay.Children.Remove(view);
            AddingImages = null;
        }

        if (_closeAfterAdding)
        {
            _closeAfterAdding = false;
            Close();
            return;
        }

        _active.FocusList();
    }

    /// <summary>
    ///  Asks which images to add to a library, and adds them.
    /// </summary>
    /// <param name="root">The library's folder.</param>
    /// <returns>When they are added or it was canceled.</returns>
    internal async Task PickImages(string root)
    {
        if (_overlay.Children.Count != 0 || IsWorking()) { return; }
        string name = _libraries.Find(library => string.Equals(library.Path, root, LaunchMedia.PathComparison)).Label ?? Path.GetFileName(root);
        List<QuickPickItem<Func<Task<IReadOnlyList<string>?>>>> items =
        [
            new()
            {
                Label = "Files…", Description = "Images, or .zip files or ShrinkIt archives of them", Icon = "file", Value = PickFiles
            },
            new()
            {
                Label = "Folder…", Description = "Every image in it and in its folders", Icon = "folder", Value = PickFolder
            },
            new()
            {
                Label = "Images in No Title",
                Description = "Those in the library's folder already",
                Icon = "library",
                Value = () => Task.FromResult<IReadOnlyList<string>?>([])
            },
            .. InDrives().Select(drive => new QuickPickItem<Func<Task<IReadOnlyList<string>?>>>
            {
                Label = $"Disk in {drive.Name}",
                Description = Path.GetFileName(drive.Path),
                Icon = "device-desktop",
                Value = () => Task.FromResult<IReadOnlyList<string>?>([drive.Path])
            })
        ];

        if ((await QuickPick.Show(_overlay, items, $"Add Images to {name}", "Select where they are"))?.Value is not { } pick)
        {
            return;
        }

        if (await pick() is { } paths) { await AddImages(root, paths); }

        async Task<IReadOnlyList<string>?> PickFiles()
        {
            IReadOnlyList<IStorageFile> files = await StorageProvider.OpenFilePickerAsync(new()
            {
                Title = $"Add Images to {name}", AllowMultiple = true
            });

            return Paths(files);
        }

        async Task<IReadOnlyList<string>?> PickFolder()
        {
            IReadOnlyList<IStorageFolder> folders = await StorageProvider.OpenFolderPickerAsync(new()
            {
                Title = $"Add Images to {name}", AllowMultiple = true
            });

            return Paths(folders);
        }

        static IReadOnlyList<string>? Paths(IEnumerable<IStorageItem> items) =>
            items.Select(item => item.TryGetLocalPath()).OfType<string>().ToList() is
                {
                Count: > 0
            } paths ? paths : null;
    }

    /// <summary>
    ///  Asks which library to add images to, and adds them.
    /// </summary>
    /// <param name="paths">The files and folders.</param>
    /// <returns>When they are added or it was canceled.</returns>
    internal async Task AddToLibrary(IReadOnlyList<string> paths)
    {
        if (IsExplorer)
        {
            AddAsked?.Invoke(this, (null, paths));
            return;
        }

        // The window may have opened for this, and not have found them yet.
        if (_libraries.Count == 0) { await FindLibraries(); }
        if (_overlay.Children.Count != 0 || IsWorking()) { return; }
        if (!_libraries.Exists(library => library.Library.Zip is null))
        {
            Notify("There is no library to add to yet. Add Library... on the left makes one of a folder.", "info");
            return;
        }

        if (await PickLibrary("Add to a Library") is { } library) { await AddImages(library.Root, paths); }
    }

    // Asks which images to add to the library shown, or to one asked for.
    private async Task PickImages()
    {
        if (await TheLibrary("Add Images") is { } library) { await PickImages(library.Root); }
    }

    // Makes a pack of the library shown, or of one asked for.
    private async Task MakePack()
    {
        if (await TheLibrary("Make Pack") is { } library) { await MakePack(library); }
    }

    // The library that the active pane shows, the only one there is, or the one picked; null when there is none.
    private async Task<MediaLibrary?> TheLibrary(string title)
    {
        // The window may have just opened, and not have found them yet.
        if (_libraries.Count == 0) { await FindLibraries(); }
        if (_overlay.Children.Count != 0 || IsWorking()) { return null; }
        List<MediaLibrary> libraries = [.. _libraries.Select(library => library.Library).Where(library => library.Zip is null)];
        if (libraries.Count == 0)
        {
            Notify("There is no library in a folder yet. Add Library... on the left makes one.", "info");
            return null;
        }

        string? root = LibraryOf(_active) ?? _active.Location?.Shown?.Root;
        return libraries.Find(library => string.Equals(library.Root, root, LaunchMedia.PathComparison))
            ?? (libraries.Count == 1 ? libraries[0] : await PickLibrary(title));
    }

    private async Task<MediaLibrary?> PickLibrary(string title)
    {
        List<QuickPickItem<MediaLibrary>> items =
        [
            .. _libraries.Where(library => library.Library.Zip is null).Select(library => new QuickPickItem<MediaLibrary>
            {
                Label = library.Label, Description = library.Path, Icon = library.Icon, Value = library.Library
            })
        ];

        return (await QuickPick.Show(_overlay, items, title, "Select the library"))?.Value;
    }

    private async Task Import(
        AddImagesView view,
        ImageSorter sorter,
        MediaLibrary library,
        IReadOnlyList<MediaLibrary> libraries,
        IReadOnlyList<string> paths)
    {
        using CancellationTokenSource sorting = CancellationTokenSource.CreateLinkedTokenSource(_closed.Token);
        bool isSorting = true;
        Progress<(int Read, int Of)> progress = new(at =>
        {
            // One can come once the last image is read.
            if (isSorting) { view.ShowProgress("Reading images", at.Read, at.Of); }
        });

        view.ShowProgress("Reading images", 0, 0);
        view.CancelAsked += CancelSorting;
        ImageImport import;
        try
        {
            import = new(sorter, await Task.Run(() => sorter.Sort(paths, libraries, sorting.Token, progress)));
        }
        finally
        {
            isSorting = false;
            view.CancelAsked -= CancelSorting;
        }

        sorting.Token.ThrowIfCancellationRequested();
        view.Show(import);
        while (await Choose(view, import) is { } move)
        {
            ImportResult result = await Add(view, import, move);
            string said = Said(result, library.Name, move);
            if (result.Titles != 0) { await Added(library.Root); }
            if (result is { Failed: 0, Stopped: false })
            {
                int skipped = import.Titles.Count;
                string others = skipped == 0 ? "" : $"\n{skipped:N0} {(skipped == 1 ? "title was" : "titles were")} skipped.";
                Notify(said + others, result.Left.Count == 0 ? "info" : "warning");
                return;
            }

            // Those that were not added are still there to be changed.
            view.Show(import, said);
            if (result.Failed != 0) { view.ShowTab(AddImagesTab.Look); }
        }

        void CancelSorting(object? sender, EventArgs e) => sorting.Cancel();
    }

    // Waits for the titles to be added: true to move their files, false to copy them, null to close the view.
    private async Task<bool?> Choose(AddImagesView view, ImageImport import)
    {
        TaskCompletionSource<bool?> chosen = new();
        view.AddAsked += Add;
        view.CancelAsked += Cancel;
        try
        {
            return await chosen.Task.WaitAsync(_closed.Token);
        }
        finally
        {
            view.AddAsked -= Add;
            view.CancelAsked -= Cancel;
        }

        void Add(object? sender, bool move) => chosen.TrySetResult(move);

        async void Cancel(object? sender, EventArgs e)
        {
            // What was changed is only here.
            if (import.IsChanged && import.Titles.Count != 0)
            {
                if (_overlay.Children[^1] != view) { return; }
                if (await Dialog.Ask(_overlay, "Close without adding the other titles? What you changed is lost.", ["Close"]) is null)
                {
                    _closeAfterAdding = false;
                    return;
                }
            }

            chosen.TrySetResult(result: null);
        }
    }

    private async Task<ImportResult> Add(AddImagesView view, ImageImport import, bool move)
    {
        using CancellationTokenSource stop = CancellationTokenSource.CreateLinkedTokenSource(_closed.Token);
        view.CancelAsked += Stop;
        _working = true;
        try
        {
            view.ShowProgress(move ? "Moving titles" : "Adding titles", 0, 0);
            return await import.AddAsync(move, InUse, stop.Token, (done, of) => view.ShowProgress(move ? "Moving titles" : "Adding titles", done, of));
        }
        finally
        {
            _working = false;
            view.CancelAsked -= Stop;
        }

        void Stop(object? sender, EventArgs e) => stop.Cancel();
    }

    private static string Said(ImportResult result, string library, bool move)
    {
        List<string> said =
        [
            $"{(move ? "Moved" : "Added")} {result.Titles:N0} {(result.Titles == 1 ? "title" : "titles")} with {result.Images:N0} {(result.Images == 1 ? "image" : "images")} to {library}."
        ];

        if (result.Stopped) { said.Add("The others were not added."); }
        if (result.Failed != 0) { said.Add($"{result.Failed:N0} could not be added."); }
        foreach ((string file, string why) in result.Left.Take(3)) { said.Add($"{file} is still there. {why}"); }
        if (result.Left.Count > 3) { said.Add($"So are {result.Left.Count - 3:N0} more."); }
        return string.Join("\n", said);
    }

    // Shows the library's titles, wherever they are open and in the active pane.
    private async Task Added(string root)
    {
        foreach (MediaPane pane in (MediaPane[])[_left, _right])
        {
            await pane.TitlesChanged();
        }

        TitlesEdited?.Invoke();
        FindPlaces();

        // A list for a drive can leave them out.
        if (_active.Location is not TitlesLocation { Fit: null } titles
            || (titles.Root is { } other && !string.Equals(other, root, LaunchMedia.PathComparison)))
        {
            OpenLibrary(root);
        }
    }

    // The files not to take from under a machine, nor from under changes that are not saved.
    private HashSet<string> InUse() => new(
        InDrives().Select(drive => drive.Path)
            .Concat(_session.Host.UnsavedEjected().Select(disk => disk.Label))
            .Concat(ImageEdits.Unsaved.Select(edit => edit.Path)),
        LibraryFile.PathComparer);

    // The files in the machine's drives.
    private IEnumerable<(string Name, string Path)> InDrives() => _session.Host.DeviceStates()
        .Where(device => device.Media is { } media && Path.IsPathFullyQualified(media.Label) && File.Exists(media.Label))
        .Select(device => (device.Info.Name, device.Media?.Label ?? ""));

    // The library whose titles or folder a pane shows, or null.
    private string? LibraryOf(MediaPane pane) => pane.Location switch
    {
        TitlesLocation { Root: { } root } => root,
        LocalLocation local => _libraries.Find(library => string.Equals(library.Path, local.Folder, LaunchMedia.PathComparison)).Path,
        _ => null
    };

    // The files and folders that a pane's selected rows are, or none when one is something else.
    private static string[] LocalPaths(MediaPane pane)
    {
        string[] paths = [.. pane.Selected.Select(item => item.LocalPath).OfType<string>()];
        return paths.Length == pane.Selected.Count && pane.Location is LocalLocation ? paths : [];
    }
}
