// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8080;

namespace Retrocore.Hosting;

/// <summary>
///  One machine's 8080 or 8085, as an <see cref="I8080Stepper{TCore}"/> reaches it: a readonly struct holding only
///  references, to the machine and, where it needs it, the target, that reads the CPU by direct calls.
/// </summary>
internal interface II8080Core
{
    /// <summary>
    ///  Gets the CPU's registers.
    /// </summary>
    I8080Registers Registers { get; }

    /// <summary>
    ///  Gets whether the CPU is between instructions.
    /// </summary>
    bool IsInstructionBoundary { get; }

    /// <summary>
    ///  Gets whether the CPU waits for as long as something outside it decides: halted, or with the machine off.
    /// </summary>
    bool IsIdle { get; }

    /// <summary>
    ///  Gets whether the machine is off, so the CPU runs nothing.
    /// </summary>
    bool IsPoweredOff { get; }

    /// <summary>
    ///  Gets whether the last cycle fetched an opcode.
    /// </summary>
    bool FetchedOpcode { get; }

    /// <summary>
    ///  Gets the last state's bus activity, read for the opcodes the CPU fetches, a device's in an acknowledge among
    ///  them.
    /// </summary>
    ProcessorCycle LastCycle { get; }

    /// <summary>
    ///  Gets whether the last cycle acknowledged an interrupt.
    /// </summary>
    bool Acknowledged { get; }

    /// <summary>
    ///  Gets whether an instruction that fetched nothing but moved the stack pointer pushed an interrupt's return, as
    ///  the 8085's TRAP and RST 5.5-7.5 do.
    /// </summary>
    bool PushesWithoutFetch { get; }

    /// <summary>
    ///  Gets the CPU's cycles since power-up.
    /// </summary>
    ulong CycleCount { get; }

    /// <summary>
    ///  Advances the machine by one CPU cycle.
    /// </summary>
    void StepCycle();

    /// <summary>
    ///  Does the target's own work as an instruction the stepper follows ends, as following BASIC does.
    /// </summary>
    void Completed();

    /// <summary>
    ///  Does the target's own work after each cycle of a run that follows no calls.
    /// </summary>
    void RanCycle();
}
