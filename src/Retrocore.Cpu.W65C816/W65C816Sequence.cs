// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.W65C816;

/// <summary>
///  The W65C816 sequence in progress or most recently completed.
/// </summary>
internal enum W65C816Sequence : byte
{
    /// <summary>
    ///  An instruction, including any repeated block move bytes or software interrupt.
    /// </summary>
    Instruction,

    /// <summary>
    ///  A hardware interrupt's response.
    /// </summary>
    Interrupt,

    /// <summary>
    ///  Reset conditioning or the sequence that loads the reset vector.
    /// </summary>
    Reset,

    /// <summary>
    ///  The final internal clock after WAI releases RDY, before an instruction or interrupt begins.
    /// </summary>
    Wake
}
