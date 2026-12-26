// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;
using static Retrocore.Cpu.M68000.M68000StatusBits;

namespace Retrocore.Cpu.M68000;

public sealed partial class M68000Processor<TBus>
{
    // MULU, MULS, DIVU and DIVS <ea>,Dn: a word source, which is not an address register.
    private bool MultiplyOrDivide(ushort opcode)
    {
        int mode = Mode((opcode >> 3) & 7, opcode & 7);
        if ((opcode & 0xC0) != 0xC0 || mode == AddressDirect || mode > Immediate)
        {
            return false;
        }

        // These actions append their remaining steps while executing, once the operand is known.
        _cacheable = false;
        ReadOperand(mode, opcode & 7, Word);
        bool multiply = (opcode >> 12) == 0xC;
        Act(multiply ? M68000Action.Multiply : M68000Action.Divide, (opcode >> 8) & 1, (opcode >> 9) & 7);
        return true;
    }

    // CHK <ea>,Dn: a word bound, which is not an address register.
    private bool Check(ushort opcode)
    {
        int mode = Mode((opcode >> 3) & 7, opcode & 7);
        if ((opcode & 0xF1C0) != 0x4180 || mode == AddressDirect || mode > Immediate)
        {
            return false;
        }

        _cacheable = false;
        ReadOperand(mode, opcode & 7, Word);
        Act(M68000Action.CheckBounds, (opcode >> 9) & 7);
        return true;
    }

    // ABCD and SBCD, register to register or -(An) to -(An).
    private bool DecimalOperation(ushort opcode)
    {
        if ((opcode & 0x1F0) != 0x100)
        {
            return false;
        }

        return Extended(
            (opcode >> 12) == 0xC ? M68000Operation.AddDecimal : M68000Operation.SubtractDecimal,
            Byte,
            (opcode & 8) != 0 ? Predecrement : DataDirect,
            opcode & 7,
            (opcode >> 9) & 7);
    }

    // Multiplies, then takes the last prefetch and idles: 34 clocks, plus two for each set bit of an unsigned
    // source, or for each change between adjacent bits of a signed one with a zero below it.
    private void Multiply(bool signed, int register)
    {
        uint source = _data & 0xFFFF;
        uint destination = _registers[register] & 0xFFFF;
        uint result = signed
            ? (uint)((short)source * (short)destination)
            : source * destination;

        _registers[register] = result;
        SetNegativeZero(result, Long);
        _status &= unchecked((ushort)~(Overflow | Carry));
        int changes = BitOperations.PopCount(signed ? (source ^ (source << 1)) & 0xFFFF : source);
        Emit(M68000MicroKind.PrefetchLast);
        Idle(34 + 2 * changes);
    }

