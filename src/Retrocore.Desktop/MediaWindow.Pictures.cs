// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

// A title's pictures, manuals and cheat sheets, which are changed in the media library.
internal sealed partial class MediaWindow
{
    /// <summary>
    ///  Gets the view of a title's pictures, while it is open.
    /// </summary>
    internal PictureView? Viewing { get; private set; }

    // Whether something is open over the window that waits for an answer. A title's pictures can be changed under one.
    private bool IsCovered => _overlay.Children.Any(child => child != Viewing);

    /// <summary>
    ///  Shows a title's pictures.
    /// </summary>
    /// <param name="entry">The title.</param>
    /// <param name="picture">The id of the picture to show first, or null.</param>
    /// <returns>When the view is closed.</returns>
    internal async Task OpenPictures(TitleEntry entry, string? picture = null)
    {
        if (_overlay.Children.Count != 0) { return; }
        PictureView view = new(entry.Library, entry.Title, picture)
        {
            Change = (said, change) => ChangeExtra(entry.Library, said, change)
        };

        if (view.Shown is null) { return; }
        TaskCompletionSource done = new();
        view.CloseAsked += async (_, _) =>
        {
            if (await MayClose(view)) { done.TrySetResult(); }
        };

        view.AddAsked += (_, _) => _ = Attach(entry with { Release = null }, onlyPictures: true);
        _overlay.Children.Add(view);
        Viewing = view;
        view.TakeFocus();
        try
        {
            await done.Task.WaitAsync(_closed.Token);
        }
        catch (OperationCanceledException)
        {
            // The window closed.
        }
        finally
        {
            _overlay.Children.Remove(view);
            Viewing = null;
            _active.FocusList();
        }
    }

    // Changes what goes with a title, which can be taken back. It gives whether that was written.
    private async Task<bool> ChangeExtra(MediaLibrary library, string? said, Action<LibraryFile> change)
    {
        bool done = false;
        await InTurn(async () =>
        {
            if (await Arrange(library, () => new LibraryArranger(library).Change(change)) is not { } changed)
            {
                // The pictures show what the library still has.
                await ShowPicturesAgain(library);
                return;
            }

            done = true;
            LibraryStep step = new([], library, changed);
            if (said is not null)
            {
                Did(step, said);
                return;
            }

            _detailsDone.Push(step);
            _detailsUndone.Clear();
        });

        return done;
    }

    // Closes the window once the notes typed for a picture are written, or are to be lost.
    private async Task CloseKeeping(PictureView view)
    {
        if (!await MayClose(view) || _closed.IsCancellationRequested) { return; }
        _overlay.Children.Remove(view);
        Viewing = null;
        Close();
    }

    // Writes the notes typed, and asks whether to lose them when they cannot be written. While something else is still
    // done to the files, the view stays open, to be closed once that is done.
    private async Task<bool> MayClose(PictureView view)
    {
        // More can be typed while it is written. When the library can be written but not read, it would never end.
        for (int tries = 0; tries < 3 && await view.Keep(); tries++)
        {
            if (!view.IsChanged) { return true; }
        }

        if (IsWorking() || _overlay.Children.LastOrDefault() != view) { return false; }
        string? answer = await Dialog.Ask(_overlay, "The notes can't be saved. Close without them?", ["Close"]);
        if (answer is null) { return false; }
        view.Forget();
        return true;
    }

    // Takes a manual or a cheat sheet out of its title.
    private Task<bool> RemoveExtra(TitleExtra extra) => ChangeExtra(
        extra.Library,
        $"Removed {extra.Name}. Its file is still in the library's folder.",
        file => ExtraEdits.Remove(file, LibraryTitles.Text(extra.Extra, "id") ?? ""));

    // Shows the pictures as the library has them now, or closes them when their title is gone.
    private async Task ShowPicturesAgain(MediaLibrary library)
    {
        if (Viewing is not { } view) { return; }
        string id = view.TitleId;
        JsonObject? title = null;
        try
        {
            title = await Task.Run(() => new LibraryEditor(library).Read().Titles.Find(each => LibraryTitles.Text(each, "id") == id));
        }
        catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
        {
            // They show as they were read last.
            Notify(exception.Message);
            title = view.Title;
        }

        if (Viewing == view) { view.Show(title ?? []); }
    }
}
