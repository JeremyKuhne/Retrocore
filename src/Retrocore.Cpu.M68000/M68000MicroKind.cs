// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68000;

/// <summary>
///  What one step of a 68000 micro-program does.
/// </summary>
internal enum M68000MicroKind : byte
{
    /// <summary>
    ///  Moves values between registers and latches, taking no time.
    /// </summary>
    Action,

    /// <summary>
    ///  Leaves the bus idle for a number of clocks.
    /// </summary>
    Idle,

    /// <summary>
    ///  Reads a word or byte from the address latch.
    /// </summary>
    Read,

    /// <summary>
    ///  Writes a word or byte to the address latch.
    /// </summary>
    Write,

    /// <summary>
    ///  Refills the prefetch's second word (IRC) from the program counter, which moves on by two.
    /// </summary>
    Prefetch,

    /// <summary>
    ///  Moves the prefetch's second word into its first (IR), then refills the second, ending the instruction's
    ///  fetches.
    /// </summary>
    PrefetchLast
}
