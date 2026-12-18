// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Tms9900;

/// <summary>
///  What the TMS 9900 tests before its next instruction, from the data manual's flow chart (Figure 8).
/// </summary>
internal enum Tms9900Check : byte
{
    /// <summary>
    ///  Nothing: the LOAD or an interrupt sequence just ran, so the next instruction runs first.
    /// </summary>
    None,

    /// <summary>
    ///  LOAD only: after RESET, <c>BLWP</c> and <c>XOP</c>.
    /// </summary>
    Load,

    /// <summary>
    ///  LOAD, then the interrupt request.
    /// </summary>
    All
}
