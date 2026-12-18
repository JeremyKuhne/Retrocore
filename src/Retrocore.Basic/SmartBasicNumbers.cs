// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Text;
using Touki.Text;

namespace Retrocore.Basic;

/// <summary>
///  SmartBASIC's numbers: five bytes, the three low bytes of a 32-bit mantissa, then its top byte with the sign in
///  bit 7 where the mantissa's always-set top bit would be, then an exponent biased by $80 (0 for zero). The value is
///  the mantissa, from 0.5 to 1, times two to the exponent less $80.
/// </summary>
/// <remarks>
///  <para>
///   <see cref="Parse"/> is SmartBASIC's STRING_TO_FLOAT and <see cref="Format"/> its FLOAT_TO_STRING, step for step
///   from the SDK's <c>SmartBasic.asm</c> with the additions and multiplications they use (FADD, NORMALIZE, FMUL),
///   so a constant reads and lists as SmartBASIC reads and lists it: the digits make a 40-bit integer, scaled by a
///   power of ten from its table, and a number lists with nine significant digits.
///  </para>
/// </remarks>
internal static class SmartBasicNumbers
{
    /// <summary>
    ///  The bytes in a number.
    /// </summary>
    internal const int Size = 5;

    /// <summary>
    ///  The bias of the exponent byte: the exponent of numbers from 0.5 to 1.
    /// </summary>
    internal const int Bias = 0x80;

    /// <summary>
    ///  The digits FLOAT_TO_STRING writes (DIGIT_COUNT).
    /// </summary>
    internal const int Digits = 9;

