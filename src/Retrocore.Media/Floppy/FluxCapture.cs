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
///  Reads the ticks from each flux transition to the next, the first from the capture's start. A disk's captures can take
///  hundreds of megabytes, so each is read when its track is decoded.
/// </param>
internal sealed record FluxCapture(int Cylinder, int Side, double TickNanoseconds, Func<int[]> Intervals)
{
    /// <summary>
    ///  Gets the ticks that a revolution takes, as the image gives it, or null when only the index times do.
    /// </summary>
    public double? RevolutionTicks { get; init; }

    /// <summary>
    ///  Gets the times of the index pulses after the capture's start, in ticks; empty when the image has none.
    /// </summary>
    public IReadOnlyList<double> IndexTicks { get; init; } = [];

    /// <summary>
    ///  Gets whether the capture is one revolution that loops on itself, so a field can go across its end.
    /// </summary>
    public bool IsLoop { get; init; }
}
