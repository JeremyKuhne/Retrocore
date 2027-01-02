// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;

namespace Retrocore.Hosting;

/// <summary>
///  What <see cref="Apple2DiskSkip"/> needs of an Apple II, IIgs or III: its drives, its time, and its processor as a
///  6502, whose memory is bank 0's on a IIgs and the banks switched in on a III.
/// </summary>
internal interface IApple2DiskHost
{
    /// <summary>
    ///  Gets the devices.
    /// </summary>
    IReadOnlyList<IDevice> Devices { get; }

    /// <summary>
    ///  Gets the machine's time, in ticks.
    /// </summary>
    ulong Ticks { get; }

    /// <summary>
    ///  Gets the ticks in a second.
    /// </summary>
    double Hertz { get; }

    /// <summary>
    ///  Gets whether the processor is about to start an instruction of a 6502 program.
    /// </summary>
    bool IsAtInstruction { get; }

    /// <summary>
    ///  Gets the program counter.
    /// </summary>
    ushort ProgramCounter { get; }

    /// <summary>
    ///  Gets the stack pointer's place in page one.
    /// </summary>
    byte StackPointer { get; }

    /// <summary>
    ///  Gets whether the carry is set.
    /// </summary>
    bool HasCarry { get; }

    /// <summary>
    ///  Gets or sets the accumulator.
    /// </summary>
    byte Accumulator { get; set; }

    /// <summary>
    ///  Reads memory, changing nothing.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte.</returns>
    byte Peek(ushort address);

    /// <summary>
    ///  Writes memory as the processor would, in no time.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The byte.</param>
    void Write(ushort address, byte value);
}
