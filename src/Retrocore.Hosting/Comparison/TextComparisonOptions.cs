// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Comparison;

/// <summary>
///  How to compare two texts.
/// </summary>
internal sealed record TextComparisonOptions
{
    /// <summary>
    ///  Gets the options that nothing was chosen for.
    /// </summary>
    internal static TextComparisonOptions Default { get; } = new();

    /// <summary>
    ///  Gets whether lines differ that only have other spaces.
    /// </summary>
    internal bool CountsSpaces { get; init; } = true;

    /// <summary>
    ///  Gets whether to look for lines that moved.
    /// </summary>
    internal bool FindsMoves { get; init; } = true;

    /// <summary>
    ///  Gets how long to look for the best comparison, or <see cref="Timeout.InfiniteTimeSpan"/>. After that, what is left
    ///  is a change as a whole.
    /// </summary>
    internal TimeSpan Limit { get; init; } = TimeSpan.FromSeconds(5);
}
