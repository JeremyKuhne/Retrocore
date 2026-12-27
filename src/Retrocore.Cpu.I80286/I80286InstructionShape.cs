// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80286;

/// <summary>
///  The byte layout of 80286 instructions, independent of the processor's bus type.
/// </summary>
internal static class I80286InstructionShape
{
    /// <summary>
    ///  The opcode is followed by a ModR/M byte.
    /// </summary>
    internal const byte HasModRM = 0x01;

    /// <summary>
    ///  The immediate is an unsigned byte.
    /// </summary>
    internal const byte HasByte = 0x02;

    /// <summary>
    ///  The immediate is a word.
    /// </summary>
    internal const byte HasWord = 0x04;

    /// <summary>
    ///  The immediate is a sign-extended byte.
    /// </summary>
    internal const byte HasSignedByte = 0x08;

    /// <summary>
    ///  A second operand follows the immediate.
    /// </summary>
    internal const byte HasSecond = 0x10;

    private const byte HasByteTarget = 0x20;
    private const byte HasWordTarget = 0x40;

    /// <summary>
    ///  The instruction may go elsewhere, so decoding and prefetching stop until it has run.
    /// </summary>
    internal const byte Transfers = 0x80;

    private static ReadOnlySpan<byte> Shapes =>
    [
        // 00
        0x01, 0x01, 0x01, 0x01, 0x02, 0x04, 0x00, 0x00, 0x01, 0x01, 0x01, 0x01, 0x02, 0x04, 0x00, 0x00,
        0x01, 0x01, 0x01, 0x01, 0x02, 0x04, 0x00, 0x00, 0x01, 0x01, 0x01, 0x01, 0x02, 0x04, 0x00, 0x00,
        0x01, 0x01, 0x01, 0x01, 0x02, 0x04, 0x00, 0x00, 0x01, 0x01, 0x01, 0x01, 0x02, 0x04, 0x00, 0x00,
        0x01, 0x01, 0x01, 0x01, 0x02, 0x04, 0x00, 0x00, 0x01, 0x01, 0x01, 0x01, 0x02, 0x04, 0x00, 0x00,

        // 40
        0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
        0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
        0x00, 0x00, 0x01, 0x01, 0x00, 0x00, 0x00, 0x00, 0x04, 0x05, 0x08, 0x09, 0x00, 0x00, 0x00, 0x00,
        0xA0, 0xA0, 0xA0, 0xA0, 0xA0, 0xA0, 0xA0, 0xA0, 0xA0, 0xA0, 0xA0, 0xA0, 0xA0, 0xA0, 0xA0, 0xA0,

        // 80
        0x03, 0x05, 0x03, 0x09, 0x01, 0x01, 0x01, 0x01, 0x01, 0x01, 0x01, 0x01, 0x01, 0x01, 0x01, 0x01,
        0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x94, 0x00, 0x00, 0x00, 0x00, 0x00,
        0x40, 0x40, 0x40, 0x40, 0x00, 0x00, 0x00, 0x00, 0x02, 0x04, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
        0x02, 0x02, 0x02, 0x02, 0x02, 0x02, 0x02, 0x02, 0x04, 0x04, 0x04, 0x04, 0x04, 0x04, 0x04, 0x04,

        // C0
        0x03, 0x03, 0x84, 0x80, 0x01, 0x01, 0x03, 0x05, 0x14, 0x00, 0x84, 0x80, 0x80, 0x82, 0x80, 0x80,
        0x01, 0x01, 0x01, 0x01, 0x02, 0x02, 0x00, 0x00, 0x01, 0x01, 0x01, 0x01, 0x01, 0x01, 0x01, 0x01,
        0xA0, 0xA0, 0xA0, 0x20, 0x02, 0x02, 0x02, 0x02, 0xC0, 0xC0, 0x94, 0xA0, 0x00, 0x00, 0x00, 0x00,
        0x00, 0x00, 0x00, 0x00, 0x80, 0x00, 0x01, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x01, 0x01
    ];

    /// <summary>
    ///  Gets the shape before any ModR/M byte is read.
    /// </summary>
    /// <param name="opcode">The unextended opcode.</param>
    /// <returns>The shape flags.</returns>
    internal static byte Shape(byte opcode) => Shapes[opcode];

    /// <summary>
    ///  Refines the shape for the F6, F7 and FF groups from the ModR/M register field.
    /// </summary>
    /// <param name="opcode">The group opcode.</param>
    /// <param name="modRM">The byte selecting the operation and operands.</param>
    /// <returns>The shape flags.</returns>
    internal static byte GroupShape(byte opcode, byte modRM)
    {
        int register = modRM >> 3 & 7;
        return opcode switch
        {
            // TEST is the only one of its group with an immediate.
            0xF6 when register <= 1 => HasModRM | HasByte,
            0xF7 when register <= 1 => HasModRM | HasWord,
            0xFF when register is >= 2 and <= 5 => HasModRM | Transfers,
            _ => HasModRM
        };
    }

    /// <summary>
    ///  Gets the number of displacement or direct address bytes.
    /// </summary>
    /// <param name="modRM">The ModR/M byte, if present.</param>
    /// <param name="shape">The shape flags.</param>
    /// <returns>The number of bytes.</returns>
    internal static int DisplacementLength(byte modRM, byte shape)
    {
        if ((shape & HasModRM) == 0)
        {
            return (shape & HasByteTarget) != 0 ? 1 : (shape & HasWordTarget) != 0 ? 2 : 0;
        }

        return (modRM >> 6) switch
        {
            0 => (modRM & 7) == 6 ? 2 : 0,
            1 => 1,
            2 => 2,
            _ => 0
        };
    }

    /// <summary>
    ///  Records a prefix byte in the instruction being decoded.
    /// </summary>
    /// <param name="instruction">The instruction being decoded.</param>
    /// <param name="value">The byte just read.</param>
    /// <returns>Whether the byte was a prefix.</returns>
    internal static bool TakePrefix(ref I80286Instruction instruction, byte value)
    {
        switch (value)
        {
            case 0x26:
            case 0x2E:
            case 0x36:
            case 0x3E:
                instruction.Override = (sbyte)(value >> 3 & 3);
                return true;
            case 0xF0:
                instruction.Prefixes |= I80286Prefixes.Lock;
                return true;
            case 0xF2:
                instruction.Prefixes = instruction.Prefixes & ~I80286Prefixes.Repeat | I80286Prefixes.RepeatNotEqual;
                return true;
            case 0xF3:
                instruction.Prefixes = instruction.Prefixes & ~I80286Prefixes.RepeatNotEqual | I80286Prefixes.Repeat;
                return true;
            default:
                return false;
        }
    }
}
