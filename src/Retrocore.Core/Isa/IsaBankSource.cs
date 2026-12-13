// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Isa;

/// <summary>
///  Where a bank-qualified reference gets its bank.
/// </summary>
public enum IsaBankSource : byte
{
    /// <summary>
    ///  No bank qualification is specified.
    /// </summary>
    None,

    /// <summary>
    ///  Bank zero.
    /// </summary>
    Zero,

    /// <summary>
    ///  The data bank register.
    /// </summary>
    Data,

    /// <summary>
    ///  The program bank register.
    /// </summary>
    Program,

    /// <summary>
    ///  The bank encoded in the operand.
    /// </summary>
    Encoded,

    /// <summary>
    ///  The bank read from a long indirect pointer.
    /// </summary>
    Pointer
}
