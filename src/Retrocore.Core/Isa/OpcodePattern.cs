// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Isa;

/// <summary>
///  An opcode word of 8 or 16 bits given as a bit pattern, such as <c>0111_DDD_0_iiiiiiii</c>: the bits it fixes,
///  and the operand fields its letters hold.
/// </summary>
/// <param name="Value">The fixed bits' values; the other bits are clear.</param>
/// <param name="Mask">The fixed bits.</param>
/// <param name="Bindings">The operand fields held in its letters, by field index.</param>
/// <param name="Size">The word's length in bytes, 1 or 2.</param>
internal sealed record OpcodePattern(ushort Value, ushort Mask, OpcodeFieldBinding[] Bindings, int Size)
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
