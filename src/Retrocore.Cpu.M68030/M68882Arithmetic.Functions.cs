// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68030;

// The transcendental instructions: the operands that have a result of their own, and the rounding.
internal partial struct M68882Arithmetic
{
    // A function's result is taken to be inexact, as the chip doesn't look for the operands of which it isn't (4.3.2).
    private M68882Extended RoundInexact(M68882Wide value)
    {
        Exceptions |= M68882Exceptions.Inexact;
        return Round(value);
    }

    private static M68882Extended OneWithSign(bool isNegative) =>
        new((ushort)(M68882Extended.Bias | (isNegative ? M68882Extended.SignBit : 0)), M68882Extended.IntegerBit);

    private M68882Extended Infinite(bool isNegative)
    {
        Exceptions |= M68882Exceptions.DivideByZero;
        return M68882Extended.Infinity(isNegative);
    }

    /// <summary>
    ///  Calculates a function of one operand.
    /// </summary>
    /// <param name="function">The function.</param>
    /// <param name="source">The operand.</param>
    /// <returns>The result.</returns>
    internal M68882Extended Calculate(M68882Function function, M68882Extended source)
    {
        if (source.IsNaN) { return Quiet(source); }
        bool isNegative = source.IsNegative;
        if (source.IsInfinity) { return CalculateInfinity(function, isNegative); }
        if (source.IsZero) { return CalculateZero(function, isNegative); }

        M68882Wide value = M68882Wide.From(source);
        switch (function)
        {
            case M68882Function.ArcSine or M68882Function.ArcCosine or M68882Function.HyperbolicArcTangent
                when value.Exponent >= 0:
                if (value.Absolute != M68882Wide.One) { return OperandError(); }

                // The manual gives the infinity the other sign than the operand's, in 6.1.6 and at the instruction.
                if (function == M68882Function.HyperbolicArcTangent) { return Infinite(!isNegative); }
                if (function == M68882Function.ArcCosine && !isNegative)
                {
                    return M68882Extended.Zero(isNegative: false);
                }

                break;
            case M68882Function.NaturalLogarithm or M68882Function.DecimalLogarithm or M68882Function.BinaryLogarithm:
                if (isNegative) { return OperandError(); }
                if (value == M68882Wide.One) { return M68882Extended.Zero(isNegative: false); }
                break;
            case M68882Function.NaturalLogarithmOfNext when isNegative && value.Exponent >= 0:
                return value.Absolute == M68882Wide.One ? Infinite(isNegative: true) : OperandError();
        }

        if (TryCalculateSmall(function, value, out M68882Wide small)) { return RoundInexact(small); }
        return RoundInexact(function switch
        {
            M68882Function.HyperbolicSine => M68882Functions.HyperbolicSine(value),
            M68882Function.NaturalLogarithmOfNext => M68882Functions.LogarithmOfNext(value),
            M68882Function.ExponentialMinusOne => M68882Functions.ExponentialMinusOne(value),
            M68882Function.HyperbolicTangent => M68882Functions.HyperbolicTangent(value),
            M68882Function.ArcTangent => M68882Functions.ArcTangent(value),
            M68882Function.ArcSine => M68882Functions.ArcSine(value),
            M68882Function.HyperbolicArcTangent => M68882Functions.HyperbolicArcTangent(value),
            M68882Function.Sine => M68882Functions.SineAndCosine(value).Sine,
            M68882Function.Tangent => Tangent(value),
            M68882Function.Exponential => M68882Functions.Exponential(value),
            M68882Function.PowerOfTwo => M68882Functions.PowerOfTwo(value),
            M68882Function.PowerOfTen => M68882Functions.PowerOfTwo(value * M68882Constants.Log2Of10),
            M68882Function.NaturalLogarithm => M68882Functions.Logarithm(value),
            M68882Function.DecimalLogarithm => M68882Functions.Logarithm(value) * M68882Constants.Log10E,
            M68882Function.BinaryLogarithm => M68882Functions.BinaryLogarithm(value),
            M68882Function.HyperbolicCosine => M68882Functions.HyperbolicCosine(value),
            M68882Function.ArcCosine => M68882Functions.ArcCosine(value),
            _ => M68882Functions.SineAndCosine(value).Cosine
        });
    }

