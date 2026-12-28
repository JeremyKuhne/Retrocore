// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;

namespace Retrocore.Basic;

/// <summary>
///  How the ZX81's 8K ROM reads and prints numbers, to the last bit.
/// </summary>
/// <remarks>
///  <para>
///   The arithmetic is the one that the Spectrum's ROM kept (<see cref="SpectrumNumber"/>), but a whole number has an
///   exponent here like any other, and only 0 is all zeros. The routines named here are in <c>Numbers.asm</c> and
///   <c>PrintNumber.asm</c>. The Timex Sinclair 1500's ROM rounds a quotient's last bit where the others don't, which can
///   make the last bit of a division, and of a number with a point or a negative exponent, another there.
///  </para>
/// </remarks>
internal static class Zx81Number
{
    // The digits that the ROM works out, and those that it shows.
    private const int WorkedDigits = 10;
    private const int PrintedDigits = 8;

    /// <summary>
    ///  Reads a number, as <c>ReadNumber</c> does.
    /// </summary>
    /// <param name="text">
    ///  The number, without spaces: digits, a point, and an <c>E</c> with a sign and digits. All of them can be missing.
    /// </param>
    /// <returns>The number.</returns>
    /// <exception cref="OverflowException">It is too large.</exception>
    internal static SpectrumNumber Parse(ReadOnlySpan<char> text)
    {
        int at = 0;
        SpectrumNumber ten = new(10);
        SpectrumNumber value = SpectrumNumber.Digits(text, ref at);
        if (at < text.Length && text[at] == '.')
        {
            at++;
            SpectrumNumber place = new(1);
            while (at < text.Length && char.IsAsciiDigit(text[at]))
            {
                place /= ten;
                value += new SpectrumNumber(text[at++] - '0') * place;
            }
        }

        if (at < text.Length && text[at] is 'E' or 'e')
        {
            at++;
            bool negative = at < text.Length && text[at] == '-';
            if (at < text.Length && text[at] is '+' or '-') { at++; }
            double power = SpectrumNumber.Digits(text, ref at).Value;
            value = ScaleByTen(value, negative ? -power : power);
        }

        return value.Full();
    }

    /// <summary>
    ///  Writes a number as PRINT and STR$ do, as <c>PrintNumber</c> does.
    /// </summary>
    /// <param name="number">The number.</param>
    /// <returns>The text.</returns>
    internal static string Format(SpectrumNumber number)
    {
        number = number.Full();
        if (number.Value == 0) { return "0"; }
        StringBuilder text = new();
        if (number.Value < 0)
        {
            text.Append('-');
            number = -number;
        }

        // About its exponent of 10, with which it is made a whole number of 8 to 10 digits.
        SpectrumNumber logarithm = SpectrumNumber.Read([0x7F, 0x1A, 0x20, 0x9A, 0x85]);
        SpectrumNumber exponent = SpectrumNumber.FromDouble(number.ToBytes()[0] - 128.5);
        int power = (int)(exponent * logarithm).Floor().Value;
        SpectrumNumber whole = (ScaleByTen(number, 8 - power) + SpectrumNumber.FromDouble(0.5)).Floor().Full();

        // The digits, the lowest first, with room for one more if they are rounded up.
        int[] digits = new int[WorkedDigits + 1];
        SpectrumNumber ten = new SpectrumNumber(10).Full();
        for (int index = 0; index < WorkedDigits; index++)
        {
            SpectrumNumber quotient = (whole / ten).Floor().Full();
            digits[index] = (int)Math.Round((whole - (quotient * ten)).Value);
            whole = quotient;
        }

        int first = Array.FindLastIndex(digits, digit => digit != 0);
        int last = first - PrintedDigits;
        if (last >= 0)
        {
            // The ninth digit rounds the others up.
            bool carry = digits[last] >= 5;
            for (int index = last + 1; carry; index++)
            {
                digits[index] = (digits[index] + 1) % 10;
                carry = digits[index] == 0;
            }

            digits.AsSpan(0, last + 1).Clear();
        }

        first = Array.FindLastIndex(digits, digit => digit != 0);
        last = Array.FindIndex(digits, digit => digit != 0);

        // The exponent of 10 of the first digit.
        int place = first + power - 8;
        int after = first;
        if (place is >= 13 or < -5)
        {
            text.Append((char)('0' + digits[after--]));
            Fraction(point: true);
            return text.Append('E').Append(place < 0 ? '-' : '+').Append(Math.Abs(place)).ToString();
        }

        if (place < -1)
        {
            text.Append('.').Append('0', -place - 1);
            Fraction(point: false);
            return text.ToString();
        }

        if (place == -1) { text.Append('0'); }
        for (int count = 0; count <= place; count++, after--)
        {
            text.Append((char)('0' + (after < 0 ? 0 : digits[after])));
        }

        Fraction(point: true);
        return text.ToString();

        // The digits after the point, if there are any.
        void Fraction(bool point)
        {
            if (after < last) { return; }
            if (point) { text.Append('.'); }
            for (; after >= last; after--) { text.Append((char)('0' + digits[after])); }
        }
    }

    // Multiplies a number by a power of 10, as ScaleByTen does: by 10^7 while it can, and then by 10.
    private static SpectrumNumber ScaleByTen(SpectrumNumber number, double power)
    {
        SpectrumNumber factor = SpectrumNumber.FromDouble(1E7);
        SpectrumNumber ten = new(10);
        for (double left = Math.Abs(power) - 1; left >= 0 && number.Value != 0;)
        {
            bool big = left >= 6;
            SpectrumNumber by = big ? factor : ten;
            number = power < 0 ? number / by : number * by;
            left -= big ? 7 : 1;
        }

        return number;
    }
}
