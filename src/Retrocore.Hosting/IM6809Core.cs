// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6809;

namespace Retrocore.Hosting;

/// <summary>
///  One machine's 6809, as an <see cref="M6809Stepper{TCore}"/> reaches it: a readonly struct holding only a reference
///  to the machine, that reads the CPU by direct calls.
/// </summary>
internal interface IM6809Core
{
    /// <summary>
    ///  Gets whether it is an HD6309.
    /// </summary>
    bool IsHD6309 { get; }

    /// <summary>
    ///  Gets the 6809's registers.
    /// </summary>
    M6809Registers Registers { get; }

    /// <summary>
    ///  Gets whether the 6809 is between instructions.
    /// </summary>
    bool IsInstructionBoundary { get; }

    /// <summary>
    ///  Gets whether the 6809 waits for as long as something outside it decides: held by HALT, or in SYNC or CWAI.
    /// </summary>
    bool IsIdle { get; }

    /// <summary>
    ///  Gets whether the 6809 waits in SYNC or CWAI for an interrupt, rather than being held by HALT.
    /// </summary>
    bool IsWaiting { get; }

    /// <summary>
    ///  Gets whether the last cycle fetched an opcode.
    /// </summary>
    bool FetchedOpcode { get; }

    /// <summary>
    ///  Gets whether the 6809 is taking an interrupt, from the first cycle of its response.
    /// </summary>
    bool IsTakingInterrupt { get; }

    /// <summary>
    ///  Gets the last cycle's bus activity, read for the opcode and page byte the 6809 fetches.
    /// </summary>
    ProcessorCycle LastCycle { get; }

    /// <summary>
    ///  Gets the 6809's cycles since power-up.
    /// </summary>
    ulong CycleCount { get; }

    /// <summary>
    ///  Advances the machine by one CPU cycle.
    /// </summary>
    void StepCycle();
}
