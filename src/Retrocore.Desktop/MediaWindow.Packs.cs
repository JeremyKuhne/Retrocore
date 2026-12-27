// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Avalonia.Platform.Storage;
using Retrocore.Hosting;
using Retrocore.Media.Volumes;

namespace Retrocore.Desktop;

// Libraries that are .zip files.
internal sealed partial class MediaWindow
{
    /// <summary>
    ///  Gets the page that asks what a pack has in it, while it is open.
    /// </summary>
    internal MakePackView? MakingPack { get; private set; }

    /// <summary>
    ///  Asks what a pack of a library is to have in it and where it goes, and makes it.
    /// </summary>
    /// <param name="library">The library.</param>
    /// <param name="path">The pack's path, or null to ask for one.</param>
    /// <returns>A task that completes once it is made, or is not.</returns>
    internal async Task MakePack(MediaLibrary library, string? path = null)
    {
        if (_overlay.Children.Count != 0 || IsWorking()) { return; }
        LibraryEditor editor = new(library);
        PackContents? contents = null;
        await Work(async () => contents = await Task.Run(() => editor.Contents(RetrocorePlaces.Current.LocalData)));
        if (contents is null || _overlay.Children.Count != 0) { return; }
        MakePackView view = new(_overlay, library.Name, contents);
        _overlay.Children.Add(view);
        MakingPack = view;
        view.TakeFocus();
        try
        {
            while (await Asked(view) is { } choice)
            {
                if ((path ?? await AskWhere(choice)) is { } zip && await MakePack(view, editor, zip, choice))
                {
                    Notify(await Made(library, contents, zip, choice), "info");
                    return;
                }

                view.ShowChoices();
            }
        }
        catch (OperationCanceledException)
        {
            // The window closed.
        }
        finally
        {
            _overlay.Children.Remove(view);
            MakingPack = null;
            _active.FocusList();
        }
    }

    private async Task<string?> AskWhere(PackChoice choice)
    {
        IStorageFile? file = await StorageProvider.SaveFilePickerAsync(new FilePickerSaveOptions
        {
            Title = "Save Pack",
            SuggestedFileName = $"{HostFile.SafeName(choice.Version.Length == 0 ? choice.Name : $"{choice.Name} {choice.Version}")}.zip",
            FileTypeChoices = [new FilePickerFileType("Packs") { Patterns = ["*.zip"] }],
            ShowOverwritePrompt = true
        });

        return file?.TryGetLocalPath();
    }

    // Waits for the pack to be saved: null to close the view.
    private async Task<PackChoice?> Asked(MakePackView view)
    {
        TaskCompletionSource<PackChoice?> asked = new();
        view.SaveAsked += Save;
        view.CancelAsked += Cancel;
        try
        {
            return await asked.Task.WaitAsync(_closed.Token);
        }
        finally
        {
            view.SaveAsked -= Save;
            view.CancelAsked -= Cancel;
        }

        void Save(object? sender, PackChoice choice) => asked.TrySetResult(choice);

        void Cancel(object? sender, EventArgs e) => asked.TrySetResult(result: null);
    }

    // Makes a pack. Gives whether it was, with no pack written when it was stopped or could not be.
    private async Task<bool> MakePack(MakePackView view, LibraryEditor editor, string zip, PackChoice choice)
    {
        bool made = false;
        using CancellationTokenSource stop = CancellationTokenSource.CreateLinkedTokenSource(_closed.Token);
        view.CancelAsked += Stop;
        view.ShowProgress(0, 0);
        IProgress<(int Done, int Of)> progress = new Progress<(int Done, int Of)>(at =>
        {
            // One can come once the last image is packed.
            if (view.IsBusy) { view.ShowProgress(at.Done, at.Of); }
        });

        try
        {
            await Work(async () =>
            {
                try
                {
                    await Task.Run(() => editor.Pack(
                        zip,
                        choice.DetailsOnly,
                        overwrite: true,
                        RetrocorePlaces.Current.LocalData,
                        choice.Name,
                        choice.Version,
                        stop.Token,
                        (done, of) => progress.Report((done, of))));

                    made = true;
                }
                catch (Exception exception) when (exception is InvalidOperationException or ArgumentException)
                {
                    Notify(exception.Message);
                }
            });
        }
        finally
        {
            view.CancelAsked -= Stop;
        }

        return made;

        void Stop(object? sender, EventArgs e) => stop.Cancel();
    }

