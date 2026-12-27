// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A title to copy into another library (<see cref="LibraryCopier"/>), and what is chosen for it.
/// </summary>
/// <param name="Id">The title's id in the library that it is copied from.</param>
/// <param name="Name">Its name.</param>
/// <param name="Same">The id of the title that the other library has of it, or null when it has none.</param>
/// <param name="NewReleases">How many of its releases the other library lacks.</param>
/// <param name="Differences">The details that the two libraries give differently.</param>
internal sealed record TitleCopy(string Id, string Name, string? Same, int NewReleases, IReadOnlyList<DetailDifference> Differences)
{
    /// <summary>
    ///  Gets what is done when the other library has the title.
    /// </summary>
    internal TitleChoice Choice { get; init; }

    /// <summary>
    ///  Gets whether the details that differ become those of the title copied, not stay as the other library has them.
    /// </summary>
    internal bool TakeDetails { get; init; }

    /// <summary>
    ///  Gets whether it is copied at all.
    /// </summary>
    internal bool IsCopied => Same is null || Choice != TitleChoice.Leave;
}