    /// <summary>
    ///  The powers of ten SmartBASIC scales by, $0B3B-$0CBB: 10^-38 to 10^38, five bytes each (POWERS_OF_TEN,
    ///  FLOAT_TENTH, FLOAT_ONE and FLOAT_TEN).
    /// </summary>
    internal static ReadOnlySpan<byte> PowersOfTen =>
    [
        0xED, 0xDC, 0xC7, 0x59, 0x02, 0x14, 0xEA, 0x1C, 0x08, 0x06, 0x99, 0x24, 0x24, 0x2A, 0x09, 0xC0,
        0x2D, 0xAD, 0x54, 0x0C, 0x98, 0x3C, 0xEC, 0x04, 0x10, 0xBE, 0x4B, 0x27, 0x26, 0x13, 0xAD, 0x1E,
        0xB1, 0x4F, 0x16, 0x2C, 0xB3, 0xCE, 0x01, 0x1A, 0xF7, 0x5F, 0x42, 0x22, 0x1D, 0xF5, 0xF7, 0xD2,
        0x4A, 0x20, 0xF3, 0xB5, 0x87, 0x7D, 0x23, 0xB8, 0xD1, 0x74, 0x1E, 0x27, 0x25, 0x06, 0x12, 0x46,
        0x2A, 0xAF, 0x87, 0x96, 0x77, 0x2D, 0xCD, 0x14, 0xBE, 0x1A, 0x31, 0x01, 0x9A, 0x6D, 0x41, 0x34,
        0x81, 0x00, 0xC9, 0x71, 0x37, 0x50, 0xA0, 0x1D, 0x17, 0x3B, 0x65, 0x08, 0xE5, 0x3C, 0x3E, 0x7E,
        0x4A, 0x1E, 0x6C, 0x41, 0x8F, 0xEE, 0x92, 0x13, 0x45, 0x32, 0xAA, 0x77, 0x38, 0x48, 0xBF, 0x94,
        0x95, 0x66, 0x4B, 0xF7, 0x7C, 0x1D, 0x10, 0x4F, 0x35, 0xDC, 0x24, 0x34, 0x52, 0x42, 0x13, 0x2E,
        0x61, 0x55, 0x09, 0xCC, 0xBC, 0x0C, 0x59, 0x0C, 0xFF, 0xEB, 0x2F, 0x5C, 0xCF, 0xFE, 0xE6, 0x5B,
        0x5F, 0x41, 0x5F, 0x70, 0x09, 0x63, 0x12, 0x77, 0xCC, 0x2B, 0x66, 0xD6, 0x94, 0xBF, 0x56, 0x69,
        0x06, 0xBD, 0x37, 0x06, 0x6D, 0x47, 0xAC, 0xC5, 0x27, 0x70, 0x59, 0x17, 0xB7, 0x51, 0x73, 0x98,
        0x6E, 0x12, 0x03, 0x77, 0x3D, 0x0A, 0xD7, 0x23, 0x7A,
        0xCD, 0xCC, 0xCC, 0x4C, 0x7D,
        0x00, 0x00, 0x00, 0x00, 0x81,
        0x00, 0x00, 0x00, 0x20, 0x84, 0x00, 0x00, 0x00, 0x48, 0x87, 0x00, 0x00, 0x00, 0x7A, 0x8A, 0x00,
        0x00, 0x40, 0x1C, 0x8E, 0x00, 0x00, 0x50, 0x43, 0x91, 0x00, 0x00, 0x24, 0x74, 0x94, 0x00, 0x80,
        0x96, 0x18, 0x98, 0x00, 0x20, 0xBC, 0x3E, 0x9B, 0x00, 0x28, 0x6B, 0x6E, 0x9E, 0x00, 0xF9, 0x02,
        0x15, 0xA2, 0x40, 0xB7, 0x43, 0x3A, 0xA5, 0x10, 0xA5, 0xD4, 0x68, 0xA8, 0x2A, 0xE7, 0x84, 0x11,
        0xAC, 0xF5, 0x20, 0xE6, 0x35, 0xAF, 0x32, 0xA9, 0x5F, 0x63, 0xB2, 0xBF, 0xC9, 0x1B, 0x0E, 0xB6,
        0x2F, 0xBC, 0xA2, 0x31, 0xB9, 0x3A, 0x6B, 0x0B, 0x5E, 0xBC, 0x05, 0x23, 0xC7, 0x0A, 0xC0, 0xC6,
        0xEB, 0x78, 0x2D, 0xC3, 0xB7, 0x26, 0xD7, 0x58, 0xC6, 0x32, 0x78, 0x86, 0x07, 0xCA, 0x3F, 0x16,
        0x68, 0x29, 0xCD, 0xCF, 0x1B, 0xC2, 0x53, 0xD0, 0x61, 0x51, 0x59, 0x04, 0xD4, 0xBA, 0xA5, 0x6F,
        0x25, 0xD7, 0x28, 0x8F, 0xCB, 0x4E, 0xDA, 0x79, 0x39, 0x3F, 0x01, 0xDE, 0xD7, 0x07, 0x8F, 0x21,
        0xE1, 0xCD, 0xC9, 0xF2, 0x49, 0xE4, 0x40, 0x7C, 0x6F, 0x7C, 0xE7, 0xA8, 0xAD, 0xC5, 0x1D, 0xEB,
        0x12, 0x19, 0x37, 0x45, 0xEE, 0x57, 0xDF, 0x84, 0x76, 0xF1, 0x96, 0x0B, 0x13, 0x1A, 0xF5, 0x7C,
        0xCE, 0x97, 0x40, 0xF8, 0x1B, 0xC2, 0xBD, 0x70, 0xFB, 0x51, 0x99, 0x76, 0x16, 0xFF
    ];

    /// <summary>
    ///  The entry of 10^0 in <see cref="PowersOfTen"/>; entry n is 10^(n less this).
    /// </summary>
    internal const int PowerOfOne = 38;

    // The entries STRING_TO_FLOAT scales a tiny number by first (10^-11), FLOAT_TO_STRING adds half of to round
    // (10^-8), and ROUND_DIGITS divides by (10^-1).
    private const int PowerForTiny = 27;
    private const int PowerForRounding = PowerOfOne - 8;
    private const int PowerOfTenth = PowerOfOne - 1;

    /// <summary>
    ///  Reads a number from text, as STRING_TO_FLOAT does: an optional sign, digits with at most one point, and an
    ///  optional exponent.
    /// </summary>
    /// <param name="text">The text; a character past its end reads as 0, as the line's end does.</param>
    /// <param name="index">
    ///  Where the number starts; on return, the first character STRING_TO_FLOAT did not take.
    /// </param>
    /// <param name="value">The number's five bytes.</param>
    /// <returns>
    ///  <see langword="false"/> when the number is too big, which SmartBASIC reports as Number Too Big.
    /// </returns>
    /// <exception cref="OverflowException">
    ///  Scaling the number overflows, which SmartBASIC reports as an Overflow error (OVERFLOW_ERROR).
    /// </exception>
    internal static bool Parse(ReadOnlySpan<byte> text, ref int index, Span<byte> value)
    {
        SmartBasicAccumulator fac = new();
        int at = index;
        bool parsed = Read(text, ref at, fac);
        index = at;
        fac.Fac.CopyTo(value);
        return parsed;
    }

