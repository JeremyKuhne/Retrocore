// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Altair;

/// <summary>
///  A drive on one of MITS's floppy controllers, an 8-inch Pertec FD-400 on the 88-DCDD or a 5.25-inch one on the 88-MDS:
///  the track its head is on, and the disk in it.
/// </summary>
/// <remarks>
///  <para>
///   The controller keeps the step, settle and head load times (<see cref="AltairFloppyController"/>). The drive's track 0
///   line reaches the status straight from its sensor, some time after a step: on the 88-DCDD, the head is taken to
///   arrive, and the line to change, when the controller's first hold-off after a step ends.
///  </para>
/// </remarks>
public sealed partial class AltairDiskDrive
{
    private readonly AltairFloppyController _controller;
    private ulong _arrivesAt;
    private bool _trackZeroBefore;

    /// <summary>
    ///  Builds a drive.
    /// </summary>
    /// <param name="controller">The controller it is on.</param>
    /// <param name="number">Its number, from 0.</param>
    internal AltairDiskDrive(AltairFloppyController controller, int number)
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
    ///  Gets the track the head is on, from 0.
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
    ///  Steps the head a track, as far as track 0 and the disk's last.
    /// </summary>
    /// <param name="cycle">The cycle count now.</param>
    /// <param name="inward">Whether to step in, toward the higher tracks.</param>
    /// <param name="arrival">The cycles until the head arrives.</param>
    /// <returns>True when the head moved to another track.</returns>
    internal bool Step(ulong cycle, bool inward, int arrival)
    {
        _trackZeroBefore = AtTrackZero(cycle);
        _arrivesAt = cycle + (ulong)arrival;
        int track = Track;
        Track = Math.Clamp(track + (inward ? 1 : -1), 0, _controller.Layout.Tracks - 1);
        return Track != track;
    }
}
