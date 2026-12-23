// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;

namespace Retrocore.Basic;

/// <summary>
///  TI BASIC's numbers: eight bytes in base 100, a power of 100 with <see cref="Bias"/> added and seven digits from 0
///  to 99, the first before the point.
/// </summary>
/// <remarks>
///  <para>
///   A negative number has its first two bytes negated as a word, and 0 has them 0 (<i>Editor/Assembler</i> §7 and
///   §16.2.1).
///  </para>
/// </remarks>
internal static class TiBasicNumbers
{
    /// <summary>
    ///  The bytes in a number.
    /// </summary>
    internal const int Size = 8;

    // The first byte of 100^0, and the largest.
    private const int Bias = 0x40;
    private const int Largest = 0x7F;

    // The largest number, and the power of ten of its first digit.
    private const double Biggest = 9.9999999999999E127;
    private const int LargestPower = ((Largest - Bias) * 2) + 1;

    // The decimal digits in the seven digits of base 100.
    private const int Digits = 14;

    // The digits PRINT shows at most, and with an exponent.
    private const int PrintedDigits = 10;
    private const int ExponentDigits = 6;

    /// <summary>
    ///  Gets a number's value.
    /// </summary>
    /// <param name="number">The number's bytes.</param>
    /// <returns>The value.</returns>
    internal static double ToDouble(ReadOnlySpan<byte> number)
    {
        int first = (short)((number[0] << 8) | number[1]);
        if (first == 0) { return 0; }
        int magnitude = Math.Abs(first);
        long digits = magnitude & 0xFF;
        for (int index = 2; index < Size; index++) { digits = (digits * 100) + number[index]; }
        int power = (((magnitude >> 8) - Bias) * 2) - (Digits - 2);
        double value = double.Parse(
            string.Create(CultureInfo.InvariantCulture, $"{digits}E{power}"),
            CultureInfo.InvariantCulture);

        return first < 0 ? -value : value;
    }

    /// <summary>
    ///  Gets the number nearest a value.
    /// </summary>
    /// <param name="value">The value.</param>
    /// <returns>The number's bytes; 0 for a value too small.</returns>
    /// <exception cref="OverflowException">The value is too big.</exception>
    internal static byte[] FromDouble(double value)
    {
        byte[] number = new byte[Size];
        if (value == 0) { return number; }
        if (!double.IsFinite(value)) { throw TooBig(); }
        double magnitude = Math.Abs(value);
        (string digits, int power) = Round(magnitude, Digits);

        // An even power of ten leaves the first digit of base 100 only one of the decimal digits.
        if ((power & 1) == 0)
        {
            (digits, power) = Round(magnitude, Digits - 1);
            if ((power & 1) == 0) { digits = $"0{digits}"; }
            else { digits += "0"; }
        }

        int exponent = (power >> 1) + Bias;
        if (exponent > Largest) { throw TooBig(); }
        if (exponent < 0) { return number; }
        for (int index = 1; index < Size; index++)
        {
            number[index] = byte.Parse(digits.AsSpan((index - 1) * 2, 2), CultureInfo.InvariantCulture);
        }

        int first = (exponent << 8) | number[1];
        if (value < 0) { first = -first; }
        number[0] = (byte)(first >> 8);
        number[1] = (byte)first;
        return number;

        static OverflowException TooBig() => new("NUMBER TOO BIG: TI BASIC's are up to 9.9999999999999E127.");
    }

    /// <summary>
    ///  Gets a value as TI BASIC keeps it: with its 13 or 14 digits, 0 for one too small, and the biggest number for
    ///  one too big, with which TI BASIC goes on after its warning.
    /// </summary>
    /// <param name="value">The value, which may be infinite.</param>
    /// <returns>The value TI BASIC has.</returns>
    internal static double Rounded(double value)
    {
        try
        {
            return ToDouble(FromDouble(value));
        }
        catch (OverflowException)
        {
            return value < 0 ? -Biggest : Biggest;
        }
    }

