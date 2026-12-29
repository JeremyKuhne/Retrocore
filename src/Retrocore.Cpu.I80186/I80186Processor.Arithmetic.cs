// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80186;

public sealed partial class I80186Processor<TBus>
{
    private const int Compare = 7;
    private const byte InvalidOpcode = 6;

    // A write that ends an instruction, without T4.
    private const int LastWriteClocks = BusClocks - 1;

    private const I8086Flags ArithmeticFlags = I8086Flags.Carry
        | I8086Flags.Parity
        | I8086Flags.Auxiliary
        | I8086Flags.Zero
        | I8086Flags.Sign
        | I8086Flags.Overflow;

    private const I8086Flags ValueFlags = I8086Flags.Parity | I8086Flags.Zero | I8086Flags.Sign;

    private void SetFlags(I8086Flags affected, I8086Flags values) =>
        _state.Registers.Flags = _state.Registers.Flags & ~affected | values;

    private static I8086Flags When(bool condition, I8086Flags flag) => condition ? flag : I8086Flags.None;

    private static ushort SignBit(bool word) => word ? (ushort)0x8000 : (ushort)0x80;

    private static ushort Mask(bool word) => word ? (ushort)0xFFFF : (ushort)0xFF;

    // SF, ZF and PF, which most results set.
    private static I8086Flags ResultFlags(ushort value, bool word) =>
        When((value & SignBit(word)) != 0, I8086Flags.Sign)
            | When((value & Mask(word)) == 0, I8086Flags.Zero)
            | When((System.Numerics.BitOperations.PopCount((byte)value) & 1) == 0, I8086Flags.Parity);

    private ushort Alu(int operation, ushort left, ushort right, bool word)
    {
        int carry = (_state.Registers.Flags & I8086Flags.Carry) != 0 ? 1 : 0;
        switch (operation)
        {
            case 0:
                return Add(left, right, 0, word);
            case 2:
                return Add(left, right, carry, word);
            case 3:
                return Subtract(left, right, carry, word);
            case 5:
            case Compare:
                return Subtract(left, right, 0, word);
            default:
                ushort result = (ushort)(operation == 1 ? left | right : operation == 4 ? left & right : left ^ right);
                SetLogicFlags(result, word);
                return result;
        }
    }

    private ushort Add(ushort left, ushort right, int carry, bool word)
    {
        int mask = Mask(word);
        int a = left & mask;
        int b = right & mask;
        int sum = a + b + carry;
        ushort result = (ushort)(sum & mask);
        SetFlags(
            ArithmeticFlags,
            ResultFlags(result, word)
                | When(sum > mask, I8086Flags.Carry)
                | When(((a ^ b ^ result) & 0x10) != 0, I8086Flags.Auxiliary)
                | When(((a ^ result) & (b ^ result) & SignBit(word)) != 0, I8086Flags.Overflow));

        return result;
    }

    private ushort Subtract(ushort left, ushort right, int borrow, bool word)
    {
        int mask = Mask(word);
        int a = left & mask;
        int b = right & mask;
        int difference = a - b - borrow;
        ushort result = (ushort)(difference & mask);
        SetFlags(
            ArithmeticFlags,
            ResultFlags(result, word)
                | When(difference < 0, I8086Flags.Carry)
                | When(((a ^ b ^ result) & 0x10) != 0, I8086Flags.Auxiliary)
                | When(((a ^ b) & (a ^ result) & SignBit(word)) != 0, I8086Flags.Overflow));

        return result;
    }

    // INC and DEC leave the carry alone.
    private ushort Increment(ushort value, bool word, bool down)
    {
        I8086Flags carry = _state.Registers.Flags & I8086Flags.Carry;
        ushort result = down ? Subtract(value, 1, 0, word) : Add(value, 1, 0, word);
        SetFlags(I8086Flags.Carry, carry);
        return result;
    }

    // The logical operations clear CF and OF, and leave AF undefined.
    private void SetLogicFlags(ushort result, bool word) =>
        SetFlags(ArithmeticFlags & ~I8086Flags.Auxiliary, ResultFlags(result, word));

    // The eight shifts and rotations, which use the low five bits of the count (80186 Hardware Reference Manual,
    // appendix A.7) and take a clock for each. OF is defined for a count of 1 only, and gets what the last step gives
    // it.
    private void Shift(bool word, ushort count, bool single)
    {
        count &= 0x1F;
        if (!ReadOperand(word, out ushort value)) { return; }
        int operation = RegisterField;
        bool carry = (_state.Registers.Flags & I8086Flags.Carry) != 0;
        bool overflow = false;
        ushort top = SignBit(word);
        ushort mask = Mask(word);
        for (int index = 0; index < count; index++)
        {
            bool high = (value & top) != 0;
            bool low = (value & 1) != 0;
            bool right = (operation & 1) != 0;
            bool filled = operation switch
            {
                0 or 7 => high,
                1 => low,
                2 or 3 => carry,
                _ => false
            };

            value = right
                ? (ushort)(value >> 1 | (filled ? top : 0))
                : (ushort)((value << 1 | (filled ? 1 : 0)) & mask);

            carry = right ? low : high;

            // OF is whether the last step changed the sign.
            overflow = high != ((value & top) != 0);
        }

        if (count != 0)
        {
            I8086Flags flags = When(carry, I8086Flags.Carry) | When(overflow, I8086Flags.Overflow);
            if (operation < 4)
            {
                SetFlags(I8086Flags.Carry | I8086Flags.Overflow, flags);
            }
            else
            {
                SetFlags(ArithmeticFlags & ~I8086Flags.Auxiliary, flags | ResultFlags(value, word));
            }
        }

        WriteBack(word, value, single ? 2 : 5 + count, single ? 15 : 17 + count);
    }

