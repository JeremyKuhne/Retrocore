// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Trs80;

/// <summary>
///  A program's file on a DragonDOS disk, which starts with a header: <c>$55</c>, the type (1 a BASIC program, 2 machine
///  language), the address to load it at, its length, the address to run, high byte first, and <c>$AA</c>.
/// </summary>
public static class DragonDosProgram
{
    /// <summary>
    ///  The bytes in the header.
    /// </summary>
    public const int HeaderLength = 9;

    /// <summary>
    ///  Where a BASIC program is in a Dragon with DragonDOS, after the screen, the DOS's memory and four pages of graphics.
    /// </summary>
    public const int BasicStart = 0x2401;

    /// <summary>
    ///  Gets whether contents start with the header of a program that <c>LOAD</c> takes.
    /// </summary>
    /// <param name="contents">The contents.</param>
    /// <returns>Whether they do.</returns>
    public static bool HasHeader(ReadOnlySpan<byte> contents) => contents is [0x55, 1 or 2, _, _, _, _, _, _, 0xAA, ..];

    /// <summary>
    ///  Makes a program's file as <c>SAVE</c> does.
    /// </summary>
    /// <param name="program">The BASIC program, as it is in memory.</param>
    /// <param name="address">Where it is there.</param>
    /// <returns>The file.</returns>
    /// <exception cref="ArgumentException">The program is longer than the header can say.</exception>
    public static byte[] BasicFile(ReadOnlySpan<byte> program, int address)
    {
        // What it runs is BASIC's own error for a wrong value, as there is nothing to run.
        const int IllegalFunctionCall = 0x8B8D;
        ArgumentOutOfRangeException.ThrowIfGreaterThan(program.Length, 0xFFFF, nameof(program));
        return
        [
            0x55, 1,
            (byte)(address >> 8), (byte)address,
            (byte)(program.Length >> 8), (byte)program.Length,
            IllegalFunctionCall >> 8, IllegalFunctionCall & 0xFF,
            0xAA,
            .. program
        ];
    }
}
