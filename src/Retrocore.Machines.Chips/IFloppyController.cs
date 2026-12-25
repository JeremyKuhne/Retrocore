// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media.Floppy;

namespace Retrocore.Machines.Chips;

/// <summary>
///  A floppy disk controller as its drives (<see cref="FloppyDrive"/>) see it: the disks in them and what the selected
///  one does.
/// </summary>
public interface IFloppyController
{
    /// <summary>
    ///  Gets whether any drive's motor is turning; on most boards they run together.
    /// </summary>
    bool MotorOn { get; }

    /// <summary>
    ///  Gets the selected drive, or -1 when none is.
    /// </summary>
    int SelectedDrive { get; }

    /// <summary>
    ///  Gets the side the selected drive's head reads, 0 or 1.
    /// </summary>
    int Side { get; }

    /// <summary>
    ///  Gets whether a command is running on the selected drive.
    /// </summary>
    bool IsBusy { get; }

    /// <summary>
    ///  Gets the sector the controller's command is for.
    /// </summary>
    byte Sector { get; }

    /// <summary>
    ///  Puts a disk in a drive, or empties it.
    /// </summary>
    /// <param name="drive">The drive, from 0.</param>
    /// <param name="disk">The disk, or null.</param>
    void Insert(int drive, FloppyDisk? disk);

    /// <summary>
    ///  Gets the disk in a drive.
    /// </summary>
    /// <param name="drive">The drive, from 0.</param>
    /// <returns>The disk, or null.</returns>
    FloppyDisk? Disk(int drive);

    /// <summary>
    ///  Gets the cylinder a drive's head is on.
    /// </summary>
    /// <param name="drive">The drive, from 0.</param>
    /// <returns>The cylinder.</returns>
    int Cylinder(int drive);

    /// <summary>
    ///  Gets what a drive is doing: only the selected drive does anything.
    /// </summary>
    /// <param name="drive">The drive, from 0.</param>
    /// <returns>The activity.</returns>
    DeviceActivity Activity(int drive);
}
