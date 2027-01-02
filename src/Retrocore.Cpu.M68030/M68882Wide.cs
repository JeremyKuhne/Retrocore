// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68030;

/// <summary>
///  A number with a 128-bit mantissa and an exponent without limits, which floating-point operations work in before
///  they round.
/// </summary>
/// <param name="IsNegative">Whether it is negative.</param>
/// <param name="Exponent">The power of two of the mantissa's high bit.</param>
/// <param name="Mantissa">The mantissa with its high bit set, or 0 for zero.</param>
/// <remarks>
///  <para>
///   An operation chops its result and sets the mantissa's lowest bit where that lost something, as the chip's sticky
///   bit does. So the result of one operation on numbers from registers rounds as the exact one would, and a result
///   barely below or above a number stays on its side of it.
///  </para>
/// </remarks>
internal readonly record struct M68882Wide(bool IsNegative, int Exponent, UInt128 Mantissa)
{
    private const int Bits = 128;
    private const int ExponentLimit = 1 << 20;
    private static readonly UInt128 s_high = UInt128.One << (Bits - 1);

    /// <summary>
    ///  Gets one.
    /// </summary>
    internal static M68882Wide One => new(IsNegative: false, 0, s_high);

    /// <summary>
    ///  Gets whether this is zero.
    /// </summary>
    internal bool IsZero => Mantissa == UInt128.Zero;

    /// <summary>
    ///  Gets the number with the other sign.
    /// </summary>
    internal M68882Wide Negated => this with { IsNegative = !IsNegative };

    /// <summary>
    ///  Gets the number without its sign.
    /// </summary>
    internal M68882Wide Absolute => this with { IsNegative = false };

    /// <summary>
    ///  Gets a number from a mantissa whose high bit may be clear.
    /// </summary>
    /// <param name="isNegative">Whether it is negative.</param>
    /// <param name="exponent">The power of two of the mantissa's high bit.</param>
    /// <param name="mantissa">The mantissa.</param>
    /// <returns>The number.</returns>
    internal static M68882Wide Normalize(bool isNegative, int exponent, UInt128 mantissa)
    {
        if (mantissa == UInt128.Zero) { return new(isNegative, 0, mantissa); }
        int shift = (int)UInt128.LeadingZeroCount(mantissa);
        return new(isNegative, exponent - shift, mantissa << shift);
    }

    /// <summary>
    ///  Gets an integer.
    /// </summary>
    /// <param name="value">The integer.</param>
    /// <returns>It as a number.</returns>
    internal static M68882Wide From(long value) =>
        Normalize(value < 0, Bits - 1, value < 0 ? (UInt128)(-(Int128)value) : (UInt128)value);

    /// <summary>
    ///  Gets a register's number, which isn't an infinity or a NaN.
    /// </summary>
    /// <param name="value">The register's number.</param>
    /// <returns>The same number.</returns>
    internal static M68882Wide From(M68882Extended value) =>
        Normalize(value.IsNegative, value.Exponent - M68882Extended.Bias, new UInt128(value.Mantissa, 0));

    /// <summary>
    ///  Shifts a mantissa down, with its lowest bit set where a bit is lost.
    /// </summary>
    /// <param name="mantissa">The mantissa.</param>
    /// <param name="count">How many bits to shift, from 0 up.</param>
    /// <returns>The mantissa.</returns>
    internal static UInt128 ShiftDown(UInt128 mantissa, int count)
    {
        if (count == 0) { return mantissa; }
        if (count >= Bits) { return mantissa == UInt128.Zero ? UInt128.Zero : UInt128.One; }
        UInt128 lost = mantissa << (Bits - count);
        return (mantissa >> count) | (lost == UInt128.Zero ? UInt128.Zero : UInt128.One);
    }

    /// <summary>
    ///  Multiplies by a power of two.
    /// </summary>
    /// <param name="power">The power, which is cut to one that is far out of every format's range.</param>
    /// <returns>The product.</returns>
    internal M68882Wide Scale(int power) =>
        IsZero ? this : this with { Exponent = Exponent + Math.Clamp(power, -ExponentLimit, ExponentLimit) };

    /// <summary>
    ///  Adds two numbers.
    /// </summary>
    /// <param name="left">One number.</param>
    /// <param name="right">The other one.</param>
    /// <returns>Their sum.</returns>
    public static M68882Wide operator +(M68882Wide left, M68882Wide right)
    {
        if (left.IsZero) { return right; }
        if (right.IsZero) { return left; }
        if (left.Exponent < right.Exponent
            || (left.Exponent == right.Exponent && left.Mantissa < right.Mantissa))
        {
            (left, right) = (right, left);
        }

        int distance = left.Exponent - right.Exponent;
        if (left.IsNegative == right.IsNegative)
        {
            UInt128 smaller = ShiftDown(right.Mantissa, distance);
            UInt128 sum = left.Mantissa + smaller;
            return sum >= left.Mantissa
                ? new(left.IsNegative, left.Exponent, sum)
                : new(left.IsNegative, left.Exponent + 1, ShiftDown(sum, 1) | s_high);
        }

        // A bit below the lowest one is kept for a number that loses its high bit.
        UInt128 lost = distance is 0 ? UInt128.Zero : distance > Bits ? UInt128.One : right.Mantissa << (Bits - distance);
        UInt128 difference = left.Mantissa - (distance >= Bits ? UInt128.Zero : right.Mantissa >> distance);
        if (lost == UInt128.Zero) { return Normalize(left.IsNegative, left.Exponent, difference); }

        UInt128 below = UInt128.Zero - lost;
        difference--;
        int shift = (int)UInt128.LeadingZeroCount(difference);
        Debug.Assert(shift < 2 || distance == 1, "Only numbers of nearly the same size cancel.");
        UInt128 mantissa = shift == 0 ? difference : (difference << shift) | (below >> (Bits - shift));
        bool isInexact = shift == 0 ? below != UInt128.Zero : below << shift != UInt128.Zero;
        return new(left.IsNegative, left.Exponent - shift, isInexact ? mantissa | UInt128.One : mantissa);
    }

    /// <summary>
    ///  Subtracts two numbers.
    /// </summary>
    /// <param name="left">The number to subtract from.</param>
    /// <param name="right">The number to subtract.</param>
    /// <returns>Their difference.</returns>
    public static M68882Wide operator -(M68882Wide left, M68882Wide right) => left + right.Negated;

    /// <summary>
    ///  Multiplies two numbers.
    /// </summary>
    /// <param name="left">One number.</param>
    /// <param name="right">The other one.</param>
    /// <returns>Their product.</returns>
    public static M68882Wide operator *(M68882Wide left, M68882Wide right)
    {
        bool isNegative = left.IsNegative != right.IsNegative;
        if (left.IsZero || right.IsZero) { return new(isNegative, 0, UInt128.Zero); }
        UInt128 high = Multiply(left.Mantissa, right.Mantissa, out UInt128 low);
        int exponent = left.Exponent + right.Exponent + 1;
        if (high < s_high)
        {
            high = (high << 1) | (low >> (Bits - 1));
            low <<= 1;
            exponent--;
        }

        return new(isNegative, exponent, low == UInt128.Zero ? high : high | UInt128.One);
    }

    /// <summary>
    ///  Divides two numbers, of which the second isn't zero.
    /// </summary>
    /// <param name="left">The dividend.</param>
    /// <param name="right">The divisor.</param>
    /// <returns>Their quotient.</returns>
    public static M68882Wide operator /(M68882Wide left, M68882Wide right)
    {
        bool isNegative = left.IsNegative != right.IsNegative;
        if (left.IsZero) { return new(isNegative, 0, UInt128.Zero); }

        // The dividend is made less than the divisor, and the quotient, a fraction of 128 bits, is then at least half.
        UInt128 remainder = left.Mantissa;
        int exponent = left.Exponent - right.Exponent;
        ulong high;
        ulong low;
        if (remainder >= right.Mantissa)
        {
            remainder -= right.Mantissa;
            high = DivideDigit(ref remainder, right.Mantissa);
            low = DivideDigit(ref remainder, right.Mantissa);
            UInt128 mantissa = ShiftDown(new UInt128(high, low), 1) | s_high;
            return new(isNegative, exponent, remainder == UInt128.Zero ? mantissa : mantissa | UInt128.One);
        }

        high = DivideDigit(ref remainder, right.Mantissa);
        low = DivideDigit(ref remainder, right.Mantissa);
        M68882Wide quotient = Normalize(isNegative, exponent - 1, new UInt128(high, low));
        return remainder == UInt128.Zero ? quotient : quotient with { Mantissa = quotient.Mantissa | UInt128.One };
    }

    /// <summary>
    ///  Gets the square root of a number that isn't negative.
    /// </summary>
    /// <returns>The root, in error by no more than a few of the lowest bits.</returns>
    internal M68882Wide SquareRoot()
    {
        if (IsZero) { return this; }

        // A root of 64 bits, which one step of Newton's makes one of 127.
        int odd = Exponent & 1;
        ulong root = SquareRoot(Mantissa >> (1 - odd), out _);
        M68882Wide estimate = new(IsNegative: false, (Exponent - odd) / 2, new UInt128(root, 0));
        return (estimate + (this / estimate)).Scale(-1);
    }

    /// <summary>
    ///  Gets the integer square root of a number of 127 or 128 bits.
    /// </summary>
    /// <param name="value">The number.</param>
    /// <param name="remainder">What the root's square leaves of it.</param>
    /// <returns>The root, which has 64 bits.</returns>
    internal static ulong SquareRoot(UInt128 value, out UInt128 remainder)
    {
        // The host's root is right to about 52 bits wherever it runs, and the loops make it exact.
        double estimate = Math.Sqrt((double)value);
        ulong root = estimate >= ulong.MaxValue ? ulong.MaxValue : (ulong)estimate;
        UInt128 better = ((value / root) + root) >> 1;
        root = better > ulong.MaxValue ? ulong.MaxValue : (ulong)better;
        while (Math.BigMul(root, root) > value) { root--; }
        remainder = value - Math.BigMul(root, root);
        while (remainder > (UInt128)root << 1 && root != ulong.MaxValue)
        {
            remainder -= ((UInt128)root << 1) + UInt128.One;
            root++;
        }

        return root;
    }

    /// <summary>
    ///  Multiplies two fractions of 128 bits.
    /// </summary>
    /// <param name="left">One fraction.</param>
    /// <param name="right">The other one.</param>
    /// <returns>Their product, chopped.</returns>
    internal static UInt128 MultiplyFractions(UInt128 left, UInt128 right) => Multiply(left, right, out _);

    /// <summary>
    ///  Gets this number, which is less than 1 and not negative, as a fraction of 128 bits.
    /// </summary>
    /// <returns>The fraction, chopped.</returns>
    internal UInt128 ToFraction()
    {
        Debug.Assert(!IsNegative && (IsZero || Exponent < 0), "A fraction is from 0 to 1.");
        return Exponent < -Bits ? UInt128.Zero : Mantissa >> (-1 - Exponent);
    }

    /// <summary>
    ///  Gets a number from a fraction of 128 bits.
    /// </summary>
    /// <param name="fraction">The fraction.</param>
    /// <returns>The number.</returns>
    internal static M68882Wide FromFraction(UInt128 fraction) => Normalize(isNegative: false, -1, fraction);

    private static UInt128 Multiply(UInt128 left, UInt128 right, out UInt128 low)
    {
        ulong leftHigh = (ulong)(left >> 64);
        ulong leftLow = (ulong)left;
        ulong rightHigh = (ulong)(right >> 64);
        ulong rightLow = (ulong)right;
        UInt128 lowest = Math.BigMul(leftLow, rightLow);
        UInt128 middle = Math.BigMul(leftHigh, rightLow) + (lowest >> 64);
        UInt128 other = Math.BigMul(leftLow, rightHigh) + (ulong)middle;
        low = (other << 64) | (ulong)lowest;
        return Math.BigMul(leftHigh, rightHigh) + (middle >> 64) + (other >> 64);
    }

    // Takes 64 bits of a quotient whose dividend is less than its divisor, and leaves the remainder.
    private static ulong DivideDigit(ref UInt128 remainder, UInt128 divisor)
    {
        ulong divisorHigh = (ulong)(divisor >> 64);
        ulong divisorLow = (ulong)divisor;

        // Without the divisor's low half the digit can be up to two too large.
        UInt128 estimate = remainder / divisorHigh;
        ulong digit = estimate > ulong.MaxValue ? ulong.MaxValue : (ulong)estimate;
        UInt128 left = remainder - Math.BigMul(digit, divisorHigh);
        UInt128 product = Math.BigMul(digit, divisorLow);
        while (left <= ulong.MaxValue && left << 64 < product)
        {
            digit--;
            product -= divisorLow;
            left += divisorHigh;
        }

        remainder = (left << 64) - product;
        return digit;
    }
}
