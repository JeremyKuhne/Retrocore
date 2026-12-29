// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.V30;

/// <summary>
///  An operation an opcode or its ModR/M byte selects. The first eight are numbered as the ModR/M byte numbers them,
///  and so are the shifts after them.
/// </summary>
internal enum V30Operation : byte
{
    /// <summary>
    ///  Adds.
    /// </summary>
    Add,

    /// <summary>
    ///  Inclusive or.
    /// </summary>
    Or,

    /// <summary>
    ///  Adds with the carry.
    /// </summary>
    AddWithCarry,

    /// <summary>
    ///  Subtracts with the borrow.
    /// </summary>
    SubtractWithBorrow,

    /// <summary>
    ///  And.
    /// </summary>
    And,

    /// <summary>
    ///  Subtracts.
    /// </summary>
    Subtract,

    /// <summary>
    ///  Exclusive or.
    /// </summary>
    Xor,

    /// <summary>
    ///  Subtracts for the flags alone.
    /// </summary>
    Compare,

    /// <summary>
    ///  Rotates left.
    /// </summary>
    RotateLeft,

    /// <summary>
    ///  Rotates right.
    /// </summary>
    RotateRight,

    /// <summary>
    ///  Rotates left through the carry.
    /// </summary>
    RotateCarryLeft,

    /// <summary>
    ///  Rotates right through the carry.
    /// </summary>
    RotateCarryRight,

    /// <summary>
    ///  Shifts left.
    /// </summary>
    ShiftLeft,

    /// <summary>
    ///  Shifts right, bringing in zeros.
    /// </summary>
    ShiftRight,

    /// <summary>
    ///  Shifts left, the encoding NEC leaves undefined.
    /// </summary>
    ShiftLeftAlias,

    /// <summary>
    ///  Shifts right, keeping the sign.
    /// </summary>
    ShiftRightArithmetic
}
