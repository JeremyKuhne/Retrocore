// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.W65C816;

namespace Retrocore.Hosting;

/// <summary>
///  A machine's W65C816 and clock as the stepper reaches them through a readonly struct holding the machine.
/// </summary>
internal interface IW65C816Core
{
    /// <summary>
    ///  Gets the W65C816's current registers.
    /// </summary>
    W65C816Registers Registers { get; }

    /// <summary>
    ///  Gets the sequence running or most recently completed.
    /// </summary>
    W65C816Sequence Sequence { get; }

    /// <summary>
    ///  Gets whether a fetched instruction has clocks left, independent of debugger call history.
    /// </summary>
    bool InInstruction { get; }

    /// <summary>
    ///  Gets whether hardware interrupt entry is in progress, independent of debugger call history.
    /// </summary>
    bool IsTakingInterrupt { get; }

    /// <summary>
    ///  Gets whether the CPU is between instructions and system sequences.
    /// </summary>
    bool IsInstructionBoundary { get; }

    /// <summary>
    ///  Gets the execution status, including WAI and STP.
    /// </summary>
    ProcessorExecutionStatus Status { get; }

    /// <summary>
    ///  Gets whether the last clock began an instruction, excluding repeat fetches within a block move.
    /// </summary>
    bool StartedInstruction { get; }

    /// <summary>
    ///  Gets the CPU's last cycle, including the opcode byte of a newly started instruction.
    /// </summary>
    ProcessorCycle LastCycle { get; }

    /// <summary>
    ///  Gets the elapsed CPU clocks.
    /// </summary>
    ulong CycleCount { get; }

    /// <summary>
    ///  Advances the machine through one CPU clock.
    /// </summary>
    void StepCycle();
}
