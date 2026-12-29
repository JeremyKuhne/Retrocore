// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  The images of every library that are in no title.
/// </summary>
internal sealed class UntitledLocation : MediaLocation
{
    /// <summary>
    ///  What the place is called.
    /// </summary>
    internal const string Name = "Not in a Title";

    /// <inheritdoc/>
    internal override string Title => Name;

    /// <inheritdoc/>
    internal override string Path => $"Libraries › {Name}";

    /// <inheritdoc/>
    internal override string Key => "not-in-a-title/";

    /// <inheritdoc/>
    internal override string Icon => "untitled";

    /// <inheritdoc/>
    internal override string TypeHeading => "Folder";

    /// <inheritdoc/>
    internal override string SizeHeading => "";

    /// <inheritdoc/>
    internal override string DetailHeading => "Platform";

    /// <inheritdoc/>
    internal override bool IsLibrary => true;

    /// <inheritdoc/>
    internal override string? ColumnsFor(double width) => width switch
    {
        >= 620 => "*,210,0,170",
        >= 420 => "*,130,0,140",
        >= 300 => "*,0,0,130",
        _ => "*,0,0,0",
    };

    /// <inheritdoc/>
    internal override MediaListing List(CancellationToken cancellation)
    {
        List<string> problems = [];
        List<MediaItem> items = [];
        foreach (MediaLibrary library in TitlesLocation.Libraries(root: null, problems))
        {
            try
            {
                bool isReadOnly = LibraryFolders.IsReadOnly(library.Root);
                foreach (JsonObject image in UntitledImages.Of(library, RetrocorePlaces.Current.LocalData, problems))
                {
                    cancellation.ThrowIfCancellationRequested();
                    if (image.String("file") is { } file)
                    {
                        items.Add(Row(new(library, image, UntitledImages.PlatformOf(image), isReadOnly), file));
                    }
                }
            }
            catch (Exception exception) when (IsReadFailure(exception))
            {
                problems.Add($"{library.Name}: {exception.Message}");
            }
        }

        return new([.. items.OrderBy(item => item.Name, StringComparer.CurrentCultureIgnoreCase)], Counted(items.Count), problems);
    }

    /// <summary>
    ///  Counts images as the line under the list does.
    /// </summary>
    /// <param name="images">How many.</param>
    /// <returns>The count, such as <c>12 images</c>.</returns>
    internal static string Counted(int images) => $"{images:N0} {(images == 1 ? "image" : "images")}";

    private static MediaItem Row(UntitledImage image, string file) => new(
        MediaItemKind.Image,
        System.IO.Path.GetFileName(file),
        image.Folder,
        long.TryParse(image.Image["length"]?.ToString(), out long length) ? length : null)
    {
        Amount = "",
        Detail = image.Platform ?? "",
        LocalPath = file,
        Untitled = image,
        Words = $"{LibrarySearch.Words(image.Image)}\n{image.Platform}\n{image.Library.Name}",
        Open = () => Of(file)
    };
}
