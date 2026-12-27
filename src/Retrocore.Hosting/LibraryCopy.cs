// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  What copying or moving titles into another library did, which <see cref="LibraryCopier.TakeBack"/> takes back.
/// </summary>
/// <param name="Titles">How many titles were copied.</param>
/// <param name="Missing">How many of their images are described only, as their files were not there to copy.</param>
/// <param name="Into">What changed in the library that they were copied to.</param>
/// <param name="Copied">The files that were made in it, each a full path with its SHA-256.</param>
/// <param name="Left">
///  What was not done, and why: a title that was not copied, or a file that stays where it was.
/// </param>
internal sealed record LibraryCopy(
    int Titles,
    int Missing,
    TitlesChange Into,
    IReadOnlyList<(string File, string Sha256)> Copied,
    IReadOnlyList<(string What, string Why)> Left)
{
    /// <summary>
    ///  Gets what changed in the library that they were moved from, or null when they were copied.
    /// </summary>
    internal TitlesChange? From { get; init; }

    /// <summary>
    ///  Gets the paths of files that were made where that library said an image was which was missing.
    /// </summary>
    internal IReadOnlySet<string> Supplied { get; init; } = new HashSet<string>();

    /// <summary>
    ///  Gets the files that were deleted there, each with the other library's file that is the same.
    /// </summary>
    internal IReadOnlyList<(string File, string Copy, string Sha256)> Deleted { get; init; } = [];
}
