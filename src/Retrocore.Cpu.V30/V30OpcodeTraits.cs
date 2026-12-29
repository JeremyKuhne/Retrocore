// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.V30;

/// <summary>
///  What the decoder does with an opcode.
/// </summary>
[Flags]
internal enum V30OpcodeTraits : byte
{
    /// <summary>
    ///  Nothing more than run its routine, on bytes.
    /// </summary>
    None = 0,

    /// <summary>
    ///  The instruction works on words.
    /// </summary>
    Word = 1,

    /// <summary>
    ///  A ModR/M byte follows.
    /// </summary>
    ModRM = 2,

    /// <summary>
    ///  The memory operand is read before the routine runs.
    /// </summary>
    Reads = 4,

    /// <summary>
    ///  The memory operand's write is asked for before the routine runs, which then only has to give the data.
    /// </summary>
    Writes = 8,

    /// <summary>
    ///  The ModR/M byte takes part in choosing the routine, which costs a clock.
    /// </summary>
    Group = 16,

    /// <summary>
    ///  It loads or stores a segment register, and no interrupt follows it.
    /// </summary>
    Segment = 32,

    /// <summary>
    ///  The decoder runs it alone: a prefix, a flag instruction or HLT.
    /// </summary>
    Immediate = 64
}
