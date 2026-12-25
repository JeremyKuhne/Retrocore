// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Altair;

namespace Retrocore.Machines.Altair;

/// <summary>
///  A Pertec FD-400 8-inch drive on the 88-DCDD: the track its head is on, and the disk in it.
/// </summary>
/// <remarks>
///  <para>
///   The controller keeps the step, settle and head load times (<see cref="AltairDiskController"/>). The drive's track 0
///   line reaches the status straight from its sensor; the head is taken to arrive, and the line to change, when the
///   controller's first hold-off after a step, <see cref="AltairDiskTiming.StepCycles"/>, ends.
///  </para>
/// </remarks>
public sealed partial class AltairDiskDrive
{
    private readonly AltairDiskController _controller;
    private ulong _arrivesAt;
    private bool _trackZeroBefore;

    /// <summary>
    ///  Builds a drive.
    /// </summary>
    /// <param name="controller">The controller it is on.</param>
    /// <param name="number">Its number, 0-15.</param>
    internal AltairDiskDrive(AltairDiskController controller, int number)
    {
        _controller = controller;
        Number = number;
        Id = $"disk{number}";
    }

    /// <summary>
    ///  Gets the drive's number on the controller.
    /// </summary>
    public int Number { get; }

    /// <summary>
    ///  Gets the track the head is on, 0-76.
    /// </summary>
    public int Track { get; private set; }

    /// <summary>
    ///  Gets whether the head is loaded against the disk, which only the selected drive's can be.
    /// </summary>
    public bool HeadLoaded => _controller.Selected == this && _controller.HeadDown;

    /// <summary>
    ///  Gets track 0 as the status shows it, which follows a step only once the head has arrived.
    /// </summary>
    /// <param name="cycle">The cycle count now.</param>
    /// <returns>True when the status shows track 0.</returns>
    internal bool AtTrackZero(ulong cycle) => cycle < _arrivesAt ? _trackZeroBefore : Track == 0;

    /// <summary>
    ///  Steps the head a track, as far as track 0 and track 76.
    /// </summary>
    /// <param name="cycle">The cycle count now.</param>
    /// <param name="inward">Whether to step in, toward the higher tracks.</param>
    /// <returns>True when the head moved to another track.</returns>
    internal bool Step(ulong cycle, bool inward)
    {
        _trackZeroBefore = AtTrackZero(cycle);
        _arrivesAt = cycle + AltairDiskTiming.StepCycles;
        int track = Track;
        Track = Math.Clamp(track + (inward ? 1 : -1), 0, AltairDisk.Tracks - 1);
        return Track != track;
    }
}
