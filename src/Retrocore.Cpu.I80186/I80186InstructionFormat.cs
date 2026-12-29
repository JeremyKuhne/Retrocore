// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80186;

/// <summary>
///  What follows each opcode, for the decoder (iAPX 86/88, 186/188 User's Manual, table 2-9).
/// </summary>
internal static class I80186InstructionFormat
{
    /// <summary>
    ///  The bits that give the length of the immediate.
    /// </summary>
    internal const byte ImmediateMask = 0x07;

    /// <summary>
    ///  A ModR/M byte follows the opcode.
    /// </summary>
    internal const byte HasModRM = 0x08;

    /// <summary>
    ///  The immediate is a byte whose sign is extended.
    /// </summary>
    internal const byte IsSigned = 0x10;

    private static readonly byte[] s_formats = CreateFormats();

    /// <summary>
    ///  Gets what follows an opcode.
    /// </summary>
    /// <param name="opcode">The opcode.</param>
    /// <returns>The format's bits.</returns>
    internal static byte Get(byte opcode) => s_formats[opcode];

    /// <summary>
    ///  Gets the format of <c>F6</c> or <c>F7</c>, of whose instructions only <c>TEST</c> has an immediate.
    /// </summary>
    /// <param name="opcode">The opcode.</param>
    /// <param name="modRM">The ModR/M byte.</param>
    /// <returns>The format's bits.</returns>
    internal static byte GetUnary(byte opcode, byte modRM) =>
        (byte)((modRM & 0x38) <= 0x08 ? HasModRM | (opcode == 0xF6 ? 1 : 2) : HasModRM);

    /// <summary>
    ///  Gets the length of the displacement that a ModR/M byte asks for.
    /// </summary>
    /// <param name="modRM">The ModR/M byte.</param>
    /// <returns>The number of bytes.</returns>
    internal static int DisplacementLength(byte modRM) =>
        (modRM >> 6) switch
        {
            0 => (modRM & 7) == 6 ? 2 : 0,
            1 => 1,
            2 => 2,
            _ => 0
        };

    private static byte[] CreateFormats()
    {
        byte[] formats = new byte[256];
        for (int opcode = 0; opcode < formats.Length; opcode++) { formats[opcode] = Create((byte)opcode); }
        return formats;
    }

    private static byte Create(byte opcode) =>
        opcode switch
        {
            < 0x40 => (opcode & 7) switch { < 4 => HasModRM, 4 => 1, 5 => 2, _ => 0 },
            0x62 => HasModRM,
            0x68 => 2,
            0x69 => HasModRM | 2,
            0x6A => IsSigned | 1,
            0x6B => HasModRM | IsSigned | 1,
            >= 0x70 and <= 0x7F => IsSigned | 1,
            0x80 or 0x82 => HasModRM | 1,
            0x81 => HasModRM | 2,
            0x83 => HasModRM | IsSigned | 1,
            >= 0x84 and <= 0x8F => HasModRM,
            0x9A or 0xEA => 4,
            >= 0xA0 and <= 0xA3 => 2,
            0xA8 => 1,
            0xA9 => 2,
            >= 0xB0 and <= 0xB7 => 1,
            >= 0xB8 and <= 0xBF => 2,
            0xC0 or 0xC1 or 0xC6 => HasModRM | 1,
            0xC2 or 0xCA => 2,
            0xC4 or 0xC5 => HasModRM,
            0xC7 => HasModRM | 2,
            0xC8 => 3,
            0xCD => 1,
            >= 0xD0 and <= 0xD3 => HasModRM,
            0xD4 or 0xD5 => 1,
            >= 0xD8 and <= 0xDF => HasModRM,
            >= 0xE0 and <= 0xE3 => IsSigned | 1,
            >= 0xE4 and <= 0xE7 => 1,
            0xE8 or 0xE9 => 2,
            0xEB => IsSigned | 1,
            0xF6 or 0xF7 or 0xFE or 0xFF => HasModRM,
            _ => 0
        };
}