    /// <summary>
    ///  Writes a number as FLOAT_TO_STRING does, for PRINT and LIST: up to nine significant digits, with a leading
    ///  point and no zero below 1, and an exponent of two digits, <c>E+09</c>, from 1E9 and below .01.
    /// </summary>
    /// <param name="value">The number's five bytes.</param>
    /// <returns>The text.</returns>
    internal static string Format(ReadOnlySpan<byte> value)
    {
        SmartBasicAccumulator fac = new();
        value[..Size].CopyTo(fac.Fac);
        if (fac.Fac[4] == 0) { return "0"; }

        using ValueStringBuilder text = new(stackalloc char[20]);
        if ((fac.Fac[3] & 0x80) != 0)
        {
            text.Append('-');
            fac.Fac[3] &= 0x7F;
        }

        // FLOAT_TO_STRING_SCALE: a number too small to find a power for is made ten times larger first.
        int decimalExponent = PowerOfOne;
        while (fac.Fac[4] < 3)
        {
            fac.Multiply(PowerOfOne + 1);
            decimalExponent = PowerOfOne - 1;
        }

        // FLOAT_TO_STRING_FIND_POWER: the first power from 10^-37 whose exponent byte with the number's less 2
        // carries, which brings the number to 1 or more and below 10 or so.
        int shift = fac.Fac[4] - 2;
        int power = 0;
        do
        {
            power++;
            decimalExponent--;
        }
        while (PowersOfTen[(power * Size) + 4] + shift < 0x100);

        fac.Multiply(power);
        RoundDigits(fac, ref decimalExponent);

        // Half a unit in the ninth digit.
        fac.LoadArg(PowerForRounding);
        fac.Arg[4]--;
        fac.Add();
        RoundDigits(fac, ref decimalExponent);

        // The number as a fixed point with four integer bits, then a digit from the top four bits at a time.
        uint mantissa = (uint)(fac.Fac[0] | (fac.Fac[1] << 8) | (fac.Fac[2] << 16) | ((fac.Fac[3] | 0x80) << 24));
        for (int exponent = fac.Fac[4]; exponent != 0x84; exponent = (exponent + 1) & 0xFF) { mantissa >>= 1; }

        Span<char> digits = stackalloc char[Digits];
        for (int digit = 0; digit < Digits; digit++)
        {
            digits[digit] = (char)('0' + (mantissa >> 28));
            mantissa &= 0x0FFF_FFFF;
            mantissa *= 10;
        }

        int count = Digits;
        while (count > 1 && digits[count - 1] == '0') { count--; }

        sbyte exponentValue = (sbyte)decimalExponent;
        bool scientific = (byte)(exponentValue + 2) >= 11;
        int whole = scientific ? 0 : exponentValue;
        int next = 0;
        if (whole < 0)
        {
            text.Append('.');
            if (whole == -2) { text.Append('0'); }
        }
        else
        {
            for (int place = 0; place <= whole; place++) { text.Append(next < count ? digits[next++] : '0'); }
            if (next < count) { text.Append('.'); }
        }

        while (next < count) { text.Append(digits[next++]); }
        if (scientific)
        {
            int magnitude = Math.Abs((int)exponentValue);
            text.Append('E');
            text.Append(exponentValue >= 0 ? '+' : '-');
            text.Append((char)('0' + (magnitude / 10)));
            text.Append((char)('0' + (magnitude % 10)));
        }

        return text.ToString();
    }

    /// <summary>
    ///  Gets a number's value.
    /// </summary>
    /// <param name="value">The number's five bytes.</param>
    /// <returns>The value.</returns>
    internal static double ToDouble(ReadOnlySpan<byte> value)
    {
        if (value[4] == 0) { return 0; }
        uint mantissa = (uint)(value[0] | (value[1] << 8) | (value[2] << 16) | ((value[3] | 0x80) << 24));
        double result = Math.ScaleB(mantissa, value[4] - Bias - 32);
        return (value[3] & 0x80) != 0 ? -result : result;
    }

