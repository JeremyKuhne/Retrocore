// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Alto;

/// <summary>
///  The control store's banks of 1K microinstructions (<i>Alto Hardware Manual</i>, May 1979, section 8.4).
/// </summary>
public enum AltoMicrocodeBank
{
    /// <summary>
    ///  The standard microcode ROM.
    /// </summary>
    Rom0,

    /// <summary>
    ///  The second ROM of the 2K ROM option.
    /// </summary>
    Rom1,

    /// <summary>
    ///  The standard control RAM.
    /// </summary>
    Ram0,

    /// <summary>
    ///  The 3K RAM option's second bank.
    /// </summary>
    Ram1,

    /// <summary>
    ///  The 3K RAM option's third bank.
    /// </summary>
    Ram2,
}
