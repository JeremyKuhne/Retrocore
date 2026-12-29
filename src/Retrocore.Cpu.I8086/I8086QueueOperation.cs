// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I8086;

/// <summary>
///  What the execution unit did with the instruction queue in a clock. The 8086 reports it on QS1 and QS0 a clock later,
///  and the V30's core gives it in the clock that the chip's lines show it.
/// </summary>
public enum I8086QueueOperation : byte
{
    /// <summary>
    ///  Nothing.
    /// </summary>
    None = 0,

    /// <summary>
    ///  Took an opcode or prefix.
    /// </summary>
    FirstByte = 1,

    /// <summary>
    ///  Emptied the queue.
    /// </summary>
    Flush = 2,

    /// <summary>
    ///  Took a later byte of an instruction.
    /// </summary>
    SubsequentByte = 3
}