    /// <summary>
    ///  Makes a number's five bytes from a value: its mantissa rounded to 32 bits, the top one implied and its place
    ///  holding the sign.
    /// </summary>
    /// <param name="value">The value.</param>
    /// <returns>The number; 0 for a value too small for the exponent.</returns>
    /// <exception cref="OverflowException">The value is too big, or not a number.</exception>
    internal static byte[] FromDouble(double value)
    {
        if (!double.IsFinite(value)) { throw new OverflowException("?Overflow Error: the number is not finite."); }
        byte[] number = new byte[Size];
        if (value == 0) { return number; }
        double magnitude = Math.Abs(value);
        int exponent = Math.ILogB(magnitude) + 1;
        ulong mantissa = (ulong)Math.Round(Math.ScaleB(magnitude, 32 - exponent), MidpointRounding.AwayFromZero);
        if (mantissa >> 32 != 0)
        {
            mantissa >>= 1;
            exponent++;
        }

        int biased = exponent + Bias;
        if (biased > byte.MaxValue) { throw new OverflowException("?Overflow Error: the number is too big."); }
        if (biased < 1) { return number; }
        number[0] = (byte)mantissa;
        number[1] = (byte)(mantissa >> 8);
        number[2] = (byte)(mantissa >> 16);
        number[3] = (byte)(((mantissa >> 24) & 0x7F) | (value < 0 ? 0x80u : 0));
        number[4] = (byte)biased;
        return number;
    }

    /// <summary>
    ///  Writes a number in text that <see cref="Parse"/> reads back to the same bytes: as <see cref="Format"/> writes
    ///  it when that reads back, or else in the fewest digits that do: the value's own digits, or digits a few units
    ///  of the last away, with up to four zeros after them.
    /// </summary>
    /// <param name="value">The number's five bytes.</param>
    /// <returns>The text; <see cref="Format"/>'s when none of those forms, up to 17 digits, reads back.</returns>
    internal static string FormatExact(ReadOnlySpan<byte> value)
    {
        string listed = Format(value);
        if (ReadsAs(listed, value)) { return listed; }
        double number = ToDouble(value);
        for (int digits = Digits + 1; digits <= 17; digits++)
        {
            string text = number.ToString("G" + digits.ToString(CultureInfo.InvariantCulture), CultureInfo.InvariantCulture);
            if (ReadsAs(text, value)) { return text; }

            // STRING_TO_FLOAT rounds as it reads each digit, so the text that gives the bytes can be a few units of its
            // last digit from the value's own, or need zeros after it.
            string scientific = number.ToString("E" + (digits - 1).ToString(CultureInfo.InvariantCulture), CultureInfo.InvariantCulture);
            int mark = scientific.IndexOf('E', StringComparison.Ordinal);
            long digitsValue = long.Parse(scientific.AsSpan(0, mark).ToString().Replace(".", "", StringComparison.Ordinal), CultureInfo.InvariantCulture);
            int exponent = int.Parse(scientific.AsSpan(mark + 1), CultureInfo.InvariantCulture) - (digits - 1);
            for (int zeros = 0; zeros <= 4; zeros++)
            {
                long power = (long)Math.Pow(10, zeros);
                for (int step = 0; step <= 9; step++)
                {
                    foreach (long candidate in (ReadOnlySpan<long>)[digitsValue - step, digitsValue + step])
                    {
                        // A candidate whose zeros a long can't hold isn't tried.
                        if (Math.Abs(candidate) > long.MaxValue / power) { continue; }

                        string near = Scaled(candidate * power, exponent - zeros);
                        if (ReadsAs(near, value)) { return near; }
                    }
                }
            }
        }

        return listed;
    }

    // Digits times a power of ten, as plain digits with a point where the power is negative, every digit kept; or
    // with an exponent.
    private static string Scaled(long digits, int exponent)
    {
        string text = digits.ToString(CultureInfo.InvariantCulture);
        if (exponent > 0 || exponent < -20 || digits < 0)
        {
            return text + "E" + exponent.ToString(CultureInfo.InvariantCulture);
        }

        int point = text.Length + exponent;
        if (exponent == 0) { return text; }
        return point > 0 ? text[..point] + "." + text[point..] : "." + new string('0', -point) + text;
    }

    // Whether text reads, whole, as the number's bytes.
    private static bool ReadsAs(string text, ReadOnlySpan<byte> value)
    {
        byte[] bytes = Encoding.ASCII.GetBytes(text);
        Span<byte> read = stackalloc byte[Size];
        int index = 0;
        try
        {
            return Parse(bytes, ref index, read) && index == bytes.Length && read.SequenceEqual(value[..Size]);
        }
        catch (OverflowException)
        {
            return false;
        }
    }

