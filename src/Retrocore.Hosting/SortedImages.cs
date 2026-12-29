// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  Images sorted for a library, of which nothing is in it yet.
/// </summary>
/// <param name="Titles">The titles, a release each, by name.</param>
/// <param name="Already">
///  The images that a title in the library has, or that another library has, and that library's name. One is the same file, or
///  another file of the same disk, such as one in another format.
/// </param>
/// <param name="Twice">The images that are the same as another here, and that one.</param>
/// <param name="Others">
///  The files that are no image a library can take, and why where there is a reason to give.
/// </param>
internal sealed record SortedImages(
    IReadOnlyList<SortedTitle> Titles,
    IReadOnlyList<(string Image, string Library, bool IsSameFile)> Already,
    IReadOnlyList<(string Image, string Same)> Twice,
    IReadOnlyList<(string File, string? Why)> Others);
