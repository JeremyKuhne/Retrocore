// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Floppy;

/// <summary>
///  One flux capture of a track in an A2R image.
/// </summary>
/// <param name="Location">
///  Where the head was: a quarter track for a drive stepped in quarter tracks (<see cref="A2rImage.QuarterTracks"/>),
///  and otherwise the track times two plus the side.
/// </param>
/// <param name="Type">The kind of capture.</param>
/// <param name="TickPicoseconds">The length of a tick in picoseconds.</param>
/// <param name="Intervals">The ticks from each flux transition to the next, the first from the capture's start.</param>
/// <param name="RevolutionTicks">
///  The ticks a revolution takes, as the image gives it: version 2's estimated loop point or a solved track's length;
///  null when only index times give it.
/// </param>
public sealed record A2rCapture(int Location, A2rCaptureType Type, long TickPicoseconds, int[] Intervals, long? RevolutionTicks)
{
    /// <summary>
    ///  Gets the times of the index pulses after the capture's start, in ticks; empty in version 2.
    /// </summary>
    public uint[] IndexTicks { get; init; } = [];
}