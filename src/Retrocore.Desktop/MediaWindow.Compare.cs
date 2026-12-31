// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

// Comparing images, which a window of its own shows.
internal sealed partial class MediaWindow
{
    /// <summary>
    ///  Raised with images to compare, two or more.
    /// </summary>
    internal event EventHandler<IReadOnlyList<ComparedImage>>? CompareAsked;

    /// <summary>
    ///  Gets the images in the panes.
    /// </summary>
    internal IEnumerable<ComparedImage> OpenImages =>
        new[] { _left.Location, _right.Location }.OfType<ImageLocation>().Select(ComparedImage.Of);

    /// <summary>
    ///  Compares the images in the two panes.
    /// </summary>
    internal void ComparePanes()
    {
        if (_overlay.Children.Count != 0) { return; }
        if (_left.Location is not ImageLocation left || _right.Location is not ImageLocation right)
        {
            Notify("Images are compared between the two panes. Open one in each first.", "info");
            return;
        }

        CompareAsked?.Invoke(this, [ComparedImage.Of(left), ComparedImage.Of(right)]);
    }

    /// <summary>
    ///  Compares the image in the active pane: with the one in the other pane, or else the image of its title that
    ///  differs least. Where there is none, it asks for one.
    /// </summary>
    /// <returns>When there is one to compare it with.</returns>
    internal async Task CompareShown()
    {
        if (_overlay.Children.Count != 0 || _active.Location is not ImageLocation shown) { return; }
        if (Other.Location is ImageLocation)
        {
            ComparePanes();
            return;
        }

        IReadOnlyList<DriveOffer> offers = await Task.Run(ComparePicker.Offers);
        ComparedImage first = ComparedImage.Of(shown);
        if (offers.FirstOrDefault(offer => ComparePicker.IsAt(offer, first)) is { } known)
        {
            first = first with
            {
                Name = known.Label
            };
        }

        DriveOffer[] near = ComparePicker.OfTitle(offers, first);
        DriveOffer? closest = await Task.Run(() => ComparePicker.Closest(first, near));
        if (_closed.IsCancellationRequested || _active.Location != shown || _overlay.Children.Count != 0) { return; }
        ComparedImage? with = closest is not null
            ? ComparePicker.Of(closest)
            : await new ComparePicker(this, _overlay, () => OpenImages, _closed.Token).Choose(first, first, Task.FromResult(offers), at: null);

        if (with is not null) { CompareAsked?.Invoke(this, [first, with]); }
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
