// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  What images added to a library are of (<see cref="LibraryEditor.Add"/>).
/// </summary>
/// <param name="Title">
///  The title's name, or the id of one the library has; null for what the image says of itself, or its file's name.
/// </param>
/// <param name="Kind">The title's kind, such as <c>system</c> or <c>game</c>, or null.</param>
/// <param name="Release">The release's name, or null for the title's only one, or a new one with no name.</param>
/// <param name="Platform">The release's platform, or null.</param>
/// <param name="Label">The image's label, such as <c>Disk 1</c>, or null.</param>
/// <param name="Side">The image's side, or null.</param>
/// <param name="Use">What the image is for, such as <c>startup</c> or <c>install</c>, or null.</param>
/// <param name="Origin">Where the image is from, such as a web address, or null.</param>
/// <param name="Folder">The folder in the library a copy goes in, or null for the title's own.</param>
/// <param name="From">
///  Where an agent found these details, which then wait to be reviewed, or null for a person's own.
/// </param>
internal sealed record ImageOf(
    string? Title = null,
    string? Kind = null,
    string? Release = null,
    string? Platform = null,
    string? Label = null,
    string? Side = null,
    string? Use = null,
    string? Origin = null,
    string? Folder = null,
    string? From = null)
{
    /// <summary>
    ///  Gets the publisher of a title that is made, when the image says none or <see cref="IsExact"/>, or of a release that is, when it isn't the title's.
    /// </summary>
    internal string? Publisher { get; init; }

    /// <summary>
    ///  Gets the year of a title that is made, when the image says none or <see cref="IsExact"/>, or of a release that is, when it isn't the title's.
    /// </summary>
    internal int? Year { get; init; }

    /// <summary>
    ///  Gets whether no release or platform named means a release with none, rather than any, and no publisher or year a
    ///  title with none, whatever the image says.
    /// </summary>
    internal bool IsExact { get; init; }

    /// <summary>
    ///  Gets each image's label and where it was found, in the images' order, in place of <see cref="Label"/>.
    /// </summary>
    internal IReadOnlyList<(string? Label, string? From)> Labels { get; init; } = [];

    /// <summary>
    ///  Gets where the title's and release's details were found, by their keys, for those not from <see cref="From"/>. The
    ///  release's name is <c>release</c>.
    /// </summary>
    internal IReadOnlyDictionary<string, string> Sources { get; init; } = new Dictionary<string, string>();

    /// <summary>
    ///  Gets whether a file copied into the library is named after its title and release, with the name it had as a detail; null for
    ///  the library's own way, which is so for an archive.
    /// </summary>
    internal bool? NamesFiles { get; init; }

    /// <summary>
    ///  Gets where a detail was found.
    /// </summary>
    /// <param name="key">Its key in <see cref="Sources"/>.</param>
    /// <returns>Where, or null for a person's own.</returns>
    internal string? FromOf(string key) => Sources.GetValueOrDefault(key) ?? From;
}
