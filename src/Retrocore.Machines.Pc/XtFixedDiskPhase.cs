// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  The phases of a command to the <see cref="XtFixedDiskAdapter"/>, as its status register shows them.
/// </summary>
internal enum XtFixedDiskPhase
{
    /// <summary>
    ///  None: the adapter waits to be selected.
    /// </summary>
    Idle,

    /// <summary>
    ///  Selected, it takes the six bytes of a command.
    /// </summary>
    Command,

    /// <summary>
    ///  It works, and wants nothing of the computer.
    /// </summary>
    Work,

    /// <summary>
    ///  It has data for the computer.
    /// </summary>
    DataIn,

    /// <summary>
    ///  It wants data from the computer.
    /// </summary>
    DataOut,

    /// <summary>
    ///  It has the command's completion byte for the computer.
    /// </summary>
    Completion
}
