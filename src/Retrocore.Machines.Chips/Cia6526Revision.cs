// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  The 6526 CIA's revisions, which differ in when an interrupt reaches the IRQ pin and how a read of the interrupt
///  control register clears it.
/// </summary>
public enum Cia6526Revision
{
    /// <summary>
    ///  The original 6526, the 64's first CIA: its IRQ pin falls one cycle after the interrupt's flag is set, a read
    ///  of the interrupt control register clears the flags at once and bit 7 a cycle later, and a read in the cycle
    ///  timer B underflows hides timer B's flag from the next read, though it still interrupts.
    /// </summary>
    Mos6526,

    /// <summary>
    ///  The 6526A and the 8521, as the 64C and 128 have: the IRQ pin falls in the cycle the flag is set, a cycle later
    ///  if it is set in the cycle of a read, and a read clears the interrupt control register a cycle later.
    /// </summary>
    Mos8521
}
