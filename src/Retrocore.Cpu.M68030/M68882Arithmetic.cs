// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68030;

/// <summary>
///  The floating-point coprocessor's operations on numbers, with one rounding and precision.
/// </summary>
/// <param name="rounding">Which way results are rounded.</param>
/// <param name="precision">What they are rounded to.</param>
/// <remarks>
///  <para>
///   The arithmetic is IEEE 754's, with the results that the MC68881/MC68882 User's Manual gives for zeros, infinities
///   and NaNs (4.5.4 and the operation tables of 4.6). An operation adds what went wrong to <see cref="Exceptions"/>.
///  </para>
/// </remarks>
internal partial struct M68882Arithmetic(M68882Rounding rounding, M68882Precision precision)
{
    private const int MantissaBits = 128;

    /// <summary>
    ///  Gets what went wrong so far.
    /// </summary>
    internal M68882Exceptions Exceptions { get; private set; }

    /// <summary>
    ///  Gets the last rounded result as it was before, whose exponent has no limits.
    /// </summary>
    internal M68882Wide Intermediate { get; private set; }

    /// <summary>
    ///  Gets FPSR's quotient byte after a remainder: the quotient's sign and its seven lowest bits.
    /// </summary>
    internal byte Quotient { get; private set; }

    /// <summary>
    ///  Rounds a number to the precision, as every operation ends (4.5.5.2 and 6.1.4 to 6.1.7).
    /// </summary>
    /// <param name="value">The number.</param>
    /// <returns>The number for a register.</returns>
    internal M68882Extended Round(M68882Wide value) => Round(value, precision);

    private M68882Extended Round(M68882Wide value, M68882Precision to)
    {
        Intermediate = value;
        if (value.IsZero) { return M68882Extended.Zero(value.IsNegative); }
        (int bits, int smallest, int largest) = to switch
        {
            M68882Precision.Single => (24, -126, 127),
            M68882Precision.Double => (53, -1022, 1023),
            M68882Precision.SingleMantissa => (24, -16383, 16383),

            // The smallest exponent of extended precision is a normal number's, since the integer bit is there.
            _ => (64, -16383, 16383)
        };

        int exponent = value.Exponent;
        UInt128 mantissa = value.Mantissa;
        if (exponent < smallest)
        {
            Exceptions |= M68882Exceptions.Underflow;
            mantissa = M68882Wide.ShiftDown(mantissa, smallest - exponent);
            exponent = smallest;

            // FSGLMUL and FSGLDIV only round a normal number to 24 bits.
            if (to == M68882Precision.SingleMantissa) { bits = 64; }
        }

        UInt128 unit = UInt128.One << (MantissaBits - bits);
        UInt128 rest = mantissa & (unit - UInt128.One);
        if (rest != UInt128.Zero)
        {
            Exceptions |= M68882Exceptions.Inexact;
            mantissa -= rest;
            if (RoundsUp(value.IsNegative, rest.CompareTo(unit >> 1), (mantissa & unit) != UInt128.Zero))
            {
                mantissa += unit;
                if (mantissa == UInt128.Zero)
                {
                    mantissa = UInt128.One << (MantissaBits - 1);
                    exponent++;
                }
            }
        }

        if (exponent > largest)
        {
            Exceptions |= M68882Exceptions.Overflow;
            if (RoundsUp(value.IsNegative, 1, isOdd: false)) { return M68882Extended.Infinity(value.IsNegative); }
            mantissa = to == M68882Precision.SingleMantissa
                ? UInt128.MaxValue
                : UInt128.MaxValue - (unit - UInt128.One);

            exponent = largest;
        }

        // A denormalized number of the smaller formats is a normal one in extended precision.
        int shift = Math.Min((int)UInt128.LeadingZeroCount(mantissa), exponent + M68882Extended.Bias);
        int biased = mantissa == UInt128.Zero ? 0 : exponent + M68882Extended.Bias - shift;
        return new((ushort)(biased | (value.IsNegative ? M68882Extended.SignBit : 0)), (ulong)(mantissa >> (64 - shift)));
    }

