// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;

namespace Retrocore.Cpu.I80286;

public sealed partial class I80286Processor<TBus>
{
    private const int Compare = 7;

    private void SetFlags(I80286Flags affected, I80286Flags values) =>
        _state.Registers.Flags = _state.Registers.Flags & ~affected | values;

    private static I80286Flags When(bool condition, I80286Flags flag) => condition ? flag : I80286Flags.None;

    private static ushort SignBit(bool word) => word ? (ushort)0x8000 : (ushort)0x80;

    private static ushort Mask(bool word) => word ? (ushort)0xFFFF : (ushort)0xFF;

    // SF, ZF and PF, which most results set.
    private static I80286Flags ResultFlags(ushort value, bool word) =>
        When((value & SignBit(word)) != 0, I80286Flags.Sign)
            | When((value & Mask(word)) == 0, I80286Flags.Zero)
            | When((BitOperations.PopCount((byte)value) & 1) == 0, I80286Flags.Parity);

    private ushort Alu(int operation, ushort left, ushort right, bool word)
    {
        int carry = (_state.Registers.Flags & I80286Flags.Carry) != 0 ? 1 : 0;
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
                return (ushort)(result & Mask(word));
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
                | When(sum > mask, I80286Flags.Carry)
                | When(((a ^ b ^ result) & 0x10) != 0, I80286Flags.Auxiliary)
                | When(((a ^ result) & (b ^ result) & SignBit(word)) != 0, I80286Flags.Overflow));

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
                | When(difference < 0, I80286Flags.Carry)
                | When(((a ^ b ^ result) & 0x10) != 0, I80286Flags.Auxiliary)
                | When(((a ^ b) & (a ^ result) & SignBit(word)) != 0, I80286Flags.Overflow));

        return result;
    }

    // INC and DEC leave the carry alone.
    private ushort Increment(ushort value, bool word, bool down)
    {
        I80286Flags carry = _state.Registers.Flags & I80286Flags.Carry;
        ushort result = down ? Subtract(value, 1, 0, word) : Add(value, 1, 0, word);
        SetFlags(I80286Flags.Carry, carry);
        return result;
    }

    // Intel calls AF undefined after the logical operations; the captures show it clear.
    private void SetLogicFlags(ushort result, bool word) => SetFlags(ArithmeticFlags, ResultFlags(result, word));

    // The eight shifts and rotations, which use the low five bits of the count (80286 Programmer's Reference Manual,
    // appendix C, item 9) and take a clock for each.
    private void Shift(bool word, ushort count, bool single)
    {
        count &= 0x1F;
        if (!ReadOperandToChange(word, out ushort value)) { return; }
        if (!single && !Pause(OperandIsRegister || count == 0 ? count : count + 1)) { return; }
        if (count == 0)
        {
            Finish(OperandIsRegister ? 5 : 2);
            return;
        }

        int operation = RegisterField;
        bool carry = (_state.Registers.Flags & I80286Flags.Carry) != 0;
        bool overflow = false;
        ushort top = SignBit(word);
        ushort mask = Mask(word);
        for (int index = 0; index < count; index++)
        {
            bool high = (value & top) != 0;
            bool low = (value & 1) != 0;
            switch (operation)
            {
                case 0:
                    value = (ushort)((value << 1 | (high ? 1 : 0)) & mask);
                    carry = high;
                    break;
                case 1:
                    value = (ushort)(value >> 1 | (low ? top : 0));
                    carry = low;
                    break;
                case 2:
                    value = (ushort)((value << 1 | (carry ? 1 : 0)) & mask);
                    carry = high;
                    break;
                case 3:
                    value = (ushort)(value >> 1 | (carry ? top : 0));
                    carry = low;
                    break;
                case 5:
                    value = (ushort)(value >> 1);
                    carry = low;
                    break;
                case 7:
                    value = (ushort)(value >> 1 | (high ? top : 0));
                    carry = low;
                    break;
                default:
                    value = (ushort)(value << 1 & mask);
                    carry = high;
                    break;
            }

            // OF is whether the last step changed the sign.
            overflow = high != ((value & top) != 0);
        }

        I80286Flags flags = When(carry, I80286Flags.Carry) | When(overflow, I80286Flags.Overflow);
        if (operation < 4)
        {
            SetFlags(I80286Flags.Carry | I80286Flags.Overflow, flags);
        }
        else
        {
            // AF is called undefined. The captures show SHL's to be that of the last addition, and SHR and SAR to set it.
            bool auxiliary = operation is 5 or 7 || (value & 0x10) != 0;
            SetFlags(ArithmeticFlags, flags | ResultFlags(value, word) | When(auxiliary, I80286Flags.Auxiliary));
        }

        if (WriteBack(word, value)) { Finish(OperandIsRegister ? single ? 2 : 5 : 3); }
    }

    // DAA and DAS.
    private void AdjustDecimal(bool subtracts)
    {
        byte value = (byte)_state.Registers.Words[AX];
        bool carry = (_state.Registers.Flags & I80286Flags.Carry) != 0;
        bool auxiliary = (_state.Registers.Flags & I80286Flags.Auxiliary) != 0 || (value & 0x0F) > 9;
        bool high = carry || value > 0x99;

        // DAS sets CF, too, when taking away the first 6 borrows.
        bool borrows = subtracts && auxiliary && value < 6;
        int adjustment = (auxiliary ? 0x06 : 0) + (high ? 0x60 : 0);
        ushort result = subtracts ? Subtract(value, (ushort)adjustment, 0, word: false) : Add(value, (ushort)adjustment, 0, word: false);
        SetFlags(
            I80286Flags.Carry | I80286Flags.Auxiliary,
            When(high || borrows, I80286Flags.Carry) | When(auxiliary, I80286Flags.Auxiliary));

        SetRegister(AX, word: false, result);
        Finish(3);
    }

    // AAA and AAS.
    private void AdjustUnpacked(bool subtracts)
    {
        ref ushort accumulator = ref _state.Registers.Words[AX];
        bool adjusts = (accumulator & 0x0F) > 9 || (_state.Registers.Flags & I80286Flags.Auxiliary) != 0;
        ushort before = accumulator;
        if (adjusts) { accumulator = (ushort)(subtracts ? accumulator - 0x106 : accumulator + 0x106); }

        // OF is that of the 6 added to or taken from AL.
        int changed = subtracts ? before & ~accumulator : ~before & accumulator;
        SetFlags(
            ArithmeticFlags,
            ResultFlags(accumulator, word: false)
                | When(adjusts, I80286Flags.Carry | I80286Flags.Auxiliary)
                | When((changed & 0x80) != 0, I80286Flags.Overflow));

        accumulator &= 0xFF0F;
        Finish(3);
    }

    // AAM, which divides AL by its immediate.
    private void AdjustAfterMultiply(byte divisor)
    {
        if (divisor == 0)
        {
            FaultDivision(I80286Division.DivideUnsigned((byte)_state.Registers.Words[AX], 0, 8).Flags, 16);
            return;
        }

        byte value = (byte)_state.Registers.Words[AX];
        _state.Registers.Words[AX] = (ushort)(value / divisor << 8 | value % divisor);
        SetFlags(ArithmeticFlags, ResultFlags(_state.Registers.Words[AX], word: false));
        Finish(16);
    }

    // AAD, which multiplies AH by its immediate and adds AL.
    private void AdjustBeforeDivide(byte factor)
    {
        ushort accumulator = _state.Registers.Words[AX];
        byte product = (byte)((accumulator >> 8) * factor);
        _state.Registers.Words[AX] = Add(product, (byte)accumulator, 0, word: false);

        // OF is undefined. The captures show it to be CF's equal.
        bool carry = (_state.Registers.Flags & I80286Flags.Carry) != 0;
        SetFlags(I80286Flags.Overflow, When(carry, I80286Flags.Overflow));
        Finish(14);
    }

    private ushort MultiplySigned(ushort left, ushort right)
    {
        int product = (short)left * (short)right;
        bool overflows = product != (short)product;
        SetProductFlags((ushort)(product >> 16), word: true, overflows);
        return (ushort)product;
    }

    // CF and OF say whether the product's high half matters. The other flags are called undefined; the captures show
    // those of the high half, and AF set.
    private void SetProductFlags(ushort high, bool word, bool matters) =>
        SetFlags(
            ArithmeticFlags,
            ResultFlags(high, word)
                | I80286Flags.Auxiliary
                | When(matters, I80286Flags.Carry | I80286Flags.Overflow));

    // MUL and IMUL with the accumulator.
    private void MultiplyAccumulator(ushort factor, bool word, bool signed)
    {
        ref I80286WordRegisters words = ref _state.Registers.Words;
        uint product;
        bool extends;
        if (word)
        {
            product = signed ? (uint)((short)words[AX] * (short)factor) : (uint)words[AX] * factor;
            words[AX] = (ushort)product;
            words[DX] = (ushort)(product >> 16);
            extends = signed ? (int)product != (short)product : product > 0xFFFF;
        }
        else
        {
            product = signed ? (uint)((sbyte)words[AX] * (sbyte)factor) : (uint)((byte)words[AX] * (byte)factor);
            words[AX] = (ushort)product;
            extends = signed ? (short)product != (sbyte)product : (ushort)product > 0xFF;
        }

        SetProductFlags((ushort)(product >> (word ? 16 : 8)), word, extends);
    }

    private void Divide(ushort divisor, bool word, bool signed)
    {
        ref I80286WordRegisters words = ref _state.Registers.Words;
        uint dividend = word ? (uint)words[DX] << 16 | words[AX] : words[AX];
        int bits = word ? 16 : 8;
        int clocks = signed ? word ? 25 : 17 : word ? 22 : 14;
        I80286Division division = signed
            ? I80286Division.DivideSigned(dividend, divisor, bits)
            : I80286Division.DivideUnsigned(dividend, divisor, bits);

        if (!OperandIsRegister) { clocks--; }
        if (division.Overflows)
        {
            FaultDivision(division.Flags, clocks + (signed ? 3 : 1));
            return;
        }

        SetFlags(ArithmeticFlags, division.Flags);
        if (word)
        {
            words[AX] = division.Quotient;
            words[DX] = division.Remainder;
        }
        else
        {
            words[AX] = (ushort)(division.Remainder << 8 | (byte)division.Quotient);
        }

        Finish(clocks);
    }

    // A divide error leaves the flags changed, so the handler finds them on the stack.
    private void FaultDivision(I80286Flags flags, int clocks)
    {
        _state.Checkpoint.Flags = _state.Checkpoint.Flags & ~ArithmeticFlags | flags;
        Fault(0, clocks: clocks);
    }
}
