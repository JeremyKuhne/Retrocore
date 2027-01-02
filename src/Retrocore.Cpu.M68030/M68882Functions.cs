// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68030;

/// <summary>
///  The functions behind the floating-point coprocessor's transcendental instructions, in 128-bit numbers.
/// </summary>
/// <remarks>
///  <para>
///   Each brings its operand near zero, where a few terms of the function's Taylor series are enough, and is in error by
///   at most the last sixteen or so of its 128 bits. The chip's are worse: typically by 64 units of extended
///   precision's last place (4.3.2). Its manual doesn't say how it calculates them, so the last bits of its results can't be
///   had from there.
///  </para>
/// </remarks>
internal static class M68882Functions
{
    private const int Bits = 128;
    private const int AngleSteps = 8;

    // Powers of two beyond this are out of every format's range.
    private const int LargestPower = 17;

    // 2 / pi as a fraction of 320 bits, the lowest first. The lowest bit is set, so that no product ends in 64 zeros.
    private static readonly ulong[] s_twoOverPi =
    [
        0xB7246E3A424DD2E1,
        0xFE5163ABDEBBC561,
        0xDB6295993C439041,
        0xFC2757D1F534DDC0,
        0xA2F9836E4E441529
    ];

    // The arc tangents of 0 to 8 eighths.
    private static readonly M68882Wide[] s_arcTangents =
    [
        default,
        new(IsNegative: false, -4, new(0xFEADD4D5617B6E32, 0xC897989F3E888EF7)),
        new(IsNegative: false, -3, new(0xFADBAFC96406EB15, 0x6DC79EF5F7A217E5)),
        new(IsNegative: false, -2, new(0xB7B0CA0F26F78473, 0x8AA32122DCFE4483)),
        new(IsNegative: false, -2, new(0xED63382B0DDA7B45, 0x6FE445ECBC3A8D03)),
        new(IsNegative: false, -1, new(0x8F005D5EF7F59F9B, 0x5C835E1665C43747)),
        new(IsNegative: false, -1, new(0xA4BC7D1934F70924, 0x19A87F2A457DAC9F)),
        new(IsNegative: false, -1, new(0xB8053E2BC2319E73, 0xCB2DA55210A4443D)),
        new(IsNegative: false, -1, new(0xC90FDAA22168C234, 0xC4C6628B80DC1CD1))
    ];

    // 1/2!, 1/3! and so on, to where they no longer matter for an operand below 1.
    private static readonly UInt128[] s_exponential = Factorials(first: 2, step: 1, count: 33);

    // 1/3!, 1/5! and so on, and 1/2!, 1/4! and so on, for the square of an operand below pi/4.
    private static readonly UInt128[] s_sine = Factorials(first: 3, step: 2, count: 15);
    private static readonly UInt128[] s_cosine = Factorials(first: 2, step: 2, count: 15);

    // 1/3, 1/5 and so on, for squares of up to 0.03.
    private static readonly UInt128[] s_odd = OddReciprocals(count: 26);

    private static UInt128[] Factorials(int first, int step, int count)
    {
        UInt128[] values = new UInt128[count];
        UInt128 value = UInt128.MaxValue;
        int next = 2;
        for (int index = 0; index < count; index++)
        {
            for (; next <= first + (index * step); next++) { value /= (uint)next; }
            values[index] = value;
        }

        return values;
    }

    private static UInt128[] OddReciprocals(int count)
    {
        UInt128[] values = new UInt128[count];
        for (int index = 0; index < count; index++) { values[index] = UInt128.MaxValue / (uint)((2 * index) + 3); }
        return values;
    }

    // c0 + c1 x + c2 x^2 and so on, of which the sum is less than 1, or with alternating signs.
    private static M68882Wide Series(ReadOnlySpan<UInt128> coefficients, UInt128 operand, bool alternates)
    {
        UInt128 sum = UInt128.Zero;
        for (int index = coefficients.Length - 1; index >= 0; index--)
        {
            UInt128 product = M68882Wide.MultiplyFractions(sum, operand);
            sum = alternates ? coefficients[index] - product : coefficients[index] + product;
        }

        return M68882Wide.FromFraction(sum);
    }

