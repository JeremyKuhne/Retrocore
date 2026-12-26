// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Commodore.Serial;

/// <summary>
///  How a device on the serial bus answers ATN in hardware, by pulling DATA through a gate that its processor's ATNA
///  output controls.
/// </summary>
public enum AtnGate
{
    /// <summary>
    ///  It has no gate: its processor answers, or nothing does.
    /// </summary>
    None,

    /// <summary>
    ///  A 1540's, 1541's or 1571's exclusive-or gate: it pulls DATA while ATNA is not what ATN is.
    /// </summary>
    Differs,

    /// <summary>
    ///  A 1581's NAND gate: it pulls DATA while ATN is held and ATNA is set.
    /// </summary>
    Both
}
