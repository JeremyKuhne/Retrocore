// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Retrocore.Isa;

namespace Retrocore.Debug.Language;

internal static partial class InstructionDocs
{
    // Where the MELPS 740 adds an instruction, or has one that the 6502's documentation does not describe for it. The
    // seven that can work on memory in place of A do so with the T flag set.
    private static readonly Dictionary<string, string> s_m740 = new(StringComparer.OrdinalIgnoreCase)
    {
        ["ADC"] = "Adds memory and the carry to A, or to the zero-page byte X points at when T is set.",
        ["AND"] = "ANDs memory into A, or into the zero-page byte X points at when T is set.",
        ["BBC"] = "Branches when a bit of A or of a zero-page byte is clear.",
        ["BBS"] = "Branches when a bit of A or of a zero-page byte is set.",
        ["BIT"] = "Tests memory against A: Z from A AND memory; N and V from memory's bits 7 and 6.",
        ["BRA"] = "Branches always.",
        ["BRK"] = "Software interrupt: pushes PC+2 and PS with B set, then jumps through the chip's BRK vector.",
        ["CLB"] = "Clears a bit of A or of a zero-page byte.",
        ["CLT"] = "Clears T, so that the accumulator's instructions work on A.",
        ["CMP"] = "Compares A, or the zero-page byte X points at when T is set, with memory.",
        ["COM"] = "Inverts the bits of a zero-page byte.",
        ["DEC"] = "Decrements memory or A.",
        ["EOR"] = "Exclusive-ORs memory into A, or into the zero-page byte X points at when T is set.",
        ["FST"] = "Connects the clock oscillator's output to the XOUTF pin.",
        ["INC"] = "Increments memory or A.",
        ["JSR"] = "Pushes the return address minus one and jumps to a subroutine.",
        ["LDA"] = "Loads A, or the zero-page byte X points at when T is set, from memory.",
        ["LDM"] = "Stores an immediate value in a zero-page byte.",
        ["ORA"] = "ORs memory into A, or into the zero-page byte X points at when T is set.",
        ["PHP"] = "Pushes PS.",
        ["PLP"] = "Pulls PS.",
        ["RRF"] = "Rotates a zero-page byte by four bits, which swaps its two digits.",
        ["RTI"] = "Returns from an interrupt: pulls PS, then PC.",
        ["SBC"] = "Subtracts memory and the borrow (the inverted carry) from A, or from the zero-page byte X points at when T is set.",
        ["SEB"] = "Sets a bit of A or of a zero-page byte.",
        ["SET"] = "Sets T, so that the accumulator's instructions work on the zero-page byte X points at.",
        ["SLW"] = "Disconnects the clock oscillator's output from the XOUTF pin.",
        ["STP"] = "Stops the chip's clock until an interrupt or a reset.",
        ["TST"] = "Tests a zero-page byte for the N and Z flags."
    };

    private static string? M740Summary(string mnemonic, InstructionSet set) =>
        set.GetMnemonic(mnemonic) == InstructionSet.UnknownMnemonic
            ? null
            : s_m740.TryGetValue(mnemonic, out string? summary) || s_docs.TryGetValue(mnemonic, out summary)
                ? summary
                : null;

    private static string? DescribeM740(string mnemonic, InstructionSet set)
    {
        if (M740Summary(mnemonic, set) is not { } summary) { return null; }
        int id = set.GetMnemonic(mnemonic);
        List<string> rows = [];
        HashSet<(int Form, byte Opcode)> seen = [];
        for (int index = 0; index < set.Encodings.Count; index++)
        {
            IsaEncoding encoding = set.GetEncoding(index);
            OperandForm form = set.GetForm(encoding.Form);

            // A bit number in the opcode makes eight encodings of one form, which share a row.
            int bits = form.OpcodeField >= 0 ? 0x1F : 0xFF;
            byte opcode = (byte)(encoding.OpcodeByte(0) & bits);
            if (encoding.Mnemonic != id || !seen.Add((encoding.Form, opcode))) { continue; }

            string mode = form.Name switch
            {
                "AccumulatorBit" => "bit of A `bit,a`",
                "AccumulatorBitRelative" => "bit of A, relative `bit,a,label`",
                "SpecialPage" => "special page `\\addr`",
                "ZeroPageBit" => "bit of the zero page `bit,zp`",
                "ZeroPageBitRelative" => "bit of the zero page, relative `bit,zp,label`",
                "ZeroPageImmediate" => "zero page `#value,zp`",
                _ => Syntax(Enum.Parse<AddressMode>(form.Name))
            };

            string code = $"${encoding.OpcodeByte(0).ToString("X2", CultureInfo.InvariantCulture)}";
            if (bits != 0xFF) { code += " + $20 × bit"; }
            string cycles = encoding.Cycles == encoding.CyclesTaken
                ? $"{encoding.Cycles}"
                : $"{encoding.CyclesTaken}/{encoding.Cycles}";

            rows.Add($"| {mode} | {code} | {cycles} | {EncodingFlags(set, index)} |");
        }

        string table = $"| Mode | Opcode | Cycles | Flags |\n| --- | --- | --- | --- |\n{string.Join('\n', rows)}";
        return $"**{mnemonic.ToUpperInvariant()}**: {summary}\n\nFlags: {MnemonicFlags(mnemonic, set)}\n\n{table}";
    }
}
