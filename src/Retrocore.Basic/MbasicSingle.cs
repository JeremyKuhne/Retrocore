// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Basic;

/// <summary>
///  A positive single-precision number in Microsoft's format, with BASIC-80 5.21's own arithmetic, as
///  <see cref="MbasicDouble"/> is for a double.
/// </summary>
/// <remarks>
///  <para>
///   Every operation rounds to the mantissa's 24 bits, a half up. The results are those of <c>Math1.asm</c> and
///   <c>Math3.asm</c>, the SDK's MBASIC source, whose routines are named at each.
///  </para>
/// </remarks>
/// <param name="Mantissa">The mantissa's 24 bits, the top one set but for zero.</param>
/// <param name="Exponent">The exponent byte: the power of two plus 128, or 0 for the number zero.</param>
internal readonly record struct MbasicSingle(uint Mantissa, int Exponent)
{
    // The digits FOUT writes, and the places it has room for after the point.
    private const int Digits = 6;
    private const int Places = 7;
    private const int MantissaBits = 24;

    // ScaleToDigits's bounds, 99999.95 and 999999.5.
    private static readonly MbasicSingle s_lowerBound = new(0xC34FF9, 0x91);
    private static readonly MbasicSingle s_upperBound = new(0xF423F8, 0x94);

    /// <summary>
    ///  Reads a number's magnitude from its four bytes, the exponent last.
    /// </summary>
    /// <param name="bytes">The bytes.</param>
    /// <returns>The number.</returns>
    public static MbasicSingle Read(ReadOnlySpan<byte> bytes) => bytes[3] == 0
        ? default
        : new(((bytes[2] | 0x80u) << 16) | ((uint)bytes[1] << 8) | bytes[0], bytes[3]);

    /// <summary>
    ///  Writes the number as its four bytes, the exponent last.
    /// </summary>
    /// <param name="bytes">Where to write.</param>
    public void Write(Span<byte> bytes)
    {
        bytes[0] = (byte)Mantissa;
        bytes[1] = (byte)(Mantissa >> 8);
        bytes[2] = (byte)((Mantissa >> 16) & 0x7F);
        bytes[3] = (byte)Exponent;
    }

    /// <summary>
    ///  Multiplies by a power of ten as FIN does, one ten at a time.
    /// </summary>
    /// <param name="power">The power, negative to divide.</param>
    /// <returns>The product.</returns>
    /// <exception cref="FormatException">It is too large.</exception>
    public MbasicSingle Scale(int power)
    {
        MbasicSingle value = this;
        for (; power > 0; power--) { value = value.TimesTen(); }
        for (; power < 0; power++) { value = value.OverTen(); }
        return value;
    }

    /// <summary>
    ///  Writes the number as PRINT and LIST do, without the space before it or a type character (<c>FormatShortest</c>):
    ///  up to six digits, with an E exponent when the point is too far from them.
    /// </summary>
    /// <param name="basic80">
    ///  Whether to write a number under .01 whose digits fit without an exponent, as BASIC-80 does and the Altair's
    ///  Extended BASIC does not.
    /// </param>
    /// <returns>The text.</returns>
    public string Format(bool basic80 = true)
    {
        if (Exponent == 0) { return "0"; }

        // To six digits before the point (ScaleToDigits), with the powers of ten divided out of it.
        MbasicSingle value = this;
        int scale = 0;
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

        // Rounded, a half up.
        int fraction = 128 + MantissaBits - value.Exponent;
        ulong whole = (value.Mantissa + (1u << (fraction - 1))) >> fraction;
        return MbasicNumbers.Text(whole, scale, Digits, basic80 ? Places : 0, 'E');
    }

    // Four times the number, plus the number, doubled (MultiplyByTen).
    private MbasicSingle TimesTen()
    {
        if (Exponent == 0) { return this; }
        uint fives = Mantissa * 5;
        int shift = fives >> (MantissaBits + 2) == 0 ? 2 : 3;
        return Rounded((fives + (1u << (shift - 1))) >> shift, Exponent + shift + 1);
    }

    // DivideByTen. It gives zero when the exponent bytes' difference does, though the quotient's could be one or two more.
    private MbasicSingle OverTen()
    {
        if (Exponent <= 5) { return default; }
        int shift = Mantissa * 16UL / 10 >> MantissaBits == 0 ? 4 : 3;
        return Rounded((uint)((((ulong)Mantissa << shift) + 5) / 10), Exponent - shift);
    }

    private int CompareTo(MbasicSingle other) =>
        Exponent != other.Exponent ? Exponent.CompareTo(other.Exponent) : Mantissa.CompareTo(other.Mantissa);

    /// <summary>
    ///  Gets the number of a rounded mantissa, whose rounding may have carried out of its 24 bits.
    /// </summary>
    /// <param name="mantissa">The mantissa.</param>
    /// <param name="exponent">The exponent byte.</param>
    /// <returns>The number.</returns>
    /// <exception cref="FormatException">It is too large.</exception>
    public static MbasicSingle Rounded(uint mantissa, int exponent)
    {
        if (mantissa >> MantissaBits != 0)
        {
            mantissa >>= 1;
            exponent++;
        }

        return exponent <= 0xFF ? new(mantissa, exponent) : throw new FormatException("?Overflow: the number is too large.");
    }
}
