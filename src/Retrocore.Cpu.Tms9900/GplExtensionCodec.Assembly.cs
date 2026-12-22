// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;

namespace Retrocore.Cpu.Tms9900;

// Parses and encodes GPL's operands in the syntax Format writes.
public sealed partial class GplExtensionCodec
{
    // A parsed general operand's Detail: the index byte, then flags, then its form.
    private const uint IndexedFlag = 1u << 8;
    private const uint VdpFlag = 1u << 9;
    private const uint IndirectFlag = 1u << 10;
    private const int FormShift = 11;

    // Forms I (one byte), II and III (a 12-bit address) and IV and V (a 16-bit address).
    private const uint ShortForm = 0;
    private const uint TwelveBitForm = 1;
    private const uint ExtendedForm = 2;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A general operand is <c>@a</c>, <c>*a</c>, <c>RAM(a)</c> or <c>RAM(@a)</c>, each optionally indexed, as
    ///   <c>@a(i)</c> or <c>RAM(a(i))</c>. Its form follows the address's text: a number takes the shortest form that
    ///   holds it, unless written in hexadecimal with three digits (at least form II) or four (form IV); an
    ///   expression of constants defined earlier is a number to <see cref="TryResolve"/>, and any other takes form IV,
    ///   since its value is not known when the instruction's length is. The index is a CPU RAM byte's address, a
    ///   number or such constants. An immediate is an expression, which may start with <c>#</c>. MOVE also takes
    ///   <c>ROM(a)</c> and <c>ROM(a(i))</c>, and <c>VDP(n)</c> as its destination.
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
        error = null;
        if (text.IsEmpty)
        {
            error = "Expected an operand.";
            return false;
        }

