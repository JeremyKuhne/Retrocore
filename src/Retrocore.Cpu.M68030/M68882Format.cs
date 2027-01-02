// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68030;

/// <summary>
///  The formats of an operand outside the floating-point coprocessor, as a command word has them (4.8.4).
/// </summary>
internal enum M68882Format : byte
{
    /// <summary>
    ///  A long integer.
    /// </summary>
    Long,

    /// <summary>
    ///  A single-precision number.
    /// </summary>
    Single,

    /// <summary>
    ///  An extended-precision number.
    /// </summary>
    Extended,

    /// <summary>
    ///  A packed decimal number.
    /// </summary>
    Packed,

    /// <summary>
    ///  A word integer.
    /// </summary>
    Word,

    /// <summary>
    ///  A double-precision number.
    /// </summary>
    Double,

    /// <summary>
    ///  A byte integer.
    /// </summary>
    Byte,

    /// <summary>
    ///  For a store, a packed decimal number whose k-factor is in a data register. For a load, the constant ROM.
    /// </summary>
    Other
}
