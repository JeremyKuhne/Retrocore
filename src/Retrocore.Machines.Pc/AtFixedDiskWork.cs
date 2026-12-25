// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  What the <see cref="AtFixedDiskAdapter"/>'s controller does until the time it waits for has come.
/// </summary>
internal enum AtFixedDiskWork
{
    /// <summary>
    ///  Nothing: it takes a command, or has data for the processor.
    /// </summary>
    None,

    /// <summary>
    ///  Its self-test, after a reset or for the Diagnose command.
    /// </summary>
    SelfTest,

    /// <summary>
    ///  A Restore or a Seek.
    /// </summary>
    Seek,

    /// <summary>
    ///  A sector's read.
    /// </summary>
    Read,

    /// <summary>
    ///  A sector's write.
    /// </summary>
    Write,

    /// <summary>
    ///  A track's format.
    /// </summary>
    Format,

    /// <summary>
    ///  A sector's check.
    /// </summary>
    Verify,

    /// <summary>
    ///  The end of a command, with its interrupt.
    /// </summary>
    Finish
}
