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
    ///  INTR, a maskable interrupt request, sampled as each instruction starts.
    /// </summary>
    InterruptRequest = 1,

    /// <summary>
    ///  NMI, which requests an interrupt on its rising edge.
    /// </summary>
    NonMaskableInterrupt = 2,

    /// <summary>
    ///  READY held low: the bus cycle in progress waits in Tw. It adds to the wait states the bus asks for.
    /// </summary>
    NotReady = 4,

    /// <summary>
    ///  TEST# held high, as a busy 8087 holds it: <c>WAIT</c> waits.
    /// </summary>
    Busy = 8,

    /// <summary>
    ///  RESET, which holds the processor while it is asserted.
    /// </summary>
    Reset = 16
}
