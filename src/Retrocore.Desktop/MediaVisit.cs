// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  A place that a tab was at, for Back or Forward to come back to.
/// </summary>
/// <param name="Location">The place.</param>
/// <param name="Filter">The words a library's list was filtered by, or none.</param>
/// <param name="Titles">Which titles it showed.</param>
/// <param name="CouldStart">The keys of the releases that could start then, or null where that was not found.</param>
internal sealed record MediaVisit(MediaLocation Location, string Filter, TitleFilter Titles, IReadOnlySet<string>? CouldStart);
