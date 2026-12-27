// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;

namespace Retrocore.Desktop;

/// <summary>
///  A change made to libraries that can be taken back: of details, of what is in which title, or of which
///  library has titles.
/// </summary>
/// <param name="Details">The details changed, or none.</param>
/// <param name="Library">The library whose titles were arranged, or null.</param>
/// <param name="Titles">How they were arranged, or null.</param>
internal sealed record LibraryStep(IReadOnlyList<DetailChange> Details, MediaLibrary? Library = null, TitlesChange? Titles = null)
{
    /// <summary>
    ///  Gets the titles that were copied or moved between libraries, or null for another change.
    /// </summary>
    internal CopiedTitles? Copy { get; init; }
}