    // e^x - 1 for x from 0 to ln 2, as x (1 + x (1/2! + x/3! ...)).
    private static M68882Wide SmallExponentialMinusOne(M68882Wide value) =>
        value * (M68882Wide.One + (value * Series(s_exponential, value.ToFraction(), alternates: false)));

    /// <summary>
    ///  Raises 2 to a power.
    /// </summary>
    /// <param name="power">The power.</param>
    /// <returns>The result, which is out of every format's range where the power is.</returns>
    internal static M68882Wide PowerOfTwo(M68882Wide power)
    {
        if (!power.IsZero && power.Exponent >= LargestPower)
        {
            return M68882Wide.One.Scale(power.IsNegative ? -(1 << LargestPower) : 1 << LargestPower);
        }

        int whole = Floor(power);
        M68882Wide fraction = power - M68882Wide.From(whole);
        return (M68882Wide.One + SmallExponentialMinusOne(fraction * M68882Constants.Ln2)).Scale(whole);
    }

    private static int Floor(M68882Wide value)
    {
        if (value.IsZero) { return 0; }
        if (value.Exponent < 0) { return value.IsNegative ? -1 : 0; }
        int whole = (int)(value.Mantissa >> (Bits - 1 - value.Exponent));
        bool isWhole = value.Mantissa << (value.Exponent + 1) == UInt128.Zero;
        return value.IsNegative ? (isWhole ? -whole : -whole - 1) : whole;
    }

    /// <summary>
    ///  Gets e to a power.
    /// </summary>
    /// <param name="power">The power.</param>
    /// <returns>The result.</returns>
    internal static M68882Wide Exponential(M68882Wide power) => PowerOfTwo(power * M68882Constants.Log2E);

    /// <summary>
    ///  Gets e to a power, less 1, which is exact to all bits for a small power too.
    /// </summary>
    /// <param name="power">The power.</param>
    /// <returns>The result.</returns>
    internal static M68882Wide ExponentialMinusOne(M68882Wide power)
    {
        // The series has no negative terms for a positive power.
        M68882Wide size = power.Absolute;
        M68882Wide result = size.Exponent < -1
            ? SmallExponentialMinusOne(size)
            : Exponential(size) - M68882Wide.One;

        return power.IsNegative ? (result / (result + M68882Wide.One)).Negated : result;
    }

    /// <summary>
    ///  Gets the hyperbolic sine.
    /// </summary>
    /// <param name="value">The operand.</param>
    /// <returns>The result.</returns>
    internal static M68882Wide HyperbolicSine(M68882Wide value)
    {
        M68882Wide power = ExponentialMinusOne(value.Absolute);
        M68882Wide result = (power + (power / (power + M68882Wide.One))).Scale(-1);
        return result with { IsNegative = value.IsNegative };
    }

    /// <summary>
    ///  Gets the hyperbolic cosine.
    /// </summary>
    /// <param name="value">The operand.</param>
    /// <returns>The result.</returns>
    internal static M68882Wide HyperbolicCosine(M68882Wide value)
    {
        M68882Wide power = Exponential(value.Absolute);
        return (power + (M68882Wide.One / power)).Scale(-1);
    }

    /// <summary>
    ///  Gets the hyperbolic tangent.
    /// </summary>
    /// <param name="value">The operand.</param>
    /// <returns>The result.</returns>
    internal static M68882Wide HyperbolicTangent(M68882Wide value)
    {
        M68882Wide two = M68882Wide.One.Scale(1);
        M68882Wide power = ExponentialMinusOne(value.Absolute.Scale(1));

        // Near 1 what is missing to it is exact, and near 0 the result.
        M68882Wide result = power.Exponent > 1 ? M68882Wide.One - (two / (power + two)) : power / (power + two);
        return result with { IsNegative = value.IsNegative };
    }

    /// <summary>
    ///  Gets the natural logarithm.
    /// </summary>
    /// <param name="value">The operand, which is above 0.</param>
    /// <returns>The result.</returns>
    internal static M68882Wide Logarithm(M68882Wide value)
    {
        M68882Wide result = MantissaLogarithm(value, out int exponent);
        return result + (M68882Wide.From(exponent) * M68882Constants.Ln2);
    }