    /// <summary>
    ///  Gets the last rounded result as an exception's handler gets it: with its mantissa rounded, and its exponent
    ///  wrapped around where it has no room (6.1.4 and 6.1.5).
    /// </summary>
    /// <param name="bits">The mantissa's bits.</param>
    /// <param name="wrap">What is added to the exponent, besides the bias.</param>
    /// <returns>The number, with an exponent of 0 if it has no room even so.</returns>
    internal readonly M68882Extended GetExceptional(int bits, int wrap)
    {
        // The manual's limits for what is called a catastrophic overflow and underflow.
        const int Largest = 0xA000;
        const int Smallest = 0x9FFF;
        UInt128 unit = UInt128.One << (MantissaBits - bits);
        UInt128 rest = Intermediate.Mantissa & (unit - UInt128.One);
        UInt128 mantissa = Intermediate.Mantissa - rest;
        int exponent = Intermediate.Exponent;
        if (rest != UInt128.Zero
            && RoundsUp(Intermediate.IsNegative, rest.CompareTo(unit >> 1), (mantissa & unit) != UInt128.Zero))
        {
            mantissa += unit;
            if (mantissa == UInt128.Zero)
            {
                mantissa = UInt128.One << (MantissaBits - 1);
                exponent++;
            }
        }

        int biased = exponent is > Largest or <= -Smallest
            ? 0
            : (exponent + M68882Extended.Bias + wrap) & M68882Extended.SpecialExponent;

        return new(
            (ushort)(biased | (Intermediate.IsNegative ? M68882Extended.SignBit : 0)),
            (ulong)(mantissa >> 64));
    }

    // Whether a number between two others becomes the one farther from zero; half is how the part that is dropped
    // compares with a half.
    private readonly bool RoundsUp(bool isNegative, int half, bool isOdd) => rounding switch
    {
        M68882Rounding.Nearest => half > 0 || (half == 0 && isOdd),
        M68882Rounding.Zero => false,
        M68882Rounding.Minus => isNegative,
        _ => !isNegative
    };

    /// <summary>
    ///  Gives an operation with no result for its operands the NaN that it returns.
    /// </summary>
    private M68882Extended OperandError()
    {
        Exceptions |= M68882Exceptions.OperandError;
        return M68882Extended.NaN;
    }

    // A NaN passes through, no longer a signaling one.
    private M68882Extended Quiet(M68882Extended nan)
    {
        if (nan.IsSignaling) { Exceptions |= M68882Exceptions.SignalingNaN; }
        return nan with { Mantissa = nan.Mantissa | M68882Extended.QuietBit };
    }

    // The result of two operands of which one is a NaN: the destination's before the source's.
    private bool TryGetNaN(M68882Extended source, M68882Extended destination, out M68882Extended result)
    {
        result = default;
        if (!source.IsNaN && !destination.IsNaN) { return false; }
        if (source.IsNaN) { result = Quiet(source); }
        if (destination.IsNaN) { result = Quiet(destination); }
        return true;
    }

    /// <summary>
    ///  Moves a number to a register, FMOVE.
    /// </summary>
    /// <param name="source">The number.</param>
    /// <returns>It in the precision.</returns>
    internal M68882Extended Move(M68882Extended source) => source switch
    {
        { IsNaN: true } => Quiet(source),
        { IsInfinity: true } => M68882Extended.Infinity(source.IsNegative),
        _ => Round(M68882Wide.From(source))
    };

    /// <summary>
    ///  Looks at a number for the condition codes, FTST, which doesn't round it.
    /// </summary>
    /// <param name="source">The number.</param>
    /// <returns>It, or a NaN that is no longer a signaling one.</returns>
    internal M68882Extended Test(M68882Extended source) => source.IsNaN ? Quiet(source) : source;

    /// <summary>
    ///  Adds, FADD.
    /// </summary>
    /// <param name="source">The source.</param>
    /// <param name="destination">The register's number.</param>
    /// <returns>The sum.</returns>
    internal M68882Extended Add(M68882Extended source, M68882Extended destination)
    {
        if (TryGetNaN(source, destination, out M68882Extended result)) { return result; }
        if (source.IsInfinity)
        {
            return destination.IsInfinity && source.IsNegative != destination.IsNegative
                ? OperandError()
                : M68882Extended.Infinity(source.IsNegative);
        }

        if (destination.IsInfinity) { return M68882Extended.Infinity(destination.IsNegative); }
        M68882Wide sum = M68882Wide.From(destination) + M68882Wide.From(source);
        if (sum.IsZero)
        {
            // Two zeros of one sign keep it, and any other sum of zero has the rounding's.
            bool isNegative = source.IsNegative == destination.IsNegative
                ? source.IsNegative
                : rounding == M68882Rounding.Minus;

            return M68882Extended.Zero(isNegative);
        }

        return Round(sum);
    }

