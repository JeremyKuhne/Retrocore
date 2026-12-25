// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu;

/// <summary>
///  What a processor is doing, the same on every core: running, waiting for an interrupt, or stopped until reset.
/// </summary>
/// <remarks>
///  <para>
///   A line that holds the processor for a cycle (the 6502's RDY, the Z80's and 8080's WAIT or READY, the 6800's
///   and 6809's HALT) doesn't change the status: the processor is still <see cref="Running"/>, and the core's
///   <c>IsHeld</c> says the line held it. Why a step returned is a <see cref="StepStop"/>, not a status.
///  </para>
/// </remarks>
public enum ProcessorExecutionStatus : byte
{
    /// <summary>
    ///  Running instructions, or an interrupt or reset sequence.
    /// </summary>
    Running,

    /// <summary>
    ///  Waiting for an interrupt or reset, with no instruction in progress: the 6502's WAI (65C02 and later), the
    ///  Z80's HALT, the 8080's HLT, the 6800's WAI, the 6809's SYNC and CWAI, and the 68000's STOP. An interrupt the
    ///  instruction waits for, or reset, ends it, and the 68000's STOP also a trace.
    /// </summary>
    Waiting,

    /// <summary>
    ///  Stopped until reset: the 6502's STP (65C02 and later), or an NMOS 6502's JAM (also <c>KIL</c>,
    ///  <c>HLT</c>), which the 6502 core's <c>IsJammed</c> tells apart, or the 68000 halted by a double bus fault.
    ///  The 80286's shutdown is here too, though a nonmaskable interrupt can also end it. The Z80, 8080 and 6809 never stop.
    /// </summary>
    Stopped
}