    // The functions that are so near their operand, or near 1, for a small one that only the side they are on matters.
    private static bool TryCalculateSmall(M68882Function function, M68882Wide value, out M68882Wide result)
    {
        // What is left out is less than a quarter of the last place: a third or half of the operand's square, or half
        // of the operand for the logarithm of the next number and its inverse.
        const int SmallSquare = -33;
        const int SmallOperand = -65;
        M68882Wide above = M68882Wide.One with { Mantissa = M68882Wide.One.Mantissa | UInt128.One };
        M68882Wide below = new(IsNegative: false, -1, UInt128.MaxValue);
        result = function switch
        {
            M68882Function.HyperbolicSine
                or M68882Function.ArcSine
                or M68882Function.HyperbolicArcTangent
                or M68882Function.Tangent when value.Exponent < SmallSquare => value * above,
            M68882Function.HyperbolicTangent
                or M68882Function.ArcTangent
                or M68882Function.Sine when value.Exponent < SmallSquare => value * below,
            M68882Function.HyperbolicCosine when value.Exponent < SmallSquare => above,
            M68882Function.Cosine when value.Exponent < SmallSquare => below,
            M68882Function.NaturalLogarithmOfNext when value.Exponent < SmallOperand =>
                value * (value.IsNegative ? above : below),
            M68882Function.ExponentialMinusOne when value.Exponent < SmallOperand =>
                value * (value.IsNegative ? below : above),
            _ => default
        };

        return !result.IsZero;
    }

    private static M68882Wide Tangent(M68882Wide value)
    {
        (M68882Wide sine, M68882Wide cosine) = M68882Functions.SineAndCosine(value);
        return sine / cosine;
    }

    /// <summary>
    ///  Calculates the sine and the cosine, FSINCOS.
    /// </summary>
    /// <param name="source">The angle.</param>
    /// <returns>Both of them.</returns>
    internal (M68882Extended Sine, M68882Extended Cosine) SineAndCosine(M68882Extended source)
    {
        if (source.IsNaN || source.IsInfinity || source.IsZero)
        {
            M68882Extended result = Calculate(M68882Function.Sine, source);
            return (result, Calculate(M68882Function.Cosine, source));
        }

        // The cosine is first, so that the sine's is the last rounding.
        (M68882Wide sine, M68882Wide cosine) = M68882Functions.SineAndCosine(M68882Wide.From(source));
        if (TryCalculateSmall(M68882Function.Sine, M68882Wide.From(source), out M68882Wide small)) { sine = small; }
        M68882Extended roundedCosine = RoundInexact(cosine);
        return (Round(sine), roundedCosine);
    }

    private M68882Extended CalculateInfinity(M68882Function function, bool isNegative)
    {
        switch (function)
        {
            case M68882Function.HyperbolicSine:
                return M68882Extended.Infinity(isNegative);
            case M68882Function.HyperbolicCosine:
                return M68882Extended.Infinity(isNegative: false);
            case M68882Function.HyperbolicTangent:
                return OneWithSign(isNegative);
            case M68882Function.ArcTangent:
                return RoundInexact(M68882Constants.HalfPi with { IsNegative = isNegative });
            case M68882Function.ExponentialMinusOne when isNegative:
                return OneWithSign(isNegative: true);
            case M68882Function.Exponential or M68882Function.PowerOfTwo or M68882Function.PowerOfTen when isNegative:
                return M68882Extended.Zero(isNegative: false);
            case M68882Function.Exponential
                or M68882Function.PowerOfTwo
                or M68882Function.PowerOfTen
                or M68882Function.ExponentialMinusOne:
            case M68882Function.NaturalLogarithm
                or M68882Function.DecimalLogarithm
                or M68882Function.BinaryLogarithm
                or M68882Function.NaturalLogarithmOfNext when !isNegative:
                return M68882Extended.Infinity(isNegative: false);
            default:
                return OperandError();
        }
    }

    private M68882Extended CalculateZero(M68882Function function, bool isNegative) => function switch
    {
        M68882Function.Exponential
            or M68882Function.PowerOfTwo
            or M68882Function.PowerOfTen
            or M68882Function.HyperbolicCosine
            or M68882Function.Cosine => OneWithSign(isNegative: false),
        M68882Function.NaturalLogarithm
            or M68882Function.DecimalLogarithm
            or M68882Function.BinaryLogarithm => Infinite(isNegative: true),
        M68882Function.ArcCosine => RoundInexact(M68882Constants.HalfPi),
        _ => M68882Extended.Zero(isNegative)
    };
}
