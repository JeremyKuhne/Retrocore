// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.W65C816;

internal sealed partial class W65C816Processor<TBus>
{
    private int OperandMask => _state.MemoryWide ? ushort.MaxValue : byte.MaxValue;

    private void ApplyOperand(ushort value)
    {
        switch (_state.MemoryOperation)
        {
            case MemoryOperation.Lda: WriteAccumulator(value);
                SetNz(value, !_state.MemoryWide);
                break;
            case MemoryOperation.Ldx: _state.X = value;
                SetNz(value, !_state.MemoryWide);
                break;
            case MemoryOperation.Ldy: _state.Y = value;
                SetNz(value, !_state.MemoryWide);
                break;
            case MemoryOperation.Adc:
            case MemoryOperation.Sbc:
                AddOrSubtract(value, subtract: _state.MemoryOperation == MemoryOperation.Sbc);
                break;
            case MemoryOperation.And:
            case MemoryOperation.Ora:
            case MemoryOperation.Eor:
                ushort result = _state.MemoryOperation switch
                {
                    MemoryOperation.And => (ushort)(_state.A & value),
                    MemoryOperation.Ora => (ushort)(_state.A | value),
                    _ => (ushort)(_state.A ^ value)
                };

                WriteAccumulator(result);
                SetNz(result, !_state.MemoryWide);
                break;
            case MemoryOperation.Cmp: Compare(_state.A, value);
                break;
            case MemoryOperation.Cpx: Compare(_state.X, value);
                break;
            case MemoryOperation.Cpy: Compare(_state.Y, value);
                break;
            case MemoryOperation.Bit:
                TestBits(value);
                if (_state.MemoryAddressing != MemoryAddressing.ImmediateM)
                {
                    byte top = _state.MemoryWide ? (byte)(value >> 8) : (byte)value;
                    _state.P = (byte)((_state.P & ~(Negative | Overflow)) | (top & (Negative | Overflow)));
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
        SetNz(unchecked((ushort)difference), !_state.MemoryWide);
    }

    private void TestBits(ushort value)
    {
        _state.P &= unchecked((byte)~Zero);
        if ((_state.A & value & OperandMask) == 0) { _state.P |= Zero; }
    }

    private void WriteAccumulator(ushort value) =>
        _state.A = AccumulatorIsByte ? (ushort)((_state.A & 0xFF00) | (value & byte.MaxValue)) : value;

    private void SetCarry(bool set) => _state.P = set ? (byte)(_state.P | Carry) : (byte)(_state.P & ~Carry);

    // Eyes & Lichty, ADC/SBC and Decimal Mode: SBC takes the complement of carry as the incoming borrow.
    private void AddOrSubtract(ushort value, bool subtract)
    {
        int mask = OperandMask;
        int sign = (mask + 1) >> 1;
        int left = _state.A & mask;
        int carryIn = _state.P & Carry;
        int result = subtract ? left - value - (1 - carryIn) : left + value + carryIn;
        int overflowResult = result;
        bool carryOut = subtract ? result >= 0 : result > mask;
        if ((_state.P & Decimal) != 0)
        {
            result = DecimalResult(left, value, carryIn, subtract, _state.MemoryWide, out carryOut, out overflowResult);
        }

        int agreement = subtract ? left ^ value : ~(left ^ value);
        bool overflow = (agreement & (left ^ overflowResult) & sign) != 0;
        SetCarry(carryOut);
        _state.P = overflow ? (byte)(_state.P | Overflow) : (byte)(_state.P & ~Overflow);
        ushort truncated = (ushort)(result & mask);
        WriteAccumulator(truncated);
        SetNz(truncated, !_state.MemoryWide);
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
        switch (_state.MemoryOperation)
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
                int lowCarry = _state.P & Carry;
                SetCarry((value & sign) != 0);
                value = (value << 1) | lowCarry;
                break;
            case MemoryOperation.Ror:
                int highCarry = (_state.P & Carry) != 0 ? sign : 0;
                SetCarry((value & 1) != 0);
                value = (value >> 1) | highCarry;
                break;
            case MemoryOperation.Inc: value++;
                break;
            case MemoryOperation.Dec: value--;
                break;
            case MemoryOperation.Tsb:
                TestBits(original);
                return (ushort)((value | _state.A) & mask);
            case MemoryOperation.Trb:
                TestBits(original);
                return (ushort)(value & ~_state.A);
            default:
                throw new InvalidOperationException("The opcode does not modify an operand.");
        }

        ushort result = (ushort)(value & mask);
        SetNz(result, !_state.MemoryWide);
        return result;
    }
}
