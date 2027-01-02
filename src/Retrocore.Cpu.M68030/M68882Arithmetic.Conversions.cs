// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;

namespace Retrocore.Cpu.M68030;

// The conversions between the formats in memory and a register's (section 3 of the MC68881/MC68882 User's Manual).
internal partial struct M68882Arithmetic
{
    private const int DecimalDigits = 17;
    private const int SingleFractionBits = 23;
    private const int DoubleFractionBits = 52;

    // An exponent of infinity or a NaN in packed decimal, with the three bits before it.
    private const uint SpecialDecimal = 0x7FFF;

    /// <summary>
    ///  Converts an integer.
    /// </summary>
    /// <param name="value">The integer.</param>
    /// <returns>The number, which is exact.</returns>
    internal static M68882Extended FromInteger(int value)
    {
        if (value == 0) { return M68882Extended.Zero(isNegative: false); }
        ulong size = (ulong)Math.Abs((long)value);
        int shift = BitOperations.LeadingZeroCount(size);
        int exponent = M68882Extended.Bias + 63 - shift;
        return new((ushort)(exponent | (value < 0 ? M68882Extended.SignBit : 0)), size << shift);
    }

    /// <summary>
    ///  Converts a number in single precision.
    /// </summary>
    /// <param name="bits">Its bits.</param>
    /// <returns>The number, which is exact. A signaling NaN is still one.</returns>
    internal static M68882Extended FromSingle(uint bits) =>
        FromReal(bits >> 31 != 0, (int)(bits >> SingleFractionBits) & 0xFF, 0xFF, (ulong)bits << (63 - SingleFractionBits));

    /// <summary>
    ///  Converts a number in double precision.
    /// </summary>
    /// <param name="bits">Its bits.</param>
    /// <returns>The number, which is exact. A signaling NaN is still one.</returns>
    internal static M68882Extended FromDouble(ulong bits) =>
        FromReal(bits >> 63 != 0, (int)(bits >> DoubleFractionBits) & 0x7FF, 0x7FF, bits << (63 - DoubleFractionBits));

    // The fraction starts below the mantissa's integer bit, and has other fields above it.
    private static M68882Extended FromReal(bool isNegative, int exponent, int special, ulong fraction)
    {
        ushort sign = isNegative ? M68882Extended.SignBit : (ushort)0;
        fraction &= ~M68882Extended.IntegerBit;
        if (exponent == special)
        {
            return fraction == 0
                ? M68882Extended.Infinity(isNegative)
                : new((ushort)(sign | M68882Extended.SpecialExponent), fraction | M68882Extended.IntegerBit);
        }

        int bias = M68882Extended.Bias - (special >> 1);
        if (exponent != 0) { return new((ushort)(sign | (exponent + bias)), fraction | M68882Extended.IntegerBit); }
        if (fraction == 0) { return M68882Extended.Zero(isNegative); }
        int shift = BitOperations.LeadingZeroCount(fraction);
        return new((ushort)(sign | (1 + bias - shift)), fraction << shift);
    }

    /// <summary>
    ///  Converts a packed decimal number (table 3-4).
    /// </summary>
    /// <param name="high">The signs, the exponent and the first digit.</param>
    /// <param name="fraction">The other sixteen digits.</param>
    /// <returns>The number, rounded to extended precision.</returns>
    /// <remarks>
    ///  <para>
    ///   This is the number nearest to the exact value. The chip's own can be a unit of its last place away (4.3.3).
    ///   Digits over 9 count as their values, as on the chip.
    ///  </para>
    /// </remarks>
    internal M68882Extended FromPacked(uint high, ulong fraction)
    {
        bool isNegative = high >> 31 != 0;
        if (((high >> 16) & SpecialDecimal) == SpecialDecimal)
        {
            return fraction == 0
                ? M68882Extended.Infinity(isNegative)
                : new((ushort)(high >> 16), fraction);
        }

        ulong digits = high & 0xF;
        for (int shift = 60; shift >= 0; shift -= 4) { digits = (digits * 10) + ((fraction >> shift) & 0xF); }
        if (digits == 0) { return M68882Extended.Zero(isNegative); }

        int exponent = (int)((((high >> 24) & 0xF) * 100) + (((high >> 20) & 0xF) * 10) + ((high >> 16) & 0xF));
        if ((high & (1u << 30)) != 0) { exponent = -exponent; }
        exponent -= DecimalDigits - 1;
        BigInteger power = BigInteger.Pow(10, Math.Abs(exponent));
        M68882Wide value = exponent < 0
            ? FromRatio(isNegative, digits, power)
            : FromRatio(isNegative, digits * power, BigInteger.One);

        // Its exactness has a flag of its own.
        M68882Exceptions before = Exceptions;
        Exceptions = M68882Exceptions.None;
        M68882Extended result = Round(value, M68882Precision.Extended);
        bool isInexact = (Exceptions & M68882Exceptions.Inexact) != 0;
        Exceptions = before | (isInexact ? M68882Exceptions.InexactDecimal : M68882Exceptions.None);
        return result;
    }

