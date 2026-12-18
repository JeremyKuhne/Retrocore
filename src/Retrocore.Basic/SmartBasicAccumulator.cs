// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Basic;

/// <summary>
///  FAC and ARG, with RESULT_SIGN, and the arithmetic the conversions use.
/// </summary>
internal sealed class SmartBasicAccumulator
{
    /// <summary>
    ///  Initializes a new instance of the <see cref="SmartBasicAccumulator"/> class, FAC and ARG zero.
    /// </summary>
    public SmartBasicAccumulator()
    {
    }

    /// <summary>
    ///  FAC: the mantissa's three low bytes, its top byte with the sign, and the exponent.
    /// </summary>
    public byte[] Fac { get; } = new byte[SmartBasicNumbers.Size];

    /// <summary>
    ///  ARG, laid out as FAC.
    /// </summary>
    public byte[] Arg { get; } = new byte[SmartBasicNumbers.Size];

    /// <summary>
    ///  RESULT_SIGN: the sign a result is stored with, in bit 7.
    /// </summary>
    public byte ResultSign { get; set; }

    /// <summary>
    ///  Gets or sets whether an exponent's range made the number 0, which ends STRING_TO_FLOAT at once.
    /// </summary>
    public bool ZeroedByExponent { get; set; }

    /// <summary>
    ///  LOAD_ARG: ARG from a power of ten in the table.
    /// </summary>
    /// <param name="power">The power's entry in <see cref="SmartBasicNumbers.PowersOfTen"/>.</param>
    public void LoadArg(int power) => SmartBasicNumbers.PowersOfTen.Slice(power * SmartBasicNumbers.Size, SmartBasicNumbers.Size).CopyTo(Arg);

    /// <summary>
    ///  FMUL_POPPED with a power of ten from the table.
    /// </summary>
    /// <param name="power">The power's entry in <see cref="SmartBasicNumbers.PowersOfTen"/>.</param>
    public void Multiply(int power)
    {
        LoadArg(power);
        Multiply();
    }

    /// <summary>
    ///  FADD: FAC + ARG, the smaller shifted to the larger's exponent with a guard byte, then rounded on the guard's
    ///  top bit; ARG is left changed.
    /// </summary>
    public void Add()
    {
        int c;
        int b;
        int e;
        int d;
        int difference;
        if (Fac[4] < Arg[4])
        {
            c = Fac[0];
            b = Fac[1];
            e = Fac[2];
            d = Fac[3];
            difference = Arg[4] - Fac[4];
            Arg.CopyTo(Fac, 0);
        }
        else
        {
            c = Arg[0];
            b = Arg[1];
            e = Arg[2];
            d = Arg[3];
            difference = Fac[4] - Arg[4];
        }

        // The smaller is 0.
        if (difference == Fac[4]) { return; }

        ResultSign = Fac[3];
        bool subtract = ((Fac[3] ^ d) & 0x80) != 0;
        Fac[3] |= 0x80;
        d |= 0x80;
        int l = 0;
        for (int bytes = difference >> 3; bytes > 0; bytes--)
        {
            l = c;
            c = b;
            b = e;
            e = d;
            d = 0;
        }

        for (int bits = difference & 7; bits > 0; bits--)
        {
            l = (l >> 1) | ((c & 1) << 7);
            c = (c >> 1) | ((b & 1) << 7);
            b = (b >> 1) | ((e & 1) << 7);
            e = (e >> 1) | ((d & 1) << 7);
            d >>= 1;
        }

        if (subtract)
        {
            SubtractMantissas(l, c, b, e, d);
            return;
        }

        int low = Fac[0] + (Fac[1] << 8) + c + (b << 8);
        int high = Fac[2] + (Fac[3] << 8) + e + (d << 8) + (low >> 16);
        int guard = l;
        int round;
        if (high > 0xFFFF)
        {
            // A carry: everything a bit right, the carry in at the top.
            long all = (1L << 40) | ((long)(high & 0xFFFF) << 24) | ((long)(low & 0xFFFF) << 8) | (long)guard;
            all >>= 1;
            guard = (int)(all & 0xFF);
            low = (int)(all >> 8) & 0xFFFF;
            high = (int)(all >> 24) & 0xFFFF;
            IncrementExponent();
        }

        round = guard >> 7;
        RoundAndStore(round, high >> 8, high & 0xFF, (low >> 8) & 0xFF, low & 0xFF);
    }

    /// <summary>
    ///  FSUB_MANTISSAS: FAC's mantissa less the shifted one, negated with the sign flipped when it went below zero,
    ///  then normalized.
    /// </summary>
    /// <param name="l">The guard byte.</param>
    /// <param name="c">The lowest byte.</param>
    /// <param name="b">The second byte.</param>
    /// <param name="e">The third byte.</param>
    /// <param name="d">The top byte.</param>
    private void SubtractMantissas(int l, int c, int b, int e, int d)
    {
        int guard = -l & 0xFF;
        int borrow = l != 0 ? 1 : 0;
        int low = Fac[0] + (Fac[1] << 8) - (c + (b << 8)) - borrow;
        borrow = low < 0 ? 1 : 0;
        low &= 0xFFFF;
        int high = Fac[2] + (Fac[3] << 8) - (e + (d << 8)) - borrow;
        if (high < 0)
        {
            high &= 0xFFFF;
            ResultSign ^= 0x80;
            int newGuard = -guard & 0xFF;
            borrow = guard != 0 ? 1 : 0;
            low = -low - borrow;
            borrow = low < 0 ? 1 : 0;
            low &= 0xFFFF;
            high = (-high - borrow) & 0xFFFF;
            guard = newGuard;
        }

        Normalize(Fac[4], high >> 8, high & 0xFF, low >> 8, low & 0xFF, guard);
    }

