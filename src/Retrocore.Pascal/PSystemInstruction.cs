// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;

namespace Retrocore.Pascal;

/// <summary>
///  A decoded p-code of the p-System's version IV.0.
/// </summary>
/// <param name="Offset">Where it is, as its decoder's caller counts.</param>
/// <param name="Opcode">Its opcode.</param>
/// <param name="Length">Its length in bytes, with its parameters.</param>
/// <param name="Operands">Its parameters' values: for a jump, the offset it goes to.</param>
public sealed record PSystemInstruction(int Offset, PSystemOpcode Opcode, int Length, IReadOnlyList<int> Operands)
{
    /// <summary>
    ///  Formats it as its mnemonic and parameters, such as <c>LOD 1, 4</c> or <c>UJP $0034</c>.
    /// </summary>
    /// <returns>The text.</returns>
    public override string ToString() => Operands.Count == 0
        ? Opcode.Mnemonic
        : $"{Opcode.Mnemonic} {string.Join(", ", Operands.Select(Text))}";

    private string Text(int value, int index)
    {
        if (Opcode.Operands[index] is not (PSystemOperand.ShortJump or PSystemOperand.LongJump))
        {
            return value.ToString(CultureInfo.InvariantCulture);
        }

        return value < 0 ? $"-${-value:X4}" : $"${value:X4}";
    }
}
