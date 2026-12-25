// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80286;

/// <summary>
///  What the instruction unit takes next from the prefetch queue.
/// </summary>
internal enum I80286DecodeStage : byte
{
    /// <summary>
    ///  A prefix or an opcode.
    /// </summary>
    Opcode,

    /// <summary>
    ///  The second byte of an opcode that starts with <c>0F</c>.
    /// </summary>
    ExtendedOpcode,

    /// <summary>
    ///  The byte that names the operands.
    /// </summary>
    ModRM,

    /// <summary>
    ///  A displacement's low byte, or its only one.
    /// </summary>
    DisplacementLow,

    /// <summary>
    ///  A displacement's high byte.
    /// </summary>
    DisplacementHigh,

    /// <summary>
    ///  A clock that extends a byte displacement's sign.
    /// </summary>
    DisplacementSign,

    /// <summary>
    ///  An immediate's low byte, or its only one.
    /// </summary>
    ImmediateLow,

    /// <summary>
    ///  An immediate's high byte.
    /// </summary>
    ImmediateHigh,

    /// <summary>
    ///  A clock that extends a byte immediate's sign.
    /// </summary>
    ImmediateSign,

    /// <summary>
    ///  A second immediate's low byte, or its only one: a far address's selector, or <c>ENTER</c>'s level.
    /// </summary>
    SecondLow,

    /// <summary>
    ///  A second immediate's high byte.
    /// </summary>
    SecondHigh
}
