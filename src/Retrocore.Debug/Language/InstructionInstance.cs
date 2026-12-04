// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Isa;
using System.Globalization;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;

namespace Retrocore.Debug.Language;

/// <summary>
///  Describes one assembled 6502 family instruction for a hover: what this instruction, with its operand, does, rather
///  than every form of its mnemonic.
/// </summary>
/// <remarks>
///  <para>
///   The instruction is decoded from the bytes its line assembled to, so its addressing mode, operand value, branch
///   target and cycles are the assembler's. A line in a macro's body assembles once for each expansion; the first is
///   described, and each expansion's address is listed.
///  </para>
/// </remarks>
internal static partial class InstructionInstance
{
    /// <summary>
    ///  The command that shows every form of a mnemonic, which the hover links to.
    /// </summary>
    internal const string ModesCommand = "retrocore.instructionModes";

    private const int MostAddressesListed = 8;

    /// <summary>
    ///  Describes the instruction a line assembled to.
    /// </summary>
    /// <param name="analysis">The analysis of the target the line is in.</param>
    /// <param name="target">The target's name.</param>
    /// <param name="otherBuilds">Counts the other analyses that assemble the line; asked only when describing.</param>
    /// <param name="path">The line's file.</param>
    /// <param name="line">The zero-based line.</param>
    /// <param name="mnemonic">The mnemonic under the cursor.</param>
    /// <param name="text">The line's text now, which an earlier build's analysis may not have.</param>
    /// <returns>
    ///  Markdown text; null where the line assembled no 6502 family instruction with that mnemonic, so the hover
    ///  describes the mnemonic instead.
    /// </returns>
    internal static string? Describe(
        SourceAnalysis analysis,
        string target,
        Func<int> otherBuilds,
        string path,
        int line,
        string mnemonic,
        string text)
    {
        string[] analyzed = analysis.LinesOf(path);
        if (line >= analyzed.Length || analyzed[line].TrimEnd('\r') != text.TrimEnd('\r')) { return null; }
        List<AssemblySourceMapEntry> entries = Statements(analysis, path, line);
        if (entries.Count == 0) { return null; }
        AssemblySourceMapEntry first = entries[0];
        if (Decode(analysis, first) is not { } instruction
            || !instruction.Mnemonic.Equals(mnemonic, StringComparison.OrdinalIgnoreCase))
        {
            return null;
        }

        InstructionSet set = instruction.InstructionSet;
        AddressMode mode = instruction.OpCode.AddressMode;
        string operand = first.Operand.Trim();
        bool branch = instruction.Form.RelativeField >= 0;
        List<string> sections = [];

        string header = $"**{instruction.Mnemonic}**{(operand.Length == 0 ? "" : $" {Code(operand)}")} · {InstructionDocs.ModeName(mode)}";
        string? summary = InstructionDocs.Brief(instruction.Mnemonic, set)?.Summary;
        sections.Add(summary is null ? header : $"{header}\n\n{summary}");

        if (branch)
        {
            sections.Add(Branch(analysis, entries, instruction, operand));
        }
        else if (OperandLine(instruction, mode, operand) is { } value)
        {
            sections.Add(value);
        }

        if (!branch) { sections.Add(Flags(instruction, mode, operand)); }
        sections.Add(Encoding(analysis, entries, instruction, target, otherBuilds));
        sections.Add(ModesLink(instruction.Mnemonic, set));
        return string.Join("\n\n", sections);
    }

    /// <summary>
    ///  Gets the link to every form of a mnemonic, which runs <see cref="ModesCommand"/>.
    /// </summary>
    /// <param name="mnemonic">The mnemonic.</param>
    /// <param name="set">The CPU.</param>
    /// <returns>The Markdown link.</returns>
    internal static string ModesLink(string mnemonic, InstructionSet set)
    {
        string arguments = new JsonArray(mnemonic.ToUpperInvariant(), set.Name).ToJsonString();
        return $"[All {mnemonic.ToUpperInvariant()} modes](command:{ModesCommand}?{Uri.EscapeDataString(arguments)})";
    }

    // The statements written at the line itself, not through a macro it invokes: one, or one per expansion of the
    // macro whose body the line is in.
    private static List<AssemblySourceMapEntry> Statements(SourceAnalysis analysis, string path, int line) =>
        [.. analysis.Result.SourceMap.Where(entry => entry.Size != 0
            && entry.Location is { } location
            && location.Line == line
            && string.Equals(Path.GetFullPath(location.Path), path, StringComparison.OrdinalIgnoreCase))];

