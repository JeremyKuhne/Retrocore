// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68000;

/// <summary>
///  What <see cref="M68000Action.Operate"/> does to the data latch, the destination, with the source latch.
/// </summary>
internal enum M68000Operation : byte
{
    /// <summary>
    ///  Adds the source, setting X, N, Z, V and C.
    /// </summary>
    Add,

    /// <summary>
    ///  Subtracts the source, setting X, N, Z, V and C.
    /// </summary>
    Subtract,

    /// <summary>
    ///  Compares with the source, setting N, Z, V and C as a subtraction would and leaving the latch.
    /// </summary>
    Compare,

    /// <summary>
    ///  Adds the source and X, setting X, N, V and C, and clearing Z for a nonzero result while leaving it for zero.
    /// </summary>
    AddExtended,

    /// <summary>
    ///  Subtracts the source and X, setting X, N, V and C, and clearing Z for a nonzero result while leaving it for
    ///  zero.
    /// </summary>
    SubtractExtended,

    /// <summary>
    ///  Ands with the source, setting N and Z and clearing V and C.
    /// </summary>
    And,

    /// <summary>
    ///  Ors with the source, setting N and Z and clearing V and C.
    /// </summary>
    Or,

    /// <summary>
    ///  Exclusive-ors with the source, setting N and Z and clearing V and C.
    /// </summary>
    ExclusiveOr,

    /// <summary>
    ///  Negates, setting X, N, Z, V and C.
    /// </summary>
    Negate,

    /// <summary>
    ///  Negates with X, setting X, N, V and C, and clearing Z for a nonzero result while leaving it for zero.
    /// </summary>
    NegateExtended,

    /// <summary>
    ///  Complements, setting N and Z and clearing V and C.
    /// </summary>
    Not,

    /// <summary>
    ///  Clears, setting Z and clearing N, V and C.
    /// </summary>
    Clear,

    /// <summary>
    ///  Tests, setting N and Z and clearing V and C.
    /// </summary>
    Test,

    /// <summary>
    ///  Sign-extends a byte to a word, or a word to a long, setting N and Z and clearing V and C.
    /// </summary>
    Extend,

    /// <summary>
    ///  Swaps the halves, setting N and Z from the long result and clearing V and C.
    /// </summary>
    Swap,

    /// <summary>
    ///  Adds the source, sign-extended from a word if the size is word, to the whole latch, setting no flags.
    /// </summary>
    AddAddress,

    /// <summary>
    ///  Subtracts the source, sign-extended from a word if the size is word, from the whole latch, setting no flags.
    /// </summary>
    SubtractAddress,

    /// <summary>
    ///  Compares the whole latch with the source, sign-extended from a word if the size is word, setting N, Z, V and
    ///  C and leaving the latch.
    /// </summary>
    CompareAddress,

    /// <summary>
    ///  Adds the source byte and X in binary-coded decimal, setting X and C on a decimal carry, clearing Z for a
    ///  nonzero result while leaving it for zero, and setting N and V as the 68000's correction leaves them.
    /// </summary>
    AddDecimal,

    /// <summary>
    ///  Subtracts the source byte and X in binary-coded decimal, setting the flags as <see cref="AddDecimal"/> does
    ///  for a borrow.
    /// </summary>
    SubtractDecimal,

    /// <summary>
    ///  Subtracts the latch's byte and X from zero in binary-coded decimal, setting the flags as
    ///  <see cref="SubtractDecimal"/> does.
    /// </summary>
    NegateDecimal
}
