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
        AnalysisImageMap map = result.ImageMap;
        bool banked = map.BankSize != 0;
        byte[]? bankedBytes = banked ? new byte[DisassembledInstruction.MaximumSize] : null;
        source.Append($".cpu {codes.Name}\n");
        string digits = $"X{codes.AddressDigits}";
        string equateDigits = digits;
        if (banked)
        {
            nativeSymbols.BankPcWidth = firstPassSymbols.BankPcWidth = codes.PcWrapBits;
            nativeSymbols.LocationKind = firstPassSymbols.LocationKind = new(map.BankSize);
            equateDigits = $"X{Math.Max(codes.AddressDigits, (codes.PcWrapBits + 3) / 4 + 1)}";
        }

        string absolutePrefix = codes.Description.AngleWidths ? ">" : "a:";
        string narrowPrefix = codes.Description.AngleWidths ? "<" : "z:";
        int prefixSpace = banked ? 2 : Math.Max(absolutePrefix.Length, narrowPrefix.Length);

        // Outside-image symbols need equates; labels are emitted only when their actual image bytes are visited.
        foreach (KeyValuePair<uint, string> pair in symbols.OrderBy(pair => pair.Key))
        {
            if (map.TryOffset(pair.Key, out _))
            {
                nativeSymbols.SetLocation(pair.Value, pair.Key);
                continue;
            }

            nativeSymbols.SetBusAddress(nativeSymbols.Declare(pair.Value), pair.Key);
            firstPassSymbols.SetBusAddress(firstPassSymbols.Declare(pair.Value), pair.Key);
            source.Append($"{pair.Value} = ${pair.Key.ToString(equateDigits, CultureInfo.InvariantCulture)}\n");
        }

        source.Append($".org ${result.Origin.ToString(digits, CultureInfo.InvariantCulture)}\n");
        Span<char> formatted = stackalloc char[Disassembler.InstructionTextBufferSize];
        Span<Range> fields = banked ? stackalloc Range[DisassembledInstruction.MaximumSize] : [];
        int offset = 0;
        int accumulatorBytes = 0, indexBytes = 0;

        // The instruction index is address-ordered; restart it when file order loops back to lower addresses.
        int next = result.InstructionIndex(result.Origin);
        while (offset < result.Image.Length)
        {
            if (offset == map.FirstSpanLength) { next = 0; }
            int limit = offset < map.FirstSpanLength ? map.FirstSpanLength : map.Length;
            uint address = map.AddressAtOffset(offset);
            if (comments.TryGetValue(address, out string? comment))
            {
                foreach (ReadOnlyMemory<char> line in new AssemblyLines(comment.AsMemory()))
                {
                    source.Append($"; {line.Span}\n");
                }
            }

            if (symbols.TryGetValue(address, out string? symbol))
            {
                firstPassSymbols.SetLocation(symbol, address);
                source.Append($"{symbol}:\n");
            }

            bool decoded = next < instructions.Length && instructions[next].Address == address;
            bool emittedNative = false;
            IsaStateWidth width = decoded && banked && codes.Name == "W65C816"
                ? instructions[next].Form.StateWidth
                : IsaStateWidth.Fixed;

            bool assertsWidth = width is IsaStateWidth.Accumulator or IsaStateWidth.Index;
            if (decoded
                && (!banked || HasFormattedFields(instructions[next].Form, fields.Length))
                && CanRepresent(in instructions[next], limit - offset, codes, symbols, comments, assertsWidth))
            {
                DisassembledInstruction instruction = instructions[next];
                if (!Disassembler.TryFormat(in instruction, formatted, out int length, fields))
                {
                    throw new InvalidOperationException("The instruction formatting buffer was too small.");
                }

                ReadOnlySpan<char> text = formatted[..length];
                native.Clear();
                bool substituted = false;
                int position = 0;
                if (banked)
                {
                    // Field positions, not equal numeric values, distinguish pointers, control targets and values.
                    OperandForm form = instruction.Form;
                    uint? control = instruction.GetDirectTarget(out int targetField);
                    for (int field = 0; field < form.FieldCount; field++)
                    {
                        (int start, int count) = fields[field].GetOffsetAndLength(text.Length);
                        native.Append(text[position..start]);
                        ReadOnlySpan<char> raw = text.Slice(start, count);
                        bool relative = form.Field(field) is OperandFieldKind.Relative8 or OperandFieldKind.Relative16;
                        uint? target = field switch
                        {
                            _ when field == targetField => control,
                            0 when form.Role is OperandRole.Memory or OperandRole.Pointer => instruction.MemoryOperandAddress(),
                            _ when relative => instruction.BankedFieldAddress(field, form.AddressBank),
                            _ => null
                        };

                        if (!raw.IsEmpty
                            && raw[0] == '$'
                            && target is uint addressValue
                            && symbols.TryGetValue(addressValue, out string? name))
                        {
                            native.Append(matcher.IsLiteral(codes, instruction.Encoding.Mnemonic, name) ? $"{name}+0" : name);
                        }
                        else if (relative && target is uint relativeAddress)
                        {
                            // For a bank-zero relative field the displayed PBR address is not the native operand.
                            native.Append($"${relativeAddress.ToString(digits, CultureInfo.InvariantCulture)}");
                        }
                        else
                        {
                            native.Append(raw);
                        }

                        position = start + count;
                    }

                    native.Append(text[position..]);
                }

                while (!banked && position < text.Length)
                {
                    // A numeric immediate or register offset is not evidence of an address reference.
                    if (text[position] != '$'
                        || IsValue(in instruction, codes)
                        || (instruction.Form.AddressField != 0 && position != 0 && text[position - 1] == '#'))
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
                        && (!codes.HasOpcodePatterns || AssemblyCompiler.PreservesPatternSymbol(codes, name.AsMemory())))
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
                bool matches;
                if (bankedBytes is not null)
                {
                    if (BankedWidthPrefix(instruction.Form) is { } prefix)
                    {
                        prefix.AsSpan().CopyTo(operandBuffer);
                        candidate = operandBuffer.AsMemory(0, prefix.Length + operand.Length);
                    }

                    matches = AssemblyCompiler.MatchesBankedExportedOperand(
                        codes, matcher, instruction.EncodingId, candidate, nativeSymbols, firstPassSymbols, (int)address,
                        bankedBytes, result.Image.Span.Slice(offset, instruction.Size));
                }
                else
                {
                    ReadOnlySpan<byte> patternBytes = codes.HasOpcodePatterns && substituted
                        ? result.Image.Span.Slice(offset, instruction.Size) : [];

                    matches = AssemblyCompiler.MatchesExportedOperand(
                        codes, matcher, instruction.EncodingId, candidate, nativeSymbols, firstPassSymbols, (int)address,
                        patternBytes, out bool needsNarrowPrefix);

                    if (!matches && !operand.IsEmpty && !codes.HasOpcodePatterns && (needsNarrowPrefix || instruction.Form.Narrow >= 0))
                    {
                        // Pin the decoded width if an unresolved forward label or relaxation would change it.
                        string prefix = needsNarrowPrefix ? narrowPrefix : absolutePrefix;
                        int prefixStart = prefixSpace - prefix.Length;

                        // The prefix goes before the address, which an immediate can precede, as in OIM #$80,>$0020.
                        int before = Math.Max(
                            matcher.AddressStart(codes, instruction.Encoding.Mnemonic, operand), 0);

                        operand[..before].CopyTo(operandBuffer.AsSpan(prefixStart));
                        prefix.AsSpan().CopyTo(operandBuffer.AsSpan(prefixStart + before));
                        candidate = operandBuffer.AsMemory(prefixStart, operand.Length + prefix.Length);
                        matches = AssemblyCompiler.MatchesExportedOperand(
                            codes, matcher, instruction.EncodingId, candidate, nativeSymbols, firstPassSymbols, (int)address, [], out _);
                    }
                }

                if (matches)
                {
                    if (assertsWidth)
                    {
                        int size = instruction.Size - instruction.Encoding.OpcodeLength;
                        bool accumulator = width == IsaStateWidth.Accumulator;
                        ref int previous = ref (accumulator ? ref accumulatorBytes : ref indexBytes);
                        if (previous != size)
                        {
                            source.Append(accumulator ? ".a" : ".i");
                            source.Append(size == 1 ? "8\n" : "16\n");
                            previous = size;
                        }
                    }

                    source.Append("    ");
                    source.Append(nativeLine[..operandStart]);
                    source.Append(candidate.Span);
                    offset += instruction.Size;
                    emittedNative = true;
                }
            }

            if (decoded) { next++; }
            if (!emittedNative)
            {
                source.Append("    .byte ");
                int count = 1;

                // An unrepresentable instruction at this address is emitted as bytes; the run stops at the next start.
                long nextStart = next < instructions.Length ? instructions[next].Address : long.MaxValue;

                // Raw runs must not swallow a label, comment or another decoded instruction's start.
                while (count < BytesPerDataLine && offset + count < limit)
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

    private static string? BankedWidthPrefix(OperandForm form) => form.FieldCount != 1 ? null : form.Field(0) switch
    {
        OperandFieldKind.Byte when form.IsNarrow => "z:",
        OperandFieldKind.Word when form.IsBankQualified => "a:",
        OperandFieldKind.Long when form.IsBankQualified => "l:",
        _ => null
    };

    private static bool HasFormattedFields(OperandForm form, int capacity) =>
        form.FieldCount == 0 || (form.FieldCount <= capacity && !form.CanonicalHoles.IsEmpty);

    /// <summary>
    ///  Checks whether native instruction syntax preserves both the exact encoding and annotation boundaries.
    /// </summary>
    /// <param name="instruction">The decoded instruction.</param>
    /// <param name="available">The number of image bytes before either the PC or storage seam.</param>
    /// <param name="codes">The native assembler's canonical encoder.</param>
    /// <param name="symbols">The symbol snapshot.</param>
    /// <param name="comments">The comment snapshot.</param>
    /// <param name="assertsWidth">Whether an explicit assembler directive can preserve this immediate's size.</param>
    /// <returns>Whether instruction text is safe instead of a raw-byte fallback.</returns>
    private static bool CanRepresent(
        in DisassembledInstruction instruction,
        int available,
        InstructionSet codes,
        Dictionary<uint, string> symbols,
        Dictionary<uint, string> comments,
        bool assertsWidth)
    {
        // Mnemonic/form aliases can assemble to a different opcode, such as an alternate NMOS NOP.
        IsaEncoding decoded = instruction.Encoding;
        if (instruction.Size > available
            || (!assertsWidth && !AssemblyCompiler.SupportsNativeForm(codes, instruction.Form))
            || !codes.TryGet(decoded.Mnemonic, decoded.Form, out int encoding)
            || encoding != instruction.EncodingId)
        {
            return false;
        }

        if (codes.HasOpcodePatterns && !IsExact(in instruction, codes))
        {
            return false;
        }

        OperandForm form = instruction.Form;
        if (form.HasPostbyte && codes.Postbytes is { } codec)
        {
            Span<byte> buffer = stackalloc byte[DisassembledInstruction.MaximumPostbyteField];
            if (!codec.IsCanonical(form.Field(form.AddressField), instruction.PostbyteBytes(buffer)[0]))
            {
                return false;
            }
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
