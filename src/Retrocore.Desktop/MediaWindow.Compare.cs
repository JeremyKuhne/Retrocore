// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Avalonia.Controls;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

// Comparing images: chosen in the media library, and shown over the image explorer's panes.
internal sealed partial class MediaWindow
{
    private CompareView? _compare;
    private Control? _explorerParts;

    /// <summary>
    ///  Raised by the media library with images to compare in the image explorer.
    /// </summary>
    internal event EventHandler<IReadOnlyList<ComparedImage>>? CompareAsked;

    /// <summary>
    ///  Gets the comparison shown, for the tour, or null.
    /// </summary>
    internal CompareView? Comparing => _compare is { IsVisible: true } shown ? shown : null;

    // The image explorer's panes, with the comparison that takes their place.
    private Panel WithCompare(Control parts)
    {
        _explorerParts = parts;
        CompareView compare = _compare = new(s_fixed) { IsVisible = false };
        compare.Stopped += (_, _) => StopComparing();
        compare.Failed += (_, why) => Notify(why);
        compare.PickAsked += (_, asked) => _ = PickCompared(asked.First, asked.At);
        return new Panel { Children = { parts, compare } };
    }

    /// <summary>
    ///  Compares images with the first of them, in place of the panes.
    /// </summary>
    /// <param name="images">The images, two or more.</param>
    /// <returns>When all are compared.</returns>
    internal Task Compare(IReadOnlyList<ComparedImage> images)
    {
        if (_compare is not { } compare || _explorerParts is not { } parts || images.Count < 2)
        {
            return Task.CompletedTask;
        }

        parts.IsVisible = false;
        compare.IsVisible = true;
        return compare.Show(images);
    }

    /// <summary>
    ///  Compares the images in the two panes.
    /// </summary>
    /// <returns>When they are compared.</returns>
    internal Task ComparePanes()
    {
        if (_overlay.Children.Count != 0) { return Task.CompletedTask; }
        if (_left.Location is not ImageLocation left || _right.Location is not ImageLocation right)
        {
            Notify("Images are compared between the two panes. Open one in each first.", "info");
            return Task.CompletedTask;
        }

        return Compare([ComparedImage.Of(left), ComparedImage.Of(right)]);
    }

    /// <summary>
    ///  Shows the panes again. Where they had no image, they show the two compared.
    /// </summary>
    internal void StopComparing()
    {
        if (Comparing is not { } compare || _explorerParts is not { } parts) { return; }
        (ImageLocation First, ImageLocation Second)? places = compare.Places;
        compare.IsVisible = false;
        compare.Clear();
        parts.IsVisible = true;
        if (places is { } both && _left.Location is null or ImagesLocation && _right.Location is null or ImagesLocation)
        {
            Fill(_left, both.First);
            if (!TwoPanes) { ToggleSinglePane(); }
            Fill(_right, both.Second);
            Activate(_left);
        }

        // A window opened to compare what didn't read has nothing in its panes yet.
        if (_left.Tab is null) { _left.OpenTab(Images()); }
        _active.FocusList();

        static void Fill(MediaPane pane, ImageLocation place)
        {
            if (pane.Tab is null) { pane.OpenTab(place); }
            else { pane.Go(place); }
        }
    }

    /// <summary>
    ///  Gets the images that rows stand for: the first of each title or release, or an image itself.
    /// </summary>
    /// <param name="rows">The rows.</param>
    /// <returns>The images, without the rows that have none.</returns>
    internal static List<ComparedImage> Compared(IEnumerable<MediaItem> rows)
    {
        List<ComparedImage> images = [];
        foreach (MediaItem row in rows)
        {
            if (row.Entry is { } entry)
            {
                if (entry.Images.Count == 0) { continue; }
                images.Add(ComparedImage.Of(NameOf(entry, entry.Images[0]), entry.Images[0].File));
            }
            else if (row is { Kind: MediaItemKind.Image, LocalPath: { } path })
            {
                images.Add(ComparedImage.Of(row.Name, path));
            }
        }

        return images;
    }

    // What to call an image of a title, by its release, and its disk where the release has several.
    private static string NameOf(TitleEntry entry, (JsonObject Release, JsonObject Image, string File) image)
    {
        string name = $"{entry.Name} {LibraryTitles.Text(image.Release, "name")}".Trim();
        return LibraryTitles.Images(image.Release).Count() == 1
            ? name
            : $"{name}, {LibraryTitles.Place(image.Image) ?? Path.GetFileName(image.File)}";
    }

    // Asks which image to compare one with: those of its title first, and then the rest of its library.
    private async Task CompareWith(TitleEntry entry)
    {
        if (_overlay.Children.Count != 0 || entry.Images.Count == 0) { return; }
        (JsonObject Release, JsonObject Image, string File)? chosen = entry.Images.Count == 1
            ? entry.Images[0]
            : await Pick(entry, entry.Images, $"Compare {entry.Label}", "Select the image to compare against");

        if (chosen is not { } first) { return; }
        TitleEntry whole = entry with
        {
            Release = null
        };

        await CompareWith(entry.Library, ComparedImage.Of(NameOf(entry, first), first.File), first.File, whole);
    }

    private async Task CompareWith(MediaLibrary library, ComparedImage first, string file, TitleEntry? whole)
    {
        List<QuickPickItem<ComparedImage>> items = whole is null ? [] : [.. Items(whole)];
        try
        {
            string? id = whole is null ? null : LibraryTitles.Text(whole.Title, "id");
            MediaListing titles = await Task.Run(() => new TitlesLocation(library.Root).List(_closed.Token));
            items.AddRange(titles.Items.Select(item => item.Entry).OfType<TitleEntry>()
                .Where(each => LibraryTitles.Text(each.Title, "id") != id)
                .SelectMany(Items));
        }
        catch (Exception exception) when (MediaLocation.IsReadFailure(exception) || exception is OperationCanceledException)
        {
            // Its own title's can still be chosen.
        }

        if (_overlay.Children.Count != 0) { return; }
        if (items.Count == 0)
        {
            Notify($"There is no title in {library.Name} to compare {first.Name} with.", "info");
            return;
        }

        QuickPickItem<ComparedImage>? with = await QuickPick.Show(_overlay, items, $"Compare {first.Name} With", "Select the other image");
        if (with?.Value is { } other) { CompareAsked?.Invoke(this, [first, other]); }

        IEnumerable<QuickPickItem<ComparedImage>> Items(TitleEntry title) => title.Images.Where(image => image.File != file).Select(image =>
        {
            string called = NameOf(title, image);
            return new QuickPickItem<ComparedImage>
            {
                Label = called,
                Detail = Path.GetFileName(image.File),
                Image = image.File,
                Value = ComparedImage.Of(called, image.File)
            };
        });
    }

    private async Task<(JsonObject Release, JsonObject Image, string File)?> Pick(
        TitleEntry entry,
        IReadOnlyList<(JsonObject Release, JsonObject Image, string File)> images,
        string title,
        string prompt)
    {
        List<QuickPickItem<string>> items =
        [
            .. images.Select(image => new QuickPickItem<string>
            {
                Label = NameOf(entry, image), Detail = Path.GetFileName(image.File), Image = image.File, Value = image.File
            })
        ];

        string? file = (await QuickPick.Show(_overlay, items, title, prompt))?.Value;
        return file is null ? null : images.First(image => image.File == file);
    }
}
