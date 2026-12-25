// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I8086;

/// <summary>
///  What the execution unit is doing.
/// </summary>
internal enum I8086Phase : byte
{
    /// <summary>
    ///  Waiting for the next instruction's first byte, or for an interrupt to take in its place.
    /// </summary>
    FirstByte,

    /// <summary>
    ///  Decoding the byte taken, which is a prefix or an opcode, and taking the ModR/M byte of one that has it.
    /// </summary>
    Decode,

    /// <summary>
    ///  Working out the address of a memory operand, and reading it if the instruction does.
    /// </summary>
    Address,

    /// <summary>
    ///  Running the instruction.
    /// </summary>
    Execute,

    /// <summary>
    ///  Taking an interrupt of a known type, from its vector to its handler.
    /// </summary>
    Interrupt,

    /// <summary>
    ///  Acknowledging a maskable interrupt to learn its type.
    /// </summary>
    Acknowledge,

    /// <summary>
    ///  Halted.
    /// </summary>
    Halted
}
