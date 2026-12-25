// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;

namespace Retrocore.Cpu.I8086;

public sealed partial class I8086Processor<TBus>
{
    private const I8086Flags ResultFlags = I8086Flags.Parity | I8086Flags.Zero | I8086Flags.Sign;
    private const I8086Flags ArithmeticFlags =
        ResultFlags | I8086Flags.Carry | I8086Flags.Auxiliary | I8086Flags.Overflow;

    private bool Carry => (_state.Flags & I8086Flags.Carry) != 0;

    // PF, ZF and SF from a result. PF is of the low byte alone.
    private static I8086Flags FlagsOf(int result, bool word)
    {
        int mask = word ? 0xFFFF : 0xFF;
        I8086Flags flags = (BitOperations.PopCount((uint)(result & 0xFF)) & 1) == 0 ? I8086Flags.Parity : 0;
        if ((result & mask) == 0) { flags |= I8086Flags.Zero; }
        if ((result & (word ? 0x8000 : 0x80)) != 0) { flags |= I8086Flags.Sign; }
        return flags;
    }

    private static I8086Flags FlagsOfAdd(int left, int right, int result, bool word)
    {
        I8086Flags flags = FlagsOf(result, word);
        if ((result & (word ? 0x10000 : 0x100)) != 0) { flags |= I8086Flags.Carry; }
        if (((left ^ right ^ result) & 0x10) != 0) { flags |= I8086Flags.Auxiliary; }
        if (((left ^ result) & (right ^ result) & (word ? 0x8000 : 0x80)) != 0) { flags |= I8086Flags.Overflow; }
        return flags;
    }

    private static I8086Flags FlagsOfSubtract(int left, int right, int result, bool word)
    {
        I8086Flags flags = FlagsOf(result, word);
        if ((result & (word ? 0x10000 : 0x100)) != 0) { flags |= I8086Flags.Carry; }
        if (((left ^ right ^ result) & 0x10) != 0) { flags |= I8086Flags.Auxiliary; }
        if (((left ^ right) & (left ^ result) & (word ? 0x8000 : 0x80)) != 0) { flags |= I8086Flags.Overflow; }
        return flags;
    }

    private void SetArithmeticFlags(I8086Flags flags) => _state.Flags = (_state.Flags & ~ArithmeticFlags) | flags;

    private int Add(int left, int right, int carry, bool word)
    {
        int result = left + right + carry;
        SetArithmeticFlags(FlagsOfAdd(left, right, result, word));
        return result;
    }

    private int Subtract(int left, int right, int borrow, bool word)
    {
        int result = left - right - borrow;
        SetArithmeticFlags(FlagsOfSubtract(left, right, result, word));
        return result;
    }

    // AND, OR, XOR and TEST clear CF and OF. Intel leaves AF undefined; the chip clears it.
    private int Logic(int result, bool word)
    {
        SetArithmeticFlags(FlagsOf(result, word));
        return result;
    }

    // INC and DEC leave CF alone.
    private int Increment(int value, bool word)
    {
        I8086Flags carry = _state.Flags & I8086Flags.Carry;
        int result = Add(value, 1, 0, word);
        _state.Flags = (_state.Flags & ~I8086Flags.Carry) | carry;
        return result;
    }

    private int Decrement(int value, bool word)
    {
        I8086Flags carry = _state.Flags & I8086Flags.Carry;
        int result = Subtract(value, 1, 0, word);
        _state.Flags = (_state.Flags & ~I8086Flags.Carry) | carry;
        return result;
    }

    // The eight operations of opcodes 00 to 3F and the immediate group. CMP's result is not kept.
    private int Calculate(int operation, int left, int right, bool word) => operation switch
    {
        0 => Add(left, right, 0, word),
        1 => Logic(left | right, word),
        2 => Add(left, right, Carry ? 1 : 0, word),
        3 => Subtract(left, right, Carry ? 1 : 0, word),
        4 => Logic(left & right, word),
        6 => Logic(left ^ right, word),
        _ => Subtract(left, right, 0, word)
    };

    private void ArithmeticWithRegister(byte opcode, bool word)
    {
        int operation = (opcode >> 3) & 7;
        int register = GetRegister(RegisterField, word);
        int operand = GetOperand(word);
        if ((opcode & 2) != 0)
        {
            int result = Calculate(operation, register, operand, word);
            if (operation != 7) { SetRegister(RegisterField, word, result); }
            Finish(2);
            return;
        }

        int stored = Calculate(operation, operand, register, word);
        if (operation == 7)
        {
            Finish(2);
            return;
        }

        Store(word, stored, 2, 4);
    }

    private void ArithmeticWithAccumulator(int operation, bool word)
    {
        if (!TryTakeImmediate(word, out int immediate)) { return; }
        int result = Calculate(operation, GetRegister(AX, word), immediate, word);
        if (operation != 7) { SetRegister(AX, word, result); }
        Finish(word ? 1 : 2);
    }

    // Opcode 83 takes a byte and extends its sign. Opcode 82 is 80 again.
    private void ArithmeticWithImmediate(byte opcode, bool word)
    {
        bool wordImmediate = opcode == 0x81;
        if (_state.Step == 0) { _state.TemporaryC = _state.Operand; }
        if (!TryTakeImmediate(wordImmediate, out int immediate)) { return; }
        if (opcode == 0x83) { immediate = (ushort)(sbyte)immediate; }
        int operation = RegisterField;
        int result = Calculate(operation, GetOperand(word), immediate, word);
        int clocks = wordImmediate ? 1 : 2;
        if (operation == 7)
        {
            Finish(_state.HasMemory ? clocks + 1 : clocks);
            return;
        }

        Store(word, result, clocks, clocks == 1 ? 2 : 4);
    }