    /// <summary>
    ///  Gets the logarithm to base 2.
    /// </summary>
    /// <param name="value">The operand, which is above 0.</param>
    /// <returns>The result.</returns>
    internal static M68882Wide BinaryLogarithm(M68882Wide value)
    {
        M68882Wide result = MantissaLogarithm(value, out int exponent);
        return (result * M68882Constants.Log2E) + M68882Wide.From(exponent);
    }

    // The natural logarithm of a mantissa between the roots of 1/2 and 2, and the exponent that goes with it.
    private static M68882Wide MantissaLogarithm(M68882Wide value, out int exponent)
    {
        // 1.4142 and up go with the next exponent, so that numbers just below 1 have none.
        exponent = (ulong)(value.Mantissa >> 64) >= 0xB504_0000_0000_0000 ? value.Exponent + 1 : value.Exponent;
        M68882Wide mantissa = value with { Exponent = value.Exponent - exponent };
        return DoubleHyperbolicArcTangent((mantissa - M68882Wide.One) / (mantissa + M68882Wide.One));
    }

    // ln ((1 + x) / (1 - x)), as 2x (1 + x^2 (1/3 + x^2/5 ...)), for x up to 0.172.
    private static M68882Wide DoubleHyperbolicArcTangent(M68882Wide value)
    {
        M68882Wide square = value * value;
        M68882Wide series = Series(s_odd, square.ToFraction(), alternates: false);
        return (value * (M68882Wide.One + (square * series))).Scale(1);
    }

    /// <summary>
    ///  Gets the natural logarithm of a number and 1, which is exact to all bits for a small one too.
    /// </summary>
    /// <param name="value">The operand, which is above -1.</param>
    /// <returns>The result.</returns>
    internal static M68882Wide LogarithmOfNext(M68882Wide value) => value.Exponent < -2
        ? DoubleHyperbolicArcTangent(value / (value + M68882Wide.One.Scale(1)))
        : Logarithm(value + M68882Wide.One);

    /// <summary>
    ///  Gets the hyperbolic arc tangent.
    /// </summary>
    /// <param name="value">The operand, between -1 and 1.</param>
    /// <returns>The result.</returns>
    internal static M68882Wide HyperbolicArcTangent(M68882Wide value) =>
        (value.Exponent < -3
            ? DoubleHyperbolicArcTangent(value)
            : Logarithm((M68882Wide.One + value) / (M68882Wide.One - value))).Scale(-1);

    /// <summary>
    ///  Gets the arc tangent.
    /// </summary>
    /// <param name="value">The operand.</param>
    /// <returns>The result.</returns>
    internal static M68882Wide ArcTangent(M68882Wide value)
    {
        M68882Wide size = value.Absolute;
        M68882Wide result = size.Exponent >= 0
            ? M68882Constants.HalfPi - SmallArcTangent(M68882Wide.One / size)
            : SmallArcTangent(size);

        return result with { IsNegative = value.IsNegative };
    }

    // The arc tangent of 0 to 1, from that of the nearest eighth and the series x (1 - x^2 (1/3 - x^2/5 ...)).
    private static M68882Wide SmallArcTangent(M68882Wide value)
    {
        if (value.IsZero) { return value; }
        int step = value.Exponent >= 0 ? AngleSteps : ((int)(value.ToFraction() >> (Bits - 4)) + 1) / 2;
        M68882Wide near = M68882Wide.From(step).Scale(-3);
        M68882Wide rest = step == 0 ? value : (value - near) / (M68882Wide.One + (value * near));
        if (rest.IsZero) { return s_arcTangents[step]; }

        M68882Wide square = rest * rest;
        M68882Wide series = Series(s_odd, square.ToFraction(), alternates: true);
        return s_arcTangents[step] + (rest * (M68882Wide.One - (square * series)));
    }

    /// <summary>
    ///  Gets the arc sine.
    /// </summary>
    /// <param name="value">The operand, from -1 to 1.</param>
    /// <returns>The result.</returns>
    internal static M68882Wide ArcSine(M68882Wide value)
    {
        M68882Wide other = ((M68882Wide.One - value) * (M68882Wide.One + value)).SquareRoot();
        return other.IsZero
            ? M68882Constants.HalfPi with { IsNegative = value.IsNegative }
            : ArcTangent(value / other);
    }

