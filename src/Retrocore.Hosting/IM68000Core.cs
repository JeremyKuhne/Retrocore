// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M68000;

namespace Retrocore.Hosting;

/// <summary>
///  One machine's 68000, as an <see cref="M68000Stepper{TCore}"/> reaches it: a readonly struct holding only a
///  reference to the machine, that reads the CPU by direct calls.
/// </summary>
internal interface IM68000Core
{
    /// <summary>
    ///  Gets the 68000's registers; between instructions, the program counter is the next instruction's address.
    /// </summary>
    M68000Registers Registers { get; }

    /// <summary>
    ///  Gets whether the 68000 is between instructions or exception sequences; it may be idle there.
    /// </summary>
    bool IsInstructionBoundary { get; }

    /// <summary>
    ///  Gets what the 68000 ran between the last two boundaries: an instruction, an interrupt's or trace's sequence, an
    ///  address or bus error's, a reset's, or the prefetch refill new registers need.
    /// </summary>
    M68000Sequence Sequence { get; }

    /// <summary>
    ///  Gets whether the 68000 waits for as long as something outside it decides: stopped by <c>STOP</c>, halted by a
    ///  double bus fault, held in reset, or with the power off.
    /// </summary>
    bool IsIdle { get; }

    /// <summary>
    ///  Gets whether the 68000 waits for an interrupt after <c>STOP</c>.
    /// </summary>
    bool IsWaiting { get; }

    /// <summary>
    ///  Gets whether the last cycle read the program, as every instruction and exception sequence does.
    /// </summary>
    bool FetchedOpcode { get; }

    /// <summary>
    ///  Gets the 68000's clocks since power-up.
    /// </summary>
    ulong CycleCount { get; }

    /// <summary>
    ///  Reads a byte as the 68000 reads it in a mode, without side effects.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="supervisor">Whether in supervisor mode, rather than user mode.</param>
    /// <returns>The byte.</returns>
    byte Peek(uint address, bool supervisor);

    /// <summary>
    ///  Advances the machine by one 68000 bus cycle or internal slot, or one wait for the bus.
    /// </summary>
    void StepCycle();
}
