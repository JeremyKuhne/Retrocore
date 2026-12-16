// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Cpu.M68000;

// Parses and encodes the 68000's ext fields in the syntax Format writes.
public sealed partial class M68000ExtensionCodec
{
    // An index register's bits in the high byte of a brief extension word: the register (D0-A7) and a long index.
    private const int IndexRegisterShift = 4;
    private const uint LongIndex = 8;

    private const uint ImmediateMode = 0b111_100;
    private const uint AbsoluteShortMode = 0b111_000;
    private const uint AbsoluteLongMode = 0b111_001;
    private const uint ProgramDisplacementMode = 0b111_010;
    private const uint ProgramIndexedMode = 0b111_011;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The registers are <c>D0</c>-<c>D7</c>, <c>A0</c>-<c>A7</c>, <c>SP</c> for <c>A7</c> and <c>PC</c>, in any
    ///   case.
    ///  </para>
    /// </remarks>
    public override bool IsRegister(ReadOnlySpan<char> text) => IsRegisterName(text);

    private static bool IsRegisterName(ReadOnlySpan<char> text) =>
        TryGetRegister(text, out _) || text.Equals("PC", StringComparison.OrdinalIgnoreCase);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   An address is <c>Dn</c>, <c>An</c>, <c>[An]</c>, <c>[An]+</c>, <c>-[An]</c>, <c>[d,An]</c>,
    ///   <c>[d,An,Xn.W]</c> (or <c>.L</c>; <c>.W</c> when there is no size), <c>[address].W</c> for a short absolute
    ///   address and <c>[address]</c> for a long one, <c>[target,PC]</c>, <c>[target,PC,Xn.W]</c> or
    ///   <c>#value</c>; a PC-relative address gives its target, as a branch does. An immediate, a branch's target
    ///   and a displacement are an expression alone, since their forms write any <c>#</c>. A register list is runs
    ///   of registers such as <c>D0-D3/A6</c>, or <c>#mask</c> with D0 in bit 0 whichever way the list's word
    ///   holds it. <c>D0</c>-<c>D7</c>, <c>A0</c>-<c>A7</c>, <c>SP</c> and <c>PC</c> are never symbols, so <c>[D0]</c>
    ///   is malformed rather than an address.
    ///  </para>
    /// </remarks>
    public override bool TryParse(
        byte fieldClass,
        ReadOnlyMemory<char> text,
        out ExtensionOperand operand,
        [NotNullWhen(returnValue: false)] out string? error)
    {
        (_, M68000ExtensionCategory kind, _) = s_categories[fieldClass & CategoryMask];
        text = Trim(text);
        operand = default;
        error = null;
        if (text.IsEmpty)
        {
            error = "Expected an operand.";
            return false;
        }

        switch (kind)
        {
            case M68000ExtensionCategory.List or M68000ExtensionCategory.ReversedList:
                if (text.Span[0] == '#')
                {
                    operand = new() { FieldClass = fieldClass, Expression = Trim(text[1..]) };
                    return HasExpression(operand, out error);
                }

                if (!TryParseList(text.Span, out uint mask))
                {
                    error = $"Expected a register list such as D0-D3/A6, not '{text}'.";
                    return false;
                }

                operand = new() { FieldClass = fieldClass, Detail = mask };
                return true;
            case not M68000ExtensionCategory.Address:
                operand = new() { FieldClass = fieldClass, Expression = text };
                return true;
        }

        if (!TryParseAddress(text, out uint bits, out uint detail, out ReadOnlyMemory<char> expression, out error))
        {
            return false;
        }

        if (!IsValid(fieldClass, bits))
        {
            error = $"The instruction cannot take '{text}' here.";
            return false;
        }

        operand = new() { FieldClass = fieldClass, Bits = bits, Detail = detail, Expression = expression };
        return true;
    }

