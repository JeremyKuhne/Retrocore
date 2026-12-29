// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Platform.Storage;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

// Cheat sheets, manuals and pictures that go with titles.
internal sealed partial class MediaWindow
{
    // The kinds of a picture, the most asked for first.
    private static readonly QuickPickItem<string>[] s_pictureKinds =
    [
        new() { Label = "Screenshot", Icon = "file-media", Value = "screenshot" },
        new() { Label = "Box", Icon = "file-media", Value = "box" },
        new() { Label = "Label", Description = "Of a disk or tape", Icon = "file-media", Value = "label" },
        new() { Label = "Map", Icon = "file-media", Value = "map" },
        new() { Label = "Manual", Description = "A page of it", Icon = "file-media", Value = "manual" },
    ];

    /// <summary>
    ///  Opens what goes with a title.
    /// </summary>
    /// <param name="extras">One, or several pictures to go through.</param>
    /// <returns>The view that shows it, or null for a PDF, which opens elsewhere.</returns>
    internal async Task<ExtraView?> OpenExtras(IReadOnlyList<TitleExtra> extras)
    {
        return await ExtraView.Open(this, _overlay, extras, message => Notify(message), closed: () => _active.FocusList());
    }

    /// <summary>
    ///  Adds a cheat sheet, manuals or pictures to a title or a release.
    /// </summary>
    /// <param name="entry">The title.</param>
    /// <param name="files">The files, or null to ask for them.</param>
    /// <param name="kind">The pictures' kind, or null to ask.</param>
    /// <param name="onlyPictures">Whether only pictures are asked for.</param>
    /// <returns>A task that completes once they are added, or are not.</returns>
    internal async Task Attach(TitleEntry entry, IReadOnlyList<string>? files = null, string? kind = null, bool onlyPictures = false)
    {
        if (IsCovered || IsWorking()) { return; }
        files ??= await AskExtras(onlyPictures);
        if (files.Count == 0) { return; }
        List<string> pictures = [.. files.Where(file => LibraryExtras.TypeOf(file) == ExtraType.Picture)];
        if (pictures.Count > 0 && kind is null)
        {
            string what = pictures.Count == 1 ? Path.GetFileName(pictures[0]) : $"{pictures.Count:N0} pictures";
            kind = (await QuickPick.Show(_overlay, s_pictureKinds, $"Attach {what}", "Select what is in the picture"))?.Value;
            if (kind is null) { return; }
        }

        // In turn with what else is changed in the pictures' view, which waits for it.
        await InTurn(() => Work(async () =>
        {
            try
            {
                string id = LibraryTitles.Text(entry.Release ?? entry.Title, "id") ?? "";
                LibraryExtras extras = new(entry.Library);
                await Task.Run(() =>
                {
                    List<string> others = [.. files.Except(pictures)];
                    if (others.Count > 0) { extras.Add(id, others, kind: null, name: null, origin: null, from: null); }
                    if (pictures.Count > 0) { extras.Add(id, pictures, kind, name: null, origin: null, from: null); }
                });
            }
            catch (Exception exception) when (exception is InvalidOperationException or ArgumentException)
            {
                Notify(exception.Message);
            }
        }));

        await Task.WhenAll(_left.TitlesChanged(), _right.TitlesChanged());
        await ShowPicturesAgain(entry.Library);
    }

    private async Task<IReadOnlyList<string>> AskExtras(bool onlyPictures)
    {
        IReadOnlyList<IStorageFile> picked = await StorageProvider.OpenFilePickerAsync(new FilePickerOpenOptions
        {
            Title = onlyPictures ? "Add Pictures" : "Attach to Title",
            AllowMultiple = true,
            FileTypeFilter =
            [
                new FilePickerFileType(onlyPictures ? "Pictures" : "Cheat sheets, manuals and pictures")
                {
                    Patterns = [.. onlyPictures ? (string[])[] : ["*.md", "*.pdf"], "*.png", "*.jpg", "*.jpeg", "*.gif"]
                }

            ]
        });

        return [.. picked.Select(file => file.TryGetLocalPath()).OfType<string>()];
    }
}
