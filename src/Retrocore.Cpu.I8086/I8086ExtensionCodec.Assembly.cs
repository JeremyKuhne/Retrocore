// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Retrocore.Isa;
using static Retrocore.Cpu.I8086.I8086OperandClass;

namespace Retrocore.Cpu.I8086;

// Parses and encodes the 8086's, 80286's and V30's operands in the syntax Format writes.
public sealed partial class I8086ExtensionCodec
{
    private const string BytePrefix = "BYTE";
    private const string WordPrefix = "WORD";

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The registers are the general registers, their halves and the segment registers, in any case. <c>BYTE</c> and
    ///   <c>WORD</c>, which give memory's size, are no symbols either.
    ///  </para>
    /// </remarks>
    public override bool IsRegister(ReadOnlySpan<char> text) =>
        IsRegisterName(text)
            || text.Equals(BytePrefix, StringComparison.OrdinalIgnoreCase)
            || text.Equals(WordPrefix, StringComparison.OrdinalIgnoreCase);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Memory is <c>[e]</c>, or a base register, an index register or both, joined by <c>+</c>, with an optional
    ///   displacement before, after or between them, as <c>[BX+SI]</c>, <c>[BP-4]</c> and <c>[Table+DI]</c>. <c>BYTE</c> or
    ///   <c>WORD</c> before it gives its size, and is needed only where no register does.
    ///  </para>
    ///  <para>
    ///   A displacement takes a byte when it is a number from -128 to 127, unless it is written in hexadecimal with more
    ///   than two digits, and otherwise a word. <see cref="TryResolve"/> makes an expression of constants a number. So
    ///   does an immediate that the processor can extend from a byte, but only when it is written as a number.
    ///  </para>
    /// </remarks>
    public override bool TryParse(
        byte fieldClass,
        ReadOnlyMemory<char> text,
        out ExtensionOperand operand,
        [NotNullWhen(returnValue: false)] out string? error)
    {
        text = Trim(text);
        operand = default;
        if (text.IsEmpty)
        {
            error = "Expected an operand.";
            return false;
        }

        I8086OperandClass kind = (I8086OperandClass)fieldClass;
        switch (kind)
        {
            case ByteRegister:
                return TryParseRegister(fieldClass, s_byteRegisters, "a byte register", text, out operand, out error);
            case WordRegister:
                return TryParseRegister(fieldClass, s_wordRegisters, "a word register", text, out operand, out error);
            case OtherWordRegister:
                if (!TryParseRegister(fieldClass, s_wordRegisters, "a word register", text, out operand, out error))
                {
                    return false;
                }

                error = operand.Bits == 0 ? "Expected a word register other than AX." : null;
                return error is null;
            case Segment:
                return TryParseRegister(fieldClass, s_segments, "a segment register", text, out operand, out error);
            case LoadedSegment:
                if (!TryParseRegister(fieldClass, s_segments, "a segment register", text, out operand, out error))
                {
                    return false;
                }

                error = operand.Bits == CodeSegment ? "Only a jump, call or return can load CS." : null;
                return error is null;
            case ByteOperand or WordOperand or SizedByteOperand or SizedWordOperand or Memory:
                return TryParseOperand(kind, text, out operand, out error);
            case ByteAddress or WordAddress:
                if (!TryParseMemory(text, out string? size, out uint bits, out Range offset, out error)
                    || !IsSize(size, isByte: kind == ByteAddress, text, out error))
                {
                    return false;
                }

                if (bits != DirectAddress)
                {
                    error = $"Expected an offset alone in brackets, not '{text}'.";
                    return false;
                }

                operand = new() { FieldClass = fieldClass, Expression = text[offset] };
                return true;
            case Far:
                return TryParseFar(fieldClass, text, out operand, out error);
        }

        if (IsRegisterName(text.Span) || IsMemory(text.Span))
        {
            error = $"Expected a value, not '{text}'.";
            return false;
        }

        if (kind == SignedImmediate8 && !IsSignedByte(text.Span))
        {
            error = $"Expected a number from -128 to 127, not '{text}'.";
            return false;
        }

        error = null;
        operand = new() { FieldClass = fieldClass, Expression = text };
        return true;
    }

    /// <inheritdoc/>
    public override bool SizesByConstants => true;

