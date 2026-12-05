// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M6800;

public sealed partial class M6800Processor<TBus>
{
    private void SetFlag(byte flag, bool set)
    {
        if (set) { _state.Registers.CC |= flag; }
        else { _state.Registers.CC &= (byte)~flag; }
    }

    private void SetNz(byte value)
    {
        SetFlag(Negative, (value & 0x80) != 0);
        SetFlag(Zero, value == 0);
    }

    private void SetLoadFlags(byte value)
    {
        SetNz(value);
        SetFlag(Overflow, set: false);
    }

    private void SetLoadFlags(ushort value)
    {
        SetFlag(Negative, (value & 0x8000) != 0);
        SetFlag(Zero, value == 0);
        SetFlag(Overflow, set: false);
    }

    private byte Add(byte left, byte right, bool withCarry)
    {
        int carry = withCarry && (_state.Registers.CC & Carry) != 0 ? 1 : 0;
        int sum = left + right + carry;
        byte result = (byte)sum;
        SetFlag(HalfCarry, (left & 15) + (right & 15) + carry > 15);
        SetNz(result);
        SetFlag(Overflow, (~(left ^ right) & (left ^ result) & 0x80) != 0);
        SetFlag(Carry, sum > 255);
        return result;
    }

    private byte Subtract(byte left, byte right, bool withBorrow)
    {
        int borrow = withBorrow && (_state.Registers.CC & Carry) != 0 ? 1 : 0;
        int difference = left - right - borrow;
        byte result = (byte)difference;
        SetNz(result);
        SetFlag(Overflow, ((left ^ right) & (left ^ result) & 0x80) != 0);
        SetFlag(Carry, difference < 0);
        return result;
    }

    private void ExecuteByte(byte opcode, byte operand)
    {
        ref M6800Registers r = ref _state.Registers;
        bool accumulatorB = opcode >= 0xC0;
        byte accumulator = accumulatorB ? r.B : r.A;
        byte result;
        bool write = true;
        switch (opcode & 15)
        {
            case 0: result = Subtract(accumulator, operand, withBorrow: false); break;
            case 1: result = Subtract(accumulator, operand, withBorrow: false); write = false; break;
            case 2: result = Subtract(accumulator, operand, withBorrow: true); break;
            case 4: result = (byte)(accumulator & operand); SetLoadFlags(result); break;
            case 5: result = (byte)(accumulator & operand); SetLoadFlags(result); write = false; break;
            case 6: result = operand; SetLoadFlags(result); break;
            case 8: result = (byte)(accumulator ^ operand); SetLoadFlags(result); break;
            case 9: result = Add(accumulator, operand, withCarry: true); break;
            case 10: result = (byte)(accumulator | operand); SetLoadFlags(result); break;
            case 11: result = Add(accumulator, operand, withCarry: false); break;
            default: throw new InvalidOperationException($"Not a byte operation: ${opcode:X2}.");
        }

        if (write)
        {
            if (accumulatorB) { r.B = result; } else { r.A = result; }
        }
    }

    private void ExecuteWord(byte opcode, ushort operand)
    {
        ref M6800Registers r = ref _state.Registers;
        if ((opcode & 15) == 12)
        {
            // The original 6800 compares the high bytes without the low byte's borrow for N and V.
            byte left = (byte)(r.X >> 8);
            byte right = (byte)(operand >> 8);
            byte high = (byte)(left - right);
            SetFlag(Negative, (high & 0x80) != 0);
            SetFlag(Overflow, ((left ^ right) & (left ^ high) & 0x80) != 0);
            SetFlag(Zero, r.X == operand);
        }
        else
        {
            if (opcode < 0xC0) { r.S = operand; } else { r.X = operand; }
            SetLoadFlags(operand);
        }
    }

    private byte Unary(int operation, byte value)
    {
        byte result;
        bool carryIn = (_state.Registers.CC & Carry) != 0;
        switch (operation)
        {
            case 0:
                result = Subtract(0, value, withBorrow: false);
                break;
            case 3:
                result = (byte)~value;
                SetLoadFlags(result);
                SetFlag(Carry, set: true);
                break;
            case 4:
            case 6:
            case 7:
                result = operation switch
                {
                    4 => (byte)(value >> 1),
                    6 => (byte)((value >> 1) | (carryIn ? 0x80 : 0)),
                    _ => (byte)((value >> 1) | (value & 0x80))
                };

                SetNz(result);
                SetFlag(Carry, (value & 1) != 0);
                SetFlag(Overflow, ((result & 0x80) != 0) != ((value & 1) != 0));
                break;
            case 8:
            case 9:
                result = (byte)((value << 1) | (operation == 9 && carryIn ? 1 : 0));
                SetNz(result);
                SetFlag(Carry, (value & 0x80) != 0);
                SetFlag(Overflow, ((result & 0x80) != 0) != ((value & 0x80) != 0));
                break;
            case 10:
                result = (byte)(value - 1);
                SetNz(result);
                SetFlag(Overflow, value == 0x80);
                break;
            case 12:
                result = (byte)(value + 1);
                SetNz(result);
                SetFlag(Overflow, value == 0x7F);
                break;
            case 13:
                result = value;
                SetLoadFlags(result);
                SetFlag(Carry, set: false);
                break;
            case 15:
                result = 0;
                SetLoadFlags(result);
                SetFlag(Carry, set: false);
                break;
            default:
                throw new InvalidOperationException($"Not a unary operation: ${operation:X1}.");
        }

        return result;
    }

    private void DecimalAdjust()
    {
        byte value = _state.Registers.A;
        int correction = 0;
        if ((value & 15) > 9 || (_state.Registers.CC & HalfCarry) != 0) { correction |= 0x06; }
        if ((value & 0xF0) > 0x80 && (value & 15) > 9) { correction |= 0x60; }
        if ((value & 0xF0) > 0x90 || (_state.Registers.CC & Carry) != 0) { correction |= 0x60; }
        int result = value + correction;
        _state.Registers.A = (byte)result;
        SetNz((byte)result);
        SetFlag(Overflow, set: false);
        SetFlag(Carry, result > 0xFF || (_state.Registers.CC & Carry) != 0);
    }
}
