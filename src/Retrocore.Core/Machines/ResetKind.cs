// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines;

/// <summary>
///  The ways a machine can be reset; as flags, the ones a machine supports.
/// </summary>
[Flags]
public enum ResetKind
{
    /// <summary>
    ///  None.
    /// </summary>
    None = 0,

    /// <summary>
    ///  Power on, or off and on again: the devices start over as when the machine is switched on.
    /// </summary>
    PowerOn = 1,

    /// <summary>
    ///  The machine's reset key or button, such as the Apple II's CONTROL-RESET, the BBC Micro's BREAK or the Model I's
    ///  reset button, which is a non-maskable interrupt.
    /// </summary>
    Warm = 2,

    /// <summary>
    ///  A second reset a machine has, such as the BBC Micro's SHIFT-BREAK, which boots a disk, or CONTROL-RESET in the
    ///  Apple III's Apple II emulation, which is a non-maskable interrupt.
    /// </summary>
    Alternate = 4
}
