// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers;
using System.Globalization;
using System.Numerics;
using Text = Retrocore.Cpu.M68000.M68000OperandText;

namespace Retrocore.Cpu.M68030;

/// <summary>
///  Writes the real numbers of immediate operands in the floating-point coprocessor's formats.
/// </summary>
/// <remarks>
///  <para>
///   The formats are those of the MC68881/MC68882 User's Manual, tables 3-1 to 3-4. A number that a binary format
///   can't hold becomes the nearest one that it can, and of two that are as near, the even one.
///  </para>
/// </remarks>
internal static class M68030RealLiteral
{
    private const int PackedDigits = 17;
    private const int PackedExponent = 999;

    /// <summary>
    ///  Gets a format's size.
    /// </summary>
    /// <param name="format">The format.</param>
    /// <returns>The bytes.</returns>
    internal static int Size(M68030RealFormat format) => format switch
    {
        M68030RealFormat.Single => 4,
        M68030RealFormat.Double => 8,
        _ => 12
    };

    /// <summary>
    ///  Writes a number.
    /// </summary>
    /// <param name="text">A decimal number, with a point or an exponent or not, or the bits after a <c>$</c>.</param>
    /// <param name="format">The format.</param>
    /// <param name="destination">The bytes to write.</param>
    /// <param name="error">Receives the diagnostic when the text isn't a number that the format has.</param>
    /// <returns>Whether it is.</returns>
    internal static bool TryWrite(
        ReadOnlySpan<char> text,
        M68030RealFormat format,
        Span<byte> destination,
        [NotNullWhen(returnValue: false)] out string? error)
    {
        int size = Size(format);
        if (text is ['$', .. var hex])
        {
            string digitsOnly = hex.TrimStart('0').ToString().PadLeft(size * 2, '0');
            if (!hex.IsEmpty
                && digitsOnly.Length == size * 2
                && Convert.FromHexString(digitsOnly, destination, out _, out _) == OperationStatus.Done)
            {
                error = null;
                return true;
            }

            error = $"Expected at most {size * 2} hexadecimal digits for the number's bits, not '{text}'.";
            return false;
        }

        if (!TryParse(text, out bool isNegative, out BigInteger digits, out int exponent))
        {
            error = $"Expected a real number such as 1.5 or -2E10, or its bits after a '$', not '{text}'.";
            return false;
        }

        bool fits = format switch
        {
            M68030RealFormat.Single => TryWriteIeee(isNegative, digits, exponent, 24, 8, destination),
            M68030RealFormat.Double => TryWriteIeee(isNegative, digits, exponent, 53, 11, destination),
            M68030RealFormat.Extended => TryWriteExtended(isNegative, digits, exponent, destination),
            _ => TryWritePacked(isNegative, digits, exponent, destination)
        };

        error = fits ? null : $"'{text}' doesn't fit the operand's format.";
        return fits;
    }

    private static bool TryWriteIeee(
        bool isNegative,
        BigInteger digits,
        int exponent,
        int precision,
        int exponentBits,
        Span<byte> destination)
    {
        int bias = (1 << (exponentBits - 1)) - 1;
        (ulong mantissa, int power) = Round(digits, exponent, precision, 1 - bias);
        ulong hidden = 1ul << (precision - 1);
        int biased = mantissa < hidden ? 0 : power + bias;
        if (biased > 2 * bias) { return false; }

        ulong high = (isNegative ? 1ul : 0) << exponentBits | (uint)biased;
        ulong bits = high << (precision - 1) | (mantissa & (hidden - 1));
        if (precision > 32)
        {
            Text.PutLong(destination, (uint)(bits >> 32));
            destination = destination[4..];
        }

        Text.PutLong(destination, (uint)bits);
        return true;
    }

