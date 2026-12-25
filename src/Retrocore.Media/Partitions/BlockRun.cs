// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Partitions;

/// <summary>
///  A run of a disk's 512-byte blocks.
/// </summary>
/// <param name="Start">The first block.</param>
/// <param name="Length">How many there are.</param>
public readonly record struct BlockRun(int Start, int Length)
{
    /// <summary>
    ///  Gets the block after the last.
    /// </summary>
    public int End => Start + Length;

    /// <summary>
    ///  Gets whether another run is all in this one.
    /// </summary>
    /// <param name="other">The other run.</param>
    /// <returns>Whether it is.</returns>
    public bool Contains(BlockRun other) => other.Start >= Start && other.End <= End;

    /// <summary>
    ///  Gets whether another run has a block of this one.
    /// </summary>
    /// <param name="other">The other run.</param>
    /// <returns>Whether it does.</returns>
    public bool Overlaps(BlockRun other) => other.Start < End && Start < other.End;
}
