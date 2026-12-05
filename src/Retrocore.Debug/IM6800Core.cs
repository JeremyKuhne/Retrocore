// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6800;

namespace Retrocore.Debug;

/// <summary>
///  Reaches an MC6800 processor through its machine.
/// </summary>
internal interface IM6800Core
{
    /// <summary>
    ///  Gets the processor's registers.
    /// </summary>
    M6800Registers Registers { get; }

    /// <summary>
    ///  Gets the most recent bus cycle.
    /// </summary>
    ProcessorCycle LastCycle { get; }

    /// <summary>
    ///  Gets whether the processor is between instructions.
    /// </summary>
    bool IsInstructionBoundary { get; }

    /// <summary>
    ///  Gets whether the processor is entering an interrupt handler.
    /// </summary>
    bool IsTakingInterrupt { get; }

    /// <summary>
    ///  Gets whether the processor is waiting for an interrupt.
    /// </summary>
    bool IsWaiting { get; }

    /// <summary>
    ///  Gets the number of cycles elapsed.
    /// </summary>
    ulong CycleCount { get; }

    /// <summary>
    ///  Advances the processor by one cycle.
    /// </summary>
    void StepCycle();
}
