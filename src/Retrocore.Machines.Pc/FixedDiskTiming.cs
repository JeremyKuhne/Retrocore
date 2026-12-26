// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  The times of IBM's 20 MB fixed disk drive, which every fixed disk here has, in a clock's cycles.
/// </summary>
/// <remarks>
///  <para>
///   From <i>Technical Reference: Options and Adapters</i>, volume 1: 3,573 rpm, and seeks of 2 ms to the next cylinder,
///   40 ms on average, taken to be a third of the cylinders, and 85 ms for its 614. Settling is given as 12 ms, more
///   than the shortest seek, so it is taken to come on top. The times between those are on straight lines, the last of
///   which goes on for drives with more cylinders. The disk's interleave is 3, a choice.
///  </para>
/// </remarks>
internal readonly struct FixedDiskTiming
{
    private const int Interleave = 3;
    private const int AverageDistance = 205;
    private const int LongestDistance = 614;

    /// <summary>
    ///  Creates the times.
    /// </summary>
    /// <param name="hertz">The clock's rate.</param>
    internal FixedDiskTiming(int hertz)
    {
        Millisecond = hertz / 1000;
        Turn = (int)(hertz * 60L / 3573);
        Sector = Turn / PcFixedDisk.SectorsPerTrack;
    }

    /// <summary>
    ///  Gets a millisecond.
    /// </summary>
    internal int Millisecond { get; }

    /// <summary>
    ///  Gets a turn of the disk.
    /// </summary>
    internal int Turn { get; }

    /// <summary>
    ///  Gets the time that a sector takes to go by.
    /// </summary>
    internal int Sector { get; }

    /// <summary>
    ///  Gets the time that the heads take to move and settle.
    /// </summary>
    /// <param name="distance">The cylinders to cross, one or more.</param>
    /// <returns>The time.</returns>
    internal int Seek(int distance) => (Millisecond * 12) + (distance <= AverageDistance
        ? Between(distance, (1, 2), (AverageDistance, 40))
        : Between(distance, (AverageDistance, 40), (LongestDistance, 85)));

    /// <summary>
    ///  Gets the time until a sector's start is under the heads.
    /// </summary>
    /// <param name="time">The clock when the heads are on the track.</param>
    /// <param name="sector">The sector, from 0.</param>
    /// <returns>The time.</returns>
    internal int Latency(ulong time, int sector)
    {
        int start = sector * Interleave % PcFixedDisk.SectorsPerTrack * Sector;
        int position = (int)(time % (uint)Turn);
        return (start - position + Turn) % Turn;
    }

    // A time on the line through two others.
    private int Between(
        int distance,
        (int Distance, int Milliseconds) first,
        (int Distance, int Milliseconds) second)
    {
        int length = (second.Milliseconds - first.Milliseconds) * Millisecond;
        return (first.Milliseconds * Millisecond)
            + (int)((long)length * (distance - first.Distance) / (second.Distance - first.Distance));
    }
}