    private static ReadOnlySpan<byte> Bytes(SourceAnalysis analysis, AssemblySourceMapEntry entry) =>
        analysis.Result.Sections[entry.Section].Bytes.Span.Slice(entry.Offset, entry.Size);

    // The 6502 family instruction a statement wrote, or null for data (even data whose bytes decode as an instruction,
    // as .byte $C9,$05 does) or another CPU's.
    private static DisassembledInstruction? Decode(SourceAnalysis analysis, AssemblySourceMapEntry entry)
    {
        if (entry.InstructionSet is not { IsMacroOnly: false } set
            || !ReferenceEquals(set.Description, M6502Isa.Description)
            || !Disassembler.TryDecode(Bytes(analysis, entry), (ushort)entry.Address, set, out DisassembledInstruction instruction)
            || instruction.Size != entry.Size
            || !WrittenAs(entry, instruction))
        {
            return null;
        }

        return instruction;
    }

    // Whether a statement was written as the instruction it assembled to: its operation is the mnemonic, with any width
    // suffix such as LDA.W.
    private static bool WrittenAs(AssemblySourceMapEntry entry, in DisassembledInstruction instruction)
    {
        string operation = entry.Operation;
        int suffix = operation.IndexOf('.', 1);
        if (suffix > 0) { operation = operation[..suffix]; }
        return operation.Equals(instruction.Mnemonic, StringComparison.OrdinalIgnoreCase);
    }

    // What the operand is, where the line names it: an immediate's value in each base, and as a character; a
    // symbol's or expression's address. A literal address says nothing the header does not.
    private static string? OperandLine(in DisassembledInstruction instruction, AddressMode mode, string operand)
    {
        string expression = Expression(operand);
        if (mode is AddressMode.Implied or AddressMode.Accumulator or AddressMode.Stack) { return null; }
        if (mode == AddressMode.Immediate)
        {
            byte value = (byte)instruction.Operand;
            string named = IsLiteral(expression) ? "" : $"{Code(expression)} = ";
            return $"Value: {named}{Code(Hex(value, 2))} = {value.ToString(CultureInfo.InvariantCulture)}{Character(value)}";
        }

        if (expression.Length == 0 || IsLiteral(expression)) { return null; }
        bool zeroPage = mode.ToString().StartsWith("ZeroPage", StringComparison.Ordinal);

        string address = $"{Code(expression)} = {Code(Hex(instruction.Operand, zeroPage ? 2 : 4))}";
        return mode switch
        {
            AddressMode.ZeroPageIndexedX or AddressMode.AbsoluteIndexedX => $"Address: {address} + X",
            AddressMode.ZeroPageIndexedY or AddressMode.AbsoluteIndexedY => $"Address: {address} + Y",
            AddressMode.AbsoluteIndirect or AddressMode.ZeroPageIndirect => $"Pointer at: {address}",
            AddressMode.ZeroPageIndexedIndirect or AddressMode.AbsoluteIndexedIndirect => $"Pointer at: {address} + X",
            AddressMode.ZeroPageIndirectIndexedY => $"Pointer at: {address}, plus Y to the address it holds",
            _ when instruction.Flow is DisassemblyFlow.Jump or DisassemblyFlow.Call => $"Target: {address}",
            _ => $"Address: {address}"
        };
    }

    // A branch's target and offset, and when it is taken in terms of the compare or subtraction just before it, where
    // every expansion says the same; the target's address only where the line assembled once, as each expansion has
    // its own.
    private static string Branch(
        SourceAnalysis analysis,
        List<AssemblySourceMapEntry> entries,
        in DisassembledInstruction instruction,
        string operand)
    {
        // A bit branch's operand is the zero-page byte, then the target.
        int comma = operand.LastIndexOf(',');
        string expression = instruction.OpCode.AddressMode == AddressMode.ZeroPageRelative && comma >= 0
            ? operand[(comma + 1)..].Trim()
            : operand;

        List<AssemblySourceMapEntry> placed = [.. entries.DistinctBy(entry => entry.Address)];
        ushort target = instruction.RelativeTarget ?? 0;
        int offset = (sbyte)instruction.GetByte(instruction.Size - 1);
        bool named = expression.Length != 0 && !IsLiteral(expression);
        List<string> names = [];
        if (named) { names.Add(Code(expression)); }
        if (placed.Count == 1 || !named) { names.Add(Code(Hex(target, 4))); }
        string text = $"Target: {string.Join(" = ", names)} (offset {offset.ToString("+0;-0;0", CultureInfo.InvariantCulture)})";
        string branch = instruction.InstructionName;
        List<string?> conditions = [.. placed.Select(entry => Condition(analysis, entry, branch)).Distinct()];
        return conditions is [{ } condition] ? $"{condition}\n\n{text}" : text;
    }

