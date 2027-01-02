// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Assembler;

// Instructions of a set whose opcodes are words of 8 to 32 bits given as bit patterns, as the 68000's are: operands go
// into the opcode word's bits and into extension words the set's codec parses and encodes.
internal static partial class AssemblyCompiler
{
    /// <summary>
    ///  Finds the first of a mnemonic's forms whose syntax matches and whose ext fields have a codec that parses them.
    /// </summary>
    /// <param name="codes">A set with opcode patterns.</param>
    /// <param name="matcher">The set's operand syntax.</param>
    /// <param name="statement">The instruction, whose <see cref="LayoutStatement.Form"/> is set.</param>
    private static void ClassifyPattern(InstructionSet codes, OperandFormMatcher matcher, ref LayoutStatement statement)
    {
        // The 68000's SP is A7, and forms that take an address register by number write it as A{}.
        if (NamesStackPointerA7(codes)) { statement.EncodingOperand = StackPointerAsA7(statement.EncodingOperand); }
        statement.Form = TryMatchPattern(codes, matcher, statement.Mnemonic, statement.EncodingOperand, out int form, out _)
            ? (ushort)form
            : OperandFormMatcher.NoForm;
    }

    /// <summary>
    ///  Finds the first of a mnemonic's forms whose syntax matches and whose ext fields have a codec that parses them.
    /// </summary>
    /// <param name="codes">A set with opcode patterns.</param>
    /// <param name="matcher">The set's operand syntax.</param>
    /// <param name="mnemonic">The mnemonic.</param>
    /// <param name="operand">The compact operand.</param>
    /// <param name="form">Receives the form.</param>
    /// <param name="error">Receives the first diagnostic for a matching form, if any.</param>
    /// <returns>Whether a form matched.</returns>
    private static bool TryMatchPattern(
        InstructionSet codes,
        OperandFormMatcher matcher,
        int mnemonic,
        ReadOnlyMemory<char> operand,
        out int form,
        out string? error)
    {
        error = null;
        Span<ReadOnlyMemory<char>> holes = new ReadOnlyMemory<char>[OperandFormMatcher.MaximumHoles];
        for (form = 0; form < codes.Forms.Count; form++)
        {
            if (!codes.TryGet(mnemonic, form, out int encoding)) { continue; }
            OperandForm candidate = codes.Forms[form];
            if (!PatternHoles(matcher, operand, candidate, holes)) { continue; }
            bool parsed = true;
            for (int field = 0; field < candidate.FieldCount && parsed; field++)
            {
                if (candidate.Field(field) != OperandFieldKind.Extended) { continue; }
                if (codes.Extensions is not { } codec)
                {
                    error ??= $"Instruction set '{codes.Name}' has no extension-word codec.";
                    parsed = false;
                    break;
                }

                parsed = codec.TryParse(
                    codes.ExtendedFieldClass(encoding, field),
                    holes[field],
                    out _,
                    out string? fieldError);

                error ??= fieldError;
            }

            if (parsed) { return true; }
        }

        form = OperandFormMatcher.NoForm;
        return false;
    }

    /// <summary>
    ///  Gets whether a proposed operand symbol keeps its spelling during pattern normalization.
    /// </summary>
    /// <param name="codes">The set.</param>
    /// <param name="symbol">The symbol to substitute for a numeric address.</param>
    /// <returns>Whether native pattern syntax preserves the symbol.</returns>
    internal static bool PreservesPatternSymbol(InstructionSet codes, ReadOnlyMemory<char> symbol) =>
        !NamesStackPointerA7(codes) || StackPointerAsA7(symbol).Span.SequenceEqual(symbol.Span);

    private static bool NamesStackPointerA7(InstructionSet codes) => codes.Extensions?.IsRegister("A7") == true;