    /// <summary>
    ///  Subtracts, FSUB.
    /// </summary>
    /// <param name="source">The source, which is subtracted.</param>
    /// <param name="destination">The register's number.</param>
    /// <returns>The difference.</returns>
    internal M68882Extended Subtract(M68882Extended source, M68882Extended destination) =>
        Add(source.IsNaN ? source : source.Negated, destination);

    // FSGLMUL and FSGLDIV drop what single precision's mantissa has no room for (4.5.5.2).
    private readonly M68882Wide GetFactor(M68882Extended operand)
    {
        M68882Wide value = M68882Wide.From(operand);
        return precision == M68882Precision.SingleMantissa
            ? value with { Mantissa = value.Mantissa & (UInt128.MaxValue << (MantissaBits - 24)) }
            : value;
    }

    /// <summary>
    ///  Multiplies, FMUL and FSGLMUL, which is a multiplication in <see cref="M68882Precision.SingleMantissa"/>.
    /// </summary>
    /// <param name="source">The source.</param>
    /// <param name="destination">The register's number.</param>
    /// <returns>The product.</returns>
    internal M68882Extended Multiply(M68882Extended source, M68882Extended destination)
    {
        if (TryGetNaN(source, destination, out M68882Extended result)) { return result; }
        bool isNegative = source.IsNegative != destination.IsNegative;
        if (source.IsInfinity || destination.IsInfinity)
        {
            return source.IsZero || destination.IsZero ? OperandError() : M68882Extended.Infinity(isNegative);
        }

        return Round(GetFactor(source) * GetFactor(destination));
    }

    /// <summary>
    ///  Divides, FDIV and FSGLDIV, which is a division in <see cref="M68882Precision.SingleMantissa"/>.
    /// </summary>
    /// <param name="source">The source, which is the divisor.</param>
    /// <param name="destination">The register's number.</param>
    /// <returns>The quotient.</returns>
    internal M68882Extended Divide(M68882Extended source, M68882Extended destination)
    {
        if (TryGetNaN(source, destination, out M68882Extended result)) { return result; }
        bool isNegative = source.IsNegative != destination.IsNegative;
        if (destination.IsInfinity)
        {
            return source.IsInfinity ? OperandError() : M68882Extended.Infinity(isNegative);
        }

        if (source.IsInfinity) { return M68882Extended.Zero(isNegative); }
        if (source.IsZero)
        {
            if (destination.IsZero) { return OperandError(); }
            Exceptions |= M68882Exceptions.DivideByZero;
            return M68882Extended.Infinity(isNegative);
        }

        return Round(GetFactor(destination) / GetFactor(source));
    }

    /// <summary>
    ///  Takes the square root, FSQRT.
    /// </summary>
    /// <param name="source">The number.</param>
    /// <returns>Its root.</returns>
    internal M68882Extended SquareRoot(M68882Extended source)
    {
        if (source.IsNaN) { return Quiet(source); }
        if (source.IsZero) { return M68882Extended.Zero(source.IsNegative); }
        if (source.IsNegative) { return OperandError(); }
        if (source.IsInfinity) { return M68882Extended.Infinity(isNegative: false); }

        M68882Wide value = M68882Wide.From(source);
        int odd = value.Exponent & 1;
        ulong root = M68882Wide.SquareRoot(value.Mantissa >> (1 - odd), out UInt128 remainder);

        // The bits after the root's 64 are only the one that says which half it is in, and whether it is exact.
        ulong rest = (remainder > root ? M68882Extended.IntegerBit : 0) | (remainder == UInt128.Zero ? 0ul : 1);
        return Round(new(IsNegative: false, (value.Exponent - odd) / 2, new UInt128(root, rest)));
    }

