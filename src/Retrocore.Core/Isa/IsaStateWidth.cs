// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Isa;

/// <summary>
///  The CPU state that determines a byte count.
/// </summary>
internal enum IsaStateWidth : byte
{
    /// <summary>
    ///  No dependency on CPU mode.
    /// </summary>
    Fixed,

    /// <summary>
    ///  M selects one or two bytes.
    /// </summary>
    Accumulator,

    /// <summary>
    ///  X selects one or two bytes.
    /// </summary>
    Index,

    /// <summary>
    ///  E selects three bytes in emulation or four in native mode.
    /// </summary>
    InterruptFrame,

    /// <summary>
    ///  An operand's register list gives the count, which is unknown until its postbyte is decoded.
    /// </summary>
    Postbyte
}
