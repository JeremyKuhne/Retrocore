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
/// <param name="within">
///  The place on the one image to search, or null for the file or folder at <paramref name="place"/>.
/// </param>
internal class SearchLocation(string text, string place, bool contents, ImageLocation? within = null) : MediaLocation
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
    internal override string? SearchPath => within is null ? place : null;

    /// <summary>
    ///  Gets the place on the one image that it searches, or null when it searches a file or a folder of images.
    /// </summary>
    internal ImageLocation? Within => within;

    /// <summary>
    ///  Gets the text sought.
    /// </summary>
    protected string Text => text;

    /// <summary>
    ///  Gets the image, or the folder of images, searched.
    /// </summary>
    protected string Place => place;

    /// <inheritdoc/>
    internal override (MediaLocation Location, string Name)? Parent => within is null ? null : (within, "");

    /// <inheritdoc/>
    internal override MediaListing List(CancellationToken cancellation)
    {
        List<MediaItem> items = [];
        MediaImage? only = within?.Image.Again();
        MediaImage? image = only;
        string more = "";
        foreach (MediaMatch match in MediaSearch.Find(text, [place], contents, cancellation, only is null ? Unsaved : _ => only.Bytes))
        {
            // One image's matches come together.
            if (only is null && image?.Path != match.Image) { image = Open(match.Image); }

            // Gone, or changed, since the search read it.
            if (image is null || match.Volume > image.Volumes.Count) { continue; }
            MediaItem item = MediaItem.Of(image, match.Volume, match.File);

            // On one image, which of its volumes it is on when there are several. A drive's disk has no path.
            string where = "";
            if (only is null)
            {
                string folder = Directory.Exists(place) ? place : System.IO.Path.GetDirectoryName(place) ?? "";
                where = $"  ·  {System.IO.Path.GetRelativePath(folder, match.Image)}";
            }
            else if (image.Volumes.Count > 1)
            {
                where = $"  ·  Volume {match.Volume}";
            }

            string line = match.Line is null ? "" : $"  {match.Line.Trim()}";
            if (items.Count == Most)
            {
                more = "The first ";
                break;
            }

            items.Add(item with { Name = $"{match.File.Path}{where}{line}" });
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
