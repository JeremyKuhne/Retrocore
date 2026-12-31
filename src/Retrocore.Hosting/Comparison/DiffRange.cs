// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Comparison;

/// <summary>
///  A run of places in a list of lines or of characters, counted from 0.
/// </summary>
/// <param name="Start">The first.</param>
/// <param name="End">The one after the last, or <paramref name="Start"/> for a run of none.</param>
internal readonly record struct DiffRange(int Start, int End)
{
    /// <summary>
    ///  Gets how many places it has.
    /// </summary>
    internal int Length => End - Start;

    /// <summary>
    ///  Gets whether it has none.
    /// </summary>
    internal bool IsEmpty => End == Start;

    /// <summary>
    ///  Gets the smallest run with this one and another in it.
    /// </summary>
    /// <param name="other">The other.</param>
    /// <returns>The run.</returns>
    internal DiffRange Join(DiffRange other) => new(Math.Min(Start, other.Start), Math.Max(End, other.End));

    /// <summary>
    ///  Gets the places that both this run and another have, or an empty run.
    /// </summary>
    /// <param name="other">The other.</param>
    /// <returns>The run.</returns>
    internal DiffRange Intersect(DiffRange other)
    {
        int start = Math.Max(Start, other.Start);
        return new(start, Math.Max(start, Math.Min(End, other.End)));
    }

    /// <summary>
    ///  Gets whether another run has any of the same places.
    /// </summary>
    /// <param name="other">The other.</param>
    /// <returns>Whether it has.</returns>
    internal bool Overlaps(DiffRange other) => Math.Max(Start, other.Start) < Math.Min(End, other.End);

    /// <summary>
    ///  Gets whether another run has any of the same places, or starts where this one ends or the other way round.
    /// </summary>
    /// <param name="other">The other.</param>
    /// <returns>Whether it does.</returns>
    internal bool Touches(DiffRange other) => Math.Max(Start, other.Start) <= Math.Min(End, other.End);

    /// <summary>
    ///  Moves it.
    /// </summary>
    /// <param name="distance">How far, or negative for back.</param>
    /// <returns>The run there.</returns>
    internal DiffRange Shift(int distance) => new(Start + distance, End + distance);
}
