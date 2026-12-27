// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  What a place in the media window holds, as it was read.
/// </summary>
/// <param name="Items">Its rows, in the place's own order.</param>
/// <param name="Summary">What it is and its room, for the line under the list.</param>
/// <param name="Problems">What of it did not read.</param>
internal sealed record MediaListing(IReadOnlyList<MediaItem> Items, string Summary, IReadOnlyList<string> Problems)
{
    /// <summary>
    ///  Gets what is shown over the list, or null for nothing.
    /// </summary>
    internal PlaceHeader? Header { get; init; }

    /// <summary>
    ///  Gets what finds the releases that can start, by their keys, from the folders of the user's ROM files; or null
    ///  for a place that lists no titles. It reads images and builds machines, so not on the UI thread.
    /// </summary>
    internal Func<IReadOnlyList<string>, IReadOnlySet<string>>? Startable { get; init; }
}
