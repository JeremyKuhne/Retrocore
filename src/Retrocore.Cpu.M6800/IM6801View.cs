// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M6800;

/// <summary>
///  A 6801 microcomputer as a debugger sees it, whatever its buses: its processor's state, its memory without side
///  effects, and each E cycle as the machine runs it.
/// </summary>
public interface IM6801View
{
    /// <summary>
    ///  Gets or sets the processor's registers.
    /// </summary>
    M6800Registers Registers { get; set; }

    /// <summary>
    ///  Gets a value indicating whether the processor is between instructions.
    /// </summary>
    bool IsInstructionBoundary { get; }

    /// <summary>
    ///  Gets a value indicating whether the processor is in WAI, waiting for an interrupt.
    /// </summary>
    bool IsWaiting { get; }

    /// <summary>
    ///  Gets a value indicating whether the processor is taking an interrupt or reset sequence.
    /// </summary>
    bool IsTakingInterrupt { get; }

    /// <summary>
    ///  Gets a value indicating whether the processor is in its reset sequence.
    /// </summary>
    bool IsResetting { get; }

    /// <summary>
    ///  Gets the processor's last bus cycle.
    /// </summary>
    ProcessorCycle LastCycle { get; }

    /// <summary>
    ///  Gets a value indicating whether the processor's last bus cycle fetched an opcode.
    /// </summary>
    bool FetchedOpcode { get; }

    /// <summary>
    ///  Gets the E cycles run.
    /// </summary>
    ulong CycleCount { get; }

    /// <summary>
    ///  Gets the operating mode, read from port 2 at reset.
    /// </summary>
    int Mode { get; }

    /// <summary>
    ///  Gets or sets what runs after each E cycle that fetches an opcode, ends an instruction, waits in WAI, or is one
    ///  of an interrupt's or a reset's, for a debugger following the instructions; null for nothing.
    /// </summary>
    Action? Stepped { get; set; }

    /// <summary>
    ///  Gets whether the processor sleeps through a loop its firmware waits in. Looking at anything but this,
    ///  <see cref="CycleCount"/>, <see cref="Mode"/> and <see cref="Stepped"/> wakes it, and it then calls
    ///  <see cref="Stepped"/> if it is between instructions.
    /// </summary>
    bool IsAsleep { get; }

    /// <summary>
    ///  Reads a byte as the processor would, without a read's side effects.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte.</returns>
    byte Peek(ushort address);

    /// <summary>
    ///  Writes a byte of the internal RAM, as a debugger does, without touching anything else.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The byte.</param>
    /// <returns>Whether the internal RAM answers at the address now, so the byte was written.</returns>
    bool PokeRam(ushort address, byte value);
}
