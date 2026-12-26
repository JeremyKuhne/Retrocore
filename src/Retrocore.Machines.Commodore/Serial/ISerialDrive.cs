// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Commodore.Serial;

/// <summary>
///  A disk drive on the serial bus with its own processor, which a computer runs a microsecond at a time: the 1540
///  and 1541 (<see cref="Cbm1541"/>), the 1571 (<see cref="Cbm1571"/>) and the 1581 (<see cref="Cbm1581"/>).
/// </summary>
public interface ISerialDrive
{
    /// <summary>
    ///  Gets the drive's model, such as <c>1571</c>.
    /// </summary>
    string Model { get; }

    /// <summary>
    ///  Gets the device number.
    /// </summary>
    int Address { get; }

    /// <summary>
    ///  Gets the drive's connection to the bus.
    /// </summary>
    SerialPort Port { get; }

    /// <summary>
    ///  Gets the mechanism.
    /// </summary>
    IDiskDrive Drive { get; }

    /// <summary>
    ///  Gets whether the activity light is lit.
    /// </summary>
    bool ActivityLight { get; }

    /// <summary>
    ///  Resets the drive, as power coming on or the bus's RESET line does; the disk stays.
    /// </summary>
    void Reset();

    /// <summary>
    ///  Runs the drive one microsecond.
    /// </summary>
    void StepCycle();
}
