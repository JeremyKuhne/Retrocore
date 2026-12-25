// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80286;

/// <summary>
///  The input lines, asserted when set.
/// </summary>
[Flags]
public enum I80286Signals : byte
{
    /// <summary>
    ///  No line is asserted.
    /// </summary>
    None = 0,

    /// <summary>
    ///  INTR, a maskable interrupt request, sampled when an instruction ends.
    /// </summary>
    InterruptRequest = 1,

    /// <summary>
    ///  NMI, which requests an interrupt on its rising edge.
    /// </summary>
    NonMaskableInterrupt = 2,

    /// <summary>
    ///  READY# held high: the bus cycle in progress repeats Tc. The clock that is a Tc samples it, and the wait states
    ///  the bus asks for run out meanwhile.
    /// </summary>
    NotReady = 4,

    /// <summary>
    ///  BUSY#, as a busy 80287 holds it: <c>WAIT</c> and most <c>ESC</c> instructions wait.
    /// </summary>
    Busy = 8,

    /// <summary>
    ///  RESET, which holds the processor while it is asserted.
    /// </summary>
    Reset = 16,

    /// <summary>
    ///  HOLD, another device's request for the bus.
    /// </summary>
    Hold = 32,

    /// <summary>
    ///  ERROR#, an 80287's unmasked exception, which the next <c>WAIT</c> or <c>ESC</c> instruction takes as
    ///  interrupt 16.
    /// </summary>
    CoprocessorError = 64
}
