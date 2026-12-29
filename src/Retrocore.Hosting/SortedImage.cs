// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  An image to add to a library.
/// </summary>
/// <param name="Path">The file's full path; for one in an archive, the copy taken out of it.</param>
/// <param name="From">What to call it: the path given, or the archive's and its name there.</param>
/// <param name="Label">Which of the release's disks or sides it is, or null.</param>
internal sealed record SortedImage(string Path, string From, string? Label)
{
    /// <summary>
    ///  Gets where the label is from: <c>image</c> or <c>file name</c>, or null for a person's own.
    /// </summary>
    internal string? LabelFrom { get; init; } = "file name";

    /// <summary>
    ///  Gets the image that this one is nearly the same as, or null.
    /// </summary>
    internal NearCopy? Near { get; init; }
}
