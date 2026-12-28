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
        PictureView view = new(entry.Library, entry.Title, picture);
        TaskCompletionSource done = new();
        view.CloseAsked += (_, _) => done.TrySetResult();
        view.ChangeAsked += (_, asked) => _ = ChangeExtra(entry.Library, asked.Said, asked.Change);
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

    // Changes what goes with a title, which can be taken back.
    private Task ChangeExtra(MediaLibrary library, string? said, Action<LibraryFile> change) => InTurn(async () =>
    {
        if (await Arrange(library, () => new LibraryArranger(library).Change(change)) is not { } changed) { return; }
        LibraryStep step = new([], library, changed);
        if (said is not null)
        {
            Did(step, said);
            return;
        }

        _detailsDone.Push(step);
        _detailsUndone.Clear();
    });

    // Takes a manual or a cheat sheet out of its title.
    private Task RemoveExtra(TitleExtra extra) => ChangeExtra(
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
            Notify(exception.Message);
        }

        if (Viewing == view) { view.Show(title ?? []); }
    }
}
