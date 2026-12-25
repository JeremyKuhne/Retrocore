// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;

namespace Retrocore.Basic;

/// <summary>
///  The Model 100's BCD numbers, which are MSX BASIC's too: an exponent byte, then the mantissa's digits two to a byte.
/// </summary>
/// <remarks>
///  <para>
///   The exponent byte holds the sign in bit 7 and the power of ten, plus <c>$40</c>, in the rest; the mantissa is
///   0.d1d2d3..., its first digit not zero, so <c>41 15 00 00</c> is 1.5 and <c>BE 10 00 00</c> is -0.001. Zero has
///   an exponent byte of zero. A single takes 4 bytes, 6 digits; a double 8 bytes, 14 digits.
///  </para>
/// </remarks>
internal static class Model100Numbers
{
    private const int Bias = 0x40;
    private const byte Sign = 0x80;

    /// <summary>
    ///  Reads a number.
    /// </summary>
    /// <param name="bytes">Its 4 or 8 bytes.</param>
    /// <returns>The value, or NaN for a byte of the mantissa that is not two decimal digits.</returns>
    internal static double Read(ReadOnlySpan<byte> bytes)
    {
        int exponent = bytes[0] & ~Sign;
        if (exponent == 0) { return 0; }

        // The digits as text, parsed once, so the double is the one nearest the decimal value.
        Span<char> text = stackalloc char[24];
        int length = 0;
        if ((bytes[0] & Sign) != 0) { text[length++] = '-'; }
        text[length++] = '0';
        text[length++] = '.';
        for (int index = 1; index < bytes.Length; index++)
        {
            int high = bytes[index] >> 4;
            int low = bytes[index] & 0x0F;

            // A byte that is not two decimal digits is no number the ROM wrote.
            if (high > 9 || low > 9) { return double.NaN; }
            text[length++] = (char)('0' + high);
            text[length++] = (char)('0' + low);
        }

        text[length++] = 'E';
        (exponent - Bias).TryFormat(text[length..], out int written, provider: CultureInfo.InvariantCulture);
        length += written;
        return double.Parse(text[..length], NumberStyles.Float, CultureInfo.InvariantCulture);
    }

    /// <summary>
    ///  Writes a number, rounded to the format's digits.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The digits are rounded from the shortest decimal that reads back as the value, half away from zero as CSNG
    ///   rounds: the digits typed, for a value parsed from them, rather than the binary value nearest them, so
    ///   <c>.1234565</c> is the single <c>.123457</c>, as BASIC's <c>B!=.1234565</c> stores it.
    ///  </para>
    /// </remarks>
    /// <param name="value">The value.</param>
    /// <param name="size">4 for a single, 8 for a double.</param>
    /// <returns>The bytes.</returns>
    /// <exception cref="OverflowException">The value is past the format's range.</exception>
    internal static byte[] Write(double value, int size)
    {
        if (!double.IsFinite(value))
        {
            throw new OverflowException("?OV Error: the number is not finite.");
        }

        byte[] bytes = new byte[size];
        if (value == 0) { return bytes; }
        int digits = (size - 1) * 2;

        // The shortest decimal that reads back as the value: its digits, and the power of ten above the first.
        string shortest = Math.Abs(value).ToString("R", CultureInfo.InvariantCulture);
        int at = shortest.IndexOf('E', StringComparison.Ordinal);
        string mantissa = at < 0 ? shortest : shortest[..at];
        int exponent = at < 0 ? 0 : int.Parse(shortest[(at + 1)..], CultureInfo.InvariantCulture);
        int point = mantissa.IndexOf('.', StringComparison.Ordinal);
        string whole = point < 0 ? mantissa : mantissa[..point];
        string written = whole + (point < 0 ? "" : mantissa[(point + 1)..]);
        string all = written.TrimStart('0');
        int leadingZeros = written.Length - all.Length;
        int power = whole.Length - leadingZeros + exponent;

        // Rounded half away from zero to the format's digits, a carry past the first adding a digit.
        char[] rounded = [.. all.PadRight(digits, '0')[..digits]];
        if (all.Length > digits && all[digits] >= '5')
        {
            int index = digits - 1;
            while (index >= 0 && rounded[index] == '9') { rounded[index--] = '0'; }
            if (index >= 0)
            {
                rounded[index]++;
            }
            else
            {
                rounded = ['1', .. rounded[..^1]];
                power++;
            }
        }

        // Too small to hold is zero, as BASIC's own underflow gives; too large is an overflow.
        if (power + Bias <= 0) { return bytes; }
        if (power + Bias > 0x7F)
        {
            throw new OverflowException("?OV Error: the number is too large.");
        }

        bytes[0] = (byte)((power + Bias) | (value < 0 ? Sign : 0));
        for (int index = 0; index < digits; index += 2)
        {
            bytes[1 + (index / 2)] = (byte)(((rounded[index] - '0') << 4) | (rounded[index + 1] - '0'));
        }

        return bytes;
    }
}
