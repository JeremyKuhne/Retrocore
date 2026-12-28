// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Threading;
using System.Text.Json.Nodes;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  A pane of the image explorer with no image, which lists those to choose one from: the machine's drives, those opened lately and the libraries'.
/// </summary>
/// <param name="drives">The rows of the drives with a disk or tape in them.</param>
/// <param name="recent">The paths of the images opened lately, the last first.</param>
/// <param name="again">Makes the list as it is by then, on the window's thread.</param>
/// <param name="machine">The name of the machine that has the drives.</param>
internal sealed class ImagesLocation(IReadOnlyList<MediaItem> drives, IReadOnlyList<string> recent, Func<ImagesLocation> again, string machine) : MediaLocation
{
    /// <summary>
    ///  Gets whether another list has the same drives with the same disks, and the same images opened lately.
    /// </summary>
    /// <param name="other">The other.</param>
    /// <returns>Whether it has.</returns>
    internal bool IsSame(ImagesLocation other) => Contents.SequenceEqual(other.Contents);

    private IEnumerable<string> Contents => [machine, .. drives.Select(drive => $"{drive.Name}\n{drive.Type}"), "", .. recent];

    /// <inheritdoc/>
    internal override MediaLocation Again() => Dispatcher.UIThread.Invoke(again);

    /// <inheritdoc/>
    internal override string Title => "No Image";

    /// <inheritdoc/>
    internal override string Path => "No Image";

    /// <inheritdoc/>
    internal override string Icon => "save";

    /// <inheritdoc/>
    internal override string TypeHeading => "From";

    /// <inheritdoc/>
    internal override string DetailHeading => "";

    /// <inheritdoc/>
    internal override string? ColumnsFor(double width) => width >= 420 ? "*,200,0,0" : "*,110,0,0";

    /// <inheritdoc/>
    internal override MediaListing List(CancellationToken cancellation)
    {
        HashSet<string> files = [with(DesktopMachines.PathComparer)];
        List<MediaItem> items = [.. drives];
        items.AddRange(recent
            .Where(path => File.Exists(path) && files.Add(path))
            .Select(path => Row(path, System.IO.Path.GetFileName(path), "Recent", System.IO.Path.GetDirectoryName(path) ?? "")));

        cancellation.ThrowIfCancellationRequested();
        JsonArray images = MediaLibraries.Images([])["images"] as JsonArray ?? [];
        items.AddRange(images
            .OfType<JsonObject>()
            .Select(DriveOffer.Of)
            .OfType<DriveOffer>()
            .Where(offer => files.Add(offer.File))
            .Select(offer => Row(offer.File, offer.Label, offer.Place, offer.Words)));

        return new(items, $"{items.Count:N0} images · double-click one to open it, or drop one here", []);
    }

    // It says what it is rather than being read for its preview, as a library can be in the cloud.
    private static MediaItem Row(string path, string name, string from, string words) => new(MediaItemKind.Image, name, from)
    {
        LocalPath = path,
        Words = $"{from}\n{words}",
        Describe = () => path,
        Open = () => ImageLocation.Of(MediaImage.Open(path))
    };
}
