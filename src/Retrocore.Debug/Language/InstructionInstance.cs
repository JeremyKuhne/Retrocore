// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.I8080;
using Retrocore.Cpu.Z80;
using Retrocore.Isa;
using System.Globalization;

namespace Retrocore.Debug.Language;

/// <summary>
///  Describes one assembled instruction for a hover: what this instruction, with its operand, does, rather than every
///  form of its mnemonic.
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
    ///  Markdown text; null where the line assembled no supported instruction with that mnemonic, so the hover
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
            || instruction.InstructionSet.GetMnemonic(mnemonic) != instruction.Encoding.Mnemonic)
        {
            return null;
        }

        InstructionSet set = instruction.InstructionSet;
        bool m6502 = ReferenceEquals(set.Description, M6502Isa.Description);
        AddressMode mode = m6502 ? instruction.OpCode.AddressMode : default;
        string operand = first.Operand.Trim();
        bool branch = instruction.Form.RelativeField >= 0 || (!m6502 && instruction.Effects.ConditionFlags != 0);
        List<string> sections = [];

        string writtenMnemonic = mnemonic.ToUpperInvariant();
        string header = $"**{writtenMnemonic}**{(operand.Length == 0 ? "" : $" {Code(operand)}")} · {(m6502 ? InstructionDocs.ModeName(mode) : ModeName(instruction))}";
        string? summary = InstructionDocs.Brief(writtenMnemonic, set)?.Summary ?? InstructionDocs.Brief(instruction.Mnemonic, set)?.Summary;
        sections.Add(summary is null ? header : $"{header}\n\n{summary}");

        if (branch)
        {
            sections.Add(m6502 ? Branch(analysis, entries, instruction, operand) : OtherBranch(analysis, entries, instruction, operand));
        }
        else if ((m6502 ? OperandLine(instruction, mode, operand) : OtherOperandLine(instruction, operand)) is { } value)
        {
            sections.Add(value);
        }

        if (!branch) { sections.Add(m6502 ? Flags(instruction, mode, operand) : OtherFlags(instruction)); }
        sections.Add(Encoding(analysis, entries, instruction, target, otherBuilds));
        sections.Add(ModesLink(writtenMnemonic, set));
        return string.Join("\n\n", sections);
    }

    // A supported CPU instruction a statement wrote, or null for data (even data whose bytes decode as an instruction,
    // as .byte $C9,$05 does) or an unsupported CPU.
    private static DisassembledInstruction? Decode(SourceAnalysis analysis, AssemblySourceMapEntry entry)
    {
        if (entry.InstructionSet is not { IsMacroOnly: false } set
            || !Supported(set)
            || !Disassembler.TryDecode(Bytes(analysis, entry), (ushort)entry.Address, set, out DisassembledInstruction instruction)
            || instruction.Size != entry.Size
            || !WrittenAs(entry, instruction))
        {
            return null;
        }

        return instruction;
    }

    private static bool Supported(InstructionSet set) =>
        ReferenceEquals(set.Description, M6502Isa.Description)
            || ReferenceEquals(set.Description, Z80Isa.Description)
            || ReferenceEquals(set.Description, I8080Isa.Description)
            || InstructionDocs.IsM6809(set);

    private static DisassembledInstruction? Decode6502(SourceAnalysis analysis, AssemblySourceMapEntry entry) =>
        entry.InstructionSet is { } set && ReferenceEquals(set.Description, M6502Isa.Description)
            ? Decode(analysis, entry)
            : null;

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

        string address = $"{Code(expression)} = {Code(Hex((int)instruction.Operand, zeroPage ? 2 : 4))}";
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

    private static string ModeName(in DisassembledInstruction instruction)
    {
        OperandForm form = instruction.Form;
        if (ConditionalReturn(instruction)) { return "conditional return"; }

        if (InstructionDocs.IsM6809(instruction.InstructionSet))
        {
            return InstructionDocs.M6809ModeText(form);
        }

        if (form.RelativeField >= 0)
        {
            return "relative";
        }

        if (form.Fields.Contains(OperandFieldKind.Restart) || form.Fields.Contains(OperandFieldKind.RestartNumber))
        {
            return "restart";
        }

        if (form.Fields.Contains(OperandFieldKind.BitNumber))
        {
            return "bit operation";
        }

        if (instruction.InstructionName == "PCHL") { return "register-indirect target"; }
        if (instruction.InstructionName is "IN" or "OUT") { return "I/O port"; }
        string name = form.Name;
        if (ReferenceEquals(instruction.InstructionSet.Description, I8080Isa.Description)
            && name is "B" or "D"
            && instruction.InstructionName is "LDAX" or "STAX")
        {
            return "register-indirect memory";
        }

        if (ReferenceEquals(instruction.InstructionSet.Description, Z80Isa.Description))
        {
            if (instruction.InstructionName == "JP" && name is "[HL]" or "[IX]" or "[IY]")
            {
                return "register-indirect target";
            }

            if (name.Contains("[IX", StringComparison.Ordinal) || name.Contains("[IY", StringComparison.Ordinal))
            {
                return "indexed memory";
            }

            if (name.Contains("[nn]", StringComparison.Ordinal) || name.Contains("[n]", StringComparison.Ordinal))
            {
                return "absolute memory";
            }

            if (name.Contains('[', StringComparison.Ordinal)) { return "register-indirect memory"; }
            if (form.FieldCount != 0 && form.Role == OperandRole.None) { return "immediate or register"; }
            return name == "Implied" ? "implied" : "register operands";
        }

        if (form.Role == OperandRole.Memory)
        {
            return instruction.Flow is DisassemblyFlow.Jump or DisassemblyFlow.Call or DisassemblyFlow.ConditionalBranch
                ? "absolute target"
                : "absolute memory";
        }

        if (name == "Implied") { return "implied"; }
        if (name == "M") { return "register-indirect memory"; }
        if (form.Fields.Count == 1 && form.Field(0) is OperandFieldKind.Byte or OperandFieldKind.Word)
        {
            return "immediate";
        }

        return "register operands";
    }

    // Operand-specific information for the Z80, Intel and 6809 forms. Source spelling stays in the heading; where
    // the encoded field can be read unambiguously, show its value or its address without guessing register state.
    private static string? OtherOperandLine(in DisassembledInstruction instruction, string operand)
    {
        OperandForm form = instruction.Form;
        InstructionSet set = instruction.InstructionSet;
        string expression = Expression(operand);

        if (InstructionDocs.IsM6809(set))
        {
            return M6809OperandLine(instruction, operand, expression, form);
        }

        if (instruction.InstructionName == "PCHL") { return "Target: the address in `HL`."; }
        if ((form.Fields.Contains(OperandFieldKind.Restart) || form.Fields.Contains(OperandFieldKind.RestartNumber))
            && instruction.DirectTarget is { } restart)
        {
            return $"Target: {Code(Hex((int)restart, 4))}";
        }

        if (ReferenceEquals(set.Description, Z80Isa.Description)
            && instruction.InstructionName == "JP"
            && form.Name is "[HL]" or "[IX]" or "[IY]")
        {
            return $"Target: the address in {Code(form.Name[1..^1])}.";
        }

        if (form.Name == "M")
        {
            return "Memory operand: `M` (the byte at HL).";
        }

        if (ReferenceEquals(set.Description, I8080Isa.Description)
            && (form.Name is "B" or "D")
            && (instruction.InstructionName is "LDAX" or "STAX"))
        {
            string register = form.Name == "B" ? "BC" : "DE";
            return $"Memory operand: `{form.Name}` (the byte at {register}).";
        }

        if (form.Fields.Count == 1 && form.Field(0) is OperandFieldKind.Byte or OperandFieldKind.Word)
        {
            string field = FirstOperandField(form, operand);
            bool bracketed = field.StartsWith('[') && field.EndsWith(']');
            expression = Expression(bracketed ? field[1..^1] : field);
            int width = form.Field(0) == OperandFieldKind.Byte ? 2 : 4;
            ushort value = (ushort)instruction.Operand;
            bool immediate = form.Role == OperandRole.None
                && instruction.Flow is DisassemblyFlow.Next or DisassemblyFlow.ConditionalBranch
                && !bracketed;

            if (immediate)
            {
                string named = expression.Length == 0 || IsLiteral(expression) ? "" : $"{Code(expression)} = ";
                string text = $"Value: {named}{Code(Hex(value, width))} = {value.ToString(CultureInfo.InvariantCulture)}";
                return form.Field(0) == OperandFieldKind.Byte ? text + Character((byte)value) : text;
            }

            if (form.Role == OperandRole.Memory || instruction.Flow is DisassemblyFlow.Jump or DisassemblyFlow.Call or DisassemblyFlow.ConditionalBranch)
            {
                string named = expression.Length == 0 || IsLiteral(expression) ? "" : $"{Code(expression)} = ";
                string kind = instruction.Flow is DisassemblyFlow.Jump or DisassemblyFlow.Call or DisassemblyFlow.ConditionalBranch
                    ? "Target"
                    : form.Role == OperandRole.Pointer ? "Pointer at" : "Address";

                return $"{kind}: {named}{Code(Hex(value, width))}";
            }
        }

        List<string> fields = [];
        for (int index = 0; index < form.FieldCount; index++)
        {
            OperandFieldKind field = form.Field(index);
            if (field == OperandFieldKind.BitNumber)
            {
                fields.Add($"Bit: {instruction.Field(index)}");
            }
            else if (field == OperandFieldKind.Displacement8)
            {
                fields.Add($"Displacement: {(sbyte)instruction.Field(index):+0;-0;0}");
            }
        }

        if (fields.Count != 0) { return string.Join(" · ", fields); }

        if (operand.Contains('[', StringComparison.Ordinal))
        {
            if (operand.Contains("[IX", StringComparison.OrdinalIgnoreCase) || operand.Contains("[IY", StringComparison.OrdinalIgnoreCase))
            {
                return $"Effective address depends on the index register: {Code(operand)}.";
            }

            if (operand.Contains("[HL]", StringComparison.OrdinalIgnoreCase)
                || operand.Contains("[BC]", StringComparison.OrdinalIgnoreCase)
                || operand.Contains("[DE]", StringComparison.OrdinalIgnoreCase))
            {
                return $"Memory operand: {Code(operand)}.";
            }
        }

        return null;
    }

    private static string? M6809OperandLine(
        in DisassembledInstruction instruction,
        string operand,
        string expression,
        OperandForm form)
    {
        if (form.Name is "Immediate8" or "Immediate16" or "Immediate32")
        {
            int width = form.Name switch { "Immediate8" => 2, "Immediate16" => 4, _ => 8 };
            uint value = instruction.Operand;
            string text = $"Value: {(IsLiteral(expression) ? "" : $"{Code(expression)} = ")}{Code(Hex(unchecked((int)value), width))} = {value.ToString(CultureInfo.InvariantCulture)}";
            return width == 2 ? text + Character((byte)value) : text;
        }

        if (form.Name.StartsWith("Immediate", StringComparison.Ordinal))
        {
            // OIM #$80,FLAGS: the mask, then the address as the other instructions have it.
            string maskText = OperandParts(operand)[0];
            operand = operand.Trim()[maskText.Length..].TrimStart()[1..].Trim();
            maskText = Expression(maskText);
            byte mask = (byte)instruction.Field(0);
            string value = $"Mask: {(IsLiteral(maskText) ? "" : $"{Code(maskText)} = ")}{Code(Hex(mask, 2))}";
            return $"{value} · {M6809AddressLine(instruction, operand, Expression(operand), form.Name["Immediate".Length..])}";
        }

        if (form.Name is "BitLoad" or "BitStore")
        {
            return $"Direct-page offset: {Code(Hex((int)instruction.Operand, 2))}; effective address depends on DP.";
        }

        return M6809AddressLine(instruction, operand, expression, form.Name);
    }

    // The address of a direct, extended or indexed operand.
    private static string? M6809AddressLine(
        in DisassembledInstruction instruction,
        string operand,
        string expression,
        string mode)
    {
        if (mode == "Direct")
        {
            string named = IsLiteral(expression) ? "" : $"{Code(expression)} = ";
            return $"Direct-page offset: {named}{Code(Hex((int)instruction.Operand, 2))}; effective address depends on DP.";
        }

        if (mode == "Extended")
        {
            string named = IsLiteral(expression) ? "" : $"{Code(expression)} = ";
            string kind = instruction.Flow is DisassemblyFlow.Jump or DisassemblyFlow.Call ? "Target" : "Address";
            return $"{kind}: {named}{Code(Hex((int)instruction.Operand, 4))}";
        }

        if (mode == "Indexed")
        {
            if (instruction.PostbyteReference == PostbyteReference.Target && instruction.RelativeTarget is { } target)
            {
                string targetKind = instruction.Flow is DisassemblyFlow.Jump or DisassemblyFlow.Call ? "Target" : "Effective address";
                return $"{targetKind}: {Code(Hex((int)target, 4))}";
            }

            string kind = instruction.PostbyteReference == PostbyteReference.Pointer ? "Pointer address" : "Effective address";
            return $"{kind} depends on the indexed operand: {Code(operand)}.";
        }

        return null;
    }

    // What each documented flag says after the instruction, using exact effects where the ISA description supplies
    // them and the CPU's flag documentation for the rest.
    private static string OtherFlags(in DisassembledInstruction instruction)
    {
        InstructionSet set = instruction.InstructionSet;
        InstructionEffects effects = instruction.Effects;
        byte changed = (byte)(effects.FlagsWritten | effects.FlagsMayWrite);
        if (!effects.IsKnown) { return "Flag effects are not documented."; }
        if (changed == 0) { return "Changes no documented flags."; }

        List<string> lines = [];
        foreach (IsaFlag flag in set.Description.Flags)
        {
            int mask = 1 << flag.Bit;
            if (flag.Words.Count == 0 || (changed & mask) == 0) { continue; }
            string meaning;
            if ((effects.FlagsSet & mask) != 0)
            {
                meaning = "set";
            }
            else if ((effects.FlagsCleared & mask) != 0)
            {
                meaning = "cleared";
            }
            else if ((effects.FlagsHidden & mask) != 0)
            {
                meaning = "depends on hidden CPU state";
            }
            else if (effects.OperandBit(flag.Bit) >= 0)
            {
                meaning = $"bit {effects.OperandBit(flag.Bit)} of the operand";
            }
            else if (effects.BytesPulled(state: default) is not 0)
            {
                // A pull can restore flags even when its byte count depends on CPU mode.
                meaning = "restored from the stack";
            }
            else if (InstructionDocs.IsM6809(set)
                && instruction.InstructionName is "ANDCC" or "ORCC" or "XANDCC" or "CWAI")
            {
                bool selected = (instruction.Operand & mask) != 0;
                meaning = instruction.InstructionName == "CWAI" && flag.Name == "E"
                    ? "set"
                    : instruction.InstructionName == "ORCC"
                        ? selected ? "set" : "unchanged"
                        : selected ? "unchanged" : "cleared";
            }
            else if (InstructionDocs.IsM6809(set)
                && instruction.InstructionName is "TFR" or "EXG")
            {
                meaning = "copied from a register";
            }
            else if (instruction.Form.Name is "BitLoad" && InstructionDocs.IsM6809(set))
            {
                // LDBT CC,0,FLAGS,7: only the bit the postbyte's low bits name can change.
                if (flag.Bit != (instruction.GetByte(instruction.Encoding.OpcodeLength) & 7)) { continue; }
                meaning = instruction.InstructionName == "LDBT" ? "the bit of memory" : "combined with the bit of memory";
            }
            else if (instruction.Form.Name is "Operands"
                && InstructionDocs.IsM6809(set)
                && instruction.InstructionName != "CMPR"
                && changed == byte.MaxValue)
            {
                // ANDR A,CC: the result replaces the flags.
                meaning = $"bit {flag.Bit} of the result";
            }
            else if (ReferenceEquals(set.Description, Z80Isa.Description) && instruction.InstructionName == "EX")
            {
                meaning = "exchanged with the alternate flag register";
            }
            else
            {
                meaning = OtherFlagMeaning(instruction, flag);
            }

            string maybe = (effects.FlagsMayWrite & mask) != 0 ? "May change" : "";
            lines.Add($"- **{flag.Name.Replace("/", "", StringComparison.Ordinal)}**{(maybe.Length == 0 ? "" : $" ({maybe})")}: {meaning}");
        }

        return lines.Count == 0 ? "Changes no documented flags." : string.Join('\n', lines);
    }

    private static string OtherFlagMeaning(in DisassembledInstruction instruction, IsaFlag flag)
    {
        string name = instruction.InstructionName;
        if (ReferenceEquals(instruction.InstructionSet.Description, Z80Isa.Description)
            && name is "INI" or "IND" or "INIR" or "INDR" or "OUTI" or "OUTD" or "OTIR" or "OTDR")
        {
            return flag.Name switch
            {
                "S" => "the sign bit of B after decrement",
                "Z" => "set if B is zero after decrement",
                "N" => "bit 7 of the transferred byte",
                _ => "derived from the transferred byte and register state"
            };
        }

        if (flag.Name == "N" && ReferenceEquals(instruction.InstructionSet.Description, Z80Isa.Description))
        {
            return "set for subtraction";
        }

        if (flag.Name is "S" or "N") { return "the sign bit of the result"; }
        if (flag.Name == "Z") { return "set if the result is zero"; }
        if (flag.Name == "P/V")
        {
            if (name is "CPI" or "CPD" or "CPIR" or "CPDR" or "LDI" or "LDD" or "LDIR" or "LDDR")
            {
                return "set while BC is nonzero";
            }

            if (name == "BIT") { return "set when the tested bit is clear"; }
            if (name is "ADD" or "ADC" or "SUB" or "SBC" or "CP" or "NEG" or "INC" or "DEC")
            {
                return "signed overflow";
            }

            if (name == "LD" && instruction.Form.Name is "A,I" or "A,R") { return "the value of IFF2"; }
            return "set when the result has even parity";
        }

        if (flag.Name is "C" or "CY" && name.StartsWith("CMP", StringComparison.Ordinal))
        {
            return "set if the comparison borrows";
        }

        if (flag.Words.Contains("carry", StringComparer.OrdinalIgnoreCase)
            && name is "ADD" or "ADC" or "SUB" or "SBC" or "CMP" or "DAD")
        {
            return "set on carry out, or borrow for subtraction";
        }

        if (flag.Name is "E" or "F" or "I") { return flag.Description; }
        if (flag.Words.Contains("half-carry", StringComparer.OrdinalIgnoreCase)) { return flag.Description; }
        if (flag.Words.Contains("parity", StringComparer.OrdinalIgnoreCase)) { return flag.Description; }
        if (flag.Words.Contains("overflow", StringComparer.OrdinalIgnoreCase)) { return "signed overflow"; }
        return flag.Description.Length == 0 ? "changed by the instruction" : flag.Description;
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
        ushort target = (ushort)(instruction.RelativeTarget ?? 0);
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

    // Branch and conditional-call/return detail for CPUs whose conditions are described by their instruction forms.
    private static string OtherBranch(
        SourceAnalysis analysis,
        List<AssemblySourceMapEntry> entries,
        in DisassembledInstruction instruction,
        string operand)
    {
        List<AssemblySourceMapEntry> placed = [.. entries.DistinctBy(entry => entry.Address)];
        List<string> parts = OperandParts(operand);
        string expression = ConditionalReturn(instruction) || parts.Count == 0 ? "" : parts[^1];
        ushort? target = (ushort?)(instruction.DirectTarget ?? instruction.RelativeTarget);
        bool named = expression.Length != 0 && !IsLiteral(Expression(expression));
        List<string> targetParts = [];
        if (named) { targetParts.Add(Code(expression)); }
        if (target is { } address && (placed.Count == 1 || !named)) { targetParts.Add(Code(Hex(address, 4))); }

        string targetText = targetParts.Count == 0
            ? ""
            : $"\n\nTarget: {string.Join(" = ", targetParts)}{(placed.Count == 1 && instruction.RelativeTarget is { } relative ? $" (offset {(short)(relative - unchecked((ushort)(instruction.Address + instruction.Size))):+0;-0;0})" : "")}";

        List<string?> conditions = [.. placed.Select(entry => Decode(analysis, entry) is { } branch
            ? OtherCondition(analysis, entry, entry.Operation, branch)
            : null).Distinct()];

        return conditions is [{ } condition] ? $"{condition}{targetText}" : targetText.TrimStart('\n');
    }

    private static bool ConditionalReturn(in DisassembledInstruction instruction)
    {
        if (ReferenceEquals(instruction.InstructionSet.Description, Z80Isa.Description))
        {
            return instruction.InstructionName == "RET" && instruction.Form.Name != "Implied";
        }

        return instruction.InstructionName is "RNZ" or "RZ" or "RNC" or "RC" or "RPO" or "RPE" or "RP" or "RM";
    }

    // The branch condition, stated by the instruction or, when one compare immediately supplies it in every
    // expansion, as the relation that compare established.
    private static string? OtherCondition(
        SourceAnalysis analysis,
        AssemblySourceMapEntry entry,
        string branchName,
        in DisassembledInstruction branch)
    {
        string? direct = ConditionText(branchName, branch);
        if (direct is null) { return null; }
        string directCondition = $"Taken when {direct}.";
        if (analysis.Result.SourceMap.Any(candidate => candidate.Section == entry.Section
            && candidate.Address == entry.Address
            && NamesAddress(candidate)))
        {
            return directCondition;
        }

        AssemblySourceMapEntry? previous = analysis.Result.SourceMap
            .Where(candidate => candidate.Section == entry.Section
                && candidate.Size != 0
                && candidate.Address + candidate.Size == entry.Address
                && candidate.Offset + candidate.Size == entry.Offset)
            .LastOrDefault();

        if (previous is null
            || Decode(analysis, previous) is not { } setter
            || setter.InstructionSet.Name != branch.InstructionSet.Name
            || (branch.Effects.ConditionFlags & ~setter.Effects.FlagsWritten) != 0
            || Skipped(analysis, previous, setter))
        {
            return directCondition;
        }

        string compare = setter.InstructionName;
        string? relation = CompareCondition(branchName, compare, setter, previous.Operand, ConditionCode(branchName, branch));
        if (relation is null) { return directCondition; }

        string source = previous.Operand.Trim().Length == 0 ? previous.Operation : $"{previous.Operation} {previous.Operand.Trim()}";
        return $"After {Code(source)}, taken when {relation}.";
    }

    private static string? ConditionCode(string operation, in DisassembledInstruction branch)
    {
        string name = operation.ToUpperInvariant();
        if (!ReferenceEquals(branch.InstructionSet.Description, Z80Isa.Description))
        {
            return ConditionFromMnemonic(name);
        }

        if (name == "DJNZ") { return "DJNZ"; }
        string condition = branch.Form.Name.Split(',')[0];
        return condition is "rel" or "nn" or "Implied" ? null : condition;
    }

    private static string? ConditionText(string operation, in DisassembledInstruction branch)
    {
        string name = operation.ToUpperInvariant();
        if (name == "DJNZ") { return "B is not zero after decrement"; }
        string? condition = ConditionCode(operation, branch);
        if (ReferenceEquals(branch.InstructionSet.Description, I8080Isa.Description))
        {
            return condition switch
            {
                "NC" => "CY is clear",
                "C" => "CY is set",
                "PO" => "P is clear",
                "PE" => "P is set",
                _ => ConditionWord(condition)
            };
        }

        return ConditionWord(condition);
    }

    // The source mnemonic names an Intel or Motorola condition; the Z80 takes it from its operand form.
    private static string? ConditionFromMnemonic(string name) => name switch
    {
        "JNZ" or "CNZ" or "RNZ" => "NZ",
        "JZ" or "CZ" or "RZ" => "Z",
        "JNC" or "CNC" or "RNC" or "BCC" or "BHS" or "LBCC" or "LBHS" => "NC",
        "JC" or "CC" or "RC" or "BCS" or "BLO" or "LBCS" or "LBLO" => "C",
        "JPO" or "CPO" or "RPO" => "PO",
        "JPE" or "CPE" or "RPE" => "PE",
        "JP" or "CP" or "RP" => "P",
        "JM" or "CM" or "RM" => "M",
        "JNK" => "NK",
        "JK" => "K",
        "BHI" or "LBHI" => "HI",
        "BLS" or "LBLS" => "LS",
        "BGE" or "LBGE" => "GE",
        "BLT" or "LBLT" => "LT",
        "BGT" or "LBGT" => "GT",
        "BLE" or "LBLE" => "LE",
        "BEQ" or "LBEQ" => "Z",
        "BNE" or "LBNE" => "NZ",
        "BMI" or "LBMI" => "MI",
        "BPL" or "LBPL" => "PL",
        "BVC" or "LBVC" => "VC",
        "BVS" or "LBVS" or "RSTV" => "VS",
        "BRA" or "LBRA" => "AL",
        "BRN" or "LBRN" => "NEVER",
        _ => null
    };

    private static string? ConditionWord(string? condition) => condition switch
    {
        "NZ" => "Z is clear",
        "Z" => "Z is set",
        "NC" => "C is clear",
        "C" => "C is set",
        "PO" => "P/V is clear",
        "PE" => "P/V is set",
        "P" => "S is clear",
        "M" => "S is set",
        "NK" => "K is clear",
        "K" => "K is set",
        "HI" => "C and Z are clear",
        "LS" => "C or Z is set",
        "GE" => "N equals V",
        "LT" => "N differs from V",
        "GT" => "Z is clear and N equals V",
        "LE" => "Z is set or N differs from V",
        "MI" => "N is set",
        "PL" => "N is clear",
        "VC" => "V is clear",
        "VS" => "V is set",
        "AL" => "always",
        "NEVER" => "never",
        _ => null
    };

    // A relational condition after a compare has a useful meaning beyond its flag test; never infer signed 8080
    // comparisons, which have no overflow flag.
    private static string? CompareCondition(
        string branchName,
        string compare,
        in DisassembledInstruction setter,
        string sourceOperand,
        string? branchCondition)
    {
        string name = branchName.ToUpperInvariant();
        string register;
        if (InstructionDocs.IsM6809(setter.InstructionSet))
        {
            register = compare switch
            {
                "CMPA" => "A",
                "CMPB" => "B",
                "CMPD" => "D",
                "CMPX" => "X",
                "CMPY" => "Y",
                "CMPU" => "U",
                "CMPS" => "S",
                "CMPE" => "E",
                "CMPF" => "F",
                "CMPW" => "W",
                _ => ""
            };
        }
        else
        {
            register = ReferenceEquals(setter.InstructionSet.Description, Z80Isa.Description)
                ? compare is "CP" or "CPI" ? "A" : ""
                : compare is "CMP" or "CPI" ? "A" : "";
        }

        if (register.Length == 0) { return null; }

        bool m6809 = InstructionDocs.IsM6809(setter.InstructionSet);
        List<string> operands = OperandParts(sourceOperand);
        string operand = m6809 ? sourceOperand.Trim() : operands.Count == 0 ? "" : operands[^1];
        string expression = operand.Length == 0 ? "memory" : Phrase(setter, setter.Form, operand);
        return name switch
        {
            "BCC" or "BHS" or "LBCC" or "LBHS" or "JNC" or "CNC" or "RNC" =>
                $"{register} ≥ {expression} (unsigned)",
            "BCS" or "BLO" or "LBCS" or "LBLO" or "JC" or "CC" or "RC" =>
                $"{register} < {expression} (unsigned)",
            "BHI" or "LBHI" => $"{register} > {expression} (unsigned)",
            "BLS" or "LBLS" => $"{register} ≤ {expression} (unsigned)",
            "BGE" or "LBGE" when m6809 => $"{register} ≥ {expression} (signed)",
            "BLT" or "LBLT" when m6809 => $"{register} < {expression} (signed)",
            "BGT" or "LBGT" when m6809 => $"{register} > {expression} (signed)",
            "BLE" or "LBLE" when m6809 => $"{register} ≤ {expression} (signed)",
            "BEQ" or "LBEQ" or "JZ" or "CZ" or "RZ" =>
                $"{register} = {expression}",
            "BNE" or "LBNE" or "JNZ" or "CNZ" or "RNZ" => $"{register} ≠ {expression}",
            "JR" or "JP" or "CALL" or "RET" when branchCondition == "Z" => $"{register} = {expression}",
            "JR" or "JP" or "CALL" or "RET" when branchCondition == "NZ" => $"{register} ≠ {expression}",
            "JR" or "JP" or "CALL" or "RET" when branchCondition == "C" => $"{register} < {expression} (unsigned)",
            "JR" or "JP" or "CALL" or "RET" when branchCondition == "NC" => $"{register} ≥ {expression} (unsigned)",
            _ => null
        };
    }

    // The value a compare reads: immediate data, addressed memory, or an indexed/indirect memory operand.
    private static string Phrase(in DisassembledInstruction instruction, OperandForm form, string operand)
    {
        string expression = Expression(operand);
        bool immediate = operand.TrimStart().StartsWith('#')
            || form.Role == OperandRole.None
                && form.FieldCount == 1
                && form.Field(0) is OperandFieldKind.Byte or OperandFieldKind.Word
                && instruction.Flow == DisassemblyFlow.Next
                && !operand.StartsWith('[', StringComparison.Ordinal);

        if (immediate)
        {
            int width = form.FieldCount != 0 && form.Field(0) == OperandFieldKind.Byte ? 2 : 4;
            return Code(expression.Length == 0 ? Hex((int)instruction.Operand, width) : expression);
        }

        bool m6809 = InstructionDocs.IsM6809(instruction.InstructionSet);
        bool word = m6809 && instruction.InstructionName is "CMPD" or "CMPX" or "CMPY" or "CMPU" or "CMPS" or "CMPW";
        if (m6809 && form.Name == "Indexed")
        {
            return $"the {(word ? "word" : "byte")} addressed by {Code(operand.Trim())}";
        }

        if (m6809 && form.Name == "Direct")
        {
            return $"the {(word ? "word" : "byte")} at direct-page offset {Code(operand.Trim())} (address depends on DP)";
        }

        if (form.Role == OperandRole.Memory && expression.Length != 0)
        {
            return $"the {(word ? "word" : "byte")} at {Code(expression)}";
        }

        if (operand.Equals("M", StringComparison.OrdinalIgnoreCase)) { return "the byte at HL"; }
        if (form.Role == OperandRole.None && expression.Length != 0) { return Code(expression); }
        return "memory";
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

        if (previous is null || Decode6502(analysis, previous) is not { } setter || Skipped(analysis, previous, setter))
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

    // Whether data just before an instruction could run it as an operand, as .byte $2C makes a BIT absolute of the
    // next two bytes. An instruction can be at most five bytes, so at most four preceding bytes can overlap it.
    private static bool Skipped(SourceAnalysis analysis, AssemblySourceMapEntry entry, in DisassembledInstruction instruction)
    {
        InstructionSet set = instruction.InstructionSet;
        foreach (AssemblySourceMapEntry before in analysis.Result.SourceMap)
        {
            if (before.Section != entry.Section
                || before.Size == 0
                || !IsDataDirective(before.Operation)
                || before.Address + before.Size != entry.Address
                || before.Offset + before.Size != entry.Offset
                || Decode(analysis, before) is not null)
            {
                continue;
            }

            ReadOnlySpan<byte> data = Bytes(analysis, before);
            ReadOnlySpan<byte> code = Bytes(analysis, entry);
            for (int back = 1; back <= Math.Min(4, data.Length); back++)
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

    private static bool IsDataDirective(string operation) => operation switch
    {
        ".BYTE" or ".BYT" => true,
        ".WORD" or ".ADDR" or ".DWORD" or ".FARADDR" or ".DBYT" => true,
        ".RES" or ".ALIGN" or ".CHECKSUM" or ".HIASCII" or ".ASCII" or ".ASCIIZ" or ".LOBYTES" or ".HIBYTES" or ".INCBIN" => true,
        "DB" or "DW" or "DFB" or "DEFB" or "DEFW" or "DEFM" or "DS" => true,
        _ => false
    };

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

}