    // Rewrites each SP that stands alone, outside quotes, as A7.
    private static ReadOnlyMemory<char> StackPointerAsA7(ReadOnlyMemory<char> operand)
    {
        ReadOnlySpan<char> text = operand.Span;
        char[]? rewritten = null;
        char quote = '\0';
        for (int index = 0; index + 1 < text.Length; index++)
        {
            if (AssemblySyntax.TogglesQuote(text, index, quote)) { quote = quote == '\0' ? text[index] : '\0'; }
            if (quote != '\0'
                || text[index] is not ('S' or 's')
                || text[index + 1] is not ('P' or 'p')
                || (index > 0 && AssemblySyntax.IsWord(text[index - 1]))
                || (index + 2 < text.Length && AssemblySyntax.IsWord(text[index + 2])))
            {
                continue;
            }

            rewritten ??= text.ToArray();
            rewritten[index] = 'A';
            rewritten[index + 1] = '7';
        }

        return rewritten is null ? operand : rewritten;
    }

    // Splits an operand into a form's fields, one hole each.
    private static bool PatternHoles(
        OperandFormMatcher matcher,
        ReadOnlyMemory<char> operand,
        OperandForm form,
        Span<ReadOnlyMemory<char>> holes)
    {
        // A form without fields may still have text, as the 8086's POP CS.
        return form.FieldCount == 0
            ? matcher.HasLiteral(form.Id, operand.Span)
            : !operand.IsEmpty && matcher.Expressions(operand, form.Id, holes) == form.FieldCount;
    }

    private static ExtensionWordCodec Codec(InstructionSet codes) =>
        codes.Extensions ?? throw new InvalidOperationException($"{codes.Name} has ext fields but no codec.");

    /// <summary>
    ///  Gets a pattern instruction's encoding and length, which its operand's syntax fixes.
    /// </summary>
    /// <param name="codes">A set with opcode patterns.</param>
    /// <param name="matcher">The set's operand syntax.</param>
    /// <param name="statement">A classified instruction.</param>
    /// <param name="project">The project, for the instruction's text in diagnostics.</param>
    /// <param name="symbols">Values known so far in this layout pass.</param>
    /// <param name="address">The instruction's address in this pass.</param>
    /// <param name="length">Receives the instruction's length in bytes.</param>
    /// <returns>The encoding.</returns>
    /// <exception cref="AssemblyError">No form of the mnemonic takes the operand.</exception>
    private static int LayoutPattern(
        InstructionSet codes,
        OperandFormMatcher matcher,
        ref LayoutStatement statement,
        AssemblyProject project,
        AssemblySymbols symbols,
        int address,
        out int length)
    {
        if (!codes.TryGet(statement.Mnemonic, statement.Form, out int encoding))
        {
            if (statement.Mnemonic == InstructionSet.UnknownMnemonic)
            {
                string operation = project.Statements[statement.Line].Operation.ToUpperInvariant();
                throw new AssemblyError(statement.Line, $"Unknown instruction: {operation} {statement.EncodingOperand}.");
            }

            TryMatchPattern(codes, matcher, statement.Mnemonic, statement.EncodingOperand, out _, out string? error);
            throw new AssemblyError(
                statement.Line,
                error ?? $"{codes.MnemonicName(statement.Mnemonic)} has no form that takes '{statement.EncodingOperand}'.");
        }

        OperandForm form = codes.Forms[statement.Form];
        RequireNativeForm(codes, form, statement.Line);
        if (statement.LiteralValue is { } known)
        {
            length = (int)known;
            return encoding;
        }

        if (codes.Extensions is { SizesByConstants: true } codec)
        {
            ResolveConstants(codes, codec, matcher, ref statement, encoding, form, symbols, address);
        }

        length = PatternLength(codes, matcher, encoding, form, statement.EncodingOperand);
        statement.LiteralValue = length;
        return encoding;
    }

