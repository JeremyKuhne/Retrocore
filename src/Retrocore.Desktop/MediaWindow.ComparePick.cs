// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Avalonia.Controls;
using Avalonia.Platform.Storage;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

// Choosing the images to compare from the media libraries.
internal sealed partial class MediaWindow
{
    // Of a title with more images, only how much the first differ is worked out.
    private const int MostCompared = 40;

    /// <summary>
    ///  Compares the image in the active pane: with the one in the other pane, or else the image of its title that
    ///  differs least. Where there is none, it asks for one.
    /// </summary>
    /// <returns>When they are compared.</returns>
    internal async Task CompareShown()
    {
        if (_overlay.Children.Count != 0 || _active.Location is not ImageLocation shown) { return; }
        if (Other.Location is ImageLocation)
        {
            await ComparePanes();
            return;
        }

        IReadOnlyList<DriveOffer> offers = await Task.Run(Offers);
        ComparedImage first = ComparedImage.Of(shown);
        if (offers.FirstOrDefault(offer => IsAt(offer, first)) is { } known)
        {
            first = first with
            {
                Name = known.Label
            };
        }

        DriveOffer[] near = OfTitle(offers, first);
        DriveOffer? closest = await Task.Run(() => Closest(first, near));
        if (_active.Location != shown || _overlay.Children.Count != 0) { return; }
        ComparedImage? with = closest is not null
            ? Of(closest)
            : await Choose(first, first, Task.FromResult(offers), at: null);

        if (with is not null) { await Compare([first, with]); }
    }

    // Asks for another image in place of one that is compared.
    private async Task PickCompared(bool first, Control at)
    {
        if (_overlay.Children.Count != 0 || Comparing is not { Beside: { } beside } compare) { return; }
        IReadOnlyList<ComparedImage> images = compare.Images;
        ComparedImage against = images[0];
        ComparedImage? picked = await Choose(first ? beside : against, first ? against : beside, Task.Run(Offers), at);

        // Others can be compared by now, as the media library's window asks for that too.
        if (picked is not null && Comparing == compare && compare.Images == images)
        {
            await compare.Replace(first, picked);
        }
    }

    // Asks for an image to compare with one: those of its title first with how much each differs, and those open here.
    private async Task<ComparedImage?> Choose(ComparedImage with, ComparedImage now, Task<IReadOnlyList<DriveOffer>> reading, Control? at)
    {
        QuickPickItem<ComparedImage> file = new()
        {
            Label = "Open Image File…", Typed = _ => "Open Image File…", Last = true
        };

        using CancellationTokenSource stop = CancellationTokenSource.CreateLinkedTokenSource(_closed.Token);
        CancellationToken stopped = stop.Token;
        QuickPickItem<ComparedImage>? picked = await QuickPick.Show(
            _overlay,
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

            ComparedImage[] open =
            [
                .. (Comparing?.Images ?? []).Concat(
                    new[] { _left.Location, _right.Location }.OfType<ImageLocation>().Select(ComparedImage.Of))
            ];

            QuickPickItem<ComparedImage>[] here =
            [
                .. open.Where(image => image != with && image.Path is { } path && listed.Add(path))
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

    // The image that differs least from one, or null.
    private static DriveOffer? Closest(ComparedImage first, IReadOnlyList<DriveOffer> near)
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
        IReadOnlyList<IStorageFile> files = await StorageProvider.OpenFilePickerAsync(new()
        {
            Title = "Open Image File"
        });

        return files is [{ } file] && file.TryGetLocalPath() is { } path ? ComparedImage.Of(Path.GetFileName(path), path) : null;
    }

    // The libraries' images, each called by its title and release alone where it is the release's only image.
    private static IReadOnlyList<DriveOffer> Offers()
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

    // The other images of an image's title.
    private static DriveOffer[] OfTitle(IReadOnlyList<DriveOffer> offers, ComparedImage image) =>
        offers.FirstOrDefault(offer => IsAt(offer, image)) is not { Title: { } title } own
            ? []
            : [.. offers.Where(offer => offer != own && offer.Title == title && offer.Library == own.Library)];

    private static bool IsAt(DriveOffer offer, ComparedImage image) =>
        image.Path is { } path && string.Equals(offer.File, path, LaunchMedia.PathComparison);

    private static ComparedImage Of(DriveOffer offer) => ComparedImage.Of(offer.Label, offer.File);

    // As its release is called elsewhere: Apple DOS 3.3 rather than Apple DOS: 3.3.
    private static string NameOf(DriveOffer offer) => offer.Label.Replace(": ", " ", StringComparison.Ordinal);
}
