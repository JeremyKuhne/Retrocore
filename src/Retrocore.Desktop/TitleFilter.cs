// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  Which titles a list of them shows, beside those with the words typed.
/// </summary>
/// <param name="Platform">The platform that a release must be for, or null for any.</param>
/// <param name="Kind">The kind the title must be, such as <c>game</c>, or null for any.</param>
/// <param name="CanStart">Whether a release must be able to start, one for the platform when there is one.</param>
internal sealed record TitleFilter(string? Platform, string? Kind, bool CanStart)
{
    /// <summary>
    ///  Shows every title.
    /// </summary>
    internal static readonly TitleFilter Every = new(Platform: null, Kind: null, CanStart: false);

    /// <summary>
    ///  Gets whether a title is shown.
    /// </summary>
    /// <param name="title">The title.</param>
    /// <param name="startable">The keys of the releases that can start, or null while they are not known.</param>
    /// <returns>Whether it is; false while that depends on what is not known.</returns>
    internal bool Takes(TitleEntry title, IReadOnlySet<string>? startable) =>
        (Kind is null || Same(LibraryTitles.Text(title.Title, "kind"), Kind))
            && ((Platform is null && !CanStart) || LibraryTitles.Releases(title.Title).Any(release => TakesRelease(title, release, startable)));

    /// <summary>
    ///  Gets whether an image that is in no title is shown, which has a platform alone to choose it by.
    /// </summary>
    /// <param name="platform">Its platform, or null when that is not known.</param>
    /// <returns>Whether it is.</returns>
    internal bool TakesPlatform(string? platform) => Platform is null || Same(platform, Platform);

    private bool TakesRelease(TitleEntry title, JsonObject release, IReadOnlySet<string>? startable) =>
        (Platform is null || Same(LibraryTitles.Text(release, "platform"), Platform))
            && (!CanStart || startable?.Contains(TitleEntry.KeyOfRelease(title.Library.Root, LibraryTitles.Text(release, "id"))) == true);

    private static bool Same(string? one, string other) => string.Equals(one, other, StringComparison.OrdinalIgnoreCase);
}