    /// <inheritdoc/>
    public override bool TryResolve(
        byte fieldClass,
        ReadOnlyMemory<char> text,
        ExtensionConstants constants,
        out ReadOnlyMemory<char> resolved,
        [NotNullWhen(returnValue: false)] out string? error)
    {
        resolved = text;
        error = null;
        switch ((I8086OperandClass)fieldClass)
        {
            case ByteOperand or WordOperand or SizedByteOperand or SizedWordOperand or Memory:
                if (IsMemory(text.Span)
                    && TryParseMemory(text, out _, out uint bits, out Range displacement, out _)
                    && Mode(bits) == WordDisplacementMode
                    && !TryParseNumber(text.Span[displacement], out _, out _)
                    && constants(text[displacement], out long value)
                    && value is >= sbyte.MinValue and <= sbyte.MaxValue)
                {
                    // A - before the expression is part of it, and a + is not.
                    ReadOnlyMemory<char> before = text[..displacement.Start];
                    if (before.Span[^1] == '+') { before = before[..^1]; }
                    string sign = value >= 0 && before.Span[^1] != '[' ? "+" : "";
                    string number = value.ToString(CultureInfo.InvariantCulture);
                    resolved = $"{before}{sign}{number}{text[displacement.End..]}".AsMemory();
                }

                return true;
            case Far when TrySplitFar(text, out ReadOnlyMemory<char> segment, out ReadOnlyMemory<char> offset):
                if (TryParseNumber(segment.Span, out _, out _)) { return true; }
                if (!constants(segment, out value) || value is < 0 or > ushort.MaxValue)
                {
                    error = $"The segment '{segment}' must be 0 to $FFFF, from numbers and constants defined earlier.";
                    return false;
                }

                resolved = $"{value}:{offset}".AsMemory();
                return true;
            default:
                return true;
        }
    }

    /// <inheritdoc/>
    public override int GetSize(in ExtensionOperand operand)
    {
        TryGetSize(operand.FieldClass, operand.Bits, extension: default, out int size);
        return size;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A byte is -<c>$80</c> to <c>$FF</c>, and a word, an offset included, -<c>$8000</c> to <c>$FFFF</c>. A near target
    ///   is any address less than 64K away, since IP wraps within its segment; where the segment starts is not known
    ///   here, so a target outside it is not an error.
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
        bits = operand.Bits;
        error = null;
        switch ((I8086OperandClass)operand.FieldClass)
        {
            case Immediate8:
                if (value is < sbyte.MinValue or > byte.MaxValue)
                {
                    error = $"The value {value} does not fit in a byte.";
                    return false;
                }

                destination[0] = (byte)value;
                return true;
            case SignedImmediate8:
                return TryPutSignedByte(value, destination, out error);
            case ByteAddress or WordAddress or Immediate16:
                return TryPutWord(value, destination, out error);
            case Short:
                if (!TryGetDistance(value, extensionAddress + 1, out long distance, out error)) { return false; }
                if (distance is < sbyte.MinValue or > sbyte.MaxValue)
                {
                    error = $"The jump target is {distance} bytes away; a short jump reaches -128 to 127.";
                    return false;
                }

                destination[0] = (byte)distance;
                return true;
            case Near:
                if (!TryGetDistance(value, extensionAddress + 2, out distance, out error)) { return false; }
                if (distance is < -ushort.MaxValue or > ushort.MaxValue)
                {
                    error = $"The target is {distance} bytes away, in another segment, which JMPF and CALLF reach.";
                    return false;
                }

                PutWord(destination, distance);
                return true;
            case Far:
                // The assembler has made the segment a number with TryResolve; another caller may not have.
                if (!TryParseNumber(operand.Index.Span, out long segment, out _) || segment is < 0 or > ushort.MaxValue)
                {
                    error = $"The segment '{operand.Index}' is not a number from 0 to $FFFF.";
                    return false;
                }

                PutWord(destination[2..], segment);
                return TryPutWord(value, destination, out error);
            case ByteRegister or WordRegister or OtherWordRegister or Segment or LoadedSegment:
                return true;
        }

        return DisplacementSize(bits) switch
        {
            1 => TryPutSignedByte(value, destination, out error),
            2 => TryPutWord(value, destination, out error),
            _ => true
        };
    }

    private static bool IsRegisterName(ReadOnlySpan<char> text) =>
        IndexOf(s_wordRegisters, text) >= 0 || IndexOf(s_byteRegisters, text) >= 0 || IndexOf(s_segments, text) >= 0;

    private static int IndexOf(string[] names, ReadOnlySpan<char> text)
    {
        for (int index = 0; index < names.Length; index++)
        {
            if (text.Equals(names[index], StringComparison.OrdinalIgnoreCase)) { return index; }
        }

        return -1;
    }

    private static bool TryParseRegister(
        byte fieldClass,
        string[] names,
        string description,
        ReadOnlyMemory<char> text,
        out ExtensionOperand operand,
        [NotNullWhen(returnValue: false)] out string? error)
    {
        int register = IndexOf(names, text.Span);
        operand = new() { FieldClass = fieldClass, Bits = (uint)Math.Max(register, 0) };
        error = register >= 0
            ? null
            : $"Expected {description}, not '{text}'. Memory needs BYTE or WORD before it where no register gives its size.";

        return error is null;
    }