    private static bool TryWriteExtended(bool isNegative, BigInteger digits, int exponent, Span<byte> destination)
    {
        // A number with the smallest exponent, which is 0, can have its integer bit set.
        const int Bias = 16383;
        (ulong mantissa, int power) = Round(digits, exponent, 64, -Bias);
        int biased = mantissa == 0 ? 0 : power + Bias;
        if (biased > 2 * Bias) { return false; }

        Text.PutLong(destination, (isNegative ? 1u << 31 : 0) | ((uint)biased << 16));
        Text.PutLong(destination[4..], (uint)(mantissa >> 32));
        Text.PutLong(destination[8..], (uint)mantissa);
        return true;
    }

    private static bool TryWritePacked(bool isNegative, BigInteger digits, int exponent, Span<byte> destination)
    {
        string text = digits.IsZero ? "0" : digits.ToString(CultureInfo.InvariantCulture);
        int power = digits.IsZero ? 0 : exponent + text.Length - 1;
        text = text.TrimEnd('0').PadRight(PackedDigits, '0');
        if (text.Length > PackedDigits || Math.Abs(power) > PackedExponent) { return false; }

        int magnitude = Math.Abs(power);
        uint places = (uint)((magnitude / 100) << 8 | (magnitude / 10 % 10) << 4 | (magnitude % 10));
        Text.PutLong(
            destination,
            (isNegative ? 1u << 31 : 0) | (power < 0 ? 1u << 30 : 0) | (places << 16) | (uint)(text[0] - '0'));

        for (int index = 0; index < 8; index++)
        {
            destination[4 + index] = (byte)((text[1 + index * 2] - '0') << 4 | (text[2 + index * 2] - '0'));
        }

        return true;
    }

    // A sign, digits with a point among them or none, and a power of ten after an E or none: digits * 10^exponent.
    private static bool TryParse(ReadOnlySpan<char> text, out bool isNegative, out BigInteger digits, out int exponent)
    {
        isNegative = text is ['-', ..];
        digits = default;
        exponent = 0;
        if (text is ['-' or '+', ..]) { text = text[1..]; }

        int letter = text.IndexOfAny('E', 'e');
        if (letter >= 0)
        {
            // Five digits are more than any format's numbers need.
            ReadOnlySpan<char> power = text[(letter + 1)..];
            if (power.TrimStart("+-").Length > 5
                || !int.TryParse(power, NumberStyles.AllowLeadingSign, CultureInfo.InvariantCulture, out exponent))
            {
                return false;
            }

            text = text[..letter];
        }

        int point = text.IndexOf('.');
        ReadOnlySpan<char> whole = point < 0 ? text : text[..point];
        ReadOnlySpan<char> fraction = point < 0 ? [] : text[(point + 1)..];
        exponent -= fraction.Length;
        string all = $"{whole}{fraction}";
        return all.Length != 0 && BigInteger.TryParse(all, NumberStyles.None, CultureInfo.InvariantCulture, out digits);
    }

    // The nearest mantissa * 2^(power - precision + 1) to digits * 10^exponent, with its high bit set unless the power
    // is the smallest.
    private static (ulong Mantissa, int Power) Round(BigInteger digits, int exponent, int precision, int smallest)
    {
        if (digits.IsZero) { return (0, smallest); }

        BigInteger numerator = digits;
        BigInteger denominator = BigInteger.One;
        if (exponent >= 0)
        {
            numerator *= BigInteger.Pow(10, exponent);
        }
        else
        {
            denominator = BigInteger.Pow(10, -exponent);
        }

        int power = (int)(numerator.GetBitLength() - denominator.GetBitLength());
        if (numerator << Math.Max(-power, 0) < denominator << Math.Max(power, 0)) { power--; }

        power = Math.Max(power, smallest);
        int shift = precision - 1 - power;
        if (shift >= 0) { numerator <<= shift; } else { denominator <<= -shift; }

        BigInteger quotient = BigInteger.DivRem(numerator, denominator, out BigInteger remainder);
        int half = (remainder << 1).CompareTo(denominator);
        if (half > 0 || (half == 0 && !quotient.IsEven)) { quotient++; }

        // Rounding up can carry into another bit.
        if (quotient.GetBitLength() > precision)
        {
            quotient >>= 1;
            power++;
        }

        return ((ulong)quotient, power);
    }
}