    // When a branch is taken, from the CMP, CPX, CPY or SBC just before it; null where something else sets the flags
    // it tests, a label or routine at the branch lets other code reach it with other flags, or data before the setter
    // could run it as an operand (the skip trick's .byte $2C).
    private static string? Condition(SourceAnalysis analysis, AssemblySourceMapEntry entry, string branch)
    {
        AssemblySourceMapEntry? previous = null;
        foreach (AssemblySourceMapEntry candidate in analysis.Result.SourceMap)
        {
            if (candidate.Section != entry.Section) { continue; }
            if (candidate.Address == entry.Address && NamesAddress(candidate)) { return null; }
            if (candidate.Size != 0
                && candidate.Address + candidate.Size == entry.Address
                && candidate.Offset + candidate.Size == entry.Offset)
            {
                previous = candidate;
            }
        }

        if (previous is null || Decode(analysis, previous) is not { } setter || Skipped(analysis, previous, setter))
        {
            return null;
        }

        string? register = Compared(setter.InstructionName);
        string operand = Phrase(setter, setter.OpCode.AddressMode, previous.Operand.Trim());
        string? condition = register is not null
            ? AfterCompare(branch, register, operand)
            : setter.InstructionName == "SBC" ? AfterSubtract(branch, BinaryFlags(setter)) : null;

        if (condition is null) { return null; }
        string source = previous.Operand.Trim().Length == 0 ? previous.Operation : $"{previous.Operation} {previous.Operand.Trim()}";
        return $"After {Code(source)}, taken when {condition}.";
    }

    // Whether a statement names its address, so that other code can reach it: a label of any kind, or a .proc.
    private static bool NamesAddress(AssemblySourceMapEntry entry) =>
        entry.Label is not null || entry.Operation.Equals(".proc", StringComparison.OrdinalIgnoreCase);

    // Whether data just before an instruction could run it as an operand: a last byte or two that decode as an
    // instruction reaching into it, as .byte $2C makes a BIT absolute of the next two bytes.
    private static bool Skipped(SourceAnalysis analysis, AssemblySourceMapEntry entry, in DisassembledInstruction instruction)
    {
        InstructionSet set = instruction.InstructionSet;
        foreach (AssemblySourceMapEntry before in analysis.Result.SourceMap)
        {
            if (before.Section != entry.Section
                || before.Size == 0
                || before.Address + before.Size != entry.Address
                || before.Offset + before.Size != entry.Offset
                || Decode(analysis, before) is not null)
            {
                continue;
            }

            ReadOnlySpan<byte> data = Bytes(analysis, before);
            ReadOnlySpan<byte> code = Bytes(analysis, entry);
            for (int back = 1; back <= Math.Min(2, data.Length); back++)
            {
                byte[] bytes = [.. data[^back..], .. code];
                if (Disassembler.TryDecode(bytes, (ushort)(entry.Address - back), set, out DisassembledInstruction spanning)
                    && spanning.Size > back)
                {
                    return true;
                }
            }
        }

        return false;
    }

    // When a branch after a compare is taken; null for one that tests V, which a compare leaves.
    private static string? AfterCompare(string branch, string register, string operand) => branch switch
    {
        "BCC" => $"{register} < {operand} (unsigned)",
        "BCS" => $"{register} ≥ {operand} (unsigned)",
        "BEQ" => $"{register} = {operand}",
        "BNE" => $"{register} ≠ {operand}",
        "BMI" => $"bit 7 of {register} − {operand} is set",
        "BPL" => $"bit 7 of {register} − {operand} is clear",
        _ => null
    };

    // When a branch after SBC is taken; on the NMOS 6502, the flags other than carry hold only in binary mode.
    private static string? AfterSubtract(string branch, bool binaryOnly)
    {
        string binary = binaryOnly ? ", in binary mode" : "";
        return branch switch
        {
            "BCC" => "the subtraction borrowed",
            "BCS" => "the subtraction did not borrow",
            "BEQ" => $"the result is zero{binary}",
            "BNE" => $"the result is not zero{binary}",
            "BMI" => $"bit 7 of the result is set{binary}",
            "BPL" => $"bit 7 of the result is clear{binary}",
            "BVS" => $"the signed result overflowed{binary}",
            "BVC" => $"the signed result did not overflow{binary}",
            _ => null
        };
    }

