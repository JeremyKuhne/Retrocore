// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;

namespace Retrocore.Pascal;

/// <summary>
///  The p-code of the UCSD p-System's version IV.0, as TI's P-Code card runs it.
/// </summary>
/// <remarks>
///  <para>
///   The opcodes and their parameters are those of the p-System's Internal Architecture guide (SofTech Microsystems
///   0400101:04A), chapter 3 and appendix B, but for two that are as the card's interpreter reads them. The guide gives
///   <c>CFP</c> a byte, though its description takes the procedure from the stack, and the card reads none; and the
///   guide's count of bytes to skip after <c>NAT-INFO</c> is a big number, and the card's a byte.
///  </para>
///  <para>
///   Strings, constants of many words and case tables aren't in the code but in the segment's constant pool, so
///   <c>LCO</c>, <c>LDC</c>, <c>LDCRL</c> and <c>XJP</c> have only an offset in it, in words.
///  </para>
/// </remarks>
public static class PSystemPcode
{
    // Each opcode from $80, in hexadecimal, its name and its parameters: a byte (U), a big number (B), a word (W), a
    // jump by a byte (S) or a word (L), or bytes to skip (K). The ones below $80 are runs of short forms.
    private const string Table = """
        80 LDCB U|81 LDCI W|82 LCO B|83 LDC U B U|84 LLA B|85 LDO B|86 LAO B|87 LDL B|88 LDA U B|89 LOD U B
        8A UJP S|8B UJPL L|8C MPI|8D DVI|8E STM U|8F MODI|90 CLP U|91 CGP U|92 CIP U U|93 CXL U U|94 CXG U U
        95 CXI U U U|96 RPU B|97 CFP|98 LDCN|99 LSL U|9A LDE U B|9B LAE U B|9C NOP|9D LPR|9E BPT|9F BNOT|A0 LOR
        A1 LAND|A2 ADI|A3 SBI|A4 STL B|A5 SRO B|A6 STR U B|A7 LDB|A8 NAT|A9 NAT-INFO K|AB CAP B|AC CSP U
        AD SLOD1 B|AE SLOD2 B|B0 EQUI|B1 NEQI|B2 LEQI|B3 GEQI|B4 LEUSW|B5 GEUSW|B6 EQPWR|B7 LEPWR|B8 GEPWR
        B9 EQBYT U U B|BA LEBYT U U B|BB GEBYT U U B|BC SRS|BD SWAP|BE TNC|BF RND|C0 ADR|C1 SBR|C2 MPR|C3 DVR
        C4 STO|C5 MOV U B|C6 DUPR|C7 ADJ U|C8 STB|C9 LDP|CA STP|CB CHK|CC FLT|CD EQREAL|CE LEREAL|CF GEREAL
        D0 LDM U|D1 SPR|D2 EFJ S|D3 NFJ S|D4 FJP S|D5 FJPL L|D6 XJP B|D7 IXA B|D8 IXP U U|D9 STE U B|DA INN
        DB UNI|DC INT|DD DIF|DE SIGNAL|DF WAIT|E0 ABI|E1 NGI|E2 DUP1|E3 ABR|E4 NGR|E5 LNOT|E6 IND B|E7 INC B
        E8 EQSTR U U|E9 LESTR U U|EA GESTR U U|EB ASTR U U|EC CSTR|ED INCI|EE DECI|EF SCIP1 U|F0 SCIP2 U
        F1 TJP S|F2 LDCRL B|F3 LDRL|F4 STRL
        """;

    private static readonly PSystemOpcode?[] s_opcodes = Opcodes();

    /// <summary>
    ///  Finds an opcode.
    /// </summary>
    /// <param name="code">Its byte.</param>
    /// <returns>The opcode, or null for one IV.0 doesn't have.</returns>
    public static PSystemOpcode? Opcode(byte code) => s_opcodes[code];

    /// <summary>
    ///  Decodes a p-code.
    /// </summary>
    /// <param name="read">Reads the byte at an offset.</param>
    /// <param name="offset">The p-code's offset.</param>
    /// <returns>The instruction, or null for an opcode IV.0 doesn't have.</returns>
    public static PSystemInstruction? Decode(Func<int, byte> read, int offset)
    {
        ArgumentNullException.ThrowIfNull(read);
        if (Opcode(read(offset)) is not { } opcode) { return null; }

        int at = offset + 1;
        int[] operands = new int[opcode.Operands.Count];
        for (int index = 0; index < operands.Length; index++)
        {
            switch (opcode.Operands[index])
            {
                case PSystemOperand.Byte:
                    operands[index] = read(at++);
                    break;
                case PSystemOperand.Big:
                    operands[index] = Big();
                    break;
                case PSystemOperand.Word:
                    operands[index] = Word();
                    break;
                case PSystemOperand.ShortJump:
                    int near = (sbyte)read(at++);
                    operands[index] = at + near;
                    break;
                case PSystemOperand.LongJump:
                    int far = Word();
                    operands[index] = at + far;
                    break;
                case PSystemOperand.Skipped:
                    operands[index] = read(at++);
                    at += operands[index];
                    break;
            }
        }

        return new(offset, opcode, at - offset, operands);

        int Big()
        {
            int high = read(at++);
            return high < 0x80 ? high : ((high & 0x7F) << 8) | read(at++);
        }

        int Word()
        {
            int low = read(at++);
            return (short)(low | (read(at++) << 8));
        }
    }

    private static PSystemOpcode?[] Opcodes()
    {
        PSystemOpcode?[] opcodes = new PSystemOpcode?[256];
        for (int number = 0; number < 0x20; number++) { Add(number, $"SLDC {number}"); }
        for (int number = 0; number < 16; number++)
        {
            Add(0x20 + number, $"SLDL{number + 1}");
            Add(0x30 + number, $"SLDO{number + 1}");
        }

        for (int number = 0; number < 8; number++)
        {
            Add(0x60 + number, $"SLLA{number + 1}");
            Add(0x68 + number, $"SSTL{number + 1}");
            Add(0x70 + number, $"SCXG{number + 1}", PSystemOperand.Byte);
            Add(0x78 + number, $"SIND{number}");
        }

        const StringSplitOptions Trimmed = StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries;
        foreach (string entry in Table.Split(['|', '\r', '\n'], Trimmed))
        {
            string[] parts = entry.Split(' ');
            int code = int.Parse(parts[0], NumberStyles.HexNumber, CultureInfo.InvariantCulture);
            Add(code, parts[1], [.. parts.Skip(2).Select(Operand)]);
        }

        return opcodes;

        void Add(int code, string mnemonic, params PSystemOperand[] operands) =>
            opcodes[code] = new((byte)code, mnemonic, operands);
    }

    private static PSystemOperand Operand(string letter) => letter switch
    {
        "U" => PSystemOperand.Byte,
        "B" => PSystemOperand.Big,
        "W" => PSystemOperand.Word,
        "S" => PSystemOperand.ShortJump,
        "L" => PSystemOperand.LongJump,
        "K" => PSystemOperand.Skipped,
        _ => throw new InvalidOperationException($"No parameter is {letter}.")
    };
}
