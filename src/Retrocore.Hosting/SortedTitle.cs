// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A release of a title that images were sorted into, not yet in the library.
/// </summary>
/// <param name="Name">The title's name.</param>
/// <param name="Release">The release's name, or null.</param>
/// <param name="Platform">The platform, or null when the images could be for several.</param>
/// <param name="Publisher">The publisher or null.</param>
/// <param name="Year">The year or null.</param>
/// <param name="Sources">
///  Where the name, <c>release</c>, <c>platform</c>, <c>publisher</c> and <c>year</c> are from, by those keys and
///  <c>name</c>: <c>image</c>, <c>file name</c>, <c>volume name</c>, or <c>Retrocore</c> for a platform it told from the image.
/// </param>
/// <param name="Images">Its images.</param>
/// <param name="Look">Why someone should look at it first; none when it is ready.</param>
internal sealed record SortedTitle(
    string Name,
    string? Release,
    string? Platform,
    string? Publisher,
    int? Year,
    IReadOnlyDictionary<string, string> Sources,
    IReadOnlyList<SortedImage> Images,
    IReadOnlyList<string> Look);
