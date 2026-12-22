// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips.Scsi;

/// <summary>
///  A device on a <see cref="ScsiBus"/>: what it drives, and what it does as the bus changes.
/// </summary>
public interface IScsiDevice
{
    /// <summary>
    ///  Gets the control signals the device makes true.
    /// </summary>
    ScsiSignals Signals { get; }

    /// <summary>
    ///  Gets the byte the device drives on the data lines, with good parity, or null where it drives none.
    /// </summary>
    byte? Data { get; }

    /// <summary>
    ///  Takes a change of the bus, which may change what the device drives.
    /// </summary>
    /// <param name="bus">The bus, as it is now.</param>
    void BusChanged(ScsiBus bus);
}