    // Says what was made. The library keeps the version, so that the next pack starts from it.
    private static async Task<string> Made(MediaLibrary library, PackContents contents, string zip, PackChoice choice)
    {
        string said = $"Made {Path.GetFileName(zip)}, {MakePackView.Size(new FileInfo(zip).Length)}.";
        if (choice.Version == (contents.Version ?? "") || LibraryFolders.IsReadOnly(library.Root)) { return said; }
        try
        {
            await Task.Run(() => new LibraryEditor(library).Set(
                what: null,
                new Dictionary<string, JsonNode?> { ["version"] = choice.Version.Length == 0 ? null : choice.Version },
                from: null));
        }
        catch (Exception exception) when (exception is InvalidOperationException
            or InvalidDataException
            or IOException
            or UnauthorizedAccessException)
        {
            return $"{said} {library.Name} could not keep the version: {exception.Message}";
        }

        return said;
    }

    /// <summary>
    ///  Extracts a library that is a .zip file to a folder named as the file is, which takes its place in the list.
    /// </summary>
    /// <param name="library">The library.</param>
    /// <param name="parent">The folder to put that folder in, or null to ask for one.</param>
    /// <returns>The library in the folder, or null when it was not extracted.</returns>
    internal async Task<MediaLibrary?> Extract(MediaLibrary library, string? parent = null)
    {
        if (parent is null)
        {
            IReadOnlyList<IStorageFolder> picked = await StorageProvider.OpenFolderPickerAsync(new()
            {
                Title = $"Extract {library.Name} To"
            });

            if (picked.Count == 0 || picked[0].TryGetLocalPath() is not { } path) { return null; }
            parent = path;
        }

        string folder = Path.Join(parent, Path.GetFileNameWithoutExtension(library.Zip));
        try
        {
            MediaLibrary extracted = await Task.Run(() => LibraryFolders.Extract(RetrocorePlaces.Current, library, folder));
            await ShowInstead(library, extracted);
            Notify($"{extracted.Name} is now in {extracted.Root}, where you can change it. The .zip file is still there.", "info");
            return extracted;
        }
        catch (Exception exception) when (exception is ArgumentException
            or InvalidOperationException
            or InvalidDataException
            or IOException
            or UnauthorizedAccessException)
        {
            Notify($"Could not extract {library.Name}: {exception.Message}");
            return null;
        }
    }

    /// <summary>
    ///  Uses a newer .zip file of a library in the place of the one listed, after saying what changed.
    /// </summary>
    /// <param name="library">The library.</param>
    /// <param name="zip">The other file, or null to ask for it.</param>
    /// <returns>A task that completes once it is used, or is not.</returns>
    internal async Task ReplacePack(MediaLibrary library, string? zip = null)
    {
        if (_overlay.Children.Count != 0 || IsWorking()) { return; }
        if (zip is null)
        {
            IReadOnlyList<IStorageFile> picked = await StorageProvider.OpenFilePickerAsync(new()
            {
                Title = $"Choose a Newer Version of {library.Name}",
                FileTypeFilter = [new FilePickerFileType("Packs") { Patterns = ["*.zip"] }]
            });

            if (picked.Count == 0 || picked[0].TryGetLocalPath() is not { } path) { return; }
            zip = path;
        }

        try
        {
            string question = await Task.Run(() => WhatChanges(library, zip));
            if (_overlay.Children.Count != 0 || await Dialog.Ask(_overlay, question, ["Replace"]) is null) { return; }
            MediaLibrary now = await Task.Run(() => LibraryFolders.Replace(RetrocorePlaces.Current, library, zip));
            await ShowInstead(library, now);
            Notify($"{now.Name} is now {Path.GetFileName(zip)}. The other .zip file is still there.", "info");
        }
        catch (Exception exception) when (exception is ArgumentException
            or InvalidOperationException
            or InvalidDataException
            or IOException
            or UnauthorizedAccessException)
        {
            Notify($"Could not replace {library.Name}: {exception.Message}");
        }
    }

