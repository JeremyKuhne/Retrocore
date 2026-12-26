// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Globalization;

namespace Retrocore.Basic;

/// <summary>
///  A real number as Locomotive BASIC keeps it, and the arithmetic of the Amstrad CPC's firmware on it, to the last bit.
/// </summary>
/// <remarks>
///  <para>
///   A real is five bytes: four of mantissa, lowest first, whose first bit is always 1, so that its place has the sign,
///   and an exponent, 128 more than the power of 2, or 0 for the number 0
///   (<i>The Anatomy of the CPC's</i>, chapter 3.2). The other type of number, an integer, is 16 bits in two's
///   complement.
///  </para>
///  <para>
///   How the results are rounded, and which digits are shown, is the firmware's: the routines that its jump block has
///   from <c>$BD5E</c> in the 6128, and from <c>$BD3D</c> in the 464, whose arithmetic is the same.
///  </para>
/// </remarks>
/// <param name="Mantissa">The mantissa, with the sign in place of its first bit.</param>
/// <param name="Exponent">The exponent.</param>
internal readonly record struct LocomotiveNumber(uint Mantissa, byte Exponent)
{
    /// <summary>
    ///  The bytes of a real.
    /// </summary>
    internal const int Size = 5;

    private const int ExponentBias = 128;
    private const uint TopBit = 0x80000000;
    private const string TooBig = "Overflow";

    // The powers of 10 that a number is scaled by, from the first.
    private const int TableSize = 13;

    // How many digits a line's number can have; the rest are only counted.
    private const int MaximumDigits = 12;

    // The first is how large a number is made before its digits are taken, and the second how large it can be. The first
    // isn't 100 million, as it should be, but a 32nd of it, so that some numbers show 7 or 8 digits and not 9.
    private static readonly LocomotiveNumber s_least = new(0x3EBC1FF0, 0x96);
    private static readonly LocomotiveNumber s_most = new(0x6E6B27FE, 0x9E);

    private static readonly LocomotiveNumber[] s_powers = Powers();

    /// <summary>
    ///  Gets the value.
    /// </summary>
    internal double Value
    {
        get
        {
            if (Exponent == 0) { return 0; }
            double magnitude = Math.ScaleB(Bits, Exponent - ExponentBias - 32);
            return IsNegative ? -magnitude : magnitude;
        }
    }

    private bool IsNegative => (Mantissa & TopBit) != 0;

    private uint Bits => Mantissa | TopBit;

    /// <summary>
    ///  Reads a real.
    /// </summary>
    /// <param name="bytes">Its five bytes.</param>
    /// <returns>The number.</returns>
    internal static LocomotiveNumber Read(ReadOnlySpan<byte> bytes) =>
        new(BinaryPrimitives.ReadUInt32LittleEndian(bytes), bytes[4]);

    /// <summary>
    ///  Gets the number's five bytes.
    /// </summary>
    /// <returns>The bytes.</returns>
    internal byte[] ToBytes() =>
        [(byte)Mantissa, (byte)(Mantissa >> 8), (byte)(Mantissa >> 16), (byte)(Mantissa >> 24), Exponent];

    /// <summary>
    ///  Makes a real of a whole number.
    /// </summary>
    /// <param name="value">The number, of at most 40 bits.</param>
    /// <returns>The real.</returns>
    internal static LocomotiveNumber FromInteger(long value) =>
        Normalize((ulong)Math.Abs(value), ExponentBias + 40, value < 0);

    /// <summary>
    ///  Makes the real nearest to a value.
    /// </summary>
    /// <param name="value">The value.</param>
    /// <returns>The real.</returns>
    /// <exception cref="OverflowException">The value is too large.</exception>
    internal static LocomotiveNumber FromDouble(double value)
    {
        if (value == 0) { return default; }
        if (!double.IsFinite(value)) { throw new OverflowException(TooBig); }
        int exponent = Math.ILogB(value) + 1;
        ulong bits = (ulong)Math.ScaleB(Math.Abs(value), 40 - exponent);
        exponent += ExponentBias;
        return exponent switch
        {
            > 0xFF => throw new OverflowException(TooBig),
            <= 0 => default,
            _ => Round(bits, exponent, value < 0)
        };
    }

    /// <summary>
    ///  Adds two numbers.
    /// </summary>
    /// <param name="left">The first.</param>
    /// <param name="right">The second.</param>
    /// <returns>The sum.</returns>
    /// <exception cref="OverflowException">It is too large.</exception>
    public static LocomotiveNumber operator +(LocomotiveNumber left, LocomotiveNumber right)
    {
        if (left.Exponent < right.Exponent) { (left, right) = (right, left); }
        int shift = left.Exponent - right.Exponent;
        if (right.Exponent == 0 || shift > 32) { return left; }

        // The smaller one has eight more bits after the shift, and the rest are lost.
        ulong larger = (ulong)left.Bits << 8;
        ulong smaller = ((ulong)right.Bits << 8) >> shift;
        int exponent = left.Exponent;
        bool negative = left.IsNegative;
        if (negative == right.IsNegative)
        {
            ulong sum = larger + smaller;
            if (sum >> 40 == 0) { return Round(sum, exponent, negative); }
            return exponent == 0xFF ? throw new OverflowException(TooBig) : Round(sum >> 1, exponent + 1, negative);
        }

        return larger >= smaller
            ? Normalize(larger - smaller, exponent, negative)
            : Normalize(smaller - larger, exponent, !negative);
    }

    /// <summary>
    ///  Changes a number's sign.
    /// </summary>
    /// <param name="value">The number.</param>
    /// <returns>The other.</returns>
    public static LocomotiveNumber operator -(LocomotiveNumber value) =>
        value.Exponent == 0 ? value : value with { Mantissa = value.Mantissa ^ TopBit };

    /// <summary>
    ///  Subtracts two numbers.
    /// </summary>
    /// <param name="left">The first.</param>
    /// <param name="right">What is taken from it.</param>
    /// <returns>The difference.</returns>
    /// <exception cref="OverflowException">It is too large.</exception>
    public static LocomotiveNumber operator -(LocomotiveNumber left, LocomotiveNumber right) => left + -right;

    /// <summary>
    ///  Multiplies two numbers.
    /// </summary>
    /// <param name="left">The first.</param>
    /// <param name="right">The second.</param>
    /// <returns>The product.</returns>
    /// <exception cref="OverflowException">It is too large.</exception>
    public static LocomotiveNumber operator *(LocomotiveNumber left, LocomotiveNumber right)
    {
        if (left.Exponent == 0 || right.Exponent == 0) { return default; }
        int exponent = left.Exponent + right.Exponent - ExponentBias;
        ulong bits = ((ulong)left.Bits * right.Bits) >> 24;
        if (bits >> 39 == 0)
        {
            bits <<= 1;
            exponent--;
        }

        return exponent switch
        {
            > 0xFF => throw new OverflowException(TooBig),
            <= 0 => default,
            _ => Round(bits, exponent, left.IsNegative != right.IsNegative)
        };
    }

    /// <summary>
    ///  Divides two numbers.
    /// </summary>
    /// <param name="left">The first.</param>
    /// <param name="right">What it is divided by.</param>
    /// <returns>The quotient.</returns>
    /// <exception cref="DivideByZeroException">The divisor is 0.</exception>
    /// <exception cref="OverflowException">It is too large.</exception>
    public static LocomotiveNumber operator /(LocomotiveNumber left, LocomotiveNumber right)
    {
        if (right.Exponent == 0) { throw new DivideByZeroException("Division by zero"); }
        if (left.Exponent == 0) { return default; }
        int exponent = left.Exponent - right.Exponent + ExponentBias + 1;
        ulong bits = (ulong)(((UInt128)left.Bits << 39) / right.Bits);
        if (left.Bits < right.Bits)
        {
            bits = (ulong)(((UInt128)left.Bits << 40) / right.Bits);
            exponent--;
        }

        return exponent switch
        {
            > 0xFF => throw new OverflowException(TooBig),
            <= 0 => default,
            _ => Round(bits, exponent, left.IsNegative != right.IsNegative)
        };
    }

    /// <summary>
    ///  Multiplies a number by a power of 10, 13 at a time and then the rest.
    /// </summary>
    /// <param name="power">The power, from -128 to 127.</param>
    /// <returns>The product.</returns>
    /// <exception cref="OverflowException">It is too large.</exception>
    internal LocomotiveNumber ScaleByTen(int power)
    {
        LocomotiveNumber result = this;
        for (int left = Math.Abs(power); left > 0; left -= TableSize)
        {
            LocomotiveNumber scale = s_powers[Math.Min(left, TableSize)];
            result = power < 0 ? result / scale : result * scale;
        }

        return result;
    }

    /// <summary>
    ///  Reads a number that starts with a digit or a point, as BASIC does from a line: spaces can be anywhere but in the
    ///  digits of an exponent.
    /// </summary>
    /// <param name="text">The text units.</param>
    /// <param name="at">Where the number starts; on return, what follows it.</param>
    /// <param name="integer">Whether it is an integer: it has no point or exponent, and is at most 32767.</param>
    /// <returns>The number, or <see langword="null"/> for a point without a digit, which isn't one.</returns>
    /// <exception cref="OverflowException">It is too large.</exception>
    internal static LocomotiveNumber? Parse(ReadOnlySpan<int> text, ref int at, out bool integer)
    {
        integer = true;
        if (text[at] == '.' && !IsDigit(text, SkipSpaces(text, at + 1)))
        {
            at++;
            return null;
        }

        long value = 0;
        int digits = 0;
        int places = 0;
        ReadDigits(text, ref at, ref value, ref digits);
        int next = SkipSpaces(text, at);
        if (next < text.Length && text[next] == '.')
        {
            integer = false;
            at = next + 1;
            places = ReadDigits(text, ref at, ref value, ref digits);
            next = SkipSpaces(text, at);
        }

        int power = 0;
        if (next < text.Length && text[next] is 'E' or 'e')
        {
            int start = SkipSpaces(text, next + 1);
            bool negative = start < text.Length && text[start] == '-';
            if (start < text.Length && text[start] is '-' or '+') { start = SkipSpaces(text, start + 1); }
            if (IsDigit(text, start))
            {
                integer = false;
                for (at = start; IsDigit(text, at); at++) { power = Math.Min((power * 10) + text[at] - '0', 1000); }
                if (power >= 100) { power = 127; }
                if (negative) { power = -power; }
            }
        }

        integer = integer && value <= short.MaxValue && digits <= MaximumDigits;
        power = Math.Clamp(power + Math.Max(digits - MaximumDigits, 0) - places, -127, 127);
        return FromInteger(value).ScaleByTen(power);
    }

    /// <summary>
    ///  Skips the characters that BASIC takes for spaces.
    /// </summary>
    /// <param name="text">The text units.</param>
    /// <param name="at">Where they could start.</param>
    /// <returns>The first that isn't one.</returns>
    internal static int SkipSpaces(ReadOnlySpan<int> text, int at)
    {
        while (at < text.Length && text[at] is ' ' or '\t' or '\n') { at++; }
        return at;
    }

    /// <summary>
    ///  Writes a number as PRINT and LIST do, with up to 9 digits.
    /// </summary>
    /// <returns>The text, without the space that PRINT puts before one that isn't negative.</returns>
    public override string ToString()
    {
        if (Exponent == 0) { return "0"; }
        LocomotiveNumber number = this with { Mantissa = Mantissa & ~TopBit };

        // About how many digits are before the point, less 9: the power of 2 times 77/256.
        int power = (((Exponent - ExponentBias) * 77) >> 8) - 9;
        number = number.ScaleByTen(-power);
        while (number.Value < s_least.Value)
        {
            number *= s_powers[1];
            power--;
        }

        while (number.Value >= s_most.Value)
        {
            number /= s_powers[1];
            power++;
        }

        string digits = number.Rounded().ToString(CultureInfo.InvariantCulture);
        return (IsNegative ? "-" : "") + WithPoint(digits, power);
    }

    /// <summary>
    ///  Gets the size of the number, rounded to a whole one.
    /// </summary>
    /// <returns>The whole number, without the sign.</returns>
    internal long Rounded() => (long)Math.Floor(Math.Abs(Value) + 0.5);

    // Digits times a power of 10, with a point where there is one, or with an exponent when there would be too many zeros.
    private static string WithPoint(string digits, int power)
    {
        if (power == 0) { return digits; }
        string kept = digits.TrimEnd('0');
        if (power < 0)
        {
            // The zeros go only as far as the point.
            int zeros = Math.Min(digits.Length - kept.Length, -power);
            kept = digits[..^zeros];
            power += zeros;
            if (power == 0) { return kept; }

            // The zeros count here though they are gone.
            if (digits.Length + power >= 0)
            {
                int whole = kept.Length + power;
                return whole > 0 ? $"{kept[..whole]}.{kept[whole..]}" : $"0.{new string('0', -whole)}{kept}";
            }
        }
        else
        {
            power += digits.Length - kept.Length;
        }

        int exponent = kept.Length + power - 1;
        string shown = kept.Length == 1 ? kept : $"{kept[0]}.{kept[1..]}";
        return string.Create(
            CultureInfo.InvariantCulture,
            $"{shown}E{(exponent < 0 ? '-' : '+')}{Math.Abs(exponent):D2}");
    }

    // Reads digits, and gives how many there were. The zeros at a number's start don't count as its digits.
    private static int ReadDigits(ReadOnlySpan<int> text, ref int at, ref long value, ref int digits)
    {
        int count = 0;
        for (int next = SkipSpaces(text, at); IsDigit(text, next); next = SkipSpaces(text, at))
        {
            int digit = text[next] - '0';
            at = next + 1;
            count++;
            if (digits == 0 && digit == 0) { continue; }
            if (digits++ < MaximumDigits) { value = (value * 10) + digit; }
        }

        return count;
    }

    private static bool IsDigit(ReadOnlySpan<int> text, int at) => at < text.Length && text[at] is >= '0' and <= '9';

    // Makes a number of 40 bits of mantissa whose first can be 0.
    private static LocomotiveNumber Normalize(ulong bits, int exponent, bool negative)
    {
        if (bits == 0) { return default; }
        while (bits >> 39 == 0)
        {
            bits <<= 1;
            if (--exponent == 0) { return default; }
        }

        return Round(bits, exponent, negative);
    }

    // Makes a number of 40 bits of mantissa, whose last eight round the rest.
    private static LocomotiveNumber Round(ulong bits, int exponent, bool negative)
    {
        ulong mantissa = (bits + 0x80) >> 8;
        if (mantissa >> 32 != 0)
        {
            mantissa >>= 1;
            if (++exponent > 0xFF) { throw new OverflowException(TooBig); }
        }

        return new(negative ? (uint)mantissa : (uint)mantissa & ~TopBit, (byte)exponent);
    }

    private static LocomotiveNumber[] Powers()
    {
        LocomotiveNumber[] powers = new LocomotiveNumber[TableSize + 1];
        long power = 1;
        for (int index = 0; index < powers.Length; index++)
        {
            powers[index] = FromDouble(power);
            power *= 10;
        }

        return powers;
    }
}
