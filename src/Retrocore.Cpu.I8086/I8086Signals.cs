// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I8086;

/// <summary>
///  The input lines, asserted when set.
/// </summary>
[Flags]
public enum I8086Signals : byte
{
    /// <summary>
    ///  No line is asserted.
    /// </summary>
    None = 0,

    /// <summary>
    ///  INTR, a maskable interrupt request, sampled in the last clock of each instruction. The V30 can choose the
    ///  interrupt up to three clocks earlier.
    /// </summary>
    InterruptRequest = 1,

    /// <summary>
    ///  NMI, which requests an interrupt on its rising edge.
    /// </summary>
    NonMaskableInterrupt = 2,

    /// <summary>
    ///  READY held low: the bus cycle in progress waits in Tw. The clock that is T3 or Tw samples it, and the first of
    ///  them that finds READY high moves the data. The wait states the bus then asks for run out even while it is low.
    /// </summary>
    NotReady = 4,

    /// <summary>
    ///  TEST# held high, as a busy 8087 holds it: <c>WAIT</c> waits.
    /// </summary>
    Busy = 8,

    /// <summary>
    ///  RESET, which holds the processor while it is asserted.
    /// </summary>
    Reset = 16,

    /// <summary>
    ///  HOLD, a request for the bus from another master, which the processor grants between bus cycles.
    /// </summary>
    Hold = 32
}
