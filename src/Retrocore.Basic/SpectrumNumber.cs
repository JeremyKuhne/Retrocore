// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Numerics;
using System.Text;

namespace Retrocore.Basic;

/// <summary>
///  A number as Spectrum BASIC keeps it, and the ROM's arithmetic on it, to the last bit.
/// </summary>
/// <remarks>
///  <para>
///   A number is five bytes. A whole number from -65535 to 65535 is 0, its sign (0 or <c>$FF</c>), its value in two's
///   complement, low byte first, and 0. Any other is an exponent, 128 more than the power of 2, and four bytes of
///   mantissa, highest first, whose first bit is always 1, so that its place has the sign.
///  </para>
///  <para>
///   The same value can have either form: <c>65535</c> is whole, and <c>6.5535E4</c> is not. A program's numbers have
///   the form that the ROM's arithmetic gave them as the line was typed, so <see cref="Parse"/> works them out as the
///   ROM does. The routines named here are in <c>Arithmetic.asm</c>, <c>Numbers.asm</c> and <c>PrintNumber.asm</c>.
///  </para>
/// </remarks>
internal readonly record struct SpectrumNumber
{
    /// <summary>
    ///  The bytes of a number.
    /// </summary>
    internal const int Size = 5;

    private const int ExponentBias = 128;
    private const uint TopBit = 0x80000000;
    private const int MaximumWhole = 0xFFFF;
    private const string TooBig = "6 Number too big";

    // The digits that PRINT shows.
    private const int PrintedDigits = 8;

    // The exponent, or 0 for a whole number, whose value is _whole; and the mantissa with its first bit set.
    private readonly byte _exponent;
    private readonly uint _mantissa;
    private readonly bool _negative;
    private readonly int _whole;

    private SpectrumNumber(byte exponent, uint mantissa, bool negative) =>
        (_exponent, _mantissa, _negative) = (exponent, mantissa, negative);

    /// <summary>
    ///  Creates a whole number.
    /// </summary>
    /// <param name="whole">The number, from -65535 to 65535.</param>
    internal SpectrumNumber(int whole) => _whole = whole;

    /// <summary>
    ///  Gets the value.
    /// </summary>
    internal double Value
    {
        get
        {
            if (_exponent == 0) { return _whole; }
            double magnitude = Math.ScaleB(_mantissa, _exponent - ExponentBias - 32);
            return _negative ? -magnitude : magnitude;
        }
    }

    // Whether the number is 0. The arithmetic gives 0 only as a whole number.
    private bool IsZero => _exponent == 0 && _whole == 0;

    /// <summary>
    ///  Reads a number.
    /// </summary>
    /// <param name="bytes">Its five bytes.</param>
    /// <returns>The number.</returns>
    internal static SpectrumNumber Read(ReadOnlySpan<byte> bytes)
    {
        if (bytes[0] == 0) { return new((bytes[2] | (bytes[3] << 8)) - (bytes[1] == 0 ? 0 : 0x10000)); }
        uint mantissa = ((uint)bytes[1] << 24) | ((uint)bytes[2] << 16) | ((uint)bytes[3] << 8) | bytes[4];
        return new(bytes[0], mantissa | TopBit, (bytes[1] & 0x80) != 0);
    }

    /// <summary>
    ///  Gets the number's five bytes.
    /// </summary>
    /// <returns>The bytes.</returns>
    internal byte[] ToBytes()
    {
        if (_exponent == 0) { return [0, _whole < 0 ? (byte)0xFF : (byte)0, (byte)_whole, (byte)(_whole >> 8), 0]; }
        uint mantissa = _negative ? _mantissa : _mantissa & ~TopBit;
        return [_exponent, (byte)(mantissa >> 24), (byte)(mantissa >> 16), (byte)(mantissa >> 8), (byte)mantissa];
    }

    /// <summary>
    ///  Makes the number nearest to a value, whole if it can be.
    /// </summary>
    /// <param name="value">The value.</param>
    /// <returns>The number.</returns>
    /// <exception cref="OverflowException">The value is too large.</exception>
    internal static SpectrumNumber FromDouble(double value)
    {
        if (Math.Abs(value) <= MaximumWhole && Math.Truncate(value) == value) { return new((int)value); }
        if (!double.IsFinite(value)) { throw new OverflowException(TooBig); }
        double magnitude = Math.Abs(value);
        int exponent = Math.ILogB(magnitude) + 1;
        double scaled = Math.Round(Math.ScaleB(magnitude, 32 - exponent), MidpointRounding.AwayFromZero);
        if (scaled >= 4294967296.0)
        {
            scaled /= 2;
            exponent++;
        }

        exponent += ExponentBias;
        if (exponent > 0xFF) { throw new OverflowException(TooBig); }
        return exponent <= 0 ? default : new((byte)exponent, (uint)scaled, value < 0);
    }

    /// <summary>
    ///  Adds two numbers, as <c>Add</c> does.
    /// </summary>
    /// <param name="left">The first.</param>
    /// <param name="right">The second.</param>
    /// <returns>The sum.</returns>
    /// <exception cref="OverflowException">It is too large.</exception>
    public static SpectrumNumber operator +(SpectrumNumber left, SpectrumNumber right)
    {
        if (left._exponent == 0 && right._exponent == 0)
        {
            int sum = left._whole + right._whole;
            if (sum is >= -MaximumWhole - 1 and <= MaximumWhole) { return new(sum); }
        }

        left = left.Full();
        right = right.Full();
        if (left._exponent > right._exponent) { (left, right) = (right, left); }

        // The one with the smaller exponent is shifted to the other's, and rounded up if the last bit out is 1.
        int exponent = right._exponent;
        long total = right.Signed() + Shift(left.Signed(), exponent - left._exponent);
        if (total is >= 1L << 32 or < -(1L << 32))
        {
            total = Shift(total, 1);
            exponent++;
        }

        bool negative = total < 0;
        ulong magnitude = (ulong)Math.Abs(total);
        if (magnitude == 1UL << 32)
        {
            magnitude >>= 1;
            exponent++;
        }

        return exponent > 0xFF ? throw new OverflowException(TooBig) : Normalize(exponent, (uint)magnitude, 0, negative);
    }

    /// <summary>
    ///  Changes a number's sign.
    /// </summary>
    /// <param name="value">The number.</param>
    /// <returns>The other.</returns>
    public static SpectrumNumber operator -(SpectrumNumber value) =>
        value._exponent == 0 ? new(-value._whole) : new(value._exponent, value._mantissa, !value._negative);

    /// <summary>
    ///  Subtracts two numbers, as <c>Subtract</c> does.
    /// </summary>
    /// <param name="left">The first.</param>
    /// <param name="right">What is taken from it.</param>
    /// <returns>The difference.</returns>
    /// <exception cref="OverflowException">It is too large.</exception>
    public static SpectrumNumber operator -(SpectrumNumber left, SpectrumNumber right) => left + -right;

    /// <summary>
    ///  Multiplies two numbers, as <c>Multiply</c> does.
    /// </summary>
    /// <param name="left">The first.</param>
    /// <param name="right">The second.</param>
    /// <returns>The product.</returns>
    /// <exception cref="OverflowException">It is too large.</exception>
    public static SpectrumNumber operator *(SpectrumNumber left, SpectrumNumber right)
    {
        if (left._exponent == 0 && right._exponent == 0)
        {
            long product = (long)left._whole * right._whole;
            if (Math.Abs(product) <= MaximumWhole) { return new((int)product); }
        }

        left = left.Full();
        right = right.Full();
        if (left.IsZero || right.IsZero) { return default; }
        ulong bits = (ulong)left._mantissa * right._mantissa;
        int exponent = left._exponent + right._exponent - ExponentBias;
        return Finish(exponent, (uint)(bits >> 32), (byte)(bits >> 24), left._negative != right._negative);
    }

    /// <summary>
    ///  Divides two numbers, as <c>Divide</c> does: the 34th bit of the quotient is always 0, so that it isn't always
    ///  rounded up when it should be.
    /// </summary>
    /// <param name="left">The first.</param>
    /// <param name="right">What it is divided by.</param>
    /// <returns>The quotient.</returns>
    /// <exception cref="OverflowException">It is too large, or the divisor is 0.</exception>
    public static SpectrumNumber operator /(SpectrumNumber left, SpectrumNumber right)
    {
        if (right.IsZero) { throw new OverflowException(TooBig); }
        if (left.IsZero) { return default; }
        left = left.Full();
        right = right.Full();
        ulong quotient = (ulong)(((UInt128)left._mantissa << 32) / right._mantissa);
        int exponent = left._exponent - right._exponent + ExponentBias + 1;
        return Finish(exponent, (uint)(quotient >> 1), (byte)((quotient & 1) << 7), left._negative != right._negative);
    }

    /// <summary>
    ///  Gets the largest whole number that isn't more than this one, as INT does.
    /// </summary>
    /// <returns>The number.</returns>
    internal SpectrumNumber Floor()
    {
        if (_exponent == 0) { return this; }
        double floor = Math.Floor(Value);
        return Math.Abs(floor) <= MaximumWhole ? new((int)floor) : FromDouble(floor);
    }

    /// <summary>
    ///  Multiplies a number by a power of 10, as <c>ScaleByTen</c> does.
    /// </summary>
    /// <param name="power">The power, from -127 to 127.</param>
    /// <returns>The product.</returns>
    /// <exception cref="OverflowException">It is too large.</exception>
    internal SpectrumNumber ScaleByTen(int power)
    {
        SpectrumNumber result = this;
        SpectrumNumber ten = new(10);
        int bits = Math.Abs(power);
        while (true)
        {
            bool set = (bits & 1) != 0;
            bits >>= 1;
            if (set) { result = power < 0 ? result / ten : result * ten; }
            if (bits == 0) { return result; }
            ten *= ten;
        }
    }

    /// <summary>
    ///  Reads a number as the ROM reads it from a line, as <c>ReadNumber</c> does.
    /// </summary>
    /// <param name="text">
    ///  The number, without spaces: digits, a point, and an <c>E</c> with a sign and digits; or for <c>BIN</c>, 0s and 1s.
    /// </param>
    /// <param name="binary">Whether it follows <c>BIN</c>.</param>
    /// <returns>The number.</returns>
    /// <exception cref="FormatException">It isn't a number.</exception>
    /// <exception cref="OverflowException">It is too large.</exception>
    internal static SpectrumNumber Parse(ReadOnlySpan<char> text, bool binary = false)
    {
        if (binary)
        {
            int bits = 0;
            foreach (char digit in text)
            {
                bits = (bits * 2) + (digit - '0');
                if (bits > MaximumWhole) { throw new OverflowException(TooBig); }
            }

            return new(bits);
        }

        int at = 0;
        SpectrumNumber ten = new(10);
        SpectrumNumber value = Digits(text, ref at);
        if (at < text.Length && text[at] == '.')
        {
            at++;
            if (at == 1 && !(text.Length > 1 && char.IsAsciiDigit(text[1])))
            {
                throw new FormatException("C Nonsense in BASIC: a point needs a digit.");
            }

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
            int start = at;
            double power = Digits(text, ref at).Value;
            if (at == start)
            {
                throw new FormatException("C Nonsense in BASIC: an E in a number needs digits after it.");
            }

            if (power > 127) { throw new OverflowException(TooBig); }
            value = value.ScaleByTen(negative ? -(int)power : (int)power);
        }

        return at == text.Length && at > 0 ? value : throw new FormatException("C Nonsense in BASIC: it isn't a number.");
    }

    /// <summary>
    ///  Writes a number as PRINT does, as <c>PrintNumber</c> does: with up to 8 digits.
    /// </summary>
    /// <returns>The text.</returns>
    public override string ToString()
    {
        if (IsZero) { return "0"; }
        StringBuilder text = new();
        SpectrumNumber number = this;
        if (Value < 0)
        {
            text.Append('-');
            number = -this;
        }

        List<int> digits = PrintDigits(number, out int point);
        if (point is >= -4 and < 9)
        {
            if (point == 0) { text.Append('0'); }
            AppendDigits(text, digits, point);
        }
        else
        {
            AppendDigits(text, digits, 1);
            text.Append(CultureInfo.InvariantCulture, $"E{(point > 0 ? "+" : "-")}{Math.Abs(point - 1)}");
        }

        return text.ToString();
    }

    // The digits that are printed of a number above 0, without the zeros at their end, and where its point is: how many
    // are before it, or as a negative number the zeros after it.
    private static List<int> PrintDigits(SpectrumNumber number, out int point)
    {
        point = 0;
        List<int> digits = [];
        SpectrumNumber whole = number.Floor();
        SpectrumNumber fraction = number - whole;
        while (whole._exponent >= ExponentBias + 28)
        {
            // It is divided to about 8 digits.
            int power = PowerOfTen(whole._exponent - ExponentBias) - 7;
            point += power;
            number = whole.ScaleByTen(-power);
            whole = number.Floor();
            fraction = number - whole;
        }

        bool carry;
        if (whole.IsZero)
        {
            // It is multiplied to start with its first digit.
            int power = PowerOfTen(fraction._exponent - 0x7E);
            point -= power;
            number = fraction.ScaleByTen(power);
            whole = number.Floor();
            fraction = number - whole;
            int first = (int)whole.Value;
            digits.Add(first);
            if (first == 0) { digits.Clear(); }
            else { point++; }
        }
        else
        {
            foreach (char digit in ((long)whole.Value).ToString(CultureInfo.InvariantCulture))
            {
                digits.Add(digit - '0');
            }

            point += digits.Count;
        }

        if (digits.Count > PrintedDigits)
        {
            carry = digits[PrintedDigits] > 4;
            digits.RemoveRange(PrintedDigits, digits.Count - PrintedDigits);
        }
        else
        {
            // What goes over as the fraction, 32 bits, is multiplied by 10 is a digit.
            SpectrumNumber full = fraction.Full();
            uint bits = full.IsZero ? 0 : (uint)Shift(full._mantissa, ExponentBias - full._exponent);
            while (digits.Count < PrintedDigits)
            {
                ulong product = bits * 10UL;
                digits.Add((int)(product >> 32));
                bits = (uint)product;
            }

            carry = bits >= TopBit;
        }

        // Rounds up, and takes off the zeros at the end.
        while (digits.Count > 0)
        {
            int digit = digits[^1] + (carry ? 1 : 0);
            carry = digit == 10;
            if (digit is not 0 and not 10)
            {
                digits[^1] = digit;
                return digits;
            }

            digits.RemoveAt(digits.Count - 1);
        }

        // All were 9.
        digits.Add(1);
        point++;
        return digits;
    }

    // How many digits a number has with this many bits, as GetDigitsOfPower works it out: a power of 2, times log10(2).
    private static int PowerOfTen(int bits)
    {
        SpectrumNumber logarithm = Read([0x7F, 0x1A, 0x20, 0x9A, 0x85]);
        return Math.Abs((int)(new SpectrumNumber(bits) * logarithm).Floor().Value);
    }

    // Digits with the point after some of them, or after zeros if there are fewer. A negative place has zeros after the
    // point.
    private static void AppendDigits(StringBuilder text, List<int> digits, int point)
    {
        for (int index = 0; index < Math.Max(point, digits.Count); index++)
        {
            if (index == Math.Max(point, 0)) { text.Append('.').Append('0', Math.Max(-point, 0)); }
            text.Append((char)('0' + (index < digits.Count ? digits[index] : 0)));
        }
    }

    /// <summary>
    ///  Reads digits, as <c>ReadDigits</c> does.
    /// </summary>
    /// <param name="text">The text.</param>
    /// <param name="at">Where they start; on return, where they end.</param>
    /// <returns>Their value, 0 if there are none.</returns>
    internal static SpectrumNumber Digits(ReadOnlySpan<char> text, ref int at)
    {
        SpectrumNumber value = default;
        SpectrumNumber ten = new(10);
        while (at < text.Length && char.IsAsciiDigit(text[at]))
        {
            value = (value * ten) + new SpectrumNumber(text[at++] - '0');
        }

        return value;
    }

    /// <summary>
    ///  Gets the same number with an exponent, unless it is 0, as <c>MakeFull</c> does.
    /// </summary>
    /// <returns>The number.</returns>
    internal SpectrumNumber Full()
    {
        // -65536, which only a sum gives, is 0 here.
        int magnitude = Math.Abs(_whole) & MaximumWhole;
        if (_exponent != 0 || magnitude == 0) { return _exponent != 0 ? this : default; }
        int shift = BitOperations.LeadingZeroCount((uint)magnitude);
        return new((byte)(ExponentBias + 32 - shift), (uint)magnitude << shift, _whole < 0);
    }

    private long Signed() => _negative ? -(long)_mantissa : _mantissa;

    // ShiftRight: a two's complement number, rounded up if the last bit that goes out is 1.
    private static long Shift(long value, int bits)
    {
        if (bits == 0) { return value; }
        return bits > 32 ? 0 : (value >> bits) + ((value >> (bits - 1)) & 1);
    }

    // The end of Multiply and Divide: tests the exponent.
    private static SpectrumNumber Finish(int exponent, uint mantissa, byte more, bool negative)
    {
        if (exponent > 0x100 || (exponent == 0x100 && (mantissa & TopBit) != 0))
        {
            throw new OverflowException(TooBig);
        }

        if (exponent <= 0) { return Smallest(exponent, mantissa, negative); }
        return Normalize(exponent, mantissa, more, negative);
    }

    // Normalize: shifts the mantissa until its first bit is 1, with the byte after it, and rounds.
    private static SpectrumNumber Normalize(int exponent, uint mantissa, byte more, bool negative)
    {
        if (mantissa == 0 && more == 0) { return default; }
        while ((mantissa & TopBit) == 0)
        {
            mantissa = (mantissa << 1) | (uint)(more >> 7);
            more <<= 1;
            exponent--;
            if (exponent == 0) { return Smallest(exponent, mantissa, negative); }
        }

        if (more >= 0x80 && ++mantissa == 0)
        {
            mantissa = TopBit;
            exponent++;
        }

        return exponent > 0xFF ? throw new OverflowException(TooBig) : new((byte)exponent, mantissa, negative);
    }

    // NearZero: a number too small for an exponent is 2^-128, if its first bit is 1, or 0.
    private static SpectrumNumber Smallest(int exponent, uint mantissa, bool negative) =>
        exponent == 0 && (mantissa & TopBit) != 0 ? new(1, TopBit, negative) : default;
}