    // DAA, DAS, AAA and AAS. Intel leaves OF undefined for all four, and SF, ZF and PF for the last two; the chip sets
    // them as for the addition or subtraction it performs.
    private void AdjustDecimal(byte opcode)
    {
        int al = GetByte(0);
        bool subtract = (opcode & 8) != 0;
        bool lowAdjust = (al & 15) > 9 || (_state.Flags & I8086Flags.Auxiliary) != 0;
        if (opcode < 0x30)
        {
            // The high digit is compared after the low one's carry would have gone into it, unless AF was set already.
            bool auxiliary = (_state.Flags & I8086Flags.Auxiliary) != 0;
            bool highAdjust = al > (auxiliary ? 0x9F : 0x99) || Carry;
            int adjustment = (lowAdjust ? 0x06 : 0) + (highAdjust ? 0x60 : 0);
            int adjusted = subtract ? al - adjustment : al + adjustment;
            I8086Flags flags = subtract
                ? FlagsOfSubtract(al, adjustment, adjusted, word: false)
                : FlagsOfAdd(al, adjustment, adjusted, word: false);

            flags &= ~(I8086Flags.Carry | I8086Flags.Auxiliary);
            if (highAdjust) { flags |= I8086Flags.Carry; }
            if (lowAdjust) { flags |= I8086Flags.Auxiliary; }
            SetArithmeticFlags(flags);
            SetByte(0, adjusted);
            Finish(3);
            return;
        }

        int change = lowAdjust ? 6 : 0;
        int result = subtract ? al - change : al + change;
        I8086Flags adjustFlags = subtract
            ? FlagsOfSubtract(al, change, result, word: false)
            : FlagsOfAdd(al, change, result, word: false);

        adjustFlags &= ~(I8086Flags.Carry | I8086Flags.Auxiliary);
        if (lowAdjust)
        {
            adjustFlags |= I8086Flags.Carry | I8086Flags.Auxiliary;
            SetByte(4, GetByte(4) + (subtract ? -1 : 1));
        }

        SetArithmeticFlags(adjustFlags);
        SetByte(0, result & 15);
        Finish(lowAdjust ? 7 : 8);
    }

    // Shifts and rotates by one, or by CL, a step at a time as the chip does.
    private void ShiftOperand(byte opcode, bool word)
    {
        int operation = RegisterField;
        int value = GetOperand(word);
        if ((opcode & 2) == 0)
        {
            Store(word, Shift(operation, value, word), 1, 3);
            return;
        }

        int count = GetByte(1);
        if (operation == 6)
        {
            if (count != 0) { value = Shift(operation, value, word); }
        }
        else
        {
            for (int index = 0; index < count; index++) { value = Shift(operation, value, word); }
        }

        Store(word, value, 7 + (4 * count), 8 + (4 * count));
    }

    private int Shift(int operation, int value, bool word)
    {
        int sign = word ? 0x8000 : 0x80;
        int mask = word ? 0xFFFF : 0xFF;
        bool high = (value & sign) != 0;
        bool low = (value & 1) != 0;
        int carryIn = Carry ? 1 : 0;
        bool left = (operation & 1) == 0;
        int result = operation switch
        {
            0 => (value << 1) | (high ? 1 : 0),
            1 => (value >> 1) | (low ? sign : 0),
            2 => (value << 1) | carryIn,
            3 => (value >> 1) | (carryIn * sign),
            4 => value << 1,
            5 => value >> 1,
            6 => mask,
            _ => (value >> 1) | (value & sign)
        };

        result &= mask;
        if (operation == 6)
        {
            // SETMO: undocumented, sets every bit.
            SetArithmeticFlags(FlagsOf(result, word));
            return result;
        }

        I8086Flags flags = (left ? high : low) ? I8086Flags.Carry : 0;
        if (((value ^ result) & sign) != 0) { flags |= I8086Flags.Overflow; }
        if (operation < 4)
        {
            _state.Flags = (_state.Flags & ~(I8086Flags.Carry | I8086Flags.Overflow)) | flags;
            return result;
        }

        // Intel leaves AF undefined. The chip clears it shifting right, and shifting left sets it from the carry out of
        // the low digit.
        if (left && (value & 8) != 0) { flags |= I8086Flags.Auxiliary; }
        SetArithmeticFlags(flags | FlagsOf(result, word));
        return result;
    }

    // The group F6 and F7: TEST, NOT, NEG, MUL, IMUL, DIV and IDIV.
    private void RunUnaryGroup(bool word)
    {
        int operand = GetOperand(word);
        switch (RegisterField)
        {
            case 0 or 1:
                if (!TryTakeImmediate(word, out int immediate, _state.HasMemory ? 1 : 2)) { return; }
                Logic(operand & immediate, word);
                Finish((_state.HasMemory ? 3 : 2) - (word ? 1 : 0));
                return;
            case 2:
                Store(word, ~operand, 2, 3);
                return;
            case 3:
                Store(word, Subtract(0, operand, 0, word), 2, 3);
                return;
            case 4 or 5:
                Multiply(operand, word, signed: RegisterField == 5);
                return;
            default:
                Divide(operand, word, signed: RegisterField == 7);
                return;
        }
    }
}
