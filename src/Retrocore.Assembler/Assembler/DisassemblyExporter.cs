// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;
using System.Globalization;
using Touki.Text;

namespace Retrocore.Assembler;

/// <summary>
///  Exports native assembly with explicit byte fallbacks rather than changing instruction encodings.
/// </summary>
internal static class DisassemblyExporter
{
    // Exported ROM source averages under ten characters per image byte, so this usually avoids regrowth.
    private const int EstimatedCharactersPerByte = 10;
    private const int BytesPerDataLine = 16;

    /// <summary>
    ///  Exports an independent analysis snapshot as annotated native assembly.
    /// </summary>
    /// <param name="result">The valid analysis.</param>
    /// <returns>Byte-exact source for the result's assembler options.</returns>
    internal static string Export(DisassemblyResult result)
    {
        if (!result.Success) { throw new InvalidOperationException("An invalid analysis project cannot be exported."); }
        InstructionSet codes = result.InstructionSet;
        OperandFormMatcher matcher = OperandFormMatcher.Get(codes.Description);
        using ValueStringBuilder source = new(result.Image.Length * EstimatedCharactersPerByte, CultureInfo.InvariantCulture);
        Dictionary<uint, string> symbols = result.SymbolMap;
        Dictionary<uint, string> comments = result.CommentMap;
        ReadOnlySpan<DisassembledInstruction> instructions = result.InstructionSpan;
        source.Append($".cpu {codes.Name}\n");
        long endAddress = result.Origin + (long)result.Image.Length;
        string digits = $"X{codes.AddressDigits}";

        // Outside-image symbols need equates; labels are emitted only when their actual image bytes are visited.
        foreach (KeyValuePair<uint, string> pair in symbols.OrderBy(pair => pair.Key))
        {
            if (pair.Key >= result.Origin && pair.Key < endAddress) { continue; }
            source.Append($"{pair.Value} = ${pair.Key.ToString(digits, CultureInfo.InvariantCulture)}\n");
        }

        source.Append($".org ${result.Origin.ToString(digits, CultureInfo.InvariantCulture)}\n");
        Span<char> formatted = stackalloc char[Disassembler.InstructionTextBufferSize];
        int offset = 0;

        // Instructions are address-ordered, so one forward index replaces a search per line and per data byte.
        int next = 0;
        while (offset < result.Image.Length)
        {
            uint address = result.Origin + (uint)offset;
            while (next < instructions.Length && instructions[next].Address < address) { next++; }
            if (comments.TryGetValue(address, out string? comment))
            {
                foreach (ReadOnlyMemory<char> line in new AssemblyLines(comment.AsMemory()))
                {
                    source.Append($"; {line.Span}\n");
                }
            }

            if (symbols.TryGetValue(address, out string? symbol))
            {
                source.Append($"{symbol}:\n");
            }

            source.Append("    ");
            bool decoded = next < instructions.Length && instructions[next].Address == address;
            if (decoded && CanRepresent(in instructions[next], codes, symbols, comments))
            {
                DisassembledInstruction instruction = instructions[next];
                if (!instruction.TryFormat(formatted, out int length))
                {
                    throw new InvalidOperationException("The instruction formatting buffer was too small.");
                }

                ReadOnlySpan<char> text = formatted[..length];
                bool widthPending = NeedsAbsolutePrefix(in instruction, codes);
                int position = 0;
                while (position < text.Length)
                {
                    if (widthPending && text[position] == ' ')
                    {
                        // The assembler would shorten a low-valued operand; > or a: keeps the wide encoding.
                        source.Append(codes.Description.AngleWidths ? " >" : " a:");
                        widthPending = false;
                        position++;
                        continue;
                    }

                    // A numeric immediate or register offset is not evidence of an address reference.
                    if (text[position] != '$' || IsValue(in instruction, codes))
                    {
                        source.Append(text[position++]);
                        continue;
                    }

                    int end = position + 1;
                    while (end < text.Length && char.IsAsciiHexDigit(text[end])) { end++; }
                    if (!uint.TryParse(
                        text[
                            (position + 1)..end],
                        NumberStyles.HexNumber,
                        CultureInfo.InvariantCulture,
                        out uint target))
                    {
                        throw new InvalidOperationException("The instruction formatter produced invalid address text.");
                    }

                    if (codes.HasOpcodePatterns && !IsPatternReference(in instruction, text, position, target))
                    {
                        // An opcode-pattern instruction's immediates and displacements stay numbers.
                        source.Append(text[position..end]);
                    }
                    else if (symbols.TryGetValue(target, out string? name))
                    {
                        if (matcher.IsLiteral(codes, instruction.Encoding.Mnemonic, name) || matcher.IsPatternName(name))
                        {
                            // Bare A selects accumulator addressing, and a bare HL the register; A+0 and HL+0 keep the
                            // symbol.
                            source.Append($"{name}+0");
                        }
                        else
                        {
                            source.Append(name);
                        }
                    }
                    else
                    {
                        source.Append(text[position..end]);
                    }

                    position = end;
                }

                offset += instruction.Size;
            }
            else
            {
                source.Append(".byte ");
                int count = 1;

                // An unrepresentable instruction at this address is emitted as bytes; the run stops at the next start.
                long nextStart = next + (decoded ? 1 : 0) < instructions.Length
                    ? instructions[next + (decoded ? 1 : 0)].Address : long.MaxValue;

                // Raw runs must not swallow a label, comment or another decoded instruction's start.
                while (count < BytesPerDataLine && offset + count < result.Image.Length)
                {
                    uint following = address + (uint)count;
                    if (symbols.ContainsKey(following) || comments.ContainsKey(following) || following == nextStart)
                    {
                        break;
                    }

                    count++;
                }

                for (int index = 0; index < count; index++)
                {
                    if (index != 0) { source.Append(", "); }
                    source.Append($"${result.Image.Span[offset + index]:X2}");
                }

                offset += count;
            }

            source.Append('\n');
        }

        return source.ToString();
    }

