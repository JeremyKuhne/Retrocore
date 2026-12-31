// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Avalonia.Controls;
using Avalonia.Platform.Storage;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  Chooses the images to compare, from the media libraries, those that are open, or a file.
/// </summary>
/// <param name="window">The window that asks.</param>
/// <param name="overlay">Where its dialogs show.</param>
/// <param name="open">Gives the images that are open.</param>
/// <param name="closed">Cancelled as the window closes.</param>
internal sealed class ComparePicker(Window window, Panel overlay, Func<IEnumerable<ComparedImage>> open, CancellationToken closed)
{
    // Of a title with more images, only how much the first differ is worked out.
    private const int MostCompared = 40;

    /// <summary>
    ///  Asks for an image to compare with one: those of its title first with how much each differs, and those open here.
    /// </summary>
    /// <param name="with">The image it is compared with.</param>
    /// <param name="now">The one it takes the place of, or the first again.</param>
    /// <param name="reading">The libraries' images.</param>
    /// <param name="at">What the list opens under, or null for the top of the window.</param>
    /// <returns>The image, or null when none was chosen.</returns>
    internal async Task<ComparedImage?> Choose(ComparedImage with, ComparedImage now, Task<IReadOnlyList<DriveOffer>> reading, Control? at)
    {
        QuickPickItem<ComparedImage> file = new()
        {
            Label = "Open Image File…", Typed = _ => "Open Image File…", Last = true
        };

        using CancellationTokenSource stop = CancellationTokenSource.CreateLinkedTokenSource(closed);
        CancellationToken stopped = stop.Token;
        QuickPickItem<ComparedImage>? picked = await QuickPick.Show(
            overlay,
            [file],
            at is null ? $"Compare {with.Name} With" : null,
            "Find in the media library",
            Items(),
            at: at);

        await stop.CancelAsync();
        return picked == file ? await OpenCompared() : picked?.Value;

        async Task<IReadOnlyList<QuickPickItem<ComparedImage>>> Items()
        {
            IReadOnlyList<DriveOffer> offers = await reading;
            List<(ComparedImage Image, TaskCompletionSource<string> Says)> asked = [];
            List<QuickPickItem<ComparedImage>> items = [];
            HashSet<string> listed = [with(DesktopMachines.PathComparer)];
            if (with.Path is { } own) { listed.Add(own); }
            DriveOffer[] near = OfTitle(offers, with) is { Length: not 0 } its ? its : OfTitle(offers, now);
            if (near.Length != 0) { items.Add(Heading(near[0].Place)); }
            items.AddRange(near.Where(offer => listed.Add(offer.File)).Select(offer => Item(Of(offer), offer.Words, !offer.InCloud)));

            QuickPickItem<ComparedImage>[] here =
            [
                .. open().Where(image => image != with && image.Path is { } path && listed.Add(path))
                    .Select(image => Item(image, words: null, compares: true))
            ];

            if (here.Length != 0) { items.AddRange([Heading("Open here"), .. here]); }
            foreach (IGrouping<string, DriveOffer> library in offers.GroupBy(offer => offer.Library ?? ""))
            {
                items.Add(Heading(library.Key));
                items.AddRange(library.Where(offer => listed.Add(offer.File)).Select(offer => Item(Of(offer), offer.Words, compares: false)));
            }

            items.Add(new() { Label = "", Separator = true, Kept = true, Last = true });
            items.Add(file);
            _ = Task.Run(() => Say(with, asked, stopped), CancellationToken.None);
            return items;

            QuickPickItem<ComparedImage> Item(ComparedImage image, string? words, bool compares)
            {
                TaskCompletionSource<string>? says = null;
                if (compares && asked.Count < MostCompared)
                {
                    says = new(TaskCreationOptions.RunContinuationsAsynchronously);
                    asked.Add((image, says));
                }

                return new()
                {
                    Label = image.Name,
                    Image = image.Path,
                    Words = words is null ? null : $"{image.Name}\n{words}",
                    Later = says?.Task,
                    Picked = image.Path is not null && image.Path == now.Path,
                    Value = image
                };
            }
        }

        static QuickPickItem<ComparedImage> Heading(string text) => new() { Label = text, Separator = true };
    }