    // A register of the class's size, or memory.
    private static bool TryParseOperand(
        I8086OperandClass kind,
        ReadOnlyMemory<char> text,
        out ExtensionOperand operand,
        [NotNullWhen(returnValue: false)] out string? error)
    {
        operand = default;
        bool isByte = kind is ByteOperand or SizedByteOperand;
        if (!IsMemory(text.Span))
        {
            int register = kind == Memory ? -1 : IndexOf(isByte ? s_byteRegisters : s_wordRegisters, text.Span);
            if (register < 0)
            {
                error = kind == Memory
                    ? $"Expected memory in brackets, not '{text}'."
                    : $"Expected a {(isByte ? "byte" : "word")} register or memory in brackets, not '{text}'.";

                return false;
            }

            error = null;
            operand = new() { FieldClass = (byte)kind, Bits = (RegisterMode << 3) | (uint)register };
            return true;
        }

        if (!TryParseMemory(text, out string? size, out uint bits, out Range displacement, out error)) { return false; }
        if (size is null && kind is SizedByteOperand or SizedWordOperand)
        {
            error = $"'{text}' needs its size, as BYTE {text} or WORD {text}.";
            return false;
        }

        if (kind == Memory && size is not null)
        {
            error = $"'{text}' takes no size here.";
            return false;
        }

        if (!IsSize(size, isByte, text, out error)) { return false; }
        operand = new() { FieldClass = (byte)kind, Bits = bits, Expression = text[displacement] };
        return true;
    }

    private static bool IsSize(
        string? size,
        bool isByte,
        ReadOnlyMemory<char> text,
        [NotNullWhen(returnValue: false)] out string? error)
    {
        error = size is null || (size == BytePrefix) == isByte
            ? null
            : $"The instruction cannot take a {size.ToLowerInvariant()} here, '{text}'.";

        return error is null;
    }

    // Whether text is memory's: a bracket, after BYTE or WORD or not.
    private static bool IsMemory(ReadOnlySpan<char> text) => text[SizeLength(text)..].StartsWith('[');

    private static int SizeLength(ReadOnlySpan<char> text)
    {
        bool isSized = text.StartsWith(BytePrefix, StringComparison.OrdinalIgnoreCase)
            || text.StartsWith(WordPrefix, StringComparison.OrdinalIgnoreCase);

        if (!isSized) { return 0; }
        ReadOnlySpan<char> rest = text[BytePrefix.Length..];
        int spaces = rest.Length - rest.TrimStart().Length;
        return rest[spaces..].StartsWith('[') ? BytePrefix.Length + spaces : 0;
    }

    // Splits memory into its size, if it has one, its mod and r/m, and where the text has its displacement or offset.
    private static bool TryParseMemory(
        ReadOnlyMemory<char> text,
        out string? size,
        out uint bits,
        out Range displacement,
        [NotNullWhen(returnValue: false)] out string? error)
    {
        ReadOnlySpan<char> span = text.Span;
        int start = SizeLength(span);
        size = start == 0 ? null : char.ToUpperInvariant(span[0]) == 'B' ? BytePrefix : WordPrefix;
        bits = 0;
        displacement = default;
        error = $"Expected memory such as [BX+SI], [BP-4] or [$1234], not '{text}'.";
        if (!span[start..].StartsWith('[') || span[^1] != ']') { return false; }

        start++;
        int end = span.Length - 1;
        string? first = null;
        string? second = null;

        // The registers are at either end, and what is left is the displacement.
        while (TryTakeRegister(span, ref start, ref end, out string? name))
        {
            if (second is not null) { return false; }
            second = first;
            first = name;
        }

        bool hasDisplacement = start < end;
        if (first is null)
        {
            if (!hasDisplacement) { return false; }
            bits = DirectAddress;
        }
        else
        {
            int selection = second is null
                ? Array.IndexOf(s_bases, first)
                : Math.Max(Array.IndexOf(s_bases, $"{first}+{second}"), Array.IndexOf(s_bases, $"{second}+{first}"));

            if (selection < 0)
            {
                error = $"'{text}' must have one of BX and BP, one of SI and DI, or one of each.";
                return false;
            }

            uint mode = !hasDisplacement ? 0u : IsSignedByte(span[start..end]) ? ByteDisplacementMode : WordDisplacementMode;

            // [BP] alone has no mod of 0.
            if (mode == 0 && selection == (int)DirectAddress) { mode = ByteDisplacementMode; }
            bits = (mode << 3) | (uint)selection;
        }

        displacement = start..end;
        error = null;
        return true;
    }