    // DAA and DAS.
    private void AdjustDecimal(bool subtracts)
    {
        byte value = (byte)_state.Registers.Words[AX];
        bool carry = (_state.Registers.Flags & I8086Flags.Carry) != 0;
        bool auxiliary = (_state.Registers.Flags & I8086Flags.Auxiliary) != 0 || (value & 0x0F) > 9;
        bool high = carry || value > 0x99;

        // DAS sets CF, too, when taking away the first 6 borrows.
        bool borrows = subtracts && auxiliary && value < 6;
        int adjustment = (auxiliary ? 0x06 : 0) + (high ? 0x60 : 0);
        byte result = (byte)(subtracts ? value - adjustment : value + adjustment);
        SetFlags(
            ArithmeticFlags & ~I8086Flags.Overflow,
            ResultFlags(result, word: false)
                | When(high || borrows, I8086Flags.Carry)
                | When(auxiliary, I8086Flags.Auxiliary));

        SetRegister(AX, word: false, result);
        Finish(4);
    }

    // AAA and AAS, which add to or take from AL and AH each by itself.
    private void AdjustUnpacked(bool subtracts)
    {
        ref ushort accumulator = ref _state.Registers.Words[AX];
        bool adjusts = (accumulator & 0x0F) > 9 || (_state.Registers.Flags & I8086Flags.Auxiliary) != 0;
        int sign = subtracts ? -1 : 1;
        int low = (byte)accumulator + (adjusts ? 6 * sign : 0);
        int high = (accumulator >> 8) + (adjusts ? sign : 0);
        accumulator = (ushort)(high << 8 | low & 0x0F);
        SetFlags(
            I8086Flags.Carry | I8086Flags.Auxiliary,
            When(adjusts, I8086Flags.Carry | I8086Flags.Auxiliary));

        Finish(subtracts ? 7 : 8);
    }

    // AAM, which divides AL by its immediate, 10 in the manuals.
    private void AdjustAfterMultiply(byte divisor)
    {
        if (divisor == 0)
        {
            if (SpendTo(19)) { TakeException(0); }
            return;
        }

        byte value = (byte)_state.Registers.Words[AX];
        _state.Registers.Words[AX] = (ushort)(value / divisor << 8 | value % divisor);
        SetFlags(ValueFlags, ResultFlags(_state.Registers.Words[AX], word: false));
        Finish(19);
    }

    // AAD, which multiplies AH by its immediate, 10 in the manuals, and adds AL.
    private void AdjustBeforeDivide(byte factor)
    {
        ushort accumulator = _state.Registers.Words[AX];
        byte result = (byte)((accumulator >> 8) * factor + accumulator);
        _state.Registers.Words[AX] = result;
        SetFlags(ValueFlags, ResultFlags(result, word: false));
        Finish(15);
    }

    private ushort MultiplySigned(ushort left, ushort right)
    {
        int product = (short)left * (short)right;
        SetProductFlags(product != (short)product);
        return (ushort)product;
    }

    // CF and OF say whether the product's high half matters. The other flags are undefined.
    private void SetProductFlags(bool matters) =>
        SetFlags(
            I8086Flags.Carry | I8086Flags.Overflow,
            When(matters, I8086Flags.Carry | I8086Flags.Overflow));

    // MUL and IMUL with the accumulator.
    private void MultiplyAccumulator(ushort factor, bool word, bool signed)
    {
        ref I8086WordRegisters words = ref _state.Registers.Words;
        if (word)
        {
            uint product = signed ? (uint)((short)words[AX] * (short)factor) : (uint)words[AX] * factor;
            words[AX] = (ushort)product;
            words[DX] = (ushort)(product >> 16);
            SetProductFlags(signed ? (int)product != (short)product : product > 0xFFFF);
        }
        else
        {
            words[AX] = (ushort)(signed ? (sbyte)words[AX] * (sbyte)factor : (byte)words[AX] * (byte)factor);
            SetProductFlags(signed ? (short)words[AX] != (sbyte)words[AX] : words[AX] > 0xFF);
        }
    }

    // DIV and IDIV. A quotient out of range takes interrupt 0, which returns to the next instruction (80C186XL User's
    // Manual, "Exceptions"). IDIV's can be the most negative number, which the 8086's can't (80186 Hardware Reference
    // Manual, appendix A.7).
    private void Divide(ushort divisor, bool word, bool signed, int clocks)
    {
        ref I8086WordRegisters words = ref _state.Registers.Words;
        uint dividend = word ? (uint)words[DX] << 16 | words[AX] : words[AX];
        long quotient = 0;
        long remainder = 0;
        bool fits = false;
        if (divisor != 0)
        {
            long numerator = signed ? word ? (int)dividend : (short)dividend : dividend;
            long denominator = signed ? word ? (short)divisor : (sbyte)divisor : divisor;
            quotient = numerator / denominator;
            remainder = numerator % denominator;
            fits = signed
                ? word ? quotient == (short)quotient : quotient == (sbyte)quotient
                : quotient <= Mask(word);
        }

        if (!fits)
        {
            if (SpendTo(clocks)) { TakeException(0); }
            return;
        }

        if (word)
        {
            words[AX] = (ushort)quotient;
            words[DX] = (ushort)remainder;
        }
        else
        {
            words[AX] = (ushort)(remainder << 8 | (byte)quotient);
        }

        Finish(clocks);
    }
}
