// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  An image that an <see cref="ImageSorter"/> found, and what is known of it.
/// </summary>
/// <param name="Path">The file's full path.</param>
/// <param name="From">What to call it, as <see cref="SortedImage.From"/> has it.</param>
/// <param name="Name">What its file name says.</param>
/// <param name="Folder">The folder it is from.</param>
internal sealed record FoundImage(string Path, string From, ImageName Name, string Folder)
{
    /// <summary>
    ///  Gets the title that it is an image of.
    /// </summary>
    internal required string Title { get; init; }

    /// <summary>
    ///  Gets where the title is from, such as <c>file name</c>.
    /// </summary>
    internal required string Source { get; init; }

    /// <summary>
    ///  Gets which of the release's disks or sides it is, or null.
    /// </summary>
    internal string? Label { get; init; }

    /// <summary>
    ///  Gets the release's name, or null.
    /// </summary>
    internal string? Release { get; init; }

    /// <summary>
    ///  Gets the platform, or null when it could be for several.
    /// </summary>
    internal string? Platform { get; init; }

    /// <summary>
    ///  Gets the publisher, or null.
    /// </summary>
    internal string? Publisher { get; init; }

    /// <summary>
    ///  Gets the year, or null.
    /// </summary>
    internal int? Year { get; init; }

    /// <summary>
    ///  Gets the details that are from the image itself, by the keys of <see cref="SortedTitle.Sources"/>, and
    ///  <c>label</c>. The others are from the file's name, and a platform from Retrocore.
    /// </summary>
    internal IReadOnlySet<string> FromImage { get; init; } = new HashSet<string>();

    /// <summary>
    ///  Gets whether the label is guessed from the names of the files beside it.
    /// </summary>
    internal bool Guessed { get; init; }

    /// <summary>
    ///  Gets whether the release is a version taken out of the file's name, as other images have the rest of it.
    /// </summary>
    internal bool GuessedVersion { get; init; }

    /// <summary>
    ///  Gets the image that this one is nearly the same as, or null.
    /// </summary>
    internal NearCopy? Near { get; init; }
}
