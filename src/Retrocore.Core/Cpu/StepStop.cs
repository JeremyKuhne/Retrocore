// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu;

/// <summary>
///  Why a step or run returned, the same for every processor and machine.
/// </summary>
/// <remarks>
///  <para>
///   The first three name what reached the instruction boundary the step stopped at. A core or machine whose
///   <c>StepInstruction</c> runs on through an interrupt's or reset's sequence to the instruction after it (the
///   6502's and its machines') reports only <see cref="InstructionRetired"/>.
///  </para>
/// </remarks>
public enum StepStop : byte
{
    /// <summary>
    ///  An instruction finished: its opcode's last cycle ran, and the processor is at the next boundary.
    /// </summary>
    InstructionRetired,

    /// <summary>
    ///  An interrupt's response reached the boundary: the stacking and vector fetch (or the Z80's and 8080's
    ///  acknowledge and call) ran, and the handler's first instruction is next.
    /// </summary>
    InterruptEntered,

    /// <summary>
    ///  A reset sequence reached the boundary: the vector is loaded, and its first instruction is next. The
    ///  6800, 6809 and TMS 9900 report one, the Lisa machine the 68000's and the Apple IIgs the 65C816's; the 6502's
    ///  runs on to the instruction after it, and the Z80's and 8080's reset takes effect at once.
    /// </summary>
    ResetCompleted,

    /// <summary>
    ///  The processor waits for an interrupt (<see cref="ProcessorExecutionStatus.Waiting"/>) and nothing in the
    ///  inputs wakes it. The 8086 also reports it while RESET holds it.
    /// </summary>
    Waiting,

    /// <summary>
    ///  The processor is stopped until reset (<see cref="ProcessorExecutionStatus.Stopped"/>).
    /// </summary>
    Stopped,

    /// <summary>
    ///  The cycle budget ran out first: the step reached no boundary, or a run used the cycles it was asked to.
    /// </summary>
    BudgetExhausted
}