    /// <summary>
    ///  Takes the absolute value, FABS.
    /// </summary>
    /// <param name="source">The number.</param>
    /// <returns>Its absolute value.</returns>
    internal M68882Extended Absolute(M68882Extended source) => Move(source.IsNaN ? source : source.Absolute);

    /// <summary>
    ///  Changes the sign, FNEG.
    /// </summary>
    /// <param name="source">The number.</param>
    /// <returns>It with the other sign.</returns>
    internal M68882Extended Negate(M68882Extended source) => Move(source.IsNaN ? source : source.Negated);

    /// <summary>
    ///  Compares, FCMP.
    /// </summary>
    /// <param name="source">The source.</param>
    /// <param name="destination">The register's number.</param>
    /// <returns>
    ///  A number that sets the condition codes as the comparison does: the sign of the register's number with its source
    ///  subtracted, or for equal ones a zero with their sign.
    /// </returns>
    internal M68882Extended Compare(M68882Extended source, M68882Extended destination)
    {
        if (TryGetNaN(source, destination, out M68882Extended result)) { return result; }
        bool isLess;
        if (source.IsInfinity || destination.IsInfinity)
        {
            if (source.IsInfinity && destination.IsInfinity && source.IsNegative == destination.IsNegative)
            {
                return M68882Extended.Zero(destination.IsNegative);
            }

            isLess = destination.IsInfinity ? destination.IsNegative : !source.IsNegative;
        }
        else
        {
            M68882Wide difference = M68882Wide.From(destination) - M68882Wide.From(source);
            if (difference.IsZero) { return M68882Extended.Zero(destination.IsNegative); }
            isLess = difference.IsNegative;
        }

        M68882Extended one = new(M68882Extended.Bias, M68882Extended.IntegerBit);
        return isLess ? one.Negated : one;
    }

    /// <summary>
    ///  Rounds to an integer, FINT and FINTRZ.
    /// </summary>
    /// <param name="source">The number.</param>
    /// <param name="towardZero">Whether its fraction is only dropped.</param>
    /// <returns>The integer.</returns>
    internal M68882Extended Integer(M68882Extended source, bool towardZero)
    {
        if (source.IsNaN) { return Quiet(source); }
        if (source.IsInfinity) { return M68882Extended.Infinity(source.IsNegative); }
        return Round(RoundToInteger(M68882Wide.From(source), towardZero));
    }

    // A number of no more than 64 bits as an integer.
    private M68882Wide RoundToInteger(M68882Wide value, bool towardZero)
    {
        const int FractionBits = 64;
        if (value.IsZero || value.Exponent >= FractionBits - 1) { return value; }

        // The integer is the high half, and its fraction the low one.
        UInt128 mantissa = M68882Wide.ShiftDown(value.Mantissa, FractionBits - 1 - value.Exponent);
        ulong integer = (ulong)(mantissa >> FractionBits);
        ulong fraction = (ulong)mantissa;
        if (fraction != 0)
        {
            Exceptions |= M68882Exceptions.Inexact;
            if (!towardZero
                && RoundsUp(value.IsNegative, fraction.CompareTo(M68882Extended.IntegerBit), (integer & 1) != 0))
            {
                integer++;
            }
        }

        return M68882Wide.Normalize(value.IsNegative, MantissaBits - 1, integer);
    }

    /// <summary>
    ///  Gets the exponent, FGETEXP.
    /// </summary>
    /// <param name="source">The number.</param>
    /// <returns>Its exponent without the bias, as a number.</returns>
    internal M68882Extended GetExponent(M68882Extended source)
    {
        if (source.IsNaN) { return Quiet(source); }
        if (source.IsInfinity) { return OperandError(); }
        if (source.IsZero) { return M68882Extended.Zero(source.IsNegative); }
        return Round(M68882Wide.From(M68882Wide.From(source).Exponent));
    }

    /// <summary>
    ///  Gets the mantissa, FGETMAN.
    /// </summary>
    /// <param name="source">The number.</param>
    /// <returns>Its mantissa with its sign, from 1 to 2.</returns>
    internal M68882Extended GetMantissa(M68882Extended source)
    {
        if (source.IsNaN) { return Quiet(source); }
        if (source.IsInfinity) { return OperandError(); }
        if (source.IsZero) { return M68882Extended.Zero(source.IsNegative); }
        return Round(M68882Wide.From(source) with { Exponent = 0 });
    }

