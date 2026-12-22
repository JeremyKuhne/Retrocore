// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.M6502;

namespace Retrocore.Machines.Atari;

/// <summary>
///  The 6507 of a drive that runs its firmware, an <see cref="Atari810"/> or an <see cref="Atari1050"/>, as a debugger
///  follows it.
/// </summary>
public interface IAtariDriveProcessor
{
    /// <summary>
    ///  Gets the drive number, 1-4.
    /// </summary>
    int Number { get; }

    /// <summary>
    ///  Gets the firmware.
    /// </summary>
    ReadOnlySpan<byte> Firmware { get; }

    /// <summary>
    ///  Gets or sets the registers, which can be set only between instructions.
    /// </summary>
    ProcessorRegisters Registers { get; set; }

    /// <summary>
    ///  Gets how many cycles it has run.
    /// </summary>
    ulong CycleCount { get; }

    /// <summary>
    ///  Gets how many times it has come to the end of an instruction or of its reset sequence.
    /// </summary>
    ulong Boundaries { get; }

    /// <summary>
    ///  Gets its last bus cycle.
    /// </summary>
    ProcessorCycle LastCycle { get; }

    /// <summary>
    ///  Gets whether its last cycle fetched an opcode.
    /// </summary>
    bool FetchedOpcode { get; }

    /// <summary>
    ///  Gets whether it is between instructions.
    /// </summary>
    bool IsInstructionBoundary { get; }

    /// <summary>
    ///  Gets whether it is in its reset sequence.
    /// </summary>
    bool IsResetting { get; }

    /// <summary>
    ///  Gets or sets what's called after each of its cycles.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   While its firmware has nothing to do a drive doesn't run it, and nothing is called. Reading any other member
    ///   brings the drive up to date first, for which it runs at most one turn of its firmware's idle loop; the whole
    ///   turns before that one changed nothing.
    ///  </para>
    /// </remarks>
    Action? Stepped { get; set; }

    /// <summary>
    ///  Reads its memory without side effects.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte.</returns>
    byte Peek(ushort address);

    /// <summary>
    ///  Writes its RAM.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The value.</param>
    /// <returns>Whether the address is RAM, and so was written.</returns>
    bool Poke(ushort address, byte value);

    /// <summary>
    ///  Gets what answers at an address.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns><c>ram</c>, <c>rom</c>, <c>io</c> or <c>none</c>.</returns>
    string KindAt(ushort address);
}
