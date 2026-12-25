// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;

namespace Retrocore.Cpu.I8086;

public sealed partial class I8086Processor<TBus>
{
    // MUL and IMUL. The chip adds the multiplicand once for each one bit in the accumulator, so those take the time.
    // IMUL multiplies magnitudes and negates the product.
    private void Multiply(int operand, bool word, bool signed)
    {
        int bits = word ? 16 : 8;
        int mask = (1 << bits) - 1;
        int sign = 1 << (bits - 1);
        int accumulator = GetRegister(AX, word);
        bool accumulatorNegative = signed && (accumulator & sign) != 0;
        bool operandNegative = signed && (operand & sign) != 0;
        int multiplier = accumulatorNegative ? (sign << 1) - accumulator : accumulator;
        int multiplicand = operandNegative ? (sign << 1) - operand : operand;
        uint product = (uint)multiplier * (uint)multiplicand;
        int clocks = (word ? 116 : 68) + BitOperations.PopCount((uint)multiplier);
        if (signed) { clocks += 10 + (accumulatorNegative ? 2 : 0) - (operandNegative ? 1 : 0); }

        // The chip keeps the product's sign in the flag a repeat prefix sets, so a prefix turns the sign around.
        if (accumulatorNegative ^ operandNegative ^ (_state.Repeat != 0))
        {
            product = 0 - product;
            clocks += (multiplicand & sign) == 0 ? 12 : 11;
        }

        // CF and OF tell whether the high half is needed. Intel leaves the other flags undefined; the chip sets them as
        // it tests that half, to which IMUL first adds the low half's sign.
        int high = (int)(product >> bits) & mask;
        int carry = signed && (product & (uint)sign) != 0 ? 1 : 0;
        int extended = high + carry;
        I8086Flags flags = FlagsOf(extended, word);
        if (carry != 0 && (high & 15) == 15) { flags |= I8086Flags.Auxiliary; }
        if ((extended & mask) == 0)
        {
            clocks++;
        }
        else
        {
            flags |= I8086Flags.Carry | I8086Flags.Overflow;
        }

        if (word)
        {
            _state.Registers[AX] = (ushort)product;
            _state.Registers[DX] = (ushort)high;
        }
        else
        {
            _state.Registers[AX] = (ushort)product;
        }

        SetArithmeticFlags(flags);
        Finish(_state.HasMemory ? clocks - 1 : clocks);
    }

    // DIV and IDIV. The chip divides magnitudes a quotient bit at a time and sets the flags as it compares.
    private void Divide(int operand, bool word, bool signed)
    {
        if (_state.Step != 0)
        {
            StartInterrupt(0);
            return;
        }

        int bits = word ? 16 : 8;
        uint mask = (1u << bits) - 1;
        uint sign = 1u << (bits - 1);
        uint divisor = (uint)operand;
        uint dividend = word ? ((uint)_state.Registers[DX] << 16) | _state.Registers[AX] : _state.Registers[AX];
        bool dividendNegative = signed && (dividend & (sign << bits)) != 0;
        bool divisorNegative = signed && (divisor & sign) != 0;
        if (dividendNegative) { dividend = word ? 0 - dividend : (ushort)(0 - dividend); }
        if (divisorNegative) { divisor = (0 - divisor) & mask; }
        int clocks = signed
            ? (word ? 164 : 100) + (dividendNegative ? 4 : 0) - (divisorNegative ? 1 : 0)
            : word ? 143 : 79;

        int memory = _state.HasMemory ? 1 : 0;
        if (!TryDivide(dividend, divisor, bits, out uint quotient, out uint remainder, out I8086Flags flags, ref clocks))
        {
            SetArithmeticFlags(flags);
            GoTo(1, signed ? 23 + (dividendNegative ? 4 : 0) - (divisorNegative ? 1 : 0) - memory : 13 - memory);
            return;
        }

        if (signed)
        {
            if (quotient >= sign)
            {
                SetArithmeticFlags(flags);
                GoTo(1, clocks - 6 - memory);
                return;
            }

            flags &= ~(I8086Flags.Carry | I8086Flags.Overflow);

            // As for IMUL, a repeat prefix turns the quotient's sign around.
            if (dividendNegative ^ divisorNegative ^ (_state.Repeat != 0)) { quotient = 0 - quotient; }
            if (dividendNegative) { remainder = 0 - remainder; }
        }

        SetArithmeticFlags(flags);
        if (word)
        {
            _state.Registers[AX] = (ushort)quotient;
            _state.Registers[DX] = (ushort)remainder;
        }
        else
        {
            SetByte(0, (int)quotient);
            SetByte(4, (int)remainder);
        }

        Finish(clocks - memory);
    }

    // The division itself, which AAM shares. A step that subtracts takes a clock more than one that does not, unless
    // the bit shifted out made the subtraction certain, and a last step that subtracts takes two more. The certain
    // steps leave the flags alone.
    private static bool TryDivide(
        uint dividend,
        uint divisor,
        int bits,
        out uint quotient,
        out uint remainder,
        out I8086Flags flags,
        ref int clocks)
    {
        bool word = bits == 16;
        quotient = 0;
        remainder = dividend >> bits;
        uint compared = remainder;
        if (remainder >= divisor)
        {
            flags = FlagsOfSubtract((int)compared, (int)divisor, (int)(compared - divisor), word);
            return false;
        }

        bool subtracted = false;
        for (int bit = bits - 1; bit >= 0; bit--)
        {
            uint trial = (remainder << 1) | ((dividend >> bit) & 1);
            bool certain = trial >> bits != 0;
            if (!certain) { compared = trial; }
            quotient <<= 1;
            subtracted = trial >= divisor;
            if (subtracted)
            {
                trial -= divisor;
                quotient |= 1;
                if (!certain) { clocks++; }
            }

            remainder = trial;
        }

        if (subtracted) { clocks += 2; }
        flags = FlagsOfSubtract((int)compared, (int)divisor, (int)(compared - divisor), word) & ~I8086Flags.Carry;
        if (quotient >> (bits - 1) == 0) { flags |= I8086Flags.Carry; }
        return true;
    }

    // AAM divides AL by its operand byte, ten in every assembler.
    private void AdjustAfterMultiply()
    {
        if (_state.Step == 3)
        {
            StartInterrupt(0);
            return;
        }

        if (!TryTakeImmediate(word: false, out int divisor)) { return; }
        int clocks = 75;
        if (!TryDivide(GetByte(0), (uint)divisor, 8, out uint quotient, out uint remainder, out _, ref clocks))
        {
            SetArithmeticFlags(FlagsOf(0, word: false));
            GoTo(3, 10);
            return;
        }

        SetByte(4, (int)quotient);
        SetByte(0, (int)remainder);
        SetArithmeticFlags(FlagsOf((int)remainder, word: false));
        Finish(clocks);
    }

    // AAD multiplies AH by its operand byte and adds AL.
    private void AdjustBeforeDivide()
    {
        if (!TryTakeImmediate(word: false, out int factor)) { return; }
        int product = (byte)(GetByte(4) * factor);
        int result = Add(GetByte(0), product, 0, word: false);
        _state.Registers[AX] = (byte)result;
        Finish(57 + BitOperations.PopCount((uint)factor));
    }
}
