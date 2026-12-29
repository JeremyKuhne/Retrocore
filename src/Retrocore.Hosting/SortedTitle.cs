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
///  <c>name</c>: <c>image</c>, <c>file name</c>, <c>volume name</c>, or <c>Retrocore</c> for a platform it guessed from the image. A detail that a person gave has none.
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
    IReadOnlyList<string> Look)
{
    /// <summary>
    ///  Why to look at a title whose images' labels are not each their own.
    /// </summary>
    internal const string NotApart = "Nothing says which disk is which";

    /// <summary>
    ///  Why to look at one of several that the library would have as one.
    /// </summary>
    internal const string SameRelease = "Another here is the same release, which these would be one with";

    /// <summary>
    ///  Why to look at a title with no platform.
    /// </summary>
    internal const string NoPlatform = "It could be for several platforms";

    /// <summary>
    ///  Why to look at a title whose images are likely for several.
    /// </summary>
    internal const string MixedPlatforms = "Its disks could be for different platforms";

    /// <summary>
    ///  Why to look at a title whose files have names that differ in a last letter.
    /// </summary>
    internal const string GuessedSides = "The sides are guessed from the names";

    /// <summary>
    ///  Why to look at a title whose files have names that differ in a version.
    /// </summary>
    internal const string GuessedVersion = "The version is guessed from the name";

    /// <summary>
    ///  Why to look at a title named as its disk is.
    /// </summary>
    internal const string VolumeName = "The title is the volume's name";

    /// <summary>
    ///  Why to look at a title named as its file is.
    /// </summary>
    internal const string FileName = "The title is only the file's name";

    /// <summary>
    ///  Why to look at one of several titles of a name.
    /// </summary>
    internal const string SameName = "Others here have this name";

    /// <summary>
    ///  Gets why to look at a title for its images that are nearly the same as others.
    /// </summary>
    internal IEnumerable<string> NearCopies => Images
        .Where(image => image.Near is not null)
        .Select(image => image.Near?.Describe(Images.Count == 1 ? null : image.Label ?? Path.GetFileName(image.From)) ?? "");

    /// <summary>
    ///  Gives the title with other details, as a person set them.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <param name="release">The release's name, or null.</param>
    /// <param name="platform">The platform, or null.</param>
    /// <param name="publisher">The publisher, or null.</param>
    /// <param name="year">The year, or null.</param>
    /// <returns>The title, in which each detail that differs is the person's own.</returns>
    internal SortedTitle With(string name, string? release, string? platform, string? publisher, int? year)
    {
        Dictionary<string, string> sources = [with(Sources)];
        if (name != Name) { sources.Remove("name"); }
        if (release != Release) { sources.Remove("release"); }
        if (platform != Platform) { sources.Remove("platform"); }
        if (publisher != Publisher) { sources.Remove("publisher"); }
        if (year != Year) { sources.Remove("year"); }
        return this with
        {
            Name = name, Release = release, Platform = platform, Publisher = publisher, Year = year, Sources = sources
        };
    }
}