    // Takes a base or index register, with its +, from the start or the end of what is in memory's brackets.
    private static bool TryTakeRegister(
        ReadOnlySpan<char> text,
        ref int start,
        ref int end,
        [NotNullWhen(returnValue: true)] out string? name)
    {
        ReadOnlySpan<char> body = text[start..end];
        int length = body.IndexOfAny('+', '-');
        ReadOnlySpan<char> word = length < 0 ? body : body[..length];
        int register = IndexOf(s_wordRegisters, word.Trim());
        if (register >= 0 && length != body.Length - 1)
        {
            // A - stays, as the displacement's sign.
            start = length < 0 ? end : body[length] == '+' ? start + length + 1 : start + length;
            name = s_wordRegisters[register];
            return true;
        }

        int plus = body.LastIndexOf('+');
        register = plus > 0 ? IndexOf(s_wordRegisters, body[(plus + 1)..].Trim()) : -1;
        name = register < 0 ? null : s_wordRegisters[register];
        if (name is null) { return false; }
        end = start + plus;
        return true;
    }

    // A far address is its segment and its offset, as $F000:$E05B.
    private static bool TryParseFar(
        byte fieldClass,
        ReadOnlyMemory<char> text,
        out ExtensionOperand operand,
        [NotNullWhen(returnValue: false)] out string? error)
    {
        operand = default;
        if (IsMemory(text.Span) || !TrySplitFar(text, out ReadOnlyMemory<char> segment, out ReadOnlyMemory<char> offset))
        {
            error = $"Expected a segment and an offset, as $F000:$E05B, not '{text}'.";
            return false;
        }

        error = null;
        operand = new() { FieldClass = fieldClass, Expression = offset, Index = segment };
        return true;
    }

    private static bool TrySplitFar(
        ReadOnlyMemory<char> text,
        out ReadOnlyMemory<char> segment,
        out ReadOnlyMemory<char> offset)
    {
        ReadOnlySpan<char> span = text.Span;
        for (int index = 1; index < span.Length - 1; index++)
        {
            if (span[index] != ':') { continue; }

            // The :: of a scoped name is not the one between them.
            if (span[index + 1] == ':')
            {
                index++;
                continue;
            }

            segment = Trim(text[..index]);
            offset = Trim(text[(index + 1)..]);
            return !segment.IsEmpty && !offset.IsEmpty;
        }

        segment = default;
        offset = default;
        return false;
    }

    private bool TryGetDistance(
        long target,
        uint next,
        out long distance,
        [NotNullWhen(returnValue: false)] out string? error)
    {
        distance = target - next;
        error = target >= 0 && target <= _addressMask
            ? null
            : $"The target {target} is outside the {_addressBits}-bit address space.";

        // The addresses wrap from the last to 0.
        if (distance > _addressMask / 2) { distance -= _addressMask + 1L; }
        if (distance < -(_addressMask / 2)) { distance += _addressMask + 1L; }
        return error is null;
    }

    private static bool TryPutSignedByte(
        long value,
        Span<byte> destination,
        [NotNullWhen(returnValue: false)] out string? error)
    {
        error = value is >= sbyte.MinValue and <= sbyte.MaxValue ? null : $"The value {value} is not from -128 to 127.";
        destination[0] = (byte)value;
        return error is null;
    }

    private static bool TryPutWord(
        long value,
        Span<byte> destination,
        [NotNullWhen(returnValue: false)] out string? error)
    {
        error = value is >= short.MinValue and <= ushort.MaxValue ? null : $"The value {value} does not fit in 16 bits.";
        PutWord(destination, value);
        return error is null;
    }

    private static void PutWord(Span<byte> destination, long value)
    {
        destination[0] = (byte)value;
        destination[1] = (byte)(value >> 8);
    }

    // Whether text is a number that takes a byte: two hexadecimal digits at most, or any other from -128 to 127.
    private static bool IsSignedByte(ReadOnlySpan<char> text) =>
        TryParseNumber(text, out long value, out int hexDigits)
            && hexDigits <= 2
            && value is >= sbyte.MinValue and <= sbyte.MaxValue;

    // Reads a decimal number or a $ hexadecimal one, after a minus or not, and gives its hexadecimal digits (0 for a
    // decimal number).
    private static bool TryParseNumber(ReadOnlySpan<char> text, out long value, out int hexDigits)
    {
        text = text.Trim();
        bool negative = text.StartsWith('-');
        if (negative) { text = text[1..]; }
        bool isHexadecimal = text.StartsWith('$');
        if (isHexadecimal) { text = text[1..]; }
        hexDigits = isHexadecimal ? text.Length : 0;
        NumberStyles style = isHexadecimal ? NumberStyles.AllowHexSpecifier : NumberStyles.None;
        bool parsed = uint.TryParse(text, style, CultureInfo.InvariantCulture, out uint number);
        value = negative ? -(long)number : number;
        return parsed;
    }

    private static ReadOnlyMemory<char> Trim(ReadOnlyMemory<char> text) => text.Trim();
}