    // STRING_TO_FLOAT: the digits as a 40-bit integer and a power of ten, normalized and scaled; false for Number Too
    // Big, with the index where STRING_TO_FLOAT stopped.
    private static bool Read(ReadOnlySpan<byte> text, ref int at, SmartBasicAccumulator fac)
    {
        fac.ResultSign = 0;
        ulong mantissa = 0;
        byte decimalExponent = 0;

        // C: what each digit adds to the power: 0 before the point, -1 after it, one more once the mantissa is full.
        byte step = 0;
        int points = 1;
        int character = At(text, at);
        if (character == '+')
        {
            at++;
        }
        else if (character == '-')
        {
            fac.ResultSign = 0xFF;
            at++;
        }

        while (true)
        {
            character = At(text, at);
            if (character is 'E' or 'e')
            {
                if (!ReadExponent(text, ref at, ref decimalExponent, fac)) { return false; }
                if (fac.Fac[4] == 0 && fac.ZeroedByExponent) { return true; }
                break;
            }

            if (character == '.')
            {
                step--;
                if (--points == 0)
                {
                    at++;
                    continue;
                }

                break;
            }

            int digit = character - '0';
            if (digit is < 0 or > 9) { break; }
            decimalExponent += step;
            if ((mantissa >> 36) == 0)
            {
                mantissa = (mantissa * 10) + (ulong)digit;
                if ((mantissa >> 36) != 0) { step++; }
            }

            at++;
        }

        // STRING_TO_FLOAT_DONE: the 40 bits to the accumulator, as if its exponent were 40, then the power.
        fac.Normalize(
            0xA8,
            (int)(mantissa >> 32) & 0xFF,
            (int)(mantissa >> 24) & 0xFF,
            (int)(mantissa >> 16) & 0xFF,
            (int)(mantissa >> 8) & 0xFF,
            (int)mantissa & 0xFF);

        int power = (byte)(decimalExponent + PowerOfOne);
        if (power >= (2 * PowerOfOne) + 1)
        {
            if (power < 0xF5)
            {
                // STRING_TO_FLOAT_RANGE: below 10^-49 is 0, above 10^38 too big.
                if ((sbyte)decimalExponent < 0)
                {
                    fac.Fac[4] = 0;
                    return true;
                }

                return false;
            }

            power = (power + 11) & 0xFF;
            fac.Multiply(PowerForTiny);
        }

        fac.Multiply(power);
        return true;
    }

    // STRING_TO_FLOAT_EXPONENT: the exponent's digits, added to the power; false when too big. A third digit after
    // 12 or more (an exponent of 120 or more) is too big, or makes the number 0 when negative, leaving the index at
    // that digit.
    private static bool ReadExponent(ReadOnlySpan<byte> text, ref int at, ref byte decimalExponent, SmartBasicAccumulator fac)
    {
        at++;
        bool negative = false;
        int character = At(text, at);
        if (character == '+')
        {
            at++;
        }
        else if (character == '-')
        {
            negative = true;
            at++;
        }

        byte exponent = 0;
        while (true)
        {
            int digit = At(text, at) - '0';
            if (digit is < 0 or > 9) { break; }
            if (exponent >= 12)
            {
                if (negative)
                {
                    fac.Fac[4] = 0;
                    fac.ZeroedByExponent = true;
                    return true;
                }

                return false;
            }

            exponent = (byte)((exponent * 10) + digit);
            at++;
        }

        if (negative) { exponent = (byte)-exponent; }
        int sum = (sbyte)decimalExponent + (sbyte)exponent;
        if (sum is < sbyte.MinValue or > sbyte.MaxValue)
        {
            // An overflow: a wrapped sum that is positive was very negative, so the number is 0.
            if ((sbyte)(byte)sum >= 0)
            {
                fac.Fac[4] = 0;
                fac.ZeroedByExponent = true;
                return true;
            }

            return false;
        }

        decimalExponent = (byte)sum;
        return true;
    }

    // ROUND_DIGITS: a number of 10 or more is divided by ten, by multiplying by a tenth.
    private static void RoundDigits(SmartBasicAccumulator fac, ref int decimalExponent)
    {
        if (fac.Fac[4] < 0x84) { return; }
        if (fac.Fac[4] == 0x84 && fac.Fac[3] < 0x20) { return; }
        decimalExponent++;
        fac.Multiply(PowerOfTenth);
    }

    private static int At(ReadOnlySpan<byte> text, int index) => index < text.Length ? text[index] : 0;
}