    // Works out how much each image differs, one after another, until the list closes.
    private static void Say(
        ComparedImage with,
        IReadOnlyList<(ComparedImage Image, TaskCompletionSource<string> Says)> asked,
        CancellationToken cancellation)
    {
        ImageLocation? place = null;
        foreach ((ComparedImage image, TaskCompletionSource<string> says) in asked)
        {
            string text = "";
            if (!cancellation.IsCancellationRequested)
            {
                try
                {
                    ImageLocation first = image.Volume is { } volume && with.Volume is null ? with.Read(volume) : place ??= with.Read();
                    text = ImageComparison.Of(first, image.Read(first.Number)).Badge;
                }
                catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
                {
                    text = "can't be compared";
                }
            }

            says.SetResult(text);
        }
    }

    /// <summary>
    ///  Finds the image that differs least from one.
    /// </summary>
    /// <param name="first">The image.</param>
    /// <param name="near">Those to look at.</param>
    /// <returns>The one, or null when none can be compared.</returns>
    internal static DriveOffer? Closest(ComparedImage first, IReadOnlyList<DriveOffer> near)
    {
        (DriveOffer Offer, ImageComparison Compared)? least = null;
        ImageLocation? place = null;
        foreach (DriveOffer offer in near.Where(offer => !offer.InCloud).Take(MostCompared))
        {
            try
            {
                place ??= first.Read();
                ImageComparison compared = ImageComparison.Of(place, Of(offer).Read(place.Number));
                if (least is not { } best || compared.Distance.CompareTo(best.Compared.Distance) < 0)
                {
                    least = (offer, compared);
                }
            }
            catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
            {
                // Another may still be compared.
            }
        }

        return least?.Offer;
    }

    private async Task<ComparedImage?> OpenCompared()
    {
        IReadOnlyList<IStorageFile> files = await window.StorageProvider.OpenFilePickerAsync(new()
        {
            Title = "Open Image File"
        });

        return files is [{ } file] && file.TryGetLocalPath() is { } path ? ComparedImage.Of(Path.GetFileName(path), path) : null;
    }

    /// <summary>
    ///  Gets the libraries' images, each called by its title and release alone where it is the release's only image.
    /// </summary>
    /// <returns>The images.</returns>
    internal static IReadOnlyList<DriveOffer> Offers()
    {
        DriveOffer[] offers =
        [
            .. (MediaLibraries.Images([])["images"] as JsonArray ?? []).OfType<JsonObject>().Select(DriveOffer.Of).OfType<DriveOffer>()
        ];

        Dictionary<(string?, string?, string?), int> releases = offers.CountBy(Key).ToDictionary();
        return [.. offers.Select(offer => offer with
        {
            Label = offer.Release is { } release && releases[Key(offer)] == 1 ? release : NameOf(offer)
        })];

        static (string?, string?, string?) Key(DriveOffer offer) => (offer.Library, offer.Title, offer.Release);
    }

    /// <summary>
    ///  Gets the other images of an image's title.
    /// </summary>
    /// <param name="offers">The libraries' images.</param>
    /// <param name="image">The image.</param>
    /// <returns>Them, or none for one in no title.</returns>
    internal static DriveOffer[] OfTitle(IReadOnlyList<DriveOffer> offers, ComparedImage image) =>
        offers.FirstOrDefault(offer => IsAt(offer, image)) is not { Title: { } title } own
            ? []
            : [.. offers.Where(offer => offer != own && offer.Title == title && offer.Library == own.Library)];

    /// <summary>
    ///  Gets whether a library's image is this one.
    /// </summary>
    /// <param name="offer">The library's.</param>
    /// <param name="image">The image.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsAt(DriveOffer offer, ComparedImage image) =>
        image.Path is { } path && string.Equals(offer.File, path, LaunchMedia.PathComparison);

    /// <summary>
    ///  Makes an image to compare of a library's.
    /// </summary>
    /// <param name="offer">The library's.</param>
    /// <returns>The image.</returns>
    internal static ComparedImage Of(DriveOffer offer) => ComparedImage.Of(offer.Label, offer.File);

    // As its release is called elsewhere: Apple DOS 3.3 rather than Apple DOS: 3.3.
    private static string NameOf(DriveOffer offer) => offer.Label.Replace(": ", " ", StringComparison.Ordinal);
}
