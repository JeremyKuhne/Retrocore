// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;

namespace Retrocore.Desktop;

// The images of the libraries that are in no title.
internal sealed partial class MediaWindow
{
    /// <summary>
    ///  Shows every library's images that are in no title in the active pane.
    /// </summary>
    internal void ShowUntitled() => _ = OpenAsync(() => new UntitledLocation(), path: null);

    // Sorts the images shown into titles, those of one library at a time, as each has its own titles.
    private async Task SortShown()
    {
        (IReadOnlyList<UntitledImage> images, bool areSome) = _left.UntitledShown;
        List<IGrouping<string, UntitledImage>> libraries = [.. images.Where(image => image.CanSort).GroupBy(image => image.Library.Root)];
        if (libraries.Count == 0 || _overlay.Children.Count != 0) { return; }
        IGrouping<string, UntitledImage>? chosen = libraries[0];
        if (libraries.Count > 1)
        {
            List<QuickPickItem<IGrouping<string, UntitledImage>>> items =
            [
                .. libraries.Select(library => new QuickPickItem<IGrouping<string, UntitledImage>>
                {
                    Label = library.First().Library.Name,
                    Description = UntitledLocation.Counted(library.Count()),
                    Icon = library.First().Library.Archive ? "archive" : "library",
                    Value = library
                })
            ];

            chosen = (await QuickPick.Show(_overlay, items, "Sort into Titles", "Select the library whose images to sort"))?.Value;
        }

        if (chosen is not null) { await Sort(chosen.Key, areSome ? [.. chosen] : []); }
    }

    // Sorts some of a library's images into titles, or all of those in no title.
    private Task Sort(string root, IReadOnlyList<UntitledImage> images) =>
        AddImages(root, [.. images.Select(image => image.Image.String("file")).OfType<string>()]);

    // What the menu of images in no title has for them.
    private void AddUntitledMenu(List<IReadOnlyList<TreeAction>> menu, IReadOnlyList<MediaItem> selected)
    {
        UntitledImage[] images = [.. selected.Select(item => item.Untitled).OfType<UntitledImage>()];
        if (images.Length == 0 || images.Length != selected.Count) { return; }
        string root = images[0].Library.Root;
        string? blocked = UntitledImage.WhyNot(images) is { } why
            ? why
            : images.All(image => LibraryFile.PathComparer.Equals(image.Library.Root, root)) ? null : "Select images of one library";

        menu.Add([new(Icon: null, "Sort into Titles…", () => _ = Sort(root, images)) { Blocked = blocked }]);
        string delete = images.Length == 1 ? "Delete File…" : "Delete Files…";
        menu.Add([new(Icon: null, delete, () => _ = DeleteUntitled(images)) { Blocked = blocked }]);
        if (selected is [{ LocalPath: { } path }])
        {
            ComparedImage image = ComparedImage.Of(selected[0].Name, path);
            menu.Add([new(Icon: null, "Compare With…", () => _ = CompareWith(images[0].Library, image, path, whole: null))]);
            menu.Add([new(Icon: null, FileManager.Open, () => _ = ShowFolder(Path.GetDirectoryName(path)))]);
        }
    }
}
