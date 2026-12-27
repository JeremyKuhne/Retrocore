// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  A search's results in the image explorer: the files found on images, by name or by what they hold.
/// </summary>
/// <param name="text">The text sought.</param>
/// <param name="place">The image, or the folder of images, searched.</param>
/// <param name="contents">Whether files' contents were searched too.</param>
internal sealed class SearchLocation(string text, string place, bool contents) : MediaLocation
{
    // More than anyone reads; a search that finds so many needs more text.
    private const int Most = 5000;

    /// <inheritdoc/>
    internal override string Title => $"Search: {text}";

    /// <inheritdoc/>
    internal override string Path => $"{(contents ? "Names and contents" : "Names")} with \"{text}\" in {place}";

    /// <inheritdoc/>
    internal override string Icon => "search";

    /// <inheritdoc/>
    internal override string DetailHeading => "Address";

    /// <inheritdoc/>
    internal override string? SearchPath => place;

    /// <inheritdoc/>
    internal override MediaListing List(CancellationToken cancellation)
    {
        List<MediaItem> items = [];
        MediaImage? image = null;
        string more = "";
        foreach (MediaMatch match in MediaSearch.Find(text, [place], contents, cancellation, Unsaved))
        {
            // One image's matches come together.
            if (image?.Path != match.Image) { image = Open(match.Image); }

            // Gone, or changed, since the search read it.
            if (image is null || match.Volume > image.Volumes.Count) { continue; }
            MediaItem item = MediaItem.Of(image, match.Volume, match.File);
            string where = System.IO.Path.GetRelativePath(Directory.Exists(place) ? place : System.IO.Path.GetDirectoryName(place) ?? "", match.Image);
            string line = match.Line is null ? "" : $"  {match.Line.Trim()}";
            if (items.Count == Most)
            {
                more = "The first ";
                break;
            }

            items.Add(item with { Name = $"{match.File.Path}  ·  {where}{line}" });
        }

        return new(items, $"{more}{Count(items)} found", []);
    }

    // An image as the window has changed it, which is how it opens.
    private static byte[]? Unsaved(string path)
    {
        ImageEdit? edit = ImageEdits.Find(path);
        return edit?.IsChanged == true ? edit.Bytes : null;
    }

    private static MediaImage? Open(string path)
    {
        try
        {
            return MediaImage.Open(path);
        }
        catch (Exception exception) when (IsReadFailure(exception))
        {
            return null;
        }
    }
}
