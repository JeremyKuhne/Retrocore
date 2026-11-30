// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  The 6526 CIA's revisions, which differ in when an interrupt reaches the IRQ pin.
/// </summary>
public enum Cia6526Revision
{
    /// <summary>
    ///  The original 6526, the 64's first CIA: its IRQ pin falls one cycle after the interrupt's flag is set, and a
    ///  read of the interrupt control register in the cycle timer B underflows loses timer B's flag.
    /// </summary>
    Mos6526,

    /// <summary>
    ///  The 6526A and the 8521, as the 64C and 128 have: the IRQ pin falls in the cycle the flag is set.
    /// </summary>
    Mos8521
}
