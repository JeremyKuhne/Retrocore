// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  A disk or tape image that a drive's pane offers.
/// </summary>
/// <param name="File">The image's full path.</param>
/// <param name="Label">What it is called: its title and side, or its file's name.</param>
/// <param name="Place">Where it is: its library and folder, or its folder.</param>
internal sealed record DriveOffer(string File, string Label, string Place)
{
    /// <summary>
    ///  Gets the id of its title, or null for an image in none.
    /// </summary>
    internal string? Title { get; private init; }

    /// <summary>
    ///  Gets its library's name, or null for an image in none.
    /// </summary>
    internal string? Library { get; private init; }

    /// <summary>
    ///  Gets what it is found by.
    /// </summary>
    internal string Words { get; private init; } = $"{Label}\n{Place}";

    /// <summary>
    ///  Gets whether it is only in the cloud, so inserting it downloads it.
    /// </summary>
    internal bool InCloud { get; private init; }

    /// <summary>
    ///  Gets the names of its title and release, which leave out which of the release's images it is, or null for an
    ///  image in none.
    /// </summary>
    internal string? Release { get; private init; }

    // Its path inside its library.
    private string? Inside { get; init; }

    /// <summary>
    ///  Gets a library's image as an offer.
    /// </summary>
    /// <param name="image">The image, as <see cref="MediaLibraries.Images"/> gives it.</param>
    /// <returns>The offer, or null for an image with no file.</returns>
    internal static DriveOffer? Of(JsonObject image) => InsertChoice.Item(image) is not { Value.File: { } file } item
        ? null
        : new(file, item.Label, item.Description ?? "")
        {
            Title = LibraryTitles.Text(image, "titleId"),
            Library = LibraryTitles.Text(image, "library"),
            Inside = LibraryTitles.Text(image, "path"),
            Words = $"{item.Label}\n{item.Description}\n{item.Detail}",
            InCloud = item.Icon == "cloud",
            Release = LibraryTitles.Text(image, "title") is { } title
                ? $"{title} {LibraryTitles.Text(image, "subtitle")}".Trim()
                : null
        };

    /// <summary>
    ///  Gets an image in no library as an offer.
    /// </summary>
    /// <param name="path">The image's full path.</param>
    /// <returns>The offer, or null when the file is not there.</returns>
    internal static DriveOffer? OfFile(string path) =>
        System.IO.File.Exists(path) ? new(path, Path.GetFileName(path), Path.GetDirectoryName(path) ?? "") : null;

    /// <summary>
    ///  Gets whether it is the image that a machine's file names as what a copy was made of.
    /// </summary>
    /// <param name="original">Its library and path inside it, or its full path.</param>
    /// <returns>Whether it is.</returns>
    internal bool Is(JsonObject original) => LibraryTitles.Text(original, "path") is { } path
        && (LibraryTitles.Text(original, "library") is { } library
            ? string.Equals(library, Library, StringComparison.OrdinalIgnoreCase) && IsAt(path, Inside)
            : IsAt(path, File));

    private bool IsAt(string was, string? now) => now is not null
        && (string.Equals(was, now, LaunchMedia.PathComparison) || PackedImage.WasAt(was, now, File));
}
