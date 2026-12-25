// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8086;

namespace Retrocore.Hosting;

/// <summary>
///  One machine's 8086 or 8088, as an <see cref="I8086Stepper{TCore}"/> reaches it: a struct that holds the machine and
///  reads its CPU by direct calls.
/// </summary>
/// <remarks>
///  <para>
///   An implementation is a readonly struct holding only a reference to the machine: the stepper holds it in a
///   readonly field.
///  </para>
/// </remarks>
internal interface II8086Core
{
    /// <summary>
    ///  Gets the registers.
    /// </summary>
    I8086Registers Registers { get; }

    /// <summary>
    ///  Gets whether the CPU is between instructions.
    /// </summary>
    bool IsInstructionBoundary { get; }

    /// <summary>
    ///  Gets whether the next instruction is still to be fetched, after a reset or a move of the program.
    /// </summary>
    bool IsStarting { get; }

    /// <summary>
    ///  Gets whether the CPU waits in <c>HLT</c> for an interrupt.
    /// </summary>
    bool IsHalted { get; }

    /// <summary>
    ///  Gets whether the CPU is taking a hardware interrupt or a trap, from the boundary before its response.
    /// </summary>
    bool IsTakingInterrupt { get; }

    /// <summary>
    ///  Gets the CPU's clocks since power-up.
    /// </summary>
    ulong CycleCount { get; }

    /// <summary>
    ///  Advances the machine by one CPU clock.
    /// </summary>
    void StepCycle();
}
