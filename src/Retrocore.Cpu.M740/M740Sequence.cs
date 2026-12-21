// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M740;

/// <summary>
///  What a 740-series processor is in the middle of.
/// </summary>
internal enum M740Sequence : byte
{
    /// <summary>
    ///  Nothing: the next cycle starts an instruction or an interrupt's response.
    /// </summary>
    Boundary,

    /// <summary>
    ///  An instruction, <c>BRK</c> included.
    /// </summary>
    Instruction,

    /// <summary>
    ///  An interrupt's response.
    /// </summary>
    Interrupt,

    /// <summary>
    ///  A reset.
    /// </summary>
    Reset,

    /// <summary>
    ///  Stopped by <c>STP</c>.
    /// </summary>
    Stopped
}
