// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68000;

/// <summary>
///  How a micro-program's read or write uses the bus.
/// </summary>
[Flags]
internal enum M68000Access : byte
{
    /// <summary>
    ///  A data word at the address latch, into or from the data latch's low word.
    /// </summary>
    Word = 0,

    /// <summary>
    ///  A byte rather than a word.
    /// </summary>
    Byte = 1,

    /// <summary>
    ///  The latch's high word rather than its low one.
    /// </summary>
    High = 2,

    /// <summary>
    ///  Two past the address latch, a long word's second half.
    /// </summary>
    Next = 4,

    /// <summary>
    ///  Program space rather than data space, as a PC-relative operand's read.
    /// </summary>
    Program = 8,

    /// <summary>
    ///  On a last prefetch, holds the next opcode back from IR until a <see cref="Release"/> write, as a long MOVE to
    ///  -(An) does; a fault in between stacks this instruction's opcode.
    /// </summary>
    Held = 16,

    /// <summary>
    ///  After a write, moves the opcode a <see cref="Held"/> prefetch kept back into IR.
    /// </summary>
    Release = 32,

    /// <summary>
    ///  On a byte access, part of an indivisible read-modify-write cycle, as TAS's read and write are; the bus sees
    ///  <see cref="M68000BusAccess.IsReadModifyWrite"/>. Word accesses ignore it, since no word one is locked.
    /// </summary>
    Locked = 64,

    /// <summary>
    ///  The interrupt acknowledge: a CPU-space read of the vector for the level being taken.
    /// </summary>
    Acknowledge = 128
}