    /// <summary>
    ///  Checks whether native instruction syntax preserves both the exact encoding and annotation boundaries.
    /// </summary>
    /// <param name="instruction">The decoded instruction.</param>
    /// <param name="codes">The native assembler's canonical encoder.</param>
    /// <param name="symbols">The symbol snapshot.</param>
    /// <param name="comments">The comment snapshot.</param>
    /// <returns>Whether instruction text is safe instead of a raw-byte fallback.</returns>
    private static bool CanRepresent(
        in DisassembledInstruction instruction,
        InstructionSet codes,
        Dictionary<uint, string> symbols,
        Dictionary<uint, string> comments)
    {
        // Mnemonic/form aliases can assemble to a different opcode, such as an alternate NMOS NOP.
        IsaEncoding decoded = instruction.Encoding;
        if (!codes.TryGet(decoded.Mnemonic, decoded.Form, out int encoding) || encoding != instruction.EncodingId)
        {
            return false;
        }

        // The assembler cannot emit bank-qualified operands or write fields in reversed wire order yet.
        OperandForm form = instruction.Form;
        if (form.IsBankQualified || (form.FieldCount != 0 && form.FieldOffset(0) != 0))
        {
            return false;
        }

        for (int index = 0; index < form.FieldCount; index++)
        {
            OperandFieldKind field = form.Field(index);
            if (codes.HasOpcodePatterns)
            {
                // The word-pattern decoder accepts more field shapes than the pattern emitter.
                if (!OperandForm.IsPatternField(field) && field != OperandFieldKind.Word) { return false; }
                continue;
            }

            if (field is OperandFieldKind.Long
                or OperandFieldKind.Signature
                or OperandFieldKind.ImmediateM
                or OperandFieldKind.ImmediateX)
            {
                return false;
            }

            // Plain relative fields use the native assembler's 16-bit target and modulo, not a wide codec.
            if (field is OperandFieldKind.Relative8 or OperandFieldKind.Relative16
                && (codes.PcWrapBits < 16 || codes.PcWrapBits < codes.AddressBits || instruction.Field(index) > ushort.MaxValue))
            {
                return false;
            }
        }

        if (codes.HasOpcodePatterns && !IsExact(in instruction, codes))
        {
            return false;
        }

        for (int index = 1; index < instruction.Size; index++)
        {
            // Native instruction text cannot place a label or comment in the middle of its own encoding.
            uint address = instruction.Address + (uint)index;
            if (symbols.ContainsKey(address) || comments.ContainsKey(address)) { return false; }
        }

        return true;
    }

