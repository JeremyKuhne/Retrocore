// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80286;

/// <summary>
///  What a data transfer does with LOCK in an instruction that holds the bus.
/// </summary>
internal enum I80286Lock : byte
{
    /// <summary>
    ///  Nothing: it isn't part of a group.
    /// </summary>
    None,

    /// <summary>
    ///  It is locked to the transfer after it.
    /// </summary>
    Continues,

    /// <summary>
    ///  It is the last of its group, so only the first byte of a word at an odd address is locked, to the second.
    /// </summary>
    Ends,

    /// <summary>
    ///  The processor holds the bus to the next cycle, whatever the prefixes.
    /// </summary>
    Automatic
}