    /// <inheritdoc/>
    public override int GetSize(in ExtensionOperand operand)
    {
        (_, M68000ExtensionCategory kind, _) = s_categories[operand.FieldClass & CategoryMask];
        int operandSize = operand.FieldClass >> SizeShift;
        return kind switch
        {
            M68000ExtensionCategory.Immediate => operandSize == 3 ? 4 : 2,
            M68000ExtensionCategory.Branch => 0,
            M68000ExtensionCategory.Address => ModeBit(operand.Bits) switch
            {
                Displacement or Indexed or AbsoluteShort or ProgramDisplacement or ProgramIndexed => 2,
                AbsoluteLong => 4,
                Immediate => operandSize == 3 ? 4 : 2,
                _ => 0
            },
            _ => 2
        };
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Displacements and branches are signed and reach as far as their bits do, measured within the 24-bit
    ///   address space; a branch's or a PC-relative address's target must be in it. A short absolute address may be
    ///   given as its word, signed or not (-<c>$8000</c> to <c>$FFFF</c>), or as the address the 68000 sign-extends
    ///   it to, in 24 bits (<c>$FF8000</c>-<c>$FFFFFF</c>) or 32 (<c>$FFFF8000</c>-<c>$FFFFFFFF</c>). A byte immediate may be negative to -128; one up to
    ///   <c>$FFFF</c> fills the whole word, as <see cref="Format"/> shows a word whose high byte is set, so that
    ///   text assembles back to the same bytes.
    ///  </para>
    /// </remarks>
    public override bool TryEncode(
        in ExtensionOperand operand,
        long value,
        uint extensionAddress,
        out uint bits,
        Span<byte> destination,
        [NotNullWhen(returnValue: false)] out string? error)
    {
        (_, M68000ExtensionCategory kind, _) = s_categories[operand.FieldClass & CategoryMask];
        int operandSize = operand.FieldClass >> SizeShift;
        bits = operand.Bits;
        error = null;

        // A target is an address, which a displacement reaches by wrapping within the 24-bit address space.
        bool relative = kind is M68000ExtensionCategory.Branch or M68000ExtensionCategory.BranchWord
            || (kind == M68000ExtensionCategory.Address && ModeBit(bits) is ProgramDisplacement or ProgramIndexed);

        if (relative && value is < 0 or > AddressMask)
        {
            error = $"The target {value} is outside the 24-bit address space.";
            return false;
        }

        switch (kind)
        {
            case M68000ExtensionCategory.Immediate:
                return TryImmediate(operandSize, value, destination, out error);
            case M68000ExtensionCategory.Branch:
                long offset = Relative(value, extensionAddress);
                if (offset is < sbyte.MinValue or > sbyte.MaxValue || offset == 0)
                {
                    error = offset == 0
                        ? "A short branch cannot go to the next instruction; write the word branch, as BRA.W."
                        : $"The branch target is {offset} bytes away; a short branch reaches -128 to 127.";

                    return false;
                }

                bits = (uint)offset & 0xFF;
                return true;
            case M68000ExtensionCategory.BranchWord:
                return TrySigned(Relative(value, extensionAddress), 16, "branch target", destination, out error);
            case M68000ExtensionCategory.Displacement:
                return TrySigned(value, 16, "displacement", destination, out error);
            case M68000ExtensionCategory.List or M68000ExtensionCategory.ReversedList:
                uint mask = operand.Detail;
                if (!operand.Expression.IsEmpty)
                {
                    if (value is < 0 or > ushort.MaxValue)
                    {
                        error = "A register list's mask must fit 16 bits.";
                        return false;
                    }

                    mask = (uint)value;
                }

                if (kind == M68000ExtensionCategory.ReversedList) { mask = Reverse(mask); }
                PutWord(destination, mask);
                return true;
        }

        switch (ModeBit(bits))
        {
            case Displacement:
                return TrySigned(value, 16, "displacement", destination, out error);
            case Indexed:
                destination[0] = (byte)operand.Detail;
                return TrySigned(value, 8, "displacement", destination[1..], out error);
            case ProgramDisplacement:
                return TrySigned(Relative(value, extensionAddress), 16, "target", destination, out error);
            case ProgramIndexed:
                destination[0] = (byte)operand.Detail;
                return TrySigned(Relative(value, extensionAddress), 8, "target", destination[1..], out error);
            case AbsoluteShort:
                if (value is >= short.MinValue and <= ushort.MaxValue
                    or >= 0xFF_8000 and <= 0xFF_FFFF
                    or >= 0xFFFF_8000 and <= uint.MaxValue)
                {
                    PutWord(destination, (uint)value);
                    return true;
                }

                error = "A short absolute address is a word (-$8000 to $FFFF) or its sign-extended address "
                    + $"($FF8000-$FFFFFF or $FFFF8000-$FFFFFFFF), not {value}.";

                return false;
            case AbsoluteLong:
                if (value is >= int.MinValue and <= uint.MaxValue)
                {
                    PutLong(destination, (uint)value);
                    return true;
                }

                error = "An absolute address must fit 32 bits.";
                return false;
            case Immediate:
                return TryImmediate(operandSize, value, destination, out error);
            default:
                return true;
        }
    }

    // A target's distance from the extension word, the PC a 68000 adds the displacement to, within 24 bits.
    private static long Relative(long target, uint extensionAddress)
    {
        long offset = (target - extensionAddress) & AddressMask;
        return offset > (AddressMask >> 1) ? offset - (AddressMask + 1L) : offset;
    }

    private static bool TrySigned(
        long value,
        int bits,
        string name,
        Span<byte> destination,
        [NotNullWhen(returnValue: false)] out string? error)
    {
        long limit = 1L << (bits - 1);
        if (value < -limit || value >= limit)
        {
            error = $"The {name} is {value} bytes away; it reaches {-limit} to {limit - 1}.";
            return false;
        }

        error = null;
        if (bits == 8)
        {
            destination[0] = (byte)value;
        }
        else
        {
            PutWord(destination, (uint)value);
        }

        return true;
    }

    private static bool TryImmediate(
        int operandSize,
        long value,
        Span<byte> destination,
        [NotNullWhen(returnValue: false)] out string? error)
    {
        error = null;
        switch (operandSize)
        {
            case 1 when value is >= sbyte.MinValue and <= byte.MaxValue:
                PutWord(destination, (uint)value & 0xFF);
                return true;
            case 1 when value is > byte.MaxValue and <= ushort.MaxValue:
            case 2 when value is >= short.MinValue and <= ushort.MaxValue:
                PutWord(destination, (uint)value);
                return true;
            case 3 when value is >= int.MinValue and <= uint.MaxValue:
                PutLong(destination, (uint)value);
                return true;
        }

        error = operandSize switch
        {
            1 => "A byte immediate must be -128 to 255, or a whole word to $FFFF.",
            2 => "The immediate must fit 16 bits.",
            _ => "The immediate must fit 32 bits."
        };

        return false;
    }

    private static void PutWord(Span<byte> destination, uint value)
    {
        destination[0] = (byte)(value >> 8);
        destination[1] = (byte)value;
    }

    private static void PutLong(Span<byte> destination, uint value)
    {
        PutWord(destination, value >> 16);
        PutWord(destination[2..], value);
    }

    private static bool HasExpression(in ExtensionOperand operand, [NotNullWhen(returnValue: false)] out string? error)
    {
        error = operand.Expression.IsEmpty ? "Expected an expression after '#'." : null;
        return error is null;
    }

    // An address's mode and register, an index word's high byte, and the expression it takes, if any.
    private static bool TryParseAddress(
        ReadOnlyMemory<char> text,
        out uint bits,
        out uint detail,
        out ReadOnlyMemory<char> expression,
        [NotNullWhen(returnValue: false)] out string? error)
    {
        bits = 0;
        detail = 0;
        expression = default;
        error = null;
        ReadOnlySpan<char> span = text.Span;
        if (span[0] == '#')
        {
            bits = ImmediateMode;
            expression = Trim(text[1..]);
            if (expression.IsEmpty)
            {
                error = "Expected an expression after '#'.";
                return false;
            }

            return true;
        }

        if (TryGetRegister(span, out int register))
        {
            bits = (uint)register;
            return true;
        }

        bool predecrement = span[0] == '-' && span.Length > 1 && Trim(text[1..]).Span is ['[', ..];
        ReadOnlyMemory<char> rest = predecrement ? Trim(text[1..]) : text;
        int close = rest.Span.LastIndexOf(']');
        if (rest.Span[0] != '[' || close < 0)
        {
            error = $"Expected a register, an address in brackets or an immediate, not '{text}'.";
            return false;
        }

        ReadOnlySpan<char> suffix = rest.Span[(close + 1)..].Trim();
        ReadOnlyMemory<char> inner = rest[1..close];
        Span<Range> parts = stackalloc Range[4];
        int count = SplitTopLevel(inner.Span, parts);
        ReadOnlyMemory<char> first = Trim(inner[parts[0]]);

        // [An], [An]+ and -[An].
        if (count == 1 && TryGetRegister(first.Span, out register) && register >= 8)
        {
            uint mode = predecrement
                ? (suffix.IsEmpty ? 4u : 0u)
                : (suffix.IsEmpty ? 2u : suffix is "+" ? 3u : 0u);

            if (mode == 0) { return Malformed(text, out error); }
            bits = (mode << 3) | (uint)(register & 7);
            return true;
        }

        // A register where an expression goes, as [D0] or [A1,A0], is a mistake rather than a symbol.
        if (predecrement || IsRegisterName(first.Span)) { return Malformed(text, out error); }

        // [address] and [address].W.
        if (count == 1)
        {
            bool shortAddress = suffix.Equals(".W", StringComparison.OrdinalIgnoreCase);
            if (!shortAddress && !suffix.IsEmpty && !suffix.Equals(".L", StringComparison.OrdinalIgnoreCase))
            {
                return Malformed(text, out error);
            }

            bits = shortAddress ? AbsoluteShortMode : AbsoluteLongMode;
            expression = first;
            return !first.IsEmpty || Malformed(text, out error);
        }

        if (!suffix.IsEmpty || count > 3 || first.IsEmpty) { return Malformed(text, out error); }
        ReadOnlySpan<char> baseRegister = inner.Span[parts[1]].Trim();
        bool program = baseRegister.Equals("PC", StringComparison.OrdinalIgnoreCase);
        if (!program && !(TryGetRegister(baseRegister, out register) && register >= 8))
        {
            return Malformed(text, out error);
        }

        expression = first;
        if (count == 2)
        {
            bits = program ? ProgramDisplacementMode : (5u << 3) | (uint)(register & 7);
            return true;
        }

        // An index register, word-sized unless it says .L.
        ReadOnlySpan<char> index = inner.Span[parts[2]].Trim();
        bool longIndex = false;
        if (index.Length > 2 && index[^2] == '.')
        {
            longIndex = index[^1] is 'L' or 'l';
            if (!longIndex && index[^1] is not ('W' or 'w')) { return Malformed(text, out error); }
            index = index[..^2];
        }

        if (!TryGetRegister(index, out int indexRegister)) { return Malformed(text, out error); }
        detail = ((uint)indexRegister << IndexRegisterShift) | (longIndex ? LongIndex : 0);
        bits = program ? ProgramIndexedMode : (6u << 3) | (uint)(register & 7);
        return true;
    }

    private static bool Malformed(ReadOnlyMemory<char> text, [NotNullWhen(returnValue: false)] out string? error)
    {
        error = $"Malformed address '{text}'.";
        return false;
    }

    // Splits at commas outside parentheses and quotes; returns the part count, or more than the span holds.
    private static int SplitTopLevel(ReadOnlySpan<char> text, Span<Range> parts)
    {
        int count = 0;
        int start = 0;
        int depth = 0;
        char quote = '\0';
        for (int index = 0; index < text.Length; index++)
        {
            char current = text[index];
            if (quote != '\0')
            {
                if (current == quote) { quote = '\0'; }
                continue;
            }

            switch (current)
            {
                case '\'' or '"':
                    quote = current;
                    break;
                case '(':
                    depth++;
                    break;
                case ')':
                    depth--;
                    break;
                case ',' when depth == 0:
                    if (count < parts.Length) { parts[count] = start..index; }
                    count++;
                    start = index + 1;
                    break;
            }
        }

        if (count < parts.Length) { parts[count] = start..text.Length; }
        return count + 1;
    }

    // D0-D7 as 0-7, A0-A7 and SP as 8-15.
    private static bool TryGetRegister(ReadOnlySpan<char> text, out int register)
    {
        register = 0;
        if (text.Equals("SP", StringComparison.OrdinalIgnoreCase))
        {
            register = 15;
            return true;
        }

        if (text.Length != 2 || text[1] is < '0' or > '7') { return false; }
        int bank = text[0] switch
        {
            'D' or 'd' => 0,
            'A' or 'a' => 8,
            _ => -1
        };

        if (bank < 0) { return false; }
        register = bank + (text[1] - '0');
        return true;
    }

    // Registers and runs of registers separated by slashes, as D0-D3/A6, as a mask with D0 in bit 0.
    private static bool TryParseList(ReadOnlySpan<char> text, out uint mask)
    {
        mask = 0;
        while (true)
        {
            int slash = text.IndexOf('/');
            ReadOnlySpan<char> item = (slash < 0 ? text : text[..slash]).Trim();
            int dash = item.IndexOf('-');
            if (!TryGetRegister((dash < 0 ? item : item[..dash]).Trim(), out int first)) { return false; }
            int last = first;
            if (dash >= 0 && (!TryGetRegister(item[(dash + 1)..].Trim(), out last) || last < first)) { return false; }
            for (int register = first; register <= last; register++) { mask |= 1u << register; }
            if (slash < 0) { return true; }
            text = text[(slash + 1)..];
        }
    }

    private static ReadOnlyMemory<char> Trim(ReadOnlyMemory<char> text)
    {
        ReadOnlySpan<char> span = text.Span;
        int start = 0;
        while (start < span.Length && char.IsWhiteSpace(span[start])) { start++; }
        int end = span.Length;
        while (end > start && char.IsWhiteSpace(span[end - 1])) { end--; }
        return text[start..end];
    }
}
