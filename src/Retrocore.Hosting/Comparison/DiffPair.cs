// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Comparison;

/// <summary>
///  A run in a first list, and the run in a second that it is compared with: either what differs between the lists, or
///  what is the same in both.
/// </summary>
/// <param name="First">The run in the first list.</param>
/// <param name="Second">The run in the second.</param>
internal readonly record struct DiffPair(DiffRange First, DiffRange Second)
{
    /// <summary>
    ///  Gets the pair with the lists the other way round.
    /// </summary>
    internal DiffPair Swapped => new(Second, First);

    /// <summary>
    ///  Gets the smallest pair with this one and another in it.
    /// </summary>
    /// <param name="other">The other.</param>
    /// <returns>The pair.</returns>
    internal DiffPair Join(DiffPair other) => new(First.Join(other.First), Second.Join(other.Second));

    /// <summary>
    ///  Gets what both this pair and another have, in each list.
    /// </summary>
    /// <param name="other">The other.</param>
    /// <returns>The pair.</returns>
    internal DiffPair Intersect(DiffPair other) => new(First.Intersect(other.First), Second.Intersect(other.Second));

    /// <summary>
    ///  Gets whether another pair touches this one in either list.
    /// </summary>
    /// <param name="other">The other.</param>
    /// <returns>Whether it does.</returns>
    internal bool Touches(DiffPair other) => First.Touches(other.First) || Second.Touches(other.Second);

    /// <summary>
    ///  Moves it in both lists.
    /// </summary>
    /// <param name="distance">How far, or negative for back.</param>
    /// <returns>The pair there.</returns>
    internal DiffPair Shift(int distance) => new(First.Shift(distance), Second.Shift(distance));

    /// <summary>
    ///  Makes it larger in both lists.
    /// </summary>
    /// <param name="before">How many more places it has before it.</param>
    /// <param name="after">How many more after it.</param>
    /// <returns>The larger pair.</returns>
    internal DiffPair Widen(int before, int after) =>
        new(new(First.Start - before, First.End + after), new(Second.Start - before, Second.End + after));

    /// <summary>
    ///  Gets what is the same in two lists from what differs.
    /// </summary>
    /// <param name="differences">What differs, in order.</param>
    /// <param name="firstLength">How long the first list is.</param>
    /// <param name="secondLength">How long the second is.</param>
    /// <returns>What is between, before and after them, in order. Some can be empty.</returns>
    internal static List<DiffPair> Between(IReadOnlyList<DiffPair> differences, int firstLength, int secondLength)
    {
        List<DiffPair> same = [];
        (int first, int second) = (0, 0);
        foreach (DiffPair difference in differences)
        {
            same.Add(new(new(first, difference.First.Start), new(second, difference.Second.Start)));
            (first, second) = (difference.First.End, difference.Second.End);
        }

        same.Add(new(new(first, firstLength), new(second, secondLength)));
        return same;
    }
}
