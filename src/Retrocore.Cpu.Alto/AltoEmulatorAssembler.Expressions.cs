// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers;

namespace Retrocore.Cpu.Alto;

public sealed partial class AltoEmulatorAssembler
{
    private static readonly SearchValues<char> s_symbolCharacters =
        SearchValues.Create("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789.$");

    private Expression? Evaluate(string text)
    {
        int position = 0;
        Expression? value = Operation(text, ref position);
        if (value is not null && position != text.Length)
        {
            Error($"'{text}' is not an expression.");
            return null;
        }

        return value;
    }

    // Operators apply left to right, without precedence (ASM's section 8).
    private Expression? Operation(string text, ref int position)
    {
        Expression? left = Primary(text, ref position);
        while (left is { } value && position < text.Length && text[position] is '+' or '-' or '*' or '/' or '&' or '!')
        {
            char op = text[position++];
            if (Primary(text, ref position) is not { } right)
            {
                return null;
            }

            if (op == '/' && right.Value == 0)
            {
                Error($"'{text}' divides by 0.");
                return null;
            }

            int result = op switch
            {
                '+' => value.Value + right.Value,
                '-' => value.Value - right.Value,
                '*' => value.Value * right.Value,
                '/' => value.Value / right.Value,
                '&' => value.Value & right.Value,
                _ => value.Value | right.Value,
            };

            left = new Expression((ushort)result, value.Relative || right.Relative);
        }

        return left;
    }

    private Expression? Primary(string text, ref int position)
    {
        if (position >= text.Length)
        {
            Error($"'{text}' ends where a value should be.");
            return null;
        }

        char c = text[position];
        switch (c)
        {
            case '-':
            case '+':
                position++;
                if (Primary(text, ref position) is not { } operand)
                {
                    return null;
                }

                return c == '-' ? operand with { Value = (ushort)-operand.Value } : operand;
            case '(':
                position++;
                Expression? inner = Operation(text, ref position);
                if (inner is null)
                {
                    return null;
                }

                if (position >= text.Length || text[position] != ')')
                {
                    Error($"'{text}' is missing a ')'.");
                    return null;
                }

                position++;
                return inner;
            case '"':
                if (position + 1 >= text.Length)
                {
                    Error($"'{text}' ends where a character should be.");
                    return null;
                }

                position += 2;
                return new Expression(text[position - 1], Relative: false);
        }

        if (char.IsAsciiDigit(c))
        {
            return Number(text, ref position);
        }

        int end = text.AsSpan(position).IndexOfAnyExcept(s_symbolCharacters);
        end = end < 0 ? text.Length : position + end;
        string name = text[position..end];
        if (name.Length == 0)
        {
            Error($"'{text}' has '{c}' where a value should be.");
            return null;
        }

        position = end;
        if (name == ".")
        {
            return new Expression((ushort)_location, Relative: true);
        }

        if (_symbols.TryGetValue(name, out ushort symbol) || _labels.TryGetValue(name, out symbol))
        {
            return new Expression(symbol, Relative: false);
        }

        if (!_failedSymbols.Contains(name))
        {
            Error($"'{name}' is not defined.");
        }

        return null;
    }

    // Octal digits; decimal when followed by '.'; nBm puts n's low bit at bit m, bit 0 the most significant.
    private Expression? Number(string text, ref int position)
    {
        int start = position;
        while (position < text.Length && char.IsAsciiDigit(text[position]))
        {
            position++;
        }

        string digits = text[start..position];
        bool isDecimal = position < text.Length && text[position] == '.';
        if (isDecimal)
        {
            position++;
        }
        else if (digits.Any(d => d > '7'))
        {
            Error($"'{digits}' is not octal; a decimal number ends in '.'.");
            return null;
        }

        int value = 0;
        foreach (char digit in digits)
        {
            value = (value * (isDecimal ? 10 : 8)) + (digit - '0');
            if (value > 0xFFFF)
            {
                Error($"'{digits}' is more than 16 bits.");
                return null;
            }
        }

        if (position < text.Length && text[position] == 'B')
        {
            position++;
            int bitStart = position;
            while (position < text.Length && char.IsAsciiDigit(text[position]))
            {
                position++;
            }

            if (!int.TryParse(text.AsSpan(bitStart, position - bitStart), out int bit) || bit > 15)
            {
                Error($"'{text}' needs a bit from 0 to 15 after 'B'.");
                return null;
            }

            value <<= 15 - bit;
            if (value > 0xFFFF)
            {
                Error($"'{text}' puts bits beyond bit 0.");
                return null;
            }
        }

        return new Expression((ushort)value, Relative: false);
    }
}
