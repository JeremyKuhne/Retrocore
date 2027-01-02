// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68000;

/// <summary>
///  Reads and writes the parts of the 68000 family's operands that its processors have in common: big-endian words,
///  numbers, registers and register lists.
/// </summary>
internal static class M68000OperandText
{
    /// <summary>
    ///  Gets a big-endian word.
    /// </summary>
    /// <param name="extension">The extension words.</param>
    /// <returns>The word.</returns>
    internal static ushort Word(ReadOnlySpan<byte> extension) => (ushort)((extension[0] << 8) | extension[1]);

    /// <summary>
    ///  Gets a big-endian long word.
    /// </summary>
    /// <param name="extension">The extension words.</param>
    /// <returns>The long word.</returns>
    internal static uint Long(ReadOnlySpan<byte> extension) =>
        ((uint)Word(extension) << 16) | (uint)((extension[2] << 8) | extension[3]);

    /// <summary>
    ///  Gets an immediate; a byte is the low byte of its word.
    /// </summary>
    /// <param name="operandSize">1 for a byte, 2 for a word or 3 for a long word.</param>
    /// <param name="extension">The extension words.</param>
    /// <returns>The value.</returns>
    internal static uint ImmediateValue(int operandSize, ReadOnlySpan<byte> extension) => operandSize switch
    {
        1 => extension[1],
        2 => Word(extension),
        _ => Long(extension)
    };

    /// <summary>
    ///  Appends an immediate at its operation's size; a byte whose word's high byte is set, which the processor
    ///  ignores, as the whole word, so that the text loses no byte.
    /// </summary>
    /// <param name="buffer">The destination.</param>
    /// <param name="length">The write position, advanced past the text.</param>
    /// <param name="operandSize">1 for a byte, 2 for a word or 3 for a long word.</param>
    /// <param name="value">The value.</param>
    /// <param name="extension">The extension words.</param>
    internal static void AppendImmediate(
        Span<char> buffer,
        ref int length,
        int operandSize,
        uint value,
        ReadOnlySpan<byte> extension)
    {
        if (operandSize == 1 && extension[0] != 0)
        {
            AppendHex(buffer, ref length, Word(extension), 4);
            return;
        }

        AppendHex(buffer, ref length, value, operandSize == 1 ? 2 : operandSize == 2 ? 4 : 8);
    }

    /// <summary>
    ///  Appends <c>D0</c>-<c>D7</c> for 0-7 and <c>A0</c>-<c>A7</c> for 8-15.
    /// </summary>
    /// <param name="buffer">The destination.</param>
    /// <param name="length">The write position, advanced past the text.</param>
    /// <param name="register">The register, 0 to 15.</param>
    internal static void AppendRegister(Span<char> buffer, ref int length, int register)
    {
        buffer[length++] = register < 8 ? 'D' : 'A';
        buffer[length++] = (char)('0' + (register & 7));
    }

    /// <summary>
    ///  Appends runs of registers as <c>D0-D3</c>, separated by slashes; no run crosses from the data to the address
    ///  registers.
    /// </summary>
    /// <param name="buffer">The destination.</param>
    /// <param name="length">The write position, advanced past the text.</param>
    /// <param name="mask">The registers, one to a bit.</param>
    internal static void AppendList(Span<char> buffer, ref int length, uint mask)
    {
        if (mask == 0)
        {
            buffer[length++] = '#';
            AppendHex(buffer, ref length, 0, 4);
            return;
        }

        bool first = true;
        int register = 0;
        while (register < 16)
        {
            if ((mask & (1u << register)) == 0)
            {
                register++;
                continue;
            }

            int last = register;
            while (last + 1 < 16 && (last + 1) % 8 != 0 && (mask & (1u << (last + 1))) != 0) { last++; }
            if (!first) { buffer[length++] = '/'; }
            AppendRegister(buffer, ref length, register);
            if (last != register)
            {
                buffer[length++] = '-';
                AppendRegister(buffer, ref length, last);
            }

            first = false;
            register = last + 1;
        }
    }

    /// <summary>
    ///  Gets a predecrement list's word, A7 in bit 0 to D0 in bit 15, in the usual order, D0 in bit 0, or the other
    ///  way.
    /// </summary>
    /// <param name="mask">The registers, one to a bit.</param>
    /// <returns>The mask with its bits in the other order.</returns>
    internal static uint Reverse(uint mask)
    {
        uint result = 0;
        for (int bit = 0; bit < 16; bit++)
        {
            if ((mask & (1u << bit)) != 0) { result |= 1u << (15 - bit); }
        }

        return result;
    }