    /// <summary>
    ///  Adds to the exponent, FSCALE.
    /// </summary>
    /// <param name="source">What to add, of which a fraction is dropped.</param>
    /// <param name="destination">The register's number.</param>
    /// <returns>The register's number times two to that power.</returns>
    internal M68882Extended Scale(M68882Extended source, M68882Extended destination)
    {
        if (TryGetNaN(source, destination, out M68882Extended result)) { return result; }
        if (source.IsInfinity) { return OperandError(); }
        if (destination.IsInfinity) { return M68882Extended.Infinity(destination.IsNegative); }

        // The manual says that 2^14 or more always overflows or underflows (4-90), also where the exponent has room for
        // it. A zero stays one.
        M68882Wide power = M68882Wide.From(source);
        int count = power.IsZero || power.Exponent < 0
            ? 0
            : power.Exponent >= 14 ? 1 << 17 : (int)(power.Mantissa >> (MantissaBits - 1 - power.Exponent));

        return Round(M68882Wide.From(destination).Scale(power.IsNegative ? -count : count));
    }

    /// <summary>
    ///  Takes a remainder, FMOD and FREM.
    /// </summary>
    /// <param name="source">The source, which is the divisor.</param>
    /// <param name="destination">The register's number.</param>
    /// <param name="toNearest">
    ///  Whether the quotient is the nearest integer, as FREM's is, rather than the one toward zero.
    /// </param>
    /// <returns>The remainder.</returns>
    internal M68882Extended Remainder(M68882Extended source, M68882Extended destination, bool toNearest)
    {
        if (TryGetNaN(source, destination, out M68882Extended result)) { return result; }
        if (destination.IsInfinity || source.IsZero) { return OperandError(); }
        byte sign = source.IsNegative != destination.IsNegative ? (byte)0x80 : (byte)0;
        Quotient = sign;
        if (source.IsInfinity || destination.IsZero) { return Move(destination); }

        M68882Wide divisor = M68882Wide.From(source);
        M68882Wide dividend = M68882Wide.From(destination);
        ulong modulus = (ulong)(divisor.Mantissa >> 64);
        ulong rest = (ulong)(dividend.Mantissa >> 64);
        int distance = dividend.Exponent - divisor.Exponent;
        if (distance < -1) { return Round(dividend); }

        uint quotient = 0;
        bool isHalf = false;
        bool isMore;
        if (distance == -1)
        {
            // The dividend is from a quarter of the divisor to all of it.
            isMore = rest > modulus;
            isHalf = rest == modulus;
        }
        else
        {
            if (rest >= modulus)
            {
                rest -= modulus;
                quotient = 1;
            }

            while (distance > 0)
            {
                int count = Math.Min(distance, 64);
                UInt128 shifted = (UInt128)rest << count;
                (UInt128 part, UInt128 left) = UInt128.DivRem(shifted, modulus);
                quotient = (count < 32 ? quotient << count : 0) | (uint)part;
                rest = (ulong)left;
                distance -= count;
            }

            isHalf = (UInt128)rest << 1 == modulus;
            isMore = (UInt128)rest << 1 > modulus;
        }

        M68882Wide remainder = distance < 0
            ? dividend
            : M68882Wide.Normalize(dividend.IsNegative, divisor.Exponent, new UInt128(rest, 0));

        if (toNearest && (isMore || (isHalf && (quotient & 1) != 0)))
        {
            quotient++;
            remainder -= divisor with { IsNegative = dividend.IsNegative };
        }

        Quotient = (byte)(sign | (quotient & 0x7F));
        return remainder.IsZero ? M68882Extended.Zero(destination.IsNegative) : Round(remainder);
    }

    /// <summary>
    ///  Gets a number of the constant ROM, FMOVECR.
    /// </summary>
    /// <param name="offset">Its offset.</param>
    /// <returns>The number, or 0 for an offset that Motorola reserves.</returns>
    internal M68882Extended Constant(int offset) => Round(M68882Constants.FromRom(offset));
}
