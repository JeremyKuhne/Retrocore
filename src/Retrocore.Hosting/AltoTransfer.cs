// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  What an emulated instruction of the Alto's does to the calls in progress.
/// </summary>
internal enum AltoTransfer
{
    /// <summary>
    ///  Nothing.
    /// </summary>
    None,

    /// <summary>
    ///  Makes one.
    /// </summary>
    Call,

    /// <summary>
    ///  Jumps to an address in a register or in memory, which may return from one.
    /// </summary>
    Jump,

    /// <summary>
    ///  Is one of the 60000B-77777B group, which may run microcode of the program's own that jumps.
    /// </summary>
    Special,

    /// <summary>
    ///  Doesn't run, as an interrupt is taken in its place.
    /// </summary>
    Interrupt,

    /// <summary>
    ///  Turns interrupts on (<c>EIR</c>), and takes one that waits.
    /// </summary>
    InterruptsOn,

    /// <summary>
    ///  Goes back to what an interrupt took the place of (<c>BRI</c>).
    /// </summary>
    InterruptReturn
}
