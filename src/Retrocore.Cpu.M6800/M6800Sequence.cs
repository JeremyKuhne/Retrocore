// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M6800;

/// <summary>
///  The active top-level processor sequence.
/// </summary>
internal enum M6800Sequence : byte
{
    /// <summary>
    ///  No sequence is in progress.
    /// </summary>
    Boundary,

    /// <summary>
    ///  An instruction is in progress.
    /// </summary>
    Instruction,

    /// <summary>
    ///  An interrupt response is in progress.
    /// </summary>
    Interrupt,

    /// <summary>
    ///  Reset is in progress.
    /// </summary>
    Reset
}
