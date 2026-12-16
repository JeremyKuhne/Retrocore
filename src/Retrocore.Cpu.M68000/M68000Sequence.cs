// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68000;

/// <summary>
///  What the 68000 runs between two boundaries (see <see cref="M68000Processor{TBus}.Sequence"/>).
/// </summary>
public enum M68000Sequence : byte
{
    /// <summary>
    ///  An instruction, with the exception it takes itself, as <c>TRAP</c>, <c>CHK</c>, a privilege violation or an
    ///  illegal opcode do.
    /// </summary>
    Instruction,

    /// <summary>
    ///  The two prefetches that fill the queue from a program counter that new registers set.
    /// </summary>
    Refill,

    /// <summary>
    ///  The reset exception: the stack pointer and program counter from the first two vectors, and the prefetch.
    /// </summary>
    Reset,

    /// <summary>
    ///  An interrupt's acknowledge, frame and vector.
    /// </summary>
    Interrupt,

    /// <summary>
    ///  The trace exception after an instruction run with the T bit set.
    /// </summary>
    Trace,

    /// <summary>
    ///  An address or bus error's frame and vector, which replace the rest of what faulted.
    /// </summary>
    Fault
}
