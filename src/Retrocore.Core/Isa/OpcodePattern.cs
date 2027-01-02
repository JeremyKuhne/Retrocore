// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Isa;

/// <summary>
///  An opcode word of 8, 16, 24 or 32 bits given as a bit pattern, such as <c>0111_DDD_0_iiiiiiii</c>: the bits it
///  fixes, and the operand fields its letters hold.
/// </summary>
/// <param name="Value">The fixed bits' values; the other bits are clear.</param>
/// <param name="Mask">The fixed bits.</param>
/// <param name="Bindings">The operand fields held in its letters, by field index.</param>
/// <param name="Size">The opcode's length in bytes, 1 to 4.</param>
internal sealed record OpcodePattern(uint Value, uint Mask, OpcodeFieldBinding[] Bindings, int Size)
{
    /// <summary>
    ///  Gets how many bits the pattern fixes; where two patterns match a word, the one that fixes more wins.
    /// </summary>
    public int FixedBits
    {
        get
        {
            int count = 0;
            for (uint mask = Mask; mask != 0; mask &= mask - 1) { count++; }
            return count;
        }
    }

    /// <summary>
    ///  Gets the pattern as the first bytes of a longer word, whose other bytes it doesn't use.
    /// </summary>
    /// <param name="wordSize">The word's length in bytes, at least <see cref="Size"/>.</param>
    /// <returns>The pattern, still as long as it was.</returns>
    public OpcodePattern InWord(int wordSize)
    {
        int unused = (wordSize - Size) * 8;
        if (unused == 0) { return this; }
        OpcodeFieldBinding[] bindings = new OpcodeFieldBinding[Bindings.Length];
        for (int index = 0; index < bindings.Length; index++)
        {
            OpcodeFieldBinding binding = Bindings[index];
            bindings[index] = binding with { Shifts = [.. binding.Shifts.Select(shift => (byte)(shift + unused))] };
        }

        return this with { Value = Value << unused, Mask = Mask << unused, Bindings = bindings };
    }

    /// <summary>
    ///  Gets the binding of a field, or <see langword="null"/>.
    /// </summary>
    /// <param name="field">The field index.</param>
    /// <returns>The binding.</returns>
    public OpcodeFieldBinding? Binding(int field)
    {
        foreach (OpcodeFieldBinding binding in Bindings)
        {
            if (binding.Field == field) { return binding; }
        }

        return null;
    }
}
