// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  What a board connects to an NEC µPD765's drive lines.
/// </summary>
public interface IUpd765Board
{
    /// <summary>
    ///  Gets the READY line while a unit is selected.
    /// </summary>
    /// <param name="unit">The unit the controller selects, 0-3.</param>
    /// <returns>Whether it is active.</returns>
    bool IsReady(int unit);

    /// <summary>
    ///  Gets the drive on the lines while a unit is selected. A board that selects the drives itself, as IBM's does,
    ///  gives the one it has selected whatever the unit.
    /// </summary>
    /// <param name="unit">The unit the controller selects, 0-3.</param>
    /// <returns>The drive, or null when none answers.</returns>
    IUpd765Drive? Drive(int unit);
}
