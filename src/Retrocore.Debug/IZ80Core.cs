// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Z80;

namespace Retrocore.Debug;

/// <summary>
///  One machine's Z80, as a <see cref="Z80Stepper{TCore}"/> reaches it: a struct that holds the machine and reads its
///  CPU by direct calls.
/// </summary>
/// <remarks>
///  <para>
///   An implementation is a readonly struct holding only a reference to the machine: the stepper holds it in a
///   readonly field.
///  </para>
/// </remarks>
internal interface IZ80Core
{
    /// <summary>
    ///  Gets the Z80's registers.
    /// </summary>
    Z80Registers Registers { get; }

    /// <summary>
    ///  Gets whether the Z80 is between instructions.
    /// </summary>
    bool IsInstructionBoundary { get; }

    /// <summary>
    ///  Gets whether the Z80 is halted, waiting for an interrupt.
    /// </summary>
    bool IsHalted { get; }

    /// <summary>
    ///  Gets whether the last cycle fetched an opcode.
    /// </summary>
    bool FetchedOpcode { get; }

    /// <summary>
    ///  Gets the Z80's status.
    /// </summary>
    ProcessorExecutionStatus Status { get; }

    /// <summary>
    ///  Gets the Z80's cycles since power-up.
    /// </summary>
    ulong CycleCount { get; }

    /// <summary>
    ///  Advances the machine by one CPU cycle.
    /// </summary>
    void StepCycle();
}