    // Divides the register by the word source, leaving the remainder in the high word and the quotient in the low. A
    // quotient too large for a word sets V, with N set and Z clear, and leaves the register. The idle before the last
    // prefetch follows the 68000's shift-and-subtract steps, as Jorge Cwik worked them out.
    private void Divide(bool signed, int register)
    {
        uint dividend = _registers[register];
        uint divisor = _data & 0xFFFF;
        if (divisor == 0)
        {
            // No SingleStepTests case divides by zero, so the idle and the flags here are the manual's, not checked.
            _status &= unchecked((ushort)~Carry);
            Idle(8);
            Trap(DivideByZeroVector);
            return;
        }

        int clocks;
        bool overflow;
        uint quotient;
        uint remainder;
        if (signed)
        {
            int numerator = (int)dividend;
            int denominator = (short)divisor;
            long absoluteNumerator = Math.Abs((long)numerator);
            long absoluteDenominator = Math.Abs((long)denominator);
            if ((absoluteNumerator >> 16) >= absoluteDenominator)
            {
                // Found early: 12 clocks, or 14 for a negative dividend.
                clocks = numerator < 0 ? 14 : 12;
                overflow = true;
                quotient = 0;
                remainder = 0;
            }
            else
            {
                // A quotient that still overflows a word is only found at the end, after the full time.
                int steps = 61 + (numerator < 0 ? 1 : 0) + (denominator >= 0 ? (numerator >= 0 ? -1 : 1) : 0);
                (long magnitudeQuotient, long magnitudeRemainder) = Math.DivRem(absoluteNumerator, absoluteDenominator);
                uint bits = (uint)magnitudeQuotient;
                steps += BitOperations.PopCount(~bits & 0xFFFEu);
                clocks = 2 * steps - 4;
                long fullQuotient = (numerator ^ denominator) < 0 ? -magnitudeQuotient : magnitudeQuotient;
                long fullRemainder = numerator < 0 ? -magnitudeRemainder : magnitudeRemainder;
                overflow = fullQuotient is > short.MaxValue or < short.MinValue;
                quotient = (uint)fullQuotient & 0xFFFF;
                remainder = (uint)fullRemainder & 0xFFFF;
            }
        }
        else
        {
            overflow = (dividend >> 16) >= divisor;
            if (overflow)
            {
                clocks = 6;
                quotient = 0;
                remainder = 0;
            }
            else
            {
                int steps = 38;
                uint shifted = divisor << 16;
                uint value = dividend;
                for (int index = 0; index < 15; index++)
                {
                    uint before = value;
                    value <<= 1;
                    if ((before & 0x8000_0000) != 0)
                    {
                        value -= shifted;
                    }
                    else
                    {
                        steps += 2;
                        if (value >= shifted)
                        {
                            value -= shifted;
                            steps--;
                        }
                    }
                }

                clocks = 2 * steps - 4;
                (quotient, remainder) = Math.DivRem(dividend, divisor);
            }
        }

        int flags = _status & ~(Negative | Zero | Overflow | Carry);
        if (overflow)
        {
            flags |= Negative | Overflow;
        }
        else
        {
            _registers[register] = (remainder << 16) | quotient;
            if ((quotient & 0x8000) != 0) { flags |= Negative; }
            if (quotient == 0) { flags |= Zero; }
        }

        _status = (ushort)flags;
        Idle(clocks);
        Emit(M68000MicroKind.PrefetchLast);
    }

    // CHK: a register above the bound traps after 8 clocks, a negative one within it after 10 (or 8 when the bound
    // less the register overflows a word); N shows the register's sign, Z whether it is zero, and V and C clear.
    // Within bounds, it idles 6 clocks before the last prefetch.
    private void CheckBounds(int register)
    {
        short value = (short)_registers[register];
        short bound = (short)_data;
        int flags = _status & ~(Negative | Zero | Overflow | Carry);
        if (value < 0) { flags |= Negative; }
        if (value == 0) { flags |= Zero; }
        _status = (ushort)flags;
        if (value > bound || value < 0)
        {
            // A negative register takes two clocks more, unless the bound less the register is negative as a word.
            Idle(value > bound || (short)(bound - value) < 0 ? 8 : 10);
            Trap(CheckVector);
            return;
        }

        Idle(6);
        Emit(M68000MicroKind.PrefetchLast);
    }

    // Binary-coded decimal on bytes, with the binary carries and corrections the 68000's ALU makes, as Flamewing's
    // tests of real chips show them; N and V follow the corrected result.
    private uint Decimal(M68000Operation operation, uint destination, uint source, uint extend)
    {
        bool add = operation == M68000Operation.AddDecimal;
        if (operation == M68000Operation.NegateDecimal)
        {
            source = destination;
            destination = 0;
        }

        uint result;
        bool carry;
        bool overflow;
        if (add)
        {
            uint sum = source + destination + extend;
            uint binaryCarries = ((source & destination) | (~sum & (source | destination))) & 0x88;
            uint decimalCarries = (((sum + 0x66) ^ sum) & 0x110) >> 1;
            uint corrections = binaryCarries | decimalCarries;
            result = sum + corrections - (corrections >> 2);
            carry = ((binaryCarries | (sum & ~result)) & 0x80) != 0;
            overflow = (~sum & result & 0x80) != 0;
        }
        else
        {
            uint difference = destination - source - extend;
            uint borrows = ((~destination & source) | (difference & ~(destination ^ source))) & 0x88;
            result = difference - (borrows - (borrows >> 2));
            carry = ((borrows | (~difference & result)) & 0x80) != 0;
            overflow = (difference & ~result & 0x80) != 0;
        }

        result &= 0xFF;
        int flags = _status & ~(Extend | Negative | Overflow | Carry);
        if ((result & 0x80) != 0) { flags |= Negative; }
        if (result != 0) { flags &= ~Zero; }
        if (overflow) { flags |= Overflow; }
        if (carry) { flags |= Extend | Carry; }
        _status = (ushort)flags;
        return result;
    }
}
