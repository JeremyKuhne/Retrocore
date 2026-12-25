// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;

namespace Retrocore.Basic;

/// <summary>
///  MSX BASIC's typed numbers: the ROM's FIN, which reads one, and FOUT, which writes one.
/// </summary>
/// <remarks>
///  <para>
///   A number with a fraction or over 32767 is decimal, in the format of <see cref="Model100Numbers"/>: an exponent byte,
///   then the digits two to a byte. Up to six digits make a single and more a double, whatever their value. The <i>MSX2
///   Technical Handbook</i>'s chapter 2 has the constants' formats (figure 2.12); the rounding, and where a number
///   ends, are the SVI-728's ROM's, from <c>$3299</c> and <c>$3425</c>.
///  </para>
/// </remarks>
internal static class MsxNumbers
{
    // The digits FIN keeps: a double's 14, and one to round them by.
    private const int KeptDigits = 15;
    private const int SingleDigits = 6;
    private const int DoubleDigits = 14;
    private const int Bias = 0x40;

    // An exponent of 12 or more takes no more digits, and is then out of range.
    private const int ExponentLimit = 12;
    private const int TooLarge = 0x80;

    private const byte ByteConstant = 0x0F;
    private const byte FirstDigit = 0x11;
    private const byte IntegerConstant = 0x1C;
    private const byte SingleConstant = 0x1D;
    private const byte DoubleConstant = 0x1F;

    /// <summary>
    ///  Crunches the number at an index, moving the index past it, but not past spaces after it.
    /// </summary>
    /// <param name="line">The line's characters.</param>
    /// <param name="x">The number's start; on return, its end.</param>
    /// <returns>The constant's type byte and value.</returns>
    /// <exception cref="FormatException">The number is out of range.</exception>
    internal static byte[] Crunch(ReadOnlySpan<int> line, ref int x)
    {
        byte type = IntegerConstant;
        int integer = 0;

        // The digits, which a decimal keeps. FIN counts those it doesn't keep too, for the exponent.
        int[] digits = new int[KeptDigits];
        int count = 0;
        int fraction = 0;
        bool point = false;
        bool rounded = false;
        int at = x;
        int end = x;
        while (true)
        {
            int unit = BasicDialect.At(line, at);
            if (unit is ' ' or '\t' or '\n')
            {
                at++;
                continue;
            }

            if (unit is >= '0' and <= '9')
            {
                int digit = unit - '0';
                end = ++at;

                // Zeros before the first digit are nothing.
                if (digit == 0 && count == 0 && !point) { continue; }
                count++;
                if (count == SingleDigits + 1) { type = DoubleConstant; }
                if (point) { fraction++; }
                if (type == IntegerConstant && ((integer * 10) + digit) <= short.MaxValue)
                {
                    integer = (integer * 10) + digit;
                    digits[count - 1] = digit;
                    continue;
                }

                if (type == IntegerConstant) { type = SingleConstant; }
                if (digit == 0 && digits[0] == 0)
                {
                    count = 0;
                    continue;
                }

                if (count <= KeptDigits) { digits[count - 1] = digit; }
                continue;
            }

            if (unit == '.' && !point)
            {
                point = true;
                if (type == IntegerConstant) { type = SingleConstant; }
                if (digits[0] == 0) { count = 0; }
                end = ++at;
                continue;
            }

            break;
        }

        int suffix = BasicDialect.At(line, at);
        int exponent = 0;
        switch (suffix)
        {
            case '%':
                x = ++at;
                return Integer(Whole(digits, count - fraction));
            case '#':
                end = ++at;
                type = DoubleConstant;
                break;
            case '!':
                end = ++at;
                rounded = type == DoubleConstant;
                type = SingleConstant;
                break;
            case 'E' or 'e' when BasicDialect.Fold(BasicDialect.At(line, Next(line, at + 1))) is 'L' or 'Q':
                // ELSE and EQV.
                break;
            case 'E' or 'e' or 'D' or 'd':
                type = suffix is 'D' or 'd' || type == DoubleConstant ? DoubleConstant : SingleConstant;
                end = ++at;
                at = Next(line, at);
                int sign = BasicDialect.At(line, at) == '-' ? -1 : 1;
                if (BasicDialect.At(line, at) is '+' or '-')
                {
                    end = ++at;
                    at = Next(line, at);
                }

                while (BasicDialect.At(line, at) is >= '0' and <= '9')
                {
                    exponent = exponent >= ExponentLimit ? TooLarge : (exponent * 10) + BasicDialect.At(line, at) - '0';
                    end = ++at;
                    at = Next(line, at);
                }

                exponent *= sign;
                break;
        }

        x = end;
        if (type == IntegerConstant) { return Integer(integer); }

        // "!" rounds before the exponent is there, so FIN loses a carry past the first digit: 9999999! is 1000000.
        if (rounded) { Round(digits, SingleDigits); }
        bool isZero = digits[0] == 0;
        int power = count - fraction + exponent;
        if (!isZero && type == DoubleConstant && Round(digits, DoubleDigits)) { power++; }
        int size = type == DoubleConstant ? DoubleDigits : SingleDigits;
        byte[] constant = new byte[2 + (size / 2)];
        constant[0] = type == DoubleConstant ? DoubleConstant : SingleConstant;
        if (isZero) { return constant; }
        if (power + Bias is < 0 or > 0x7F) { throw new FormatException("Overflow: the number is out of range."); }
        constant[1] = (byte)(power + Bias);
        for (int index = 0; index < size; index += 2)
        {
            constant[2 + (index / 2)] = (byte)((digits[index] << 4) | digits[index + 1]);
        }

        return constant;
    }

