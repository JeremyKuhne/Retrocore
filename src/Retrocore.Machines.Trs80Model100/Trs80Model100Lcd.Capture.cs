// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Trs80Model100;

public sealed partial class Trs80Model100Lcd
{
    /// <summary>
    ///  Captures the panel's state: its drivers and whether it is blank.
    /// </summary>
    /// <returns>The snapshot.</returns>
    internal Snapshot CaptureState() => new([.. _drivers.Select(driver => driver.CaptureState())], Blank);

    /// <summary>
    ///  Restores a state from <see cref="CaptureState"/>.
    /// </summary>
    /// <param name="snapshot">The snapshot.</param>
    internal void RestoreState(Snapshot snapshot)
    {
        for (int index = 0; index < _drivers.Length; index++) { _drivers[index].RestoreState(snapshot.Drivers[index]); }
        Blank = snapshot.Blank;
    }
}
