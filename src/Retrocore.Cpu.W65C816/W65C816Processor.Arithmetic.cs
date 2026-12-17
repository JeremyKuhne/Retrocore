// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.W65C816;

internal sealed partial class W65C816Processor<TBus>
{
    private int OperandMask => _memoryWide ? ushort.MaxValue : byte.MaxValue;

    private void ApplyOperand(ushort value)
    {
        switch (_memoryOperation)
        {
            case MemoryOperation.Lda: WriteAccumulator(value);
                SetNz(value, !_memoryWide);
                break;
            case MemoryOperation.Ldx: _x = value;
                SetNz(value, !_memoryWide);
                break;
            case MemoryOperation.Ldy: _y = value;
                SetNz(value, !_memoryWide);
                break;
            case MemoryOperation.Adc:
            case MemoryOperation.Sbc:
                AddOrSubtract(value, subtract: _memoryOperation == MemoryOperation.Sbc);
                break;
            case MemoryOperation.And:
            case MemoryOperation.Ora:
            case MemoryOperation.Eor:
                ushort result = _memoryOperation switch
                {
                    MemoryOperation.And => (ushort)(_a & value),
                    MemoryOperation.Ora => (ushort)(_a | value),
                    _ => (ushort)(_a ^ value)
                };

                WriteAccumulator(result);
                SetNz(result, !_memoryWide);
                break;
            case MemoryOperation.Cmp: Compare(_a, value);
                break;
            case MemoryOperation.Cpx: Compare(_x, value);
                break;
            case MemoryOperation.Cpy: Compare(_y, value);
                break;
            case MemoryOperation.Bit:
                TestBits(value);
                if (_memoryAddressing != MemoryAddressing.ImmediateM)
                {
                    byte top = _memoryWide ? (byte)(value >> 8) : (byte)value;
                    _p = (byte)((_p & ~(Negative | Overflow)) | (top & (Negative | Overflow)));
                }

                break;
            default:
                throw new InvalidOperationException("The opcode does not consume a read operand.");
        }
    }

    private void Compare(ushort register, ushort value)
    {
        int difference = (register & OperandMask) - value;
        SetCarry(difference >= 0);
        SetNz(unchecked((ushort)difference), !_memoryWide);
    }

    private void TestBits(ushort value)
    {
        _p &= unchecked((byte)~Zero);
        if ((_a & value & OperandMask) == 0) { _p |= Zero; }
    }

    private void WriteAccumulator(ushort value) =>
        _a = AccumulatorIsByte ? (ushort)((_a & 0xFF00) | (value & byte.MaxValue)) : value;

    private void SetCarry(bool set) => _p = set ? (byte)(_p | Carry) : (byte)(_p & ~Carry);

    // Eyes & Lichty, ADC/SBC and Decimal Mode: SBC takes the complement of carry as the incoming borrow.
    private void AddOrSubtract(ushort value, bool subtract)
    {
        int mask = OperandMask;
        int sign = (mask + 1) >> 1;
        int left = _a & mask;
        int carryIn = _p & Carry;
        int result = subtract ? left - value - (1 - carryIn) : left + value + carryIn;
        int overflowResult = result;
        bool carryOut = subtract ? result >= 0 : result > mask;
        if ((_p & Decimal) != 0)
        {
            result = DecimalResult(left, value, carryIn, subtract, _memoryWide, out carryOut, out overflowResult);
        }

        int agreement = subtract ? left ^ value : ~(left ^ value);
        bool overflow = (agreement & (left ^ overflowResult) & sign) != 0;
        SetCarry(carryOut);
        _p = overflow ? (byte)(_p | Overflow) : (byte)(_p & ~Overflow);
        ushort truncated = (ushort)(result & mask);
        WriteAccumulator(truncated);
        SetNz(truncated, !_memoryWide);
    }

    private static int DecimalResult(int left, int right, int carry, bool subtract, bool wide, out bool carryOut, out int overflowResult)
    {
        int result = 0;
        int beforeAdjust = 0;
        int bits = wide ? 16 : 8;
        for (int shift = 0; shift < bits; shift += 4)
        {
            int a = (left >> shift) & 0xF;
            int b = (right >> shift) & 0xF;
            int digit = subtract ? a - b - (1 - carry) : a + b + carry;
            beforeAdjust = digit << shift;
            if (subtract)
            {
                carry = digit >= 0 ? 1 : 0;
                if (carry == 0) { digit -= 6; }
            }
            else
            {
                carry = digit > 9 ? 1 : 0;
                if (carry != 0) { digit += 6; }
            }

            result |= (digit & 0xF) << shift;
        }

        // V uses the top digit before decimal correction; it is not a signed decimal overflow flag.
        overflowResult = beforeAdjust;
        carryOut = carry != 0;
        return result;
    }

    private ushort ModifyValue(ushort original)
    {
        int mask = OperandMask;
        int sign = (mask + 1) >> 1;
        int value = original & mask;
        switch (_memoryOperation)
        {
            case MemoryOperation.Asl:
                SetCarry((value & sign) != 0);
                value <<= 1;
                break;
            case MemoryOperation.Lsr:
                SetCarry((value & 1) != 0);
                value >>= 1;
                break;
            case MemoryOperation.Rol:
                int lowCarry = _p & Carry;
                SetCarry((value & sign) != 0);
                value = (value << 1) | lowCarry;
                break;
            case MemoryOperation.Ror:
                int highCarry = (_p & Carry) != 0 ? sign : 0;
                SetCarry((value & 1) != 0);
                value = (value >> 1) | highCarry;
                break;
            case MemoryOperation.Inc: value++;
                break;
            case MemoryOperation.Dec: value--;
                break;
            case MemoryOperation.Tsb:
                TestBits(original);
                return (ushort)((value | _a) & mask);
            case MemoryOperation.Trb:
                TestBits(original);
                return (ushort)(value & ~_a);
            default:
                throw new InvalidOperationException("The opcode does not modify an operand.");
        }

        ushort result = (ushort)(value & mask);
        SetNz(result, !_memoryWide);
        return result;
    }
}