    // Whether an add or subtract sets negative, overflow and zero from its binary result even in decimal mode, as the
    // NMOS 6502's ADC and SBC (and the undocumented ARR, ISC and RRA that use them) do; the 65C02 corrects them.
    private static bool BinaryFlags(in DisassembledInstruction instruction) =>
        instruction.InstructionName is "ADC" or "SBC" or "ARR" or "ISC" or "RRA"
            && M6502Isa.VariantOf(instruction.InstructionSet) == ProcessorVariant.Mos6502;

    // The register a compare compares, or null for another instruction.
    private static string? Compared(string instruction) => instruction switch
    {
        "CMP" => "A",
        "CPX" => "X",
        "CPY" => "Y",
        _ => null
    };

    // An operand as a flag's or condition's meaning names it: an immediate's value; the byte at one address; else
    // memory.
    private static string Phrase(in DisassembledInstruction instruction, AddressMode mode, string operand)
    {
        string expression = Expression(operand);
        if (mode == AddressMode.Immediate)
        {
            return Code(expression.Length == 0 ? Hex((byte)instruction.Operand, 2) : expression);
        }

        return mode is AddressMode.ZeroPage or AddressMode.Absolute && expression.Length != 0
            ? $"the byte at {Code(expression)}"
            : "memory";
    }

    // Each flag the instruction changes and what it says afterward, in the flags line's order; flags that say the same
    // thing share a line.
    private static string Flags(in DisassembledInstruction instruction, AddressMode mode, string operand)
    {
        InstructionSet set = instruction.InstructionSet;
        bool binaryOnly = BinaryFlags(instruction);
        InstructionEffects effects = instruction.Effects;
        int changed = effects.FlagsWritten | effects.FlagsMayWrite;
        string name = instruction.InstructionName;
        string register = Compared(name) ?? "A";
        string value = Phrase(instruction, mode, operand);

        List<(string Letters, string? Meaning)> lines = [];
        foreach (IsaFlag flag in set.Description.Flags)
        {
            if (flag.Words.Count == 0 || (changed & (1 << flag.Bit)) == 0) { continue; }
            string letter = flag.Name.Replace("/", "", StringComparison.Ordinal);
            string? meaning = Meaning(name, letter, register, value);
            if (meaning is not null && letter is "N" or "V" or "Z" && binaryOnly) { meaning += ", in binary mode"; }
            int same = lines.FindIndex(existing => existing.Meaning is not null && existing.Meaning == meaning);
            if (same >= 0) { lines[same] = ($"{lines[same].Letters} {letter}", meaning); }
            else { lines.Add((letter, meaning)); }
        }

        if (lines.Count == 0) { return "Changes no flags."; }
        return string.Join('\n', lines.Select(line => line.Meaning is null ? $"- **{line.Letters}**" : $"- **{line.Letters}**: {line.Meaning}"));
    }

    // What a flag says after an instruction, or null where there is nothing short to say.
    private static string? Meaning(string instruction, string flag, string register, string value) => (instruction, flag) switch
    {
        ("CMP" or "CPX" or "CPY", "C") => $"set if {register} ≥ {value} (unsigned)",
        ("CMP" or "CPX" or "CPY", "Z") => $"set if {register} = {value}",
        ("CMP" or "CPX" or "CPY", "N") => $"bit 7 of {register} − {value}",
        ("ADC", "C") => "set if the sum carries out of bit 7",
        ("SBC", "C") => "set if the subtraction did not borrow",
        ("ADC" or "SBC", "V") => "set if the signed result overflows",
        ("ASL" or "ROL", "C") => "the old bit 7",
        ("LSR" or "ROR", "C") => "the old bit 0",
        ("BIT" or "TRB" or "TSB", "Z") => $"set if A AND {value} is zero",
        ("BIT", "N") => $"bit 7 of {value}",
        ("BIT", "V") => $"bit 6 of {value}",
        ("PLP" or "RTI", _) => "pulled from the stack",
        ("CLC" or "CLD" or "CLI" or "CLV", _) => "cleared",
        ("SEC" or "SED" or "SEI", _) => "set",
        ("BRK", "I") => "set",
        ("BRK", "D") => "cleared",
        (_, "Z") => "set if the result is zero",
        (_, "N") => "bit 7 of the result",
        _ => null
    };

