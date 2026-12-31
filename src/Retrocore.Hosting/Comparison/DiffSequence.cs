// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Comparison;

/// <summary>
///  A list of lines or of characters to compare with another, as numbers that are the same where they are.
/// </summary>
internal abstract class DiffSequence
{
    /// <summary>
    ///  Gets the numbers.
    /// </summary>
    internal abstract ReadOnlySpan<int> Elements { get; }

    /// <summary>
    ///  Gets how many there are.
    /// </summary>
    internal int Length => Elements.Length;

    /// <summary>
    ///  Gets how good a place is for a difference to start or end.
    /// </summary>
    /// <param name="offset">The place, before the element with that number.</param>
    /// <returns>The score, more for a better one.</returns>
    internal abstract int BoundaryScore(int offset);

    /// <summary>
    ///  Gets whether two of its elements are the same in everything, also in what comparing leaves out.
    /// </summary>
    /// <param name="offset">The place of one.</param>
    /// <param name="other">The place of the other.</param>
    /// <returns>Whether they are.</returns>
    internal abstract bool IsExactly(int offset, int other);
}