    /// <summary>
    ///  Writes a single or double as FOUT does, without its type's character.
    /// </summary>
    /// <param name="bytes">Its 4 or 8 bytes.</param>
    /// <param name="indicator">The letter before an exponent: E, as FOUT has it for both.</param>
    /// <returns>The number, or null when the bytes are none that FIN makes.</returns>
    internal static string? Format(ReadOnlySpan<byte> bytes, char indicator = 'E')
    {
        if ((bytes[0] & 0x80) != 0) { return null; }
        if (bytes[0] == 0) { return "0"; }
        Span<char> digits = stackalloc char[(bytes.Length - 1) * 2];
        for (int index = 0; index < digits.Length; index++)
        {
            int digit = (bytes[1 + (index / 2)] >> (index % 2 == 0 ? 4 : 0)) & 0x0F;
            if (digit > 9) { return null; }
            digits[index] = (char)('0' + digit);
        }

        if (digits[0] == '0') { return null; }
        int power = bytes[0] - Bias;
        string kept = digits.ToString().TrimEnd('0');
        if (power is < -1 or > DoubleDigits)
        {
            string rest = kept.Length > 1 ? $".{kept[1..]}" : "";
            int exponent = Math.Abs(power - 1);
            return $"{kept[0]}{rest}{indicator}{(power < 1 ? '-' : '+')}{exponent.ToString("D2", CultureInfo.InvariantCulture)}";
        }

        if (power <= 0) { return $".{new string('0', -power)}{kept}"; }
        return kept.Length <= power ? kept.PadRight(power, '0') : $"{kept[..power]}.{kept[power..]}";
    }

    /// <summary>
    ///  Writes a result as PRINT does, without a positive number's leading space.
    /// </summary>
    /// <param name="result">The number.</param>
    /// <returns>The text.</returns>
    internal static string Format(BasicResult result)
    {
        double value = result.Value.Number;

        // Bytes that are not decimal digits, which a program may have poked into a variable, read as no number.
        if (result.Integer || double.IsNaN(value)) { return value.ToString(CultureInfo.InvariantCulture); }
        byte[] bytes = Model100Numbers.Write(Math.Abs(value), result.Double ? 8 : 4);
        string text = Format(bytes) ?? "0";
        return value < 0 && bytes[0] != 0 ? $"-{text}" : text;
    }

    /// <summary>
    ///  Rounds a number to the digits a single or double keeps.
    /// </summary>
    /// <param name="value">The number.</param>
    /// <param name="isDouble">Whether it is a double.</param>
    /// <returns>The number it holds.</returns>
    /// <exception cref="FormatException">It is too large.</exception>
    internal static double Rounded(double value, bool isDouble = true)
    {
        try
        {
            return Model100Numbers.Read(Model100Numbers.Write(value, isDouble ? 8 : 4));
        }
        catch (OverflowException exception)
        {
            throw new FormatException(exception.Message, exception);
        }
    }

    /// <summary>
    ///  Crunches the number at the start of a string, as VAL reads it: what follows the number plays no part.
    /// </summary>
    /// <param name="text">The text, starting with a digit, a point or <c>&amp;</c>.</param>
    /// <returns>The number, as a crunched line holds it.</returns>
    /// <exception cref="FormatException">The number is too large.</exception>
    internal static byte[] Leading(string text)
    {
        if (text[0] != '&')
        {
            int at = 0;
            return Crunch([.. text.Select(character => (int)character)], ref at);
        }

        int end = 1;
        while (end < text.Length && text[end] == ' ') { end++; }
        if (end < text.Length && char.IsAsciiLetter(text[end])) { end++; }
        while (end < text.Length && (char.IsAsciiHexDigit(text[end]) || text[end] == ' ')) { end++; }
        return BasicDialect.Msx.Tokenize(text[..end]);
    }

    // The next character that is not a space.
    private static int Next(ReadOnlySpan<int> line, int at)
    {
        while (BasicDialect.At(line, at) is ' ' or '\t' or '\n') { at++; }
        return at;
    }

    private static byte[] Integer(int value) => value switch
    {
        < 10 => [(byte)(FirstDigit + value)],
        <= byte.MaxValue => [ByteConstant, (byte)value],
        _ => [IntegerConstant, (byte)value, (byte)(value >> 8)]
    };

    // What CINT makes of the digits, the first of them before the point.
    private static int Whole(int[] digits, int before)
    {
        long value = 0;
        for (int index = 0; index < before && value <= short.MaxValue; index++)
        {
            value = (value * 10) + (index < digits.Length ? digits[index] : 0);
        }

        return value <= short.MaxValue ? (int)value : throw new FormatException("Overflow: an integer is at most 32767.");
    }

    // Rounds digits half up, and says whether they became one more.
    private static bool Round(int[] digits, int size)
    {
        bool up = digits[size] >= 5;
        digits.AsSpan(size).Clear();
        int index = size - 1;
        while (up && index >= 0)
        {
            if (digits[index] < 9)
            {
                digits[index]++;
                return false;
            }

            digits[index--] = 0;
        }

        if (!up) { return false; }
        digits[0] = 1;
        return true;
    }
}
