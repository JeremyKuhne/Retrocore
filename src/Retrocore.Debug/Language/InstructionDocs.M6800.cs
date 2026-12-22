// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Retrocore.Cpu.M6800;
using Retrocore.Isa;

namespace Retrocore.Debug.Language;

internal static partial class InstructionDocs
{
    private static readonly Dictionary<string, string> s_m6800 = new(StringComparer.OrdinalIgnoreCase)
    {
        ["ABA"] = "Adds B to A.",
        ["CBA"] = "Compares A with B (A - B).",
        ["CLC"] = "Clears the carry.",
        ["CLI"] = "Clears the interrupt mask, allowing IRQ.",
        ["CLV"] = "Clears overflow.",
        ["CPX"] = "Compares X with a 16-bit value. N and V reflect the high-byte subtraction without the low-byte borrow; Z reflects both bytes.",
        ["DES"] = "Decrements S.",
        ["DEX"] = "Decrements X.",
        ["INS"] = "Increments S.",
        ["INX"] = "Increments X.",
        ["LDAA"] = "Loads A from memory or an immediate value.",
        ["LDAB"] = "Loads B from memory or an immediate value.",
        ["LDS"] = "Loads S from memory or an immediate value.",
        ["ORAA"] = "ORs memory or an immediate value into A.",
        ["ORAB"] = "ORs memory or an immediate value into B.",
        ["PSHA"] = "Pushes A onto the stack.",
        ["PSHB"] = "Pushes B onto the stack.",
        ["PULA"] = "Pulls A from the stack.",
        ["PULB"] = "Pulls B from the stack.",
        ["RTI"] = "Returns from an interrupt: pulls CC, B, A, X, and PC from the stack.",
        ["SBA"] = "Subtracts B from A.",
        ["SEC"] = "Sets the carry.",
        ["SEI"] = "Sets the interrupt mask, masking IRQ.",
        ["SEV"] = "Sets overflow.",
        ["STAA"] = "Stores A to memory.",
        ["STAB"] = "Stores B to memory.",
        ["SWI"] = "Stacks PC, X, A, B and CC, masks IRQ, and jumps through the vector at $FFFA.",
        ["TAB"] = "Copies A to B.",
        ["TAP"] = "Copies A's condition bits to CC.",
        ["TBA"] = "Copies B to A.",
        ["TPA"] = "Copies CC to A, with bits 7 and 6 set.",
        ["TSX"] = "Copies S plus one to X.",
        ["TXS"] = "Copies X minus one to S.",
        ["WAI"] = "Stacks PC, X, A, B and CC, then waits for an unmasked interrupt."
    };

    // Where the MC6801 adds or changes an instruction the 6809's documentation does not describe for it.
    private static readonly Dictionary<string, string> s_m6801 = new(StringComparer.OrdinalIgnoreCase)
    {
        ["ASLD"] = "Shifts D (A:B) left one bit; C takes bit 15.",
        ["CPX"] = "Compares X with a 16-bit value (X - value), setting N, Z, V and C from the full 16-bit subtraction.",
        ["LSRD"] = "Shifts D (A:B) right one bit, clearing bit 15; C takes bit 0.",
        ["PSHX"] = "Pushes X onto the stack, low byte first.",
        ["PULX"] = "Pulls X from the stack, high byte first."
    };

    // What the HD6301V1 adds to the MC6801's instructions.
    private static readonly Dictionary<string, string> s_hd6301 = new(StringComparer.OrdinalIgnoreCase)
    {
        ["AIM"] = "ANDs an immediate value into a byte of memory.",
        ["EIM"] = "Exclusive-ORs an immediate value into a byte of memory.",
        ["OIM"] = "ORs an immediate value into a byte of memory.",
        ["SLP"] = "Stops the processor until an interrupt request or a reset; the timer and the serial interface go on.",
        ["TIM"] = "ANDs an immediate value with a byte of memory for the flags alone.",
        ["XGDX"] = "Exchanges D (A:B) and X."
    };

    private static string? M6800Summary(string mnemonic, InstructionSet set)
    {
        if (set.GetMnemonic(mnemonic) == InstructionSet.UnknownMnemonic) { return null; }
        if (set.Name == M6800Isa.HD6301Name && s_hd6301.TryGetValue(mnemonic, out string? hd6301))
        {
            return hd6301;
        }

        if (set.Name is M6800Isa.M6801Name or M6800Isa.HD6301Name && s_m6801.TryGetValue(mnemonic, out string? m6801))
        {
            return m6801;
        }

        return s_m6800.TryGetValue(mnemonic, out string? summary) || s_m6809.TryGetValue(mnemonic, out summary)
            ? summary
            : null;
    }

    private static string? DescribeM6800(string mnemonic, InstructionSet set)
    {
        string? summary = M6800Summary(mnemonic, set);
        if (summary is null) { return null; }
        int id = set.GetMnemonic(mnemonic);
        List<string> rows = [];
        for (int index = 0; index < set.Encodings.Count; index++)
        {
            IsaEncoding encoding = set.GetEncoding(index);
            if (encoding.Mnemonic != id || !set.TryGet(id, encoding.Form, out int canonical) || canonical != index)
            {
                continue;
            }

            OperandForm form = set.GetForm(encoding.Form);
            string mode = form.Name switch
            {
                "Implied" => "inherent",
                "Immediate8" => "immediate `#n`",
                "Immediate16" => "immediate `#nn`",
                "Direct" => "direct `addr`",
                "Indexed" => "indexed `offset,X`",
                "Extended" => "extended `addr`",
                "ImmediateDirect" => "direct `#n,addr`",
                "ImmediateIndexed" => "indexed `#n,offset,X`",
                "Relative8" => "relative `label`",
                _ => form.Name
            };

            rows.Add($"| {mode} | `{M6809Bytes(encoding, form)}` | {encoding.Cycles.ToString(CultureInfo.InvariantCulture)} | {EncodingFlags(set, index)} |");
        }

        string header = "| Mode | Opcode | Cycles | Flags |\n| --- | --- | --- | --- |";
        string table = rows.Count == 0 ? "" : $"\n\n{header}\n{string.Join('\n', rows)}";
        return $"**{mnemonic.ToUpperInvariant()}**: {summary}\n\nFlags: {MnemonicFlags(mnemonic, set)}{table}";
    }
}
