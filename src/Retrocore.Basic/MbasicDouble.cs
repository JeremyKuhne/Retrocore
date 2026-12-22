// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Numerics;

namespace Retrocore.Basic;

/// <summary>
///  A positive double-precision number in Microsoft's format, with BASIC-80 5.21's own arithmetic: what FIN reads a
///  typed number with, and FOUT writes one with, to the bit.
/// </summary>
/// <remarks>
///  <para>
///   The mantissa's 56 bits are a fraction from .5 to 1, and the exponent byte is the power of two plus 128, with 0 for
///   the number zero. The operations keep 8 bits more, the round byte, and drop what is shifted past it, then round up
///   when the round byte is $80 or more. Dividing by ten is neither a division nor rounded once: it is a sum of 17 terms,
///   or for a small number a multiplication by 0.1. The results are those of <c>Math2.asm</c> and <c>Math3.asm</c>, the
///   SDK's MBASIC source, whose routines are named at each.
///  </para>
/// </remarks>
/// <param name="Mantissa">The mantissa's 56 bits, the top one set but for zero.</param>
/// <param name="Exponent">The exponent byte.</param>
internal readonly record struct MbasicDouble(ulong Mantissa, int Exponent)
{
    // The digits FOUT writes.
    private const int Digits = 16;
    private const int MantissaBits = 56;
    private const ulong MantissaMask = (1UL << MantissaBits) - 1;

    // The constants' bytes in the source, DoubleOneTenth, DoubleTenBillion, DigitsLowerBound and DigitsUpperBound.
    private static readonly MbasicDouble s_oneTenth = new(0xCCCCCCCCCCCCCD, 0x7D);
    private static readonly MbasicDouble s_tenBillion = new(0x9502F900000000, 0xA2);
    private static readonly MbasicDouble s_lowerBound = new(0xE35FA9319FFFE1, 0xB2);
    private static readonly MbasicDouble s_upperBound = new(0x8E1BC9BF03FFFE, 0xB6);
    private static readonly MbasicDouble s_half = new(1UL << (MantissaBits - 1), 0x80);

    /// <summary>
    ///  Gets whether the number is zero.
    /// </summary>
    public bool IsZero => Exponent == 0;

    /// <summary>
    ///  Reads a number's magnitude from its eight bytes, the exponent last.
    /// </summary>
    /// <param name="bytes">The bytes.</param>
    /// <returns>The number.</returns>
    public static MbasicDouble Read(ReadOnlySpan<byte> bytes)
    {
        if (bytes[7] == 0) { return default; }
        ulong mantissa = bytes[6] | 0x80u;
        for (int index = 5; index >= 0; index--) { mantissa = (mantissa << 8) | bytes[index]; }
        return new(mantissa, bytes[7]);
    }

    /// <summary>
    ///  Reads a single-precision number's magnitude from its four bytes, the exponent last.
    /// </summary>
    /// <param name="bytes">The bytes.</param>
    /// <returns>The number.</returns>
    public static MbasicDouble ReadSingle(ReadOnlySpan<byte> bytes) => bytes[3] == 0
        ? default
        : new((((ulong)bytes[2] | 0x80) << 48) | ((ulong)bytes[1] << 40) | ((ulong)bytes[0] << 32), bytes[3]);

    /// <summary>
    ///  Writes the number as its eight bytes, the exponent last.
    /// </summary>
    /// <param name="bytes">Where to write.</param>
    public void Write(Span<byte> bytes)
    {
        bytes[..8].Clear();
        if (IsZero) { return; }
        for (int index = 0; index < 7; index++) { bytes[index] = (byte)(Mantissa >> (8 * index)); }
        bytes[6] &= 0x7F;
        bytes[7] = (byte)Exponent;
    }

    /// <summary>
    ///  Gets the number of a whole value that fits in the mantissa.
    /// </summary>
    /// <param name="value">The value.</param>
    /// <returns>The number.</returns>
    public static MbasicDouble Whole(ulong value)
    {
        if (value == 0) { return default; }
        int bits = 64 - BitOperations.LeadingZeroCount(value);
        return new(value << (MantissaBits - bits), 128 + bits);
    }

    /// <summary>
    ///  Gets the value of a number that has no fraction.
    /// </summary>
    /// <returns>The value.</returns>
    public BigInteger ToWhole()
    {
        int shift = Exponent - 128 - MantissaBits;
        return shift >= 0 ? new BigInteger(Mantissa) << shift : Mantissa >> -shift;
    }

    /// <summary>
    ///  Rounds the number to an integer (<c>CintFunction</c>): adds a half, rounds that to a single's 24 bits, and drops
    ///  the fraction.
    /// </summary>
    /// <returns>The integer.</returns>
    /// <exception cref="FormatException">It is too large.</exception>
    public int ToInteger()
    {
        const int DroppedBits = MantissaBits - 24;
        MbasicDouble sum = Add(s_half);
        ulong mantissa = (sum.Mantissa >> DroppedBits) + ((sum.Mantissa >> (DroppedBits - 1)) & 1);
        int exponent = sum.Exponent;
        if (mantissa == 1UL << 24)
        {
            mantissa >>= 1;
            exponent++;
        }

        return exponent < 0x90
            ? (int)(mantissa >> (24 + 128 - exponent))
            : throw new FormatException("?Overflow: an integer is at most 32767.");
    }

    /// <summary>
    ///  Adds a number (<c>AddDouble</c>).
    /// </summary>
    /// <param name="other">The number.</param>
    /// <returns>The sum.</returns>
    /// <exception cref="FormatException">It is too large.</exception>
    public MbasicDouble Add(MbasicDouble other)
    {
        if (other.IsZero) { return this; }
        if (IsZero) { return other; }
        (MbasicDouble large, MbasicDouble small) = Exponent >= other.Exponent ? (this, other) : (other, this);
        int shift = large.Exponent - small.Exponent;
        if (shift > MantissaBits) { return large; }

        // The mantissas with the round byte below them.
        ulong aligned = (small.Mantissa << 8) >> shift;
        ulong sum = unchecked((large.Mantissa << 8) + aligned);
        return sum < aligned ? Round((sum >> 1) | (1UL << 63), large.Exponent + 1) : Round(sum, large.Exponent);
    }

    /// <summary>
    ///  Multiplies by ten (<c>MultiplyDoubleByTen</c>): four times the number, plus the number, doubled.
    /// </summary>
    /// <returns>The product.</returns>
    /// <exception cref="FormatException">It is too large.</exception>
    public MbasicDouble TimesTen()
    {
        if (IsZero) { return this; }
        MbasicDouble fives = Checked(Mantissa, Exponent + 2).Add(this);
        return Checked(fives.Mantissa, fives.Exponent + 1);
    }

    /// <summary>
    ///  Divides by ten (<c>DivideDoubleByTen</c>): 3/4 of the number and 15 terms, each 1/16 of the one before, over 8.
    /// </summary>
    /// <returns>The quotient.</returns>
    public MbasicDouble OverTen()
    {
        if (Exponent < 0x41) { return Times(s_oneTenth); }
        MbasicDouble term = Halved(2).Add(Halved(1));
        MbasicDouble sum = term;
        for (int count = 0; count < 15; count++)
        {
            term = term.Halved(4);
            sum = sum.Add(term);
        }

        return sum.Halved(3);
    }

    /// <summary>
    ///  Writes the number as PRINT and LIST do, without the space before it or a type character (<c>FormatShortest</c>):
    ///  up to 16 digits, with a D exponent when they don't reach the point.
    /// </summary>
    /// <returns>The text.</returns>
    public string Format()
    {
        if (IsZero) { return "0"; }
        MbasicDouble value = ToDigits(out int scale);

        // Half more, and the fraction dropped.
        MbasicDouble rounded = value.Add(s_half);
        ulong whole = rounded.Mantissa >> (128 + MantissaBits - rounded.Exponent);
        string digits = whole.ToString(CultureInfo.InvariantCulture).PadLeft(Digits, '0');
        string significant = digits.TrimEnd('0');

        // The digits before the point. A number under .01 has an exponent, unless that is above -16 and the zeros and
        // digits after the point come to 16 or fewer.
        int before = Digits + scale;
        if (before > Digits || (before < -1 && (before < -14 || significant.Length - before > Digits)))
        {
            int exponent = before - 1;
            string fraction = significant.Length > 1 ? "." + significant[1..] : "";
            return $"{significant[0]}{fraction}D{(exponent < 0 ? '-' : '+')}{Math.Abs(exponent):D2}";
        }

        if (before <= 0) { return $".{new string('0', -before)}{significant}"; }
        return significant.Length <= before ? digits[..before] : $"{significant[..before]}.{significant[before..]}";
    }

    // Scales the number to 16 digits before the point (ScaleToDigits), with the powers of ten divided out of it.
    private MbasicDouble ToDigits(out int scale)
    {
        MbasicDouble value = this;
        scale = 0;
        while (value.Exponent < 0x91)
        {
            value = value.Times(s_tenBillion);
            scale -= 10;
        }

        while (value.CompareTo(s_upperBound) >= 0)
        {
            value = value.OverTen();
            scale++;
        }

        while (value.CompareTo(s_lowerBound) < 0)
        {
            value = value.TimesTen();
            scale--;
        }

        return value;
    }

    // Multiplies (MultiplyDouble): this number's bits from the bottom, adding the other's mantissa for each 1 and
    // shifting the product right, past the round byte, each time.
    private MbasicDouble Times(MbasicDouble other)
    {
        int exponent = Exponent + other.Exponent - 128;
        if (IsZero || other.IsZero || exponent <= 0) { return default; }
        UInt128 product = 0;
        for (int bit = 0; bit < MantissaBits; bit++)
        {
            if (((Mantissa >> bit) & 1) != 0) { product += (UInt128)other.Mantissa << 8; }
            product >>= 1;
        }

        ulong bits = (ulong)product;
        int shift = BitOperations.LeadingZeroCount(bits);
        return exponent <= shift ? default : Round(bits << shift, exponent - shift);
    }

    // Halves the number some times, by its exponent; zero when that runs out.
    private MbasicDouble Halved(int times) => Exponent <= times ? default : new(Mantissa, Exponent - times);

    private int CompareTo(MbasicDouble other) =>
        Exponent != other.Exponent ? Exponent.CompareTo(other.Exponent) : Mantissa.CompareTo(other.Mantissa);

    // Rounds a mantissa with its round byte (RoundDouble).
    private static MbasicDouble Round(ulong bits, int exponent)
    {
        ulong mantissa = (bits >> 8) + ((bits >> 7) & 1);
        return mantissa > MantissaMask ? Checked(mantissa >> 1, exponent + 1) : Checked(mantissa, exponent);
    }

    private static MbasicDouble Checked(ulong mantissa, int exponent) =>
        exponent <= 0xFF ? new(mantissa, exponent) : throw new FormatException("?Overflow: the number is too large.");
}