    /// <summary>
    ///  NORMALIZE: shifts the 40 bits H L B C E left until H's top bit is set, taking one from the exponent D a
    ///  bit, 0 when it runs out, then rounds on E's top bit.
    /// </summary>
    /// <param name="d">The exponent.</param>
    /// <param name="h">The top byte.</param>
    /// <param name="l">The second byte.</param>
    /// <param name="b">The third byte.</param>
    /// <param name="c">The fourth byte.</param>
    /// <param name="e">The lowest byte, the guard.</param>
    public void Normalize(int d, int h, int l, int b, int c, int e)
    {
        while (h == 0)
        {
            h = l;
            l = b;
            b = c;
            c = e;
            e = 0;
            d -= 8;
            if (d <= 0)
            {
                Fac[4] = 0;
                return;
            }
        }

        while ((h & 0x80) == 0)
        {
            d--;
            if (d == 0)
            {
                Fac[4] = 0;
                return;
            }

            h = ((h << 1) | (l >> 7)) & 0xFF;
            l = ((l << 1) | (b >> 7)) & 0xFF;
            b = ((b << 1) | (c >> 7)) & 0xFF;
            c = ((c << 1) | (e >> 7)) & 0xFF;
            e = (e << 1) & 0xFF;
        }

        Fac[4] = (byte)d;
        RoundAndStore(e >> 7, h, l, b, c);
    }

    /// <summary>
    ///  FMUL: the product's top 32 bits and a guard byte, from ARG added in for each of FAC's bits from the lowest,
    ///  shifting right a bit at a time (a whole byte for a zero byte).
    /// </summary>
    public void Multiply()
    {
        ResultSign = (byte)(Arg[3] ^ Fac[3]);
        Fac[3] |= 0x80;
        Arg[3] |= 0x80;
        int d = Fac[4];
        if (d == 0) { return; }
        int h = Arg[4];
        if (h == 0)
        {
            Fac[4] = 0;
            return;
        }

        int sum = h + d;
        int exponent;
        if (sum > 0xFF)
        {
            exponent = (sum - 0x100 - 0x81) & 0xFF;
            if ((exponent & 0x80) == 0 && exponent != 0x7F) { throw new OverflowException(); }
        }
        else
        {
            exponent = sum - 0x81;
            if (exponent < 0)
            {
                Fac[4] = 0;
                return;
            }
        }

        Fac[4] = (byte)exponent;
        uint argument = (uint)(Arg[0] | (Arg[1] << 8) | (Arg[2] << 16) | (Arg[3] << 24));
        uint product = 0;
        int guard = 0;
        for (int index = 0; index < 4; index++)
        {
            int multiplier = Fac[index];
            if (multiplier == 0)
            {
                guard = (int)(product & 0xFF);
                product >>= 8;
                continue;
            }

            for (int bit = 0; bit < 8; bit++)
            {
                ulong next = product;
                if (((multiplier >> bit) & 1) != 0) { next += argument; }
                guard = (guard >> 1) | (int)((next & 1) << 7);
                product = (uint)(next >> 1);
            }
        }

        int top = (int)(product >> 24);
        if ((top & 0x80) != 0)
        {
            IncrementExponent();
            RoundAndStore(guard >> 7, top, (int)(product >> 16) & 0xFF, (int)(product >> 8) & 0xFF, (int)product & 0xFF);
            return;
        }

        // A bit left, the guard's top bit in, then round on its next.
        product = (product << 1) | (uint)(guard >> 7);
        RoundAndStore((guard >> 6) & 1, (int)(product >> 24), (int)(product >> 16) & 0xFF, (int)(product >> 8) & 0xFF, (int)product & 0xFF);
    }

    /// <summary>
    ///  FADD_ROUND_CARRY and FADD_STORE: adds the round bit, carrying into the exponent when the mantissa wraps, and
    ///  stores the mantissa with RESULT_SIGN in the top byte's bit 7.
    /// </summary>
    /// <param name="round">1 to round up.</param>
    /// <param name="h">The top byte.</param>
    /// <param name="l">The second byte.</param>
    /// <param name="b">The third byte.</param>
    /// <param name="c">The lowest byte.</param>
    private void RoundAndStore(int round, int h, int l, int b, int c)
    {
        if (round != 0)
        {
            c = (c + 1) & 0xFF;
            if (c == 0)
            {
                b = (b + 1) & 0xFF;
                if (b == 0)
                {
                    l = (l + 1) & 0xFF;
                    if (l == 0)
                    {
                        h = (h + 1) & 0xFF;
                        if (h == 0) { IncrementExponent(); }
                    }
                }
            }
        }

        Fac[0] = (byte)c;
        Fac[1] = (byte)b;
        Fac[2] = (byte)l;
        Fac[3] = (byte)((h & 0x7F) | (ResultSign & 0x80));
    }

    /// <summary>
    ///  INCREMENT_EXPONENT: an exponent past $FF is an overflow.
    /// </summary>
    private void IncrementExponent()
    {
        Fac[4]++;
        if (Fac[4] == 0) { throw new OverflowException(); }
    }
}
