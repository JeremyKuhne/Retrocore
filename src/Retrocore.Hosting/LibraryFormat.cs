// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  How some of a library's images can be stored, as <see cref="LibraryImages.Formats"/> finds.
/// </summary>
/// <param name="Format">The format's name, such as <c>WOZ</c>, or null for the one that each image has.</param>
/// <param name="Extension">The extension its files have, without the dot, or null for the one that each has.</param>
/// <param name="Compress">Whether they are compressed too.</param>
/// <param name="Changes">How many of the images it changes.</param>
/// <param name="Already">How many are stored so already.</param>
/// <param name="Losses">What the format can't hold of them, with the image's name when there are several.</param>
internal sealed record LibraryFormat(
    string? Format,
    string? Extension,
    bool Compress,
    int Changes,
    int Already,
    IReadOnlyList<string> Losses)
{
    /// <summary>
    ///  Gets the extensions that the images have now, each once, without the dot.
    /// </summary>
    internal IReadOnlyList<string> From { get; init; } = [];
}
