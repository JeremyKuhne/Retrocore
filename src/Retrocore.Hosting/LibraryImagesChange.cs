// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  What <see cref="LibraryImages"/> did to a library's images.
/// </summary>
/// <param name="Change">What changed in the library's titles.</param>
/// <param name="Images">How many images were converted, or files deleted.</param>
/// <param name="Before">The bytes that the images' files had.</param>
/// <param name="After">The bytes that the new ones have.</param>
/// <param name="Left">The files that were left as they are, each with why.</param>
internal sealed record LibraryImagesChange(
    TitlesChange Change,
    int Images,
    long Before,
    long After,
    IReadOnlyList<(string File, string Why)> Left)
{
    /// <summary>
    ///  Gets the files that were deleted, by their paths inside the library.
    /// </summary>
    internal IReadOnlyList<string> Deleted { get; init; } = [];
}
