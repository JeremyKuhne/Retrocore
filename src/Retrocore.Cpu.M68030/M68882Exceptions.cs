// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68030;

/// <summary>
///  What can go wrong in a floating-point operation, as the bits of FPSR's exception byte and FPCR's enable byte
///  (MC68881/MC68882 User's Manual, figures 2-6 and 2-2).
/// </summary>
[Flags]
internal enum M68882Exceptions : byte
{
    /// <summary>
    ///  Nothing.
    /// </summary>
    None = 0,

    /// <summary>
    ///  A decimal operand had no exact binary value, INEX1.
    /// </summary>
    InexactDecimal = 1 << 0,

    /// <summary>
    ///  The result was rounded, INEX2.
    /// </summary>
    Inexact = 1 << 1,

    /// <summary>
    ///  A division by zero, or a function that is infinite at its operand, DZ.
    /// </summary>
    DivideByZero = 1 << 2,

    /// <summary>
    ///  The result was too small for a normal number, UNFL.
    /// </summary>
    Underflow = 1 << 3,

    /// <summary>
    ///  The result was too large, OVFL.
    /// </summary>
    Overflow = 1 << 4,

    /// <summary>
    ///  The operation has no result for its operands, OPERR.
    /// </summary>
    OperandError = 1 << 5,

    /// <summary>
    ///  An operand was a signaling NaN, SNAN.
    /// </summary>
    SignalingNaN = 1 << 6,

    /// <summary>
    ///  A condition that doesn't expect NaNs was tested after one, BSUN.
    /// </summary>
    UnorderedCondition = 1 << 7
}
