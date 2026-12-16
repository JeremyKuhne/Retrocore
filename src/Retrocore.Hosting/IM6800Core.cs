// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6800;

namespace Retrocore.Hosting;

/// <summary>
///  One machine's 6800, as an <see cref="M6800Stepper{TCore}"/> reaches it: a readonly struct holding only a reference
///  to the machine, that reads the CPU by direct calls.
/// </summary>
internal interface IM6800Core
{
    /// <summary>
    ///  Gets the 6800's registers.
    /// </summary>
    M6800Registers Registers { get; }

    /// <summary>
    ///  Gets whether the 6800 is between instructions.
    /// </summary>
    bool IsInstructionBoundary { get; }

    /// <summary>
    ///  Gets whether the 6800 waits for as long as something outside it decides: held by HALT, or in <c>WAI</c>.
    /// </summary>
    bool IsIdle { get; }

    /// <summary>
    ///  Gets whether the 6800 waits in <c>WAI</c>, its registers stacked for the interrupt that ends the wait.
    /// </summary>
    bool IsWaiting { get; }

    /// <summary>
    ///  Gets whether the last cycle fetched an opcode.
    /// </summary>
    bool FetchedOpcode { get; }

    /// <summary>
    ///  Gets whether the 6800 is taking an interrupt, from the first cycle of its response.
    /// </summary>
    bool IsTakingInterrupt { get; }

    /// <summary>
    ///  Gets the last cycle's bus activity, read for the opcodes the 6800 fetches.
    /// </summary>
    ProcessorCycle LastCycle { get; }

    /// <summary>
    ///  Gets the 6800's cycles since power-up.
    /// </summary>
    ulong CycleCount { get; }

    /// <summary>
    ///  Advances the machine by one CPU cycle.
    /// </summary>
    void StepCycle();
}
