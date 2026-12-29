// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80186;

/// <summary>
///  What the execution unit is doing.
/// </summary>
internal enum I80186Operation : byte
{
    /// <summary>
    ///  Nothing: the last instruction has ended, and the next one's first byte has not been taken.
    /// </summary>
    None,

    /// <summary>
    ///  Taking an instruction's bytes from the queue.
    /// </summary>
    Decode,

    /// <summary>
    ///  Running an instruction.
    /// </summary>
    Instruction,

    /// <summary>
    ///  Entering the handler of a hardware interrupt or of the trap.
    /// </summary>
    Interrupt,

    /// <summary>
    ///  Waiting for an interrupt after <c>HLT</c>.
    /// </summary>
    Halted
}