    /// <summary>
    ///  Gets the arc cosine.
    /// </summary>
    /// <param name="value">The operand, from -1 to 1.</param>
    /// <returns>The result.</returns>
    internal static M68882Wide ArcCosine(M68882Wide value)
    {
        M68882Wide divisor = M68882Wide.One + value;
        return divisor.IsZero
            ? M68882Constants.Pi
            : ArcTangent(((M68882Wide.One - value) / divisor).SquareRoot()).Scale(1);
    }

    /// <summary>
    ///  Gets the sine and the cosine.
    /// </summary>
    /// <param name="value">The operand, with no more than 64 bits.</param>
    /// <returns>Both results.</returns>
    internal static (M68882Wide Sine, M68882Wide Cosine) SineAndCosine(M68882Wide value)
    {
        M68882Wide rest = ReduceAngle(value.Absolute, out int quadrant);
        M68882Wide square = rest * rest;
        UInt128 fraction = square.ToFraction();
        M68882Wide sine = rest * (M68882Wide.One - (square * Series(s_sine, fraction, alternates: true)));
        M68882Wide cosine = M68882Wide.One - (square * Series(s_cosine, fraction, alternates: true));
        if ((quadrant & 1) != 0) { (sine, cosine) = (cosine, sine.Negated); }
        if ((quadrant & 2) != 0) { (sine, cosine) = (sine.Negated, cosine.Negated); }
        return (value.IsNegative ? sine.Negated : sine, cosine);
    }

    // Takes quarter turns from an angle until it is between -pi/4 and pi/4. What is left of an angle up to 2^64 is right
    // to 120 bits. The manual says that one over 10^20 loses all accuracy; here that comes later, and one over 2^320
    // leaves nothing.
    private static M68882Wide ReduceAngle(M68882Wide value, out int quadrant)
    {
        const int FractionBits = 320;
        quadrant = 0;
        if (value.Exponent < -1) { return value; }
        if (value.Exponent >= FractionBits) { return default; }

        // The product with 2 / pi has the number of quarter turns above the point, whose place depends on the exponent.
        Span<ulong> product = stackalloc ulong[6];
        ulong mantissa = (ulong)(value.Mantissa >> 64);
        ulong carry = 0;
        for (int index = 0; index < s_twoOverPi.Length; index++)
        {
            UInt128 part = Math.BigMul(mantissa, s_twoOverPi[index]) + (UInt128)carry;
            product[index] = (ulong)part;
            carry = (ulong)(part >> 64);
        }

        product[^1] = carry;
        int point = FractionBits + 63 - value.Exponent;
        quadrant = (int)WordAt(product, point) & 3;
        UInt128 high = new(WordAt(product, point - 64), WordAt(product, point - 128));
        ulong low = WordAt(product, point - 192);

        // More than half of a quarter turn is the next one, less the rest.
        bool isNegative = high >> (Bits - 1) != UInt128.Zero;
        if (isNegative)
        {
            quadrant = (quadrant + 1) & 3;
            low = unchecked(0 - low);
            high = low == 0 ? UInt128.Zero - high : ~high;
        }

        int shift = (int)UInt128.LeadingZeroCount(high);
        UInt128 fraction = shift == 0 ? high : high << shift;
        if (shift is > 0 and <= 64) { fraction |= low >> (64 - shift); }
        if (shift > 64) { fraction |= (UInt128)low << (shift - 64); }
        return M68882Wide.Normalize(isNegative, -1 - shift, fraction) * M68882Constants.HalfPi;
    }

    // 64 bits of a number whose lowest word is first, from a place that may be outside it.
    private static ulong WordAt(ReadOnlySpan<ulong> words, int place)
    {
        int index = place >> 6;
        int shift = place & 63;
        ulong low = (uint)index < (uint)words.Length ? words[index] : 0;
        ulong high = (uint)(index + 1) < (uint)words.Length ? words[index + 1] : 0;
        return shift == 0 ? low : (low >> shift) | (high << (64 - shift));
    }
}
