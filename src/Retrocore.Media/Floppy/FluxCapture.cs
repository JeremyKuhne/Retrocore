// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Floppy;

/// <summary>
///  The flux that a drive read from a track, usually of several revolutions, whatever image format it comes from.
/// </summary>
/// <param name="Cylinder">The physical cylinder.</param>
/// <param name="Side">The side, 0 or 1.</param>
/// <param name="TickNanoseconds">The length of a tick in nanoseconds.</param>
/// <param name="Intervals">
///  Reads the ticks from each flux transition to the next, the first from the capture's start. An image can leave
///  them in its bytes until the track is decoded, as a disk's can take hundreds of megabytes.
/// </param>
internal sealed record FluxCapture(int Cylinder, int Side, double TickNanoseconds, Func<int[]> Intervals)
{
    /// <summary>
    ///  Gets where the head was, in quarters of the 48 to an inch of a 40-track drive, when the image has places between the whole
    ///  tracks; null otherwise.
    /// </summary>
    public int? QuarterTrack { get; init; }

    /// <summary>
    ///  Gets the ticks that a revolution takes, as the image gives it, or null when it does not.
    /// </summary>
    public double? RevolutionTicks { get; init; }

    /// <summary>
    ///  Gets the times of the index pulses from the capture's start, in ticks; empty when the image does not say.
    ///  One at 0 is a capture that starts at the index.
    /// </summary>
    public IReadOnlyList<double> IndexTicks { get; init; } = [];

    /// <summary>
    ///  Gets whether the capture is one revolution that loops on itself, so a field can go across its end. The time
    ///  from the last transition to the end of <see cref="RevolutionTicks"/> comes before the first interval's.
    /// </summary>
    public bool IsLoop { get; init; }
}
