// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Z80;

namespace Retrocore.Hosting;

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
    ///  Gets whether the Z80 waits in HALT for an interrupt.
    /// </summary>
    bool IsWaiting { get; }

    /// <summary>
    ///  Gets whether the last cycle fetched an opcode.
    /// </summary>
    bool FetchedOpcode { get; }

    /// <summary>
    ///  Gets whether the Z80 is taking an interrupt or NMI, from the first T-state of its response through the rest of
    ///  it, or in mode 0 through the acknowledge, as <c>Z80Processor.IsTakingInterrupt</c>.
    /// </summary>
    bool IsTakingInterrupt { get; }

    /// <summary>
    ///  Gets whether the last cycle ended with the machine's other processor chosen to run, as only the MSX turbo R's can,
    ///  so <see cref="Registers"/> are another's than before it.
    /// </summary>
    bool ChangedProcessor { get; }

    /// <summary>
    ///  Gets the last T-state's bus activity, read for the opcodes the Z80 fetches.
    /// </summary>
    ProcessorCycle LastCycle { get; }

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