    private static M68882Wide FromRatio(bool isNegative, BigInteger numerator, BigInteger denominator)
    {
        // The quotient has 128 bits or 129, and the lowest is set for a remainder.
        int shift = MantissaBits - (int)(numerator.GetBitLength() - denominator.GetBitLength());
        if (shift >= 0) { numerator <<= shift; } else { denominator <<= -shift; }
        BigInteger quotient = BigInteger.DivRem(numerator, denominator, out BigInteger remainder);
        bool isInexact = !remainder.IsZero;
        int exponent = MantissaBits - 1 - shift;
        if (quotient.GetBitLength() > MantissaBits)
        {
            isInexact |= !quotient.IsEven;
            quotient >>= 1;
            exponent++;
        }

        return M68882Wide.Normalize(
            isNegative,
            exponent,
            (UInt128)quotient | (isInexact ? UInt128.One : UInt128.Zero));
    }

    /// <summary>
    ///  Converts a register's number to an integer.
    /// </summary>
    /// <param name="source">The number.</param>
    /// <param name="bits">The integer's size: 8, 16 or 32.</param>
    /// <returns>The integer, in the low bits. One out of range becomes the largest or the smallest.</returns>
    internal uint ToInteger(M68882Extended source, int bits)
    {
        uint mask = uint.MaxValue >> (32 - bits);
        if (source.IsNaN)
        {
            // The NaN's highest bits. A signaling one is reported as that only.
            if (!source.IsSignaling) { Exceptions |= M68882Exceptions.OperandError; }
            return (uint)(Quiet(source).Mantissa >> (64 - bits));
        }

        uint limit = (mask >> 1) + (source.IsNegative ? 1u : 0);
        if (source.IsInfinity)
        {
            Exceptions |= M68882Exceptions.OperandError;
            return limit;
        }

        M68882Exceptions before = Exceptions;
        M68882Wide value = RoundToInteger(M68882Wide.From(source), towardZero: false);
        if (value.IsZero) { return 0; }
        if (value.Exponent >= 32 || (ulong)(value.Mantissa >> (MantissaBits - 1 - value.Exponent)) > limit)
        {
            Exceptions = before | M68882Exceptions.OperandError;
            return limit;
        }

        uint size = (uint)(value.Mantissa >> (MantissaBits - 1 - value.Exponent));
        return (value.IsNegative ? unchecked(0 - size) : size) & mask;
    }

    /// <summary>
    ///  Converts a register's number to single precision.
    /// </summary>
    /// <param name="source">The number.</param>
    /// <returns>Its bits.</returns>
    internal uint ToSingle(M68882Extended source) =>
        (uint)ToReal(source, M68882Precision.Single, SingleFractionBits, 0xFF);

    /// <summary>
    ///  Converts a register's number to double precision.
    /// </summary>
    /// <param name="source">The number.</param>
    /// <returns>Its bits.</returns>
    internal ulong ToDouble(M68882Extended source) =>
        ToReal(source, M68882Precision.Double, DoubleFractionBits, 0x7FF);

    private ulong ToReal(M68882Extended source, M68882Precision to, int fractionBits, int special)
    {
        M68882Extended value = ToFormat(source, to);
        int exponent = 0;
        ulong mantissa = value.Mantissa;
        if (value.Exponent == M68882Extended.SpecialExponent)
        {
            exponent = special;
        }
        else if (mantissa != 0)
        {
            exponent = value.Exponent - M68882Extended.Bias + (special >> 1);
            if (exponent <= 0)
            {
                // Its bits are in the register's format, but the integer bit isn't 1 in this one.
                mantissa >>= 1 - exponent;
                exponent = 0;
            }
        }

        ulong fraction = (mantissa & ~M68882Extended.IntegerBit) >> (63 - fractionBits);
        int signPlace = fractionBits + (special == 0xFF ? 8 : 11);
        return (value.IsNegative ? 1ul << signPlace : 0) | ((ulong)(uint)exponent << fractionBits) | fraction;
    }

