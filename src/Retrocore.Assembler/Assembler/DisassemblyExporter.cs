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
        using ValueStringBuilder native = new(Disassembler.InstructionTextBufferSize, CultureInfo.InvariantCulture);
        char[] operandBuffer = new char[Disassembler.InstructionTextBufferSize];
        Dictionary<uint, string> symbols = result.SymbolMap;
        AssemblySymbols nativeSymbols = new(symbols.Count);
        AssemblySymbols firstPassSymbols = new(symbols.Count);
        Dictionary<uint, string> comments = result.CommentMap;
        ReadOnlySpan<DisassembledInstruction> instructions = result.InstructionSpan;
        source.Append($".cpu {codes.Name}\n");
        long endAddress = result.Origin + (long)result.Image.Length;
        string digits = $"X{codes.AddressDigits}";
        string absolutePrefix = codes.Description.AngleWidths ? ">" : "a:";
        string narrowPrefix = codes.Description.AngleWidths ? "<" : "z:";
        int prefixSpace = Math.Max(absolutePrefix.Length, narrowPrefix.Length);

        // Outside-image symbols need equates; labels are emitted only when their actual image bytes are visited.
        foreach (KeyValuePair<uint, string> pair in symbols.OrderBy(pair => pair.Key))
        {
            nativeSymbols.SetValue(pair.Value, pair.Key);
            if (pair.Key >= result.Origin && pair.Key < endAddress) { continue; }
            firstPassSymbols.SetValue(pair.Value, pair.Key);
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
                firstPassSymbols.SetValue(symbol, address);
                source.Append($"{symbol}:\n");
            }

            source.Append("    ");
            bool decoded = next < instructions.Length && instructions[next].Address == address;
            bool emittedNative = false;
            if (decoded && CanRepresent(in instructions[next], codes, symbols, comments))
            {
                DisassembledInstruction instruction = instructions[next];
                if (!instruction.TryFormat(formatted, out int length))
                {
                    throw new InvalidOperationException("The instruction formatting buffer was too small.");
                }

                ReadOnlySpan<char> text = formatted[..length];
                native.Clear();
                bool substituted = false;
                int position = 0;
                while (position < text.Length)
                {
                    // A numeric immediate or register offset is not evidence of an address reference.
                    if (text[position] != '$' || IsValue(in instruction, codes))
                    {
                        native.Append(text[position++]);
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
                        native.Append(text[position..end]);
                    }
                    else if (symbols.TryGetValue(target, out string? name)
                        && (!codes.HasOpcodePatterns || AssemblyCompiler.PreservesPatternSymbol(name.AsMemory())))
                    {
                        substituted = true;
                        if (matcher.IsLiteral(codes, instruction.Encoding.Mnemonic, name) || matcher.IsPatternName(name))
                        {
                            // Bare A selects accumulator addressing, and a bare HL the register; A+0 and HL+0 keep the
                            // symbol.
                            native.Append($"{name}+0");
                        }
                        else
                        {
                            native.Append(name);
                        }
                    }
                    else
                    {
                        native.Append(text[position..end]);
                    }

                    position = end;
                }

                ReadOnlySpan<char> nativeLine = native.AsSpan();
                int separator = nativeLine.IndexOf(' ');
                int operandStart = separator < 0 ? nativeLine.Length : separator + 1;
                ReadOnlySpan<char> operand = nativeLine[operandStart..];
                int capacity = prefixSpace + operand.Length;
                if (capacity > operandBuffer.Length) { Array.Resize(ref operandBuffer, capacity); }
                operand.CopyTo(operandBuffer.AsSpan(prefixSpace));
                ReadOnlyMemory<char> candidate = operandBuffer.AsMemory(prefixSpace, operand.Length);
                ReadOnlySpan<byte> patternBytes = codes.HasOpcodePatterns && substituted
                    ? result.Image.Span.Slice(offset, instruction.Size) : [];

                bool matches = AssemblyCompiler.MatchesExportedOperand(
                    codes, matcher, instruction.EncodingId, candidate, nativeSymbols, firstPassSymbols, (int)address,
                    patternBytes, out bool needsNarrowPrefix);

                if (!matches && !operand.IsEmpty && !codes.HasOpcodePatterns && (needsNarrowPrefix || instruction.Form.Narrow >= 0))
                {
                    // Pin the decoded width if an unresolved forward label or relaxation would change it.
                    string prefix = needsNarrowPrefix ? narrowPrefix : absolutePrefix;
                    int prefixStart = prefixSpace - prefix.Length;
                    prefix.AsSpan().CopyTo(operandBuffer.AsSpan(prefixStart));
                    candidate = operandBuffer.AsMemory(prefixStart, operand.Length + prefix.Length);
                    matches = AssemblyCompiler.MatchesExportedOperand(
                        codes, matcher, instruction.EncodingId, candidate, nativeSymbols, firstPassSymbols, (int)address, [], out _);
                }

                if (matches)
                {
                    source.Append(nativeLine[..operandStart]);
                    source.Append(candidate.Span);
                    offset += instruction.Size;
                    emittedNative = true;
                }
            }

            if (!emittedNative)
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
        if (!AssemblyCompiler.SupportsNativeForm(codes, instruction.Form)
            || !codes.TryGet(decoded.Mnemonic, decoded.Form, out int encoding)
            || encoding != instruction.EncodingId)
        {
            return false;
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
            : form.IsRegisterRelative || (form.RelativeField < 0 && (form.Role == OperandRole.None || !form.HasAddressOperand));
    }
}