    /// <summary>
    ///  Appends a displacement as a sign and a hexadecimal number.
    /// </summary>
    /// <param name="buffer">The destination.</param>
    /// <param name="length">The write position, advanced past the text.</param>
    /// <param name="value">The value.</param>
    /// <param name="digits">The number of digits.</param>
    internal static void AppendSigned(Span<char> buffer, ref int length, int value, int digits)
    {
        if (value < 0) { buffer[length++] = '-'; }
        AppendHex(buffer, ref length, (uint)Math.Abs((long)value), digits);
    }

    /// <summary>
    ///  Appends a hexadecimal number.
    /// </summary>
    /// <param name="buffer">The destination.</param>
    /// <param name="length">The write position, advanced past the text.</param>
    /// <param name="value">The value.</param>
    /// <param name="digits">The number of digits.</param>
    internal static void AppendHex(Span<char> buffer, ref int length, uint value, int digits)
    {
        const string HexDigits = "0123456789ABCDEF";
        buffer[length++] = '$';
        for (int shift = (digits - 1) * 4; shift >= 0; shift -= 4)
        {
            buffer[length++] = HexDigits[(int)((value >> shift) & 15)];
        }
    }

    /// <summary>
    ///  Writes a big-endian word.
    /// </summary>
    /// <param name="destination">The bytes to write.</param>
    /// <param name="value">The value.</param>
    internal static void PutWord(Span<byte> destination, uint value)
    {
        destination[0] = (byte)(value >> 8);
        destination[1] = (byte)value;
    }

    /// <summary>
    ///  Writes a big-endian long word.
    /// </summary>
    /// <param name="destination">The bytes to write.</param>
    /// <param name="value">The value.</param>
    internal static void PutLong(Span<byte> destination, uint value)
    {
        PutWord(destination, value >> 16);
        PutWord(destination[2..], value);
    }

    /// <summary>
    ///  Writes a signed displacement of 8, 16 or 32 bits, if the value fits.
    /// </summary>
    /// <param name="value">The value.</param>
    /// <param name="bits">The number of bits: 8, 16 or 32.</param>
    /// <param name="name">What the value is, for the diagnostic.</param>
    /// <param name="destination">The bytes to write.</param>
    /// <param name="error">Receives the diagnostic when the value does not fit.</param>
    /// <returns>Whether the value fits.</returns>
    internal static bool TrySigned(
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
        else if (bits == 16)
        {
            PutWord(destination, (uint)value);
        }
        else
        {
            PutLong(destination, (uint)value);
        }

        return true;
    }

    /// <summary>
    ///  Writes an immediate of an operation's size, if the value fits.
    /// </summary>
    /// <param name="operandSize">1 for a byte, 2 for a word or 3 for a long word.</param>
    /// <param name="value">The value.</param>
    /// <param name="destination">The bytes to write.</param>
    /// <param name="error">Receives the diagnostic when the value does not fit.</param>
    /// <returns>Whether the value fits.</returns>
    internal static bool TryImmediate(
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

    /// <summary>
    ///  Gets D0-D7 as 0-7, and A0-A7 and SP as 8-15.
    /// </summary>
    /// <param name="text">The text.</param>
    /// <param name="register">Receives the register, 0 to 15.</param>
    /// <returns>Whether the text is one of them.</returns>
    internal static bool TryGetRegister(ReadOnlySpan<char> text, out int register)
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

    /// <summary>
    ///  Gets registers and runs of registers separated by slashes, as <c>D0-D3/A6</c>, as a mask with D0 in bit 0.
    /// </summary>
    /// <param name="text">The text.</param>
    /// <param name="mask">Receives the registers, D0 in bit 0.</param>
    /// <returns>Whether the text is such a list.</returns>
    internal static bool TryParseList(ReadOnlySpan<char> text, out uint mask)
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

    /// <summary>
    ///  Splits at commas outside parentheses, brackets and quotes.
    /// </summary>
    /// <param name="text">The text.</param>
    /// <param name="parts">Receives the parts.</param>
    /// <returns>The number of parts, more than <paramref name="parts"/> holds when it is too short.</returns>
    internal static int SplitTopLevel(ReadOnlySpan<char> text, Span<Range> parts)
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
                case '(' or '[':
                    depth++;
                    break;
                case ')' or ']':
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

    /// <summary>
    ///  Removes the white space at both ends.
    /// </summary>
    /// <param name="text">The text.</param>
    /// <returns>The text between them.</returns>
    internal static ReadOnlyMemory<char> Trim(ReadOnlyMemory<char> text)
    {
        ReadOnlySpan<char> span = text.Span;
        int start = 0;
        while (start < span.Length && char.IsWhiteSpace(span[start])) { start++; }
        int end = span.Length;
        while (end > start && char.IsWhiteSpace(span[end - 1])) { end--; }
        return text[start..end];
    }
}
