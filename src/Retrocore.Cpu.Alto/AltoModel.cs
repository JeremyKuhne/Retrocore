// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Alto;

/// <summary>
///  The two versions of the Alto (<i>Alto Hardware Manual</i>, May 1979, section 1 and appendix F).
/// </summary>
public enum AltoModel
{
    /// <summary>
    ///  The Alto II, of 1976 and later: memory that latches what it fetches and stores a cycle or two sooner, with
    ///  error correction, and the 2K ROM, 3K RAM and extended memory options.
    /// </summary>
    AltoII,

    /// <summary>
    ///  The Alto I, of 1973: 64K words of memory with a parity bit, whose words must be taken as they come, and 1K of
    ///  ROM and 1K of RAM.
    /// </summary>
    AltoI,
}