    // Asks to replace a library, with what differs and what that does to the user's machines.
    private static string WhatChanges(MediaLibrary library, string zip)
    {
        MediaLibrary newer = LibraryFolders.NewerVersion(RetrocorePlaces.Current, library, zip);
        LibraryChanges changes = LibraryChanges.Between(library, newer, RetrocorePlaces.Current.LocalData);
        int gone = 0;
        int changed = 0;
        foreach (string file in ImagesOfMachines().Files)
        {
            if (MediaLibrary.Inside(library.Root, file) is null || ImageHashes.Of(file) is not { } sha256) { continue; }

            // A machine takes what is at the image's place, whatever it is now, and else finds it by its hash.
            string there = Path.Join(newer.Root, Path.GetRelativePath(library.Root, file));
            if (File.Exists(there))
            {
                if (ImageHashes.Of(there) != sha256) { changed++; }
            }
            else if (changes.GoneImages.Contains(sha256))
            {
                gone++;
            }
        }

        List<string> lines = [$"Replace {library.Name} with {Path.GetFileName(zip)}?", .. changes.Lines()];
        if (changed != 0)
        {
            lines.Add($"Your machines use {Count(changed)} that changed, and will use the new {(changed == 1 ? "one" : "ones")}.");
        }

        if (gone != 0)
        {
            lines.Add($"Your machines use {Count(gone)} that {(gone == 1 ? "is" : "are")} gone, and will not find {(gone == 1 ? "it" : "them")}.");
        }

        if (newer.Name != library.Name)
        {
            lines.Add($"Its name is now {newer.Name}. Your machines look for its disks in {library.Name}.");
        }

        return string.Join("\n", lines.Select(LibraryChanges.OneLine));

        static string Count(int images) => images == 1 ? "an image" : $"{images:N0} images";
    }

    /// <summary>
    ///  Looks for a library's missing images in the user's files, and copies those found into it. One that is a .zip file is
    ///  extracted to a folder first.
    /// </summary>
    /// <param name="library">The library.</param>
    /// <param name="paths">The files and folders to look in, or null to ask for folders.</param>
    /// <returns>A task that completes once they are copied, or are not.</returns>
    internal async Task FindMissing(MediaLibrary library, IReadOnlyList<string>? paths = null)
    {
        if (_overlay.Children.Count != 0 || IsWorking()) { return; }
        if (library.Zip is not null)
        {
            string question = $"Nothing is added to a .zip file. Extract {library.Name} to a folder, and add the images to that?";
            if (await Dialog.Ask(_overlay, question, ["Extract to Folder…"]) is null || await Extract(library) is not { } extracted)
            {
                return;
            }

            library = extracted;
        }

        if (paths is null)
        {
            IReadOnlyList<IStorageFolder> picked = await StorageProvider.OpenFolderPickerAsync(new()
            {
                Title = $"Look for Images of {library.Name} In",
                AllowMultiple = true
            });

            paths = [.. picked.Select(folder => folder.TryGetLocalPath()).OfType<string>()];
            if (paths.Count == 0) { return; }
        }

        if (_overlay.Children.Count != 0) { return; }
        using CancellationTokenSource stop = CancellationTokenSource.CreateLinkedTokenSource(_closed.Token);
        WorkingView view = new(_overlay, "Find Missing Images", "Reading files");
        view.StopAsked += (_, _) => stop.Cancel();
        _overlay.Children.Add(view);
        IProgress<(int Done, int Of)> progress = new Progress<(int Done, int Of)>(at => view.ShowProgress(at.Done, at.Of));
        FoundMissing? found = null;
        try
        {
            await Work(async () => found = await Task.Run(() =>
                new MissingImages(library, RetrocorePlaces.Current.LocalData).Find(paths, stop.Token, (done, of) => progress.Report((done, of)))));
        }
        catch (InvalidOperationException exception)
        {
            Notify(exception.Message);
        }
        finally
        {
            _overlay.Children.Remove(view);
            _active.FocusList();
        }

        if (found is null) { return; }
        await _left.TitlesChanged();
        await _right.TitlesChanged();
        Notify($"{(stop.IsCancellationRequested ? "Stopped. " : "")}{Said(found)}", found.Left.Count == 0 ? "info" : "warning");
    }

    // Says what looking for missing images came to, with the first file that failed.
    private static string Said(FoundMissing found)
    {
        string said = $"Found {found.Copied.Count:N0} {(found.Copied.Count == 1 ? "image" : "images")}. ";
        said += found.Missing == 0 ? "None is missing now." : $"{found.Missing:N0} {(found.Missing == 1 ? "is" : "are")} still missing.";
        if (found.Left.Count == 0) { return said; }
        said += $"\n{Path.GetFileName(found.Left[0].File)}: {found.Left[0].Why}";
        return found.Left.Count == 1 ? said : $"{said}\n…and {found.Left.Count - 1:N0} more.";
    }

    // Shows a library that took the place of a .zip file, whose tabs close, as what it was unpacked to is no library now.
    private async Task ShowInstead(MediaLibrary was, MediaLibrary now)
    {
        LibraryAdded?.Invoke();
        FindPlaces();
        await OpenAsync(() => TitlesLocation.Open(now.Root), path: null);
        foreach (MediaPane pane in (MediaPane[])[_left, _right])
        {
            pane.CloseTabs(was.Root);
        }
    }
}