        ReadOnlySpan<char> span = text.Span;
        bool general = span[0] is '@' or '*' || StartsWith(span, "RAM(");
        bool grom = StartsWith(span, "ROM(");
        switch (fieldClass)
        {
            case General:
                return TryParseOperand(fieldClass, 0, text, out operand, out error);
            case Source or Source2 or Count:
                if (general)
                {
                    return TryParseOperand(fieldClass, 0, text, out operand, out error);
                }

                return TryParseImmediate(fieldClass, 1, text, out operand, out error);
            case Move:
                if (general) { return TryParseOperand(fieldClass, MoveOperand, text, out operand, out error); }
                if (grom) { return TryParseRom(fieldClass, text, out operand, out error); }
                error = $"Expected a GS or ROM(address) as MOVE's source, not '{text}'.";
                return false;
            case Destination:
                if (general) { return TryParseOperand(fieldClass, MoveOperand, text, out operand, out error); }
                if (grom) { return TryParseRom(fieldClass, text, out operand, out error); }
                if (StartsWith(span, "VDP(") && span[^1] == ')')
                {
                    return TryParseImmediate(fieldClass, MoveVdpRegister, Trim(text[4..^1]), out operand, out error);
                }

                error = $"Expected a GD, ROM(address) or VDP(register) as MOVE's destination, not '{text}'.";
                return false;
            default:
                return TryParseImmediate(fieldClass, 0, text, out operand, out error);
        }
    }

    private static bool TryParseImmediate(
        byte fieldClass,
        uint bits,
        ReadOnlyMemory<char> text,
        out ExtensionOperand operand,
        [NotNullWhen(returnValue: false)] out string? error)
    {
        operand = default;
        error = null;
        if (!text.IsEmpty && text.Span[0] == '#')
        {
            text = Trim(text[1..]);
        }

        if (text.IsEmpty)
        {
            error = "Expected a value.";
            return false;
        }

        ReadOnlySpan<char> span = text.Span;
        if (span[0] is '@' or '*' || StartsWith(span, "RAM(") || StartsWith(span, "ROM("))
        {
            error = $"Expected a value, not the operand '{text}'.";
            return false;
        }

        operand = new() { FieldClass = fieldClass, Bits = bits, Expression = text };
        return true;
    }

    private static bool TryParseOperand(
        byte fieldClass,
        uint bits,
        ReadOnlyMemory<char> text,
        out ExtensionOperand operand,
        [NotNullWhen(returnValue: false)] out string? error)
    {
        operand = default;
        error = null;
        uint detail = 0;
        ReadOnlyMemory<char> body;
        ReadOnlySpan<char> span = text.Span;
        if (StartsWith(span, "RAM("))
        {
            if (span[^1] != ')')
            {
                error = $"Expected ')' to close '{text}'.";
                return false;
            }

            detail |= VdpFlag;
            body = Trim(text[4..^1]);
            if (!body.IsEmpty && body.Span[0] == '@')
            {
                detail |= IndirectFlag;
                body = Trim(body[1..]);
            }
        }
        else if (span[0] is '@' or '*')
        {
            if (span[0] == '*')
            {
                detail |= IndirectFlag;
            }

            body = Trim(text[1..]);
        }
        else
        {
            error = $"Expected @a, *a, RAM(a) or RAM(@a), each optionally indexed as @a(i), not '{text}'.";
            return false;
        }

        if (TrySplitIndex(body, out ReadOnlyMemory<char> address, out ReadOnlyMemory<char> indexText))
        {
            if (!TryParseIndex(indexText, out uint index, out error)) { return false; }
            detail |= IndexedFlag | index;
            body = address;
        }

        if (body.IsEmpty)
        {
            error = $"Expected an address in '{text}'.";
            return false;
        }

        detail |= ChooseForm(body.Span, detail) << FormShift;
        operand = new() { FieldClass = fieldClass, Bits = bits, Detail = detail, Expression = body, Index = indexText };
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
        ReadOnlySpan<char> span = text.Span;
        bool grom = StartsWith(span, "ROM(");
        bool parenthesized = grom || StartsWith(span, "RAM(");
        int start = parenthesized ? 4 : 0;
        if (!grom && start < span.Length && span[start] is '@' or '*')
        {
            start++;
        }

        if (start == 0)
        {
            return true;
        }

        ReadOnlyMemory<char> body = parenthesized ? text[start..^1] : text[start..];
        bool indexed = TrySplitIndex(body, out ReadOnlyMemory<char> address, out ReadOnlyMemory<char> index);
        ReadOnlyMemory<char> newIndex = index;
        if (indexed && !TryParseNumber(index.Span, out _, out _))
        {
            if (!constants(index, out long value) || value is < 0 or > 0xFF)
            {
                error = $"The index '{index}' must be 0 to $FF, from numbers and constants defined earlier.";
                return false;
            }

            newIndex = $"${value:X}".AsMemory();
        }

        // A GROM address always takes two bytes, and may be a label
        ReadOnlyMemory<char> newAddress = address;
        if (!grom
            && !TryParseNumber(address.Span, out _, out _)
            && constants(address, out long number)
            && number <= ushort.MaxValue
            && number >= (indexed ? short.MinValue : 0))
        {
            // An offset below an index is a word, as in RAM(-1(i))
            newAddress = $"${number & 0xFFFF:X}".AsMemory();
        }

        if (!newIndex.Equals(index) || !newAddress.Equals(address))
        {
            string end = parenthesized ? ")" : "";
            resolved = (indexed
                ? $"{text[..start]}{newAddress}({newIndex}){end}"
                : $"{text[..start]}{newAddress}{end}").AsMemory();
        }

        return true;
    }

    // An index: a CPU RAM byte's address. A name's value isn't known until TryResolve writes it as a number.
    private static bool TryParseIndex(
        ReadOnlyMemory<char> text,
        out uint index,
        [NotNullWhen(returnValue: false)] out string? error)
    {
        error = null;
        if (!TryParseNumber(text.Span, out index, out _))
        {
            index = 0;
            if (text.IsEmpty)
            {
                error = "Expected an index between the parentheses.";
                return false;
            }
        }

        if (index > 0xFF)
        {
            error = $"The index '{text}' is not a CPU RAM byte's address, 0 to $FF.";
            return false;
        }

        return true;
    }

    // MOVE's GROM address, ROM(a) or ROM(a(i)).
    private static bool TryParseRom(
        byte fieldClass,
        ReadOnlyMemory<char> text,
        out ExtensionOperand operand,
        [NotNullWhen(returnValue: false)] out string? error)
    {
        operand = default;
        if (text.Span[^1] != ')')
        {
            error = $"Expected ')' to close '{text}'.";
            return false;
        }

        ReadOnlyMemory<char> body = Trim(text[4..^1]);
        if (!TrySplitIndex(body, out ReadOnlyMemory<char> address, out ReadOnlyMemory<char> indexText))
        {
            return TryParseImmediate(fieldClass, MoveRom, body, out operand, out error);
        }

        if (!TryParseIndex(indexText, out uint index, out error)
            || !TryParseImmediate(fieldClass, MoveIndexedRom, address, out operand, out error))
        {
            return false;
        }

        operand = operand with { Detail = index, Index = indexText };
        return true;
    }

    // The form an address's text fixes (see TryParse).
    private static uint ChooseForm(ReadOnlySpan<char> address, uint detail)
    {
        if (!TryParseNumber(address, out uint value, out int hexDigits) || hexDigits >= 4 || value > 0xFFF)
        {
            return ExtendedForm;
        }

        bool plain = (detail & (IndexedFlag | VdpFlag | IndirectFlag)) == 0;
        if (plain && value <= 0x7F && hexDigits < 3)
        {
            return ShortForm;
        }

        return (value & 0xF00) == 0xF00 ? ExtendedForm : TwelveBitForm;
    }

    // Splits a trailing (index) from an address, when the parenthesis follows a name, number or parenthesis.
    private static bool TrySplitIndex(
        ReadOnlyMemory<char> text,
        out ReadOnlyMemory<char> address,
        out ReadOnlyMemory<char> index)
    {
        address = text;
        index = default;
        ReadOnlySpan<char> span = text.Span;
        if (span.IsEmpty || span[^1] != ')')
        {
            return false;
        }

        int depth = 0;
        int open = -1;
        for (int position = span.Length - 1; position >= 0; position--)
        {
            if (span[position] == ')')
            {
                depth++;
            }
            else if (span[position] == '(' && --depth == 0)
            {
                open = position;
                break;
            }
        }

        if (open <= 0)
        {
            return false;
        }

        char before = span[open - 1];
        if (!char.IsAsciiLetterOrDigit(before) && before is not ('_' or ')' or '.'))
        {
            return false;
        }

        // .lobyte(a) and b .mod (c) are operators and their operands, not indexes
        if (EndsWithOperator(span[..open]))
        {
            return false;
        }

        address = Trim(text[..open]);
        index = Trim(text[(open + 1)..^1]);
        return true;
    }

    private static bool EndsWithOperator(ReadOnlySpan<char> text) =>
        text.EndsWith(".lobyte", StringComparison.OrdinalIgnoreCase)
            || text.EndsWith(".hibyte", StringComparison.OrdinalIgnoreCase)
            || text.EndsWith(".bankbyte", StringComparison.OrdinalIgnoreCase)
            || text.EndsWith(".not", StringComparison.OrdinalIgnoreCase)
            || text.EndsWith(".and", StringComparison.OrdinalIgnoreCase)
            || text.EndsWith(".or", StringComparison.OrdinalIgnoreCase)
            || text.EndsWith(".xor", StringComparison.OrdinalIgnoreCase)
            || text.EndsWith(".mod", StringComparison.OrdinalIgnoreCase);

    // Reads a decimal number or a $ hexadecimal one, giving the hexadecimal digits written (0 for decimal).
    private static bool TryParseNumber(ReadOnlySpan<char> text, out uint value, out int hexDigits)
    {
        value = 0;
        hexDigits = 0;
        bool hex = !text.IsEmpty && text[0] == '$';
        ReadOnlySpan<char> digits = hex ? text[1..] : text;
        if (digits.IsEmpty || digits.Length > 8)
        {
            return false;
        }

        foreach (char digit in digits)
        {
            int number = hex ? HexValue(digit) : (char.IsAsciiDigit(digit) ? digit - '0' : -1);
            if (number < 0)
            {
                return false;
            }

            value = (value * (hex ? 16u : 10u)) + (uint)number;
        }

        hexDigits = hex ? digits.Length : 0;
        return true;
    }

    private static int HexValue(char digit)
    {
        if (char.IsAsciiDigit(digit))
        {
            return digit - '0';
        }

        char upper = char.ToUpperInvariant(digit);
        return upper is >= 'A' and <= 'F' ? upper - 'A' + 10 : -1;
    }

    /// <inheritdoc/>
    public override int GetSize(in ExtensionOperand operand)
    {
        byte kind = KindOf(operand.FieldClass, operand.Bits);
        if (kind != OperandKind)
        {
            return FixedSize(kind);
        }

        int size = (operand.Detail >> FormShift) switch
        {
            ShortForm => 1,
            TwelveBitForm => 2,
            _ => 3
        };

        return (operand.Detail & IndexedFlag) != 0 ? size + 1 : size;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A one-byte immediate is -<c>$80</c> to <c>$FF</c>; a two-byte one, a GROM address or a table -<c>$8000</c> to
    ///   <c>$FFFF</c>; and a general operand's address 0 to <c>$FFFF</c>. BR's and BS's target must be in the 8K that
    ///   holds the opcode.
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
        // The assembler has made it a number with TryResolve; another caller may not have
        if (!operand.Index.IsEmpty && !TryParseNumber(operand.Index.Span, out _, out _))
        {
            error = $"The index '{operand.Index}' is not a number.";
            return false;
        }

        switch (KindOf(operand.FieldClass, operand.Bits))
        {
            case Immediate8Kind:
                if (value is < sbyte.MinValue or > byte.MaxValue)
                {
                    error = $"The value {value} does not fit in a byte.";
                    return false;
                }

                destination[0] = (byte)value;
                return true;
            case VdpRegisterKind:
                if (value is < 0 or > LastVdpRegister)
                {
                    error = $"The VDP has registers 0 to 7, not {value}.";
                    return false;
                }

                destination[0] = (byte)value;
                return true;
            case BranchKind:
                if (value is < 0 or > ushort.MaxValue || (value & 0xE000) != ((extensionAddress - 1) & 0xE000))
                {
                    error = $"The branch target {value} is not in the same 8K of GROM as the instruction.";
                    return false;
                }

                bits = (uint)(value >> 8) & 0x1F;
                destination[0] = (byte)value;
                return true;
            case Immediate16Kind or LabelKind or GromKind or IndexedGromKind or TableKind:
                if (value is < short.MinValue or > ushort.MaxValue)
                {
                    error = $"The value {value} does not fit in two bytes.";
                    return false;
                }

                destination[0] = (byte)(value >> 8);
                destination[1] = (byte)value;
                if (KindOf(operand.FieldClass, operand.Bits) == IndexedGromKind)
                {
                    destination[2] = (byte)operand.Detail;
                }

                return true;
        }

        return TryEncodeOperand(operand.Detail, value, destination, out error);
    }

    private static bool TryEncodeOperand(
        uint detail,
        long value,
        Span<byte> destination,
        [NotNullWhen(returnValue: false)] out string? error)
    {
        error = null;
        uint form = detail >> FormShift;
        if (form == ShortForm)
        {
            if (value is < 0 or > 0x7F)
            {
                error = $"The address {value} is not in the first 128 bytes of CPU RAM.";
                return false;
            }

            destination[0] = (byte)value;
            return true;
        }

        int header = 0x80;
        header |= (detail & IndexedFlag) != 0 ? 0x40 : 0;
        header |= (detail & VdpFlag) != 0 ? 0x20 : 0;
        header |= (detail & IndirectFlag) != 0 ? 0x10 : 0;
        int position;
        if (form == TwelveBitForm)
        {
            if (value is < 0 or > 0xFFF || (value & 0xF00) == 0xF00)
            {
                error = $"The address {value} does not fit a 12-bit address below $F00.";
                return false;
            }

            destination[0] = (byte)(header | (int)(value >> 8));
            destination[1] = (byte)value;
            position = 2;
        }
        else
        {
            if (value is < 0 or > ushort.MaxValue)
            {
                error = $"The address {value} is not 0 to $FFFF.";
                return false;
            }

            destination[0] = (byte)(header | 0x0F);
            destination[1] = (byte)(value >> 8);
            destination[2] = (byte)value;
            position = 3;
        }

        if ((detail & IndexedFlag) != 0)
        {
            destination[position] = (byte)detail;
        }

        return true;
    }

    private static bool StartsWith(ReadOnlySpan<char> text, string prefix) =>
        text.StartsWith(prefix, StringComparison.OrdinalIgnoreCase);

    private static ReadOnlyMemory<char> Trim(ReadOnlyMemory<char> text)
    {
        ReadOnlySpan<char> span = text.Span;
        int start = 0;
        int end = span.Length;
        while (start < end && char.IsWhiteSpace(span[start]))
        {
            start++;
        }

        while (end > start && char.IsWhiteSpace(span[end - 1]))
        {
            end--;
        }

        return text[start..end];
    }
}