    /// <summary>
    ///  Converts a register's number to the extended precision of memory.
    /// </summary>
    /// <param name="source">The number.</param>
    /// <returns>It with no redundant form, and no longer a signaling NaN.</returns>
    internal M68882Extended ToExtended(M68882Extended source) => ToFormat(source, M68882Precision.Extended);

    private M68882Extended ToFormat(M68882Extended source, M68882Precision to) => source switch
    {
        { IsNaN: true } => Quiet(source),
        { IsInfinity: true } => M68882Extended.Infinity(source.IsNegative),
        _ => Round(M68882Wide.From(source), to)
    };

    /// <summary>
    ///  Converts a register's number to packed decimal.
    /// </summary>
    /// <param name="source">The number.</param>
    /// <param name="factor">
    ///  The k-factor, -64 to 63: the number of digits from 1 up, or those after the decimal point as 0 and below.
    /// </param>
    /// <returns>The signs, the exponent and the first digit, and the other sixteen digits.</returns>
    /// <remarks>
    ///  <para>
    ///   This is the number nearest to the exact value, where the chip's can be a unit of its last place away (4.3.3).
    ///   The manual doesn't say what a number too small for the digits after the point becomes. Here it keeps one digit.
    ///  </para>
    /// </remarks>
    internal (uint High, ulong Fraction) ToPacked(M68882Extended source, int factor)
    {
        uint sign = source.IsNegative ? 1u << 31 : 0;
        if (source.IsNaN) { return (sign | (SpecialDecimal << 16), Quiet(source).Mantissa); }
        if (source.IsInfinity) { return (sign | (SpecialDecimal << 16), 0); }
        if (factor > DecimalDigits)
        {
            Exceptions |= M68882Exceptions.OperandError;
            factor = DecimalDigits;
        }

        if (source.IsZero) { return (sign, 0); }

        // The estimate of the decimal exponent can be one too large or too small.
        M68882Wide value = M68882Wide.From(source);
        int power = (int)Math.Floor(value.Exponent * 0.30102999566398120);
        if (!IsAtLeastPowerOfTen(value, power)) { power--; }
        else if (IsAtLeastPowerOfTen(value, power + 1)) { power++; }

        int count = factor > 0 ? factor : Math.Clamp(power + 1 - factor, 1, DecimalDigits);
        (BigInteger numerator, BigInteger denominator) = Ratio(value, power - count + 1);
        BigInteger digits = BigInteger.DivRem(numerator, denominator, out BigInteger remainder);
        if (!remainder.IsZero)
        {
            Exceptions |= M68882Exceptions.Inexact;
            if (RoundsUp(source.IsNegative, (remainder << 1).CompareTo(denominator), !digits.IsEven)) { digits++; }
        }

        digits *= BigInteger.Pow(10, DecimalDigits - count);
        ulong number = (ulong)digits;
        if (number == 100_000_000_000_000_000)
        {
            number /= 10;
            power++;
        }

        int size = Math.Abs(power);
        if (size > 999) { Exceptions |= M68882Exceptions.OperandError; }
        ulong fraction = 0;
        for (int shift = 0; shift < 64; shift += 4)
        {
            (number, ulong digit) = Math.DivRem(number, 10);
            fraction |= digit << shift;
        }

        int exponent = (size / 100 % 10 << 8) | (size / 10 % 10 << 4) | (size % 10);
        uint high = sign
            | (power < 0 ? 1u << 30 : 0)
            | ((uint)exponent << 16)
            | ((uint)(size / 1000) << 12)
            | (uint)number;

        return (high, fraction);
    }

    private static bool IsAtLeastPowerOfTen(M68882Wide value, int power)
    {
        (BigInteger numerator, BigInteger denominator) = Ratio(value, power);
        return numerator >= denominator;
    }

    // The size of a number from a register over a power of ten.
    private static (BigInteger Numerator, BigInteger Denominator) Ratio(M68882Wide value, int power)
    {
        BigInteger numerator = (ulong)(value.Mantissa >> 64);
        BigInteger denominator = BigInteger.One;
        int shift = value.Exponent - 63;
        if (shift >= 0) { numerator <<= shift; } else { denominator <<= -shift; }
        if (power >= 0)
        {
            denominator *= BigInteger.Pow(10, power);
        }
        else
        {
            numerator *= BigInteger.Pow(10, -power);
        }

        return (numerator, denominator);
    }
}
