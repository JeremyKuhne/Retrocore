// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Tests;

/// <summary>
///  The registers a case of <see cref="HD6309ProgramGenerator"/> loads before its instruction.
/// </summary>
/// <param name="random">The source of the values.</param>
internal sealed class HD6309Operands(Random random)
{
    /// <summary>
    ///  Gets or sets accumulator D.
    /// </summary>
    internal int D { get; set; } = Word(random);

    /// <summary>
    ///  Gets or sets accumulator W.
    /// </summary>
    internal int W { get; set; } = Word(random);

    /// <summary>
    ///  Gets register V.
    /// </summary>
    internal int V { get; } = random.Next(0x10000);

    /// <summary>
    ///  Gets or sets the direct page.
    /// </summary>
    internal int DP { get; set; } = random.Next(0x100);

    /// <summary>
    ///  Gets the condition codes, whose interrupt masks are set over it.
    /// </summary>
    internal int CC { get; set; } = random.Next(0x100);

    /// <summary>
    ///  Gets or sets index register X, clear of the program as the other pointers are.
    /// </summary>
    internal int X { get; set; } = random.Next(0x0500, 0x0D00);

    /// <summary>
    ///  Gets or sets index register Y.
    /// </summary>
    internal int Y { get; set; } = random.Next(0x0500, 0x0D00);

    /// <summary>
    ///  Gets or sets the user stack pointer.
    /// </summary>
    internal int U { get; set; } = random.Next(0x0500, 0x0D00);

    /// <summary>
    ///  Gets or sets the system stack pointer.
    /// </summary>
    internal int S { get; set; } = random.Next(0x0500, 0x0D00);

    /// <summary>
    ///  Sets an index register by its postbyte number.
    /// </summary>
    /// <param name="register">0 to 3 for X, Y, U and S.</param>
    /// <param name="value">The value.</param>
    internal void SetIndex(int register, int value)
    {
        switch (register)
        {
            case 0:
                X = value;
                return;
            case 1:
                Y = value;
                return;
            case 2:
                U = value;
                return;
            default:
                S = value;
                return;
        }
    }

    private static int Word(Random random) => random.Next(3) switch
    {
        0 => random.Next(6) switch { 0 => 0x0000, 1 => 0x7FFF, 2 => 0x8000, 3 => 0xFFFF, 4 => 0x0001, _ => 0x00FF },
        _ => random.Next(0x10000)
    };
}