    /// <summary>
    ///  Reads a number as TI BASIC does: its digits are rounded, a half up, to the 13 or 14 it keeps.
    /// </summary>
    /// <param name="text">The number: a sign, digits with a point, and an exponent after E, as they are there.</param>
    /// <returns>The value; the biggest number for one too big.</returns>
    internal static double Parse(string text)
    {
        int exponent = text.IndexOf('E', StringComparison.Ordinal);
        string mantissa = (exponent < 0 ? text : text[..exponent]).TrimStart('-', '+');
        int point = mantissa.IndexOf('.', StringComparison.Ordinal);
        string digits = mantissa.Replace(".", "", StringComparison.Ordinal);
        string significant = digits.TrimStart('0');
        if (significant.Length == 0) { return 0; }

        // The first digit's power of ten; an exponent too long for an int is as good as one of a million.
        double given = exponent < 0 ? 0 : double.Parse(text.AsSpan(exponent + 1), CultureInfo.InvariantCulture);
        int whole = (point < 0 ? digits.Length : point) - (digits.Length - significant.Length);
        int power = whole - 1 + (int)Math.Clamp(given, -1000000, 1000000);
        (significant, power) = Round(significant, power, (power & 1) == 0 ? Digits - 1 : Digits);
        double value = double.Parse(
            string.Create(CultureInfo.InvariantCulture, $"{significant[..1]}.{significant[1..]}E{power}"),
            CultureInfo.InvariantCulture);

        return Rounded(text[0] == '-' ? -value : value);
    }

    /// <summary>
    ///  Writes a value as STR$ does.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   As the console's conversion does: an integer of up to ten digits whole; else ten digits, or up to ten places
    ///   for a number below 0.1, and an exponent for a power of ten above 9 or for a small number whose digits don't
    ///   fit in ten places, with six digits. A number that isn't an integer keeps its point, even with no digit after
    ///   it.
    ///  </para>
    /// </remarks>
    /// <param name="value">The value.</param>
    /// <returns>The text.</returns>
    internal static string Format(double value)
    {
        if (value == 0) { return "0"; }
        double magnitude = Math.Abs(value);
        string sign = value < 0 ? "-" : "";
        (string digits, int power) = Round(magnitude, Digits);
        digits = digits.TrimEnd('0');
        if (power is >= 0 and < PrintedDigits && digits.Length <= power + 1)
        {
            return sign + digits.PadRight(power + 1, '0');
        }

        int count = power switch
        {
            > 9 or < -4 => ExponentDigits,
            >= -1 => PrintedDigits,
            _ => PrintedDigits + 1 + power
        };

        (digits, power) = Round(digits, power, count);

        // A number that rounds to one too big is the biggest instead.
        if (power > LargestPower) { (digits, power) = (new string('9', count), LargestPower); }
        digits = digits.TrimEnd('0');

        // The places after the point are what the digits and the power take
        if (power > 9 || digits.Length - 1 - power > PrintedDigits)
        {
            string places = Math.Abs(power) > 99 ? "**" : Math.Abs(power).ToString("D2", CultureInfo.InvariantCulture);
            return $"{sign}{digits[..1]}.{digits[1..]}E{(power < 0 ? '-' : '+')}{places}";
        }

        if (power < 0) { return $"{sign}.{new string('0', -power - 1)}{digits}"; }
        string whole = digits.PadRight(power + 1, '0');
        return $"{sign}{whole[..(power + 1)]}.{whole[(power + 1)..]}";
    }

    // A value's decimal digits, and the power of ten of the first.
    private static (string Digits, int Power) Round(double magnitude, int count)
    {
        string text = magnitude.ToString($"E{count - 1}", CultureInfo.InvariantCulture);
        int exponent = text.IndexOf('E', StringComparison.Ordinal);
        return (
            text[..exponent].Replace(".", "", StringComparison.Ordinal),
            int.Parse(text.AsSpan(exponent + 1), NumberStyles.AllowLeadingSign, CultureInfo.InvariantCulture));
    }

    // Decimal digits rounded to fewer, a 5 up.
    private static (string Digits, int Power) Round(string digits, int power, int count)
    {
        if (digits.Length <= count) { return (digits, power); }
        long rounded = long.Parse(digits.AsSpan(0, count), CultureInfo.InvariantCulture);
        if (digits[count] >= '5') { rounded++; }
        string text = rounded.ToString(CultureInfo.InvariantCulture);
        return text.Length > count ? (text, power + 1) : (text, power);
    }
}