    // Puts constants' values in the operand's text, once, since labels can't change them in a later pass.
    private static void ResolveConstants(
        InstructionSet codes,
        ExtensionWordCodec codec,
        OperandFormMatcher matcher,
        ref LayoutStatement statement,
        int encoding,
        OperandForm form,
        AssemblySymbols symbols,
        int address)
    {
        int line = statement.Line;
        ReadOnlyMemory<char> operand = statement.EncodingOperand;
        Span<Range> ranges = stackalloc Range[OperandFormMatcher.MaximumHoles];
        int count = form.FieldCount == 0 ? 0 : matcher.ExpressionRanges(operand.Span, form.Id, ranges);
        for (int field = count - 1; field >= 0; field--)
        {
            if (form.Field(field) != OperandFieldKind.Extended) { continue; }
            ReadOnlyMemory<char> text = operand[ranges[field]];
            if (!codec.TryResolve(
                codes.ExtendedFieldClass(encoding, field),
                text,
                Evaluate,
                out ReadOnlyMemory<char> resolved,
                out string? error))
            {
                throw new AssemblyError(line, error);
            }

            if (!resolved.Equals(text))
            {
                // From the last field to the first, so that the ranges before it stay right
                operand = $"{operand[..ranges[field].Start]}{resolved}{operand[ranges[field].End..]}".AsMemory();
            }
        }

        statement.EncodingOperand = operand;

        bool Evaluate(ReadOnlyMemory<char> expression, out long value)
        {
            ExpressionPrograms programs = symbols.Programs;
            int start = programs.Count;
            bool known = TryValue(expression, symbols, address, line, out value, out _, out _, programs)
                && programs.IsLayoutIndependent(start, programs.Count - start, symbols);

            programs.Truncate(start);
            return known;
        }
    }

    private static int PatternLength(
        InstructionSet codes,
        OperandFormMatcher matcher,
        int encoding,
        OperandForm form,
        ReadOnlyMemory<char> operand)
    {
        Span<ReadOnlyMemory<char>> holes = new ReadOnlyMemory<char>[OperandFormMatcher.MaximumHoles];
        PatternHoles(matcher, operand, form, holes);
        int length = codes.Size(encoding);
        for (int field = 0; field < form.FieldCount; field++)
        {
            if (form.Field(field) != OperandFieldKind.Extended) { continue; }
            ExtensionWordCodec codec = Codec(codes);
            codec.TryParse(codes.ExtendedFieldClass(encoding, field), holes[field], out ExtensionOperand parsed, out _);
            length += codec.GetSize(parsed);
        }

        return length;
    }

    private static bool MatchesPatternBytes(
        ref LayoutStatement statement,
        InstructionSet codes,
        OperandFormMatcher matcher,
        int encoding,
        AssemblySymbols symbols,
        int address,
        ReadOnlySpan<byte> original)
    {
        OperandForm form = codes.Forms[statement.Form];
        if (PatternLength(codes, matcher, encoding, form, statement.EncodingOperand) != original.Length)
        {
            return false;
        }

        statement.Encoding = encoding;
        statement.Address = address;
        statement.Size = original.Length;
        Span<byte> emitted = stackalloc byte[original.Length];
        try
        {
            EmitPattern(in statement, codes, matcher, symbols, emitted);
        }
        catch (AssemblyError)
        {
            return false;
        }

        return emitted.SequenceEqual(original);
    }