    /// <summary>
    ///  Checks whether an opcode-pattern instruction's text keeps every bit of its extension words, which it does not
    ///  where they hold bits the CPU ignores and the syntax cannot show, as a 68000 index word's bits 8-10.
    /// </summary>
    /// <param name="instruction">The decoded instruction.</param>
    /// <param name="codes">The instruction's set.</param>
    /// <returns>Whether every ext field formats exactly.</returns>
    private static bool IsExact(in DisassembledInstruction instruction, InstructionSet codes)
    {
        if (codes.Extensions is not { } codec) { return true; }
        OperandForm form = instruction.Form;
        Span<byte> buffer = stackalloc byte[DisassembledInstruction.MaximumSize];
        for (int index = 0; index < form.FieldCount; index++)
        {
            if (form.Field(index) != OperandFieldKind.Extended) { continue; }
            ReadOnlySpan<byte> extension = instruction.ExtensionBytes(index, buffer, out _, out byte fieldClass, out uint bits);
            if (!codec.IsExact(fieldClass, bits, extension)) { return false; }
        }

        return true;
    }

    /// <summary>
    ///  Checks whether an absolute instruction needs an explicit width because the assembler would shorten it.
    /// </summary>
    /// <param name="instruction">The decoded instruction.</param>
    /// <param name="codes">The native assembler's canonical encoder.</param>
    /// <returns>Whether hex digit width alone would not keep the absolute encoding.</returns>
    private static bool NeedsAbsolutePrefix(in DisassembledInstruction instruction, InstructionSet codes)
    {
        OperandForm form = instruction.Form;
        return form.Narrow >= 0
            && instruction.Operand <= (1u << (codes.Forms[form.Narrow].Size * InstructionEncoding.BitsPerByte)) - 1
            && codes.Has(instruction.Encoding.Mnemonic, form.Narrow);
    }

    /// <summary>
    ///  Gets whether a number in an opcode-pattern instruction's text, such as a 68000's, is an address it refers to:
    ///  its branch or jump target, or an effective address's absolute or PC-relative address, rather than an
    ///  immediate (after <c>#</c>) or a displacement from an address register (before <c>,A</c>, or negative).
    /// </summary>
    /// <param name="instruction">The decoded instruction.</param>
    /// <param name="text">The instruction's text.</param>
    /// <param name="position">The position of the number's <c>$</c>.</param>
    /// <param name="value">The number's value.</param>
    /// <returns>Whether a symbol for the value can stand for it.</returns>
    private static bool IsPatternReference(in DisassembledInstruction instruction, ReadOnlySpan<char> text, int position, uint value)
    {
        if (position > 0 && text[position - 1] is '#' or '-') { return false; }
        int end = position + 1;
        while (end < text.Length && char.IsAsciiHexDigit(text[end])) { end++; }
        if (text[end..].StartsWith(",A", StringComparison.Ordinal)) { return false; }
        if (instruction.DirectTarget == value) { return true; }
        OperandForm form = instruction.Form;
        for (int index = 0; index < form.FieldCount; index++)
        {
            if (instruction.GetExtensionReference(index) != ExtensionReference.None
                && (instruction.Field(index) & instruction.InstructionSet.AddressMask) == value)
            {
                return true;
            }
        }

        return false;
    }

    /// <summary>
    ///  Gets whether an instruction's formatted hex literal is a value/offset rather than a symbol target.
    /// </summary>
    /// <param name="instruction">The decoded instruction.</param>
    /// <param name="codes">The instruction's set.</param>
    /// <returns>Whether no field is a static memory address or branch target.</returns>
    private static bool IsValue(in DisassembledInstruction instruction, InstructionSet codes)
    {
        OperandForm form = instruction.Form;
        if (codes.HasOpcodePatterns)
        {
            // Each effective address says what it names; IsPatternReference checks each number.
            return false;
        }

        return form.HasPostbyte
            ? instruction.PostbyteReference == PostbyteReference.None
            : form.IsRegisterRelative || (form.Role == OperandRole.None && form.RelativeField < 0);
    }
}
