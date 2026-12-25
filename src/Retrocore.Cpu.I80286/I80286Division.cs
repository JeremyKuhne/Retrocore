// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;

namespace Retrocore.Cpu.I80286;

/// <summary>
///  What DIV or IDIV gives.
/// </summary>
/// <param name="Overflows">Whether it takes interrupt 0 instead.</param>
/// <param name="Quotient">The quotient.</param>
/// <param name="Remainder">The remainder.</param>
/// <param name="Flags">The arithmetic flags, which Intel calls undefined.</param>
/// <remarks>
///  <para>
///   The flags, and the quotients out of range that IDIV gives as the most negative number instead of taking interrupt 0,
///   are as SingleStepTests' <c>286_DIVISION.md</c> describes them (MIT; see <c>THIRD-PARTY-NOTICES</c>).
///  </para>
/// </remarks>
internal readonly record struct I80286Division(bool Overflows, ushort Quotient, ushort Remainder, I80286Flags Flags)
{
    /// <summary>
    ///  Divides as DIV does.
    /// </summary>
    /// <param name="dividend">The dividend, twice as wide as the divisor.</param>
    /// <param name="divisor">The divisor.</param>
    /// <param name="bits">The divisor's width, 8 or 16.</param>
    /// <returns>The result.</returns>
    public static I80286Division DivideUnsigned(uint dividend, ushort divisor, int bits)
    {
        uint mask = (1u << bits) - 1;
        uint width = divisor & mask;
        uint high = dividend >> bits;
        if (high >= width)
        {
            // The flags are those of the last subtraction the divider tries.
            uint partial = high;
            for (int bit = bits - 1; bit >= 1; bit--)
            {
                if (partial >= width) { partial -= width; }
                partial = (partial << 1 | (dividend >> bit & 1)) & (mask << 1 | 1);
            }

            uint left = partial & mask;
            uint difference = left - width & mask;
            uint top = 1u << (bits - 1);
            I80286Flags flags = ResultFlags(difference, bits)
                | When(left < width, I80286Flags.Carry)
                | When(((left ^ width ^ difference) & 0x10) != 0, I80286Flags.Auxiliary)
                | When(((left ^ width) & (left ^ difference) & top) != 0, I80286Flags.Overflow);

            return new(Overflows: true, 0, 0, flags);
        }

        uint quotient = dividend / width;
        uint remainder = dividend % width;
        bool carry = (quotient & 1) == 0 || remainder + width > mask;
        return new(
            Overflows: false,
            (ushort)quotient,
            (ushort)remainder,
            ResultFlags(remainder, bits) | I80286Flags.Auxiliary | When(carry, I80286Flags.Carry | I80286Flags.Overflow));
    }

    /// <summary>
    ///  Divides as IDIV does.
    /// </summary>
    /// <param name="dividend">The dividend, twice as wide as the divisor.</param>
    /// <param name="divisor">The divisor.</param>
    /// <param name="bits">The divisor's width, 8 or 16.</param>
    /// <returns>The result.</returns>
    public static I80286Division DivideSigned(uint dividend, ushort divisor, int bits)
    {
        uint mask = (1u << bits) - 1;
        uint top = 1u << (bits - 1);
        uint width = divisor & mask;
        bool negative = (dividend >> (2 * bits - 1) & 1) != 0;
        bool divisorNegative = (width & top) != 0;
        bool subtracts = negative == divisorNegative;

        // Each step shifts in a bit of the dividend and tries to bring the remainder nearer zero by the divisor. The
        // remainder has no room for the bit the shift pushes out, which is how some overflows go unseen.
        uint addend = subtracts ? mask + 1 - width : width;
        uint remainder = dividend >> bits;
        uint quotient = 0;
        uint trial;
        for (int bit = bits - 1; bit >= 0; bit--)
        {
            remainder = (remainder << 1 & mask) | (dividend >> bit & 1);
            trial = remainder + addend;
            bool accepted = trial > mask != negative;
            if (accepted) { remainder = trial & mask; }
            quotient = quotient << 1 | (accepted ? 1u : 0);
        }

        // A last trial finds a negative dividend that divides exactly, and leaves the flags.
        trial = remainder + addend;
        if ((trial & mask) == 0)
        {
            remainder = 0;
            quotient++;
        }

        I80286Flags flags = ResultFlags(remainder, bits)
            | I80286Flags.Auxiliary
            | When(trial > mask != subtracts, I80286Flags.Carry | I80286Flags.Overflow);

        bool overflows = width == 0 || quotient > (subtracts ? top - 1 : top);
        return new(
            overflows,
            (ushort)((subtracts ? quotient : 0 - quotient) & mask),
            (ushort)remainder,
            flags);
    }

    private static I80286Flags ResultFlags(uint value, int bits) =>
        When((value >> (bits - 1) & 1) != 0, I80286Flags.Sign)
            | When(value == 0, I80286Flags.Zero)
            | When((BitOperations.PopCount((byte)value) & 1) == 0, I80286Flags.Parity);

    private static I80286Flags When(bool condition, I80286Flags flag) => condition ? flag : I80286Flags.None;
}
