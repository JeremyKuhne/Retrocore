// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Isa;

/// <summary>
///  The opcode bits an operand field is held in: the runs of its letters, most significant first, in the order
///  the line's <c>$n=letters</c> names them.
/// </summary>
/// <param name="Field">The form's field index, from 0.</param>
/// <param name="Shifts">Where each run's lowest bit is in the word.</param>
/// <param name="Widths">Each run's width in bits.</param>
/// <param name="ClassName">The class an extended field names after <c>:</c>, or <see langword="null"/>.</param>
internal sealed record OpcodeFieldBinding(int Field, byte[] Shifts, byte[] Widths, string? ClassName)
{
    /// <summary>
    ///  Gets the field's width in bits.
    /// </summary>
    public int Width
    {
        get
        {
            int width = 0;
            foreach (byte run in Widths) { width += run; }
            return width;
        }
    }

    /// <summary>
    ///  Gets the field's bits from an opcode word.
    /// </summary>
    /// <param name="word">The opcode word.</param>
    /// <returns>The bits, the first run's highest.</returns>
    public uint Extract(uint word)
    {
        uint bits = 0;
        for (int run = 0; run < Shifts.Length; run++)
        {
            uint mask = (1u << Widths[run]) - 1;
            bits = (bits << Widths[run]) | ((word >> Shifts[run]) & mask);
        }

        return bits;
    }

    /// <summary>
    ///  Puts the field's bits into an opcode word.
    /// </summary>
    /// <param name="word">The opcode word.</param>
    /// <param name="bits">The bits, which fit the field's width.</param>
    /// <returns>The word with the field's bits replaced.</returns>
    public uint Insert(uint word, uint bits)
    {
        for (int run = Shifts.Length - 1; run >= 0; run--)
        {
            uint mask = (1u << Widths[run]) - 1;
            word = (word & ~(mask << Shifts[run])) | ((bits & mask) << Shifts[run]);
            bits >>= Widths[run];
        }

        return word;
    }
}
