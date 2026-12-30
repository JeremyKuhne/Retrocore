// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.S100;

/// <summary>
///  What a <see cref="NorthStarDrive"/> needs of the North Star disk controller it is cabled to, whether single
///  density (<see cref="NorthStarController"/>) or double density (<see cref="NorthStarDoubleDensityController"/>).
/// </summary>
internal interface INorthStarController
{
    /// <summary>
    ///  Gets the drive selected, whose head is against its disk, or null.
    /// </summary>
    NorthStarDrive? Selected { get; }

    /// <summary>
    ///  Gets whether the drives' motors run.
    /// </summary>
    bool MotorOn { get; }

    /// <summary>
    ///  Gets whether the card is writing to the disk.
    /// </summary>
    bool Writing { get; }

    /// <summary>
    ///  Gets the card's count of the sector under the head.
    /// </summary>
    int Sector { get; }

    /// <summary>
    ///  Gets whether software used the card during the last revolution.
    /// </summary>
    bool IsBusy { get; }

    /// <summary>
    ///  Gets whether the card reads and writes double density disks as well as single density ones.
    /// </summary>
    bool AllowsDoubleDensity { get; }

    /// <summary>
    ///  Gets the controller phrase for <see cref="Devices.DeviceInfo.Controller"/>.
    /// </summary>
    string ControllerDescription { get; }

    /// <summary>
    ///  Lets go of a disk that comes out of its drive, which keeps what was written on it.
    /// </summary>
    /// <param name="drive">The drive.</param>
    void Removed(NorthStarDrive drive);
}