    /// <summary>
    ///  Emits a pattern instruction: its opcode word with each field's bits, then each field's extension words and
    ///  operand bytes in the form's extension order.
    /// </summary>
    /// <param name="statement">The laid-out instruction.</param>
    /// <param name="codes">A set with opcode patterns.</param>
    /// <param name="matcher">The set's operand syntax.</param>
    /// <param name="symbols">Final symbol values.</param>
    /// <param name="destination">The instruction's bytes.</param>
    private static void EmitPattern(
        in LayoutStatement statement,
        InstructionSet codes,
        OperandFormMatcher matcher,
        AssemblySymbols symbols,
        Span<byte> destination)
    {
        int encoding = statement.Encoding
            ?? throw new InvalidOperationException("An instruction must have a stabilized encoding before emission.");

        IsaEncoding opcode = codes.Encodings[encoding];
        OperandForm form = codes.Forms[opcode.Form];
        bool big = codes.Endianness == Endianness.Big;
        // The encoding's opcode bytes, of which the set reads its one to four.
        Span<byte> opcodeBytes = [opcode.OpcodeByte(0), opcode.OpcodeByte(1), opcode.OpcodeByte(2), opcode.OpcodeByte(3)];
        codes.TryReadOpcodeWord(opcodeBytes, out uint word);

        Span<ReadOnlyMemory<char>> holes = new ReadOnlyMemory<char>[OperandFormMatcher.MaximumHoles];
        PatternHoles(matcher, statement.EncodingOperand, form, holes);
        int line = statement.Line;
        int position = opcode.OpcodeLength;
        IReadOnlyList<int> order = form.ExtensionOrder;
        for (int index = 0; index < form.FieldCount; index++)
        {
            int field = order.Count == 0 ? index : order[index];
            OperandFieldKind kind = form.Field(field);
            ReadOnlyMemory<char> hole = holes[field];
            switch (kind)
            {
                case OperandFieldKind.Extended:
                    ExtensionWordCodec codec = Codec(codes);
                    codec.TryParse(codes.ExtendedFieldClass(encoding, field), hole, out ExtensionOperand parsed, out _);
                    int size = codec.GetSize(parsed);
                    long value = parsed.Expression.IsEmpty ? 0 : Value(parsed.Expression, symbols, statement.Address, line);
                    uint extensionAddress = (uint)(statement.Address + position);
                    if (!codec.TryEncode(parsed, value, extensionAddress, out uint bits, destination.Slice(position, size), out string? error))
                    {
                        throw new AssemblyError(line, error);
                    }

                    // The codec's class checked the mode's bits, so a field that doesn't fit is a codec defect.
                    if (codes.HasOpcodeField(encoding, field)
                        && !codes.TryPutOpcodeField(encoding, field, word, (int)bits, out word))
                    {
                        throw new InvalidOperationException($"Field {field} of encoding {encoding} does not fit ${bits:X}.");
                    }

                    position += size;
                    break;
                case OperandFieldKind.OpcodeBits or OperandFieldKind.SignedOpcodeBits or OperandFieldKind.QuickOpcodeBits:
                    long number = Value(hole, symbols, statement.Address, line);
                    if (number is < int.MinValue or > int.MaxValue
                        || !codes.TryPutOpcodeField(encoding, field, word, (int)number, out word))
                    {
                        throw new AssemblyError(line, $"'{hole}' does not fit {codes.MnemonicName(statement.Mnemonic)}'s operand.");
                    }

                    break;
                case OperandFieldKind.Word:
                    long operandWord = Value(hole, symbols, statement.Address, line);
                    if (operandWord is < short.MinValue or > ushort.MaxValue)
                    {
                        throw new AssemblyError(line, $"'{hole}' must fit 16 bits.");
                    }

                    PutPatternWord(destination[position..], (uint)operandWord, big);
                    position += sizeof(ushort);
                    break;
                default:
                    throw new AssemblyError(line, $"{form.Name}'s {kind} field cannot be assembled in a bit-pattern set.");
            }
        }

        // Another pattern that fixes more of these bits would read the word back as a different instruction, and a
        // longer one could take a shorter opcode with the operand after it. It is harmless where the name is the same,
        // as with the 8086's AAM, whose usual base has an opcode of its own.
        uint readBack = word;
        for (int index = opcode.OpcodeLength; index < Math.Min(codes.OpcodeWordSize, destination.Length); index++)
        {
            int shift = (codes.OpcodeWordSize - 1 - index) * 8;
            readBack = readBack & ~(0xFFu << shift) | (uint)destination[index] << shift;
        }

        if (!codes.TryDecodeOpcodeWord(readBack, out int decoded)
            || (decoded != encoding
                && (codes.Encodings[decoded].OpcodeLength <= opcode.OpcodeLength
                    || codes.Encodings[decoded].Mnemonic != opcode.Mnemonic)))
        {
            throw new AssemblyError(line, $"{codes.MnemonicName(statement.Mnemonic)} cannot take '{statement.EncodingOperand}'.");
        }

        codes.WriteOpcodeWord(encoding, destination, word);
    }

    private static void PutPatternWord(Span<byte> destination, uint value, bool big)
    {
        destination[big ? 0 : 1] = (byte)(value >> 8);
        destination[big ? 1 : 0] = (byte)value;
    }
}