    // The bytes, size and cycles, and where the line assembled: each expansion's address in this target, and how
    // many other builds also assemble it.
    private static string Encoding(
        SourceAnalysis analysis,
        List<AssemblySourceMapEntry> entries,
        in DisassembledInstruction instruction,
        string target,
        Func<int> otherBuilds)
    {
        string bytes = Hexes(Bytes(analysis, entries[0]));
        List<string> parts = [Code(bytes), instruction.Size == 1 ? "1 byte" : $"{instruction.Size} bytes"];
        if (InstructionCycles.Of(instruction) is { } cycles)
        {
            string text = cycles.Cycles == cycles.Taken
                ? $"{cycles.Cycles} cycles"
                : $"{cycles.Cycles} cycles, {cycles.Taken} taken";

            if (InstructionCycles.AcrossPage(instruction) is { } across) { text += $", {across} across a page"; }
            parts.Add(text);
        }

        string encoding = string.Join(" · ", parts);
        List<AssemblySourceMapEntry> placed = [.. entries.DistinctBy(entry => entry.Address)];
        bool same = placed.All(entry => Hexes(Bytes(analysis, entry)) == bytes);
        IEnumerable<string> addresses = placed.Take(MostAddressesListed).Select(entry => same
            ? Code(Hex(entry.Address, 4))
            : $"{Code(Hex(entry.Address, 4))} ({Code(Hexes(Bytes(analysis, entry)))})");

        string more = placed.Count > MostAddressesListed ? $" and {placed.Count - MostAddressesListed} more" : "";
        string expansions = placed.Count > 1 ? $", {placed.Count} expansions" : "";
        int others = otherBuilds();
        string elsewhere = others == 0 ? "" : $"; also in {others} other build{(others == 1 ? "" : "s")}";
        return $"{encoding}\n\nAt {string.Join(", ", addresses)}{more} in {target}{expansions}{elsewhere}";
    }

    // An operand's value or address: without #, a width prefix, parentheses or an index register.
    private static string Expression(string operand)
    {
        string text = operand.Trim().TrimStart('#').Trim();
        text = WidthPrefix().Replace(text, "");
        text = IndexSuffix().Replace(text, "");
        if (text.StartsWith('(') && Closing(text) == text.Length - 1) { text = text[1..^1].Trim(); }
        return IndexSuffix().Replace(text, "");
    }

    // The index of the parenthesis that closes the one a text starts with, or -1.
    private static int Closing(string text)
    {
        int depth = 0;
        for (int index = 0; index < text.Length; index++)
        {
            if (text[index] == '(') { depth++; }
            else if (text[index] == ')' && --depth == 0) { return index; }
        }

        return -1;
    }

    private static bool IsLiteral(string expression) => Literal().IsMatch(expression);

    // A printable character, or one with bit 7 set as the Apple II's text has them.
    private static string Character(byte value)
    {
        int character = value & 0x7F;
        if (character < 0x20 || character == 0x7F) { return ""; }
        string text = Code($"'{(char)character}'");
        return value >= 0x80 ? $" = {text} with bit 7 set" : $" = {text}";
    }

    private static string Hex(int value, int digits) => "$" + value.ToString($"X{digits}", CultureInfo.InvariantCulture);

    private static string Hexes(ReadOnlySpan<byte> bytes) =>
        string.Join(' ', bytes.ToArray().Select(value => value.ToString("X2", CultureInfo.InvariantCulture)));

    // Inline code, fenced past any backticks the text has.
    private static string Code(string text)
    {
        string fence = text.Contains('`', StringComparison.Ordinal) ? "``" : "`";
        string pad = text.StartsWith('`') || text.EndsWith('`') ? " " : "";
        return $"{fence}{pad}{text}{pad}{fence}";
    }

    [GeneratedRegex(@"^[aAzZ]:(?!:)")]
    private static partial Regex WidthPrefix();

    [GeneratedRegex(@"\s*,\s*[xXyY]\s*$")]
    private static partial Regex IndexSuffix();

    [GeneratedRegex(@"^(?:\$[0-9A-Fa-f]+|0[xX][0-9A-Fa-f]+|%[01]+|[0-9]+)$")]
    private static partial Regex Literal();
}
