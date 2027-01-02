// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68030;

public sealed partial class M68030Processor<TBus>
{
    // The opcode lines of the operations.
    private const int OrLine = 8;
    private const int SubtractLine = 9;
    private const int CompareLine = 11;
    private const int AndLine = 12;
    private const int AddLine = 13;

    // Exclusive or shares CMP's line, and has a number here.
    private const int ExclusiveOr = 16;

    // Adds or subtracts, or works bit by bit, and sets the flags. The result's upper bytes are zero.
    private uint Operate(int operation, uint source, uint destination, int size)
    {
        int shift = (4 - size) * 8;
        source <<= shift;
        destination <<= shift;
        uint result;
        switch (operation)
        {
            case AddLine:
                result = destination + source;
                _v = (source ^ result) & (destination ^ result);
                _c = result < source ? 1u : 0;
                _x = _c;
                break;
            case SubtractLine:
                result = destination - source;
                _v = (source ^ destination) & (destination ^ result);
                _c = destination < source ? 1u : 0;
                _x = _c;
                break;
            case CompareLine:
                result = destination - source;
                _v = (source ^ destination) & (destination ^ result);
                _c = destination < source ? 1u : 0;
                break;
            case OrLine:
                result = destination | source;
                _v = 0;
                _c = 0;
                break;
            case AndLine:
                result = destination & source;
                _v = 0;
                _c = 0;
                break;
            default:
                result = destination ^ source;
                _v = 0;
                _c = 0;
                break;
        }

        _n = result;
        _z = result;
        return result >> shift;
    }

    private void SetCompareFlags(uint source, uint destination, int size) =>
        Operate(CompareLine, source, destination, size);

    private void OperateToData(uint opcode)
    {
        int size = OperandSize(opcode);
        int operation = (int)(opcode >> 12);
        uint source = FetchOperand(opcode, size);
        if (IsRegister(opcode)) { Charge(2, 0, 2); } else { Charge(0, 0, 2); }
        int register = Upper(opcode);
        uint result = Operate(operation, source, _registers[register], size);
        if (operation != CompareLine) { WriteData(register, result, size); }
    }

    private void OperateFromData(uint opcode)
    {
        int size = OperandSize(opcode);
        int operation = (int)(opcode >> 12);
        if (operation == CompareLine) { operation = ExclusiveOr; }
        uint source = _registers[Upper(opcode)];
        if (IsRegister(opcode))
        {
            // Only EOR has a data register here.
            Charge(2, 0, 2);
            int register = (int)opcode & 7;
            WriteData(register, Operate(operation, source, _registers[register], size), size);
            return;
        }

        uint destination = FetchOperand(opcode, size);
        Charge(0, 1, 3);
        OperateOnMemory(operation, source, destination, size);
    }

    // Writes a result where its operand came from. The flags change only once the write is done, as it may fail.
    private void OperateOnMemory(int operation, uint source, uint destination, int size)
    {
        uint result = operation switch
        {
            AddLine => destination + source,
            SubtractLine => destination - source,
            OrLine => destination | source,
            AndLine => destination & source,
            _ => destination ^ source
        };

        Write(_operandAddress, result, size);
        Operate(operation, source, destination, size);
    }

    private void OperateToAddress(uint opcode)
    {
        int size = (opcode & 0x100) != 0 ? 4 : 2;
        int operation = (int)(opcode >> 12);
        uint source = SignExtend(FetchOperand(opcode, size), size);
        int clocks = size == 2 || operation == CompareLine ? 4 : 2;
        Charge(IsRegister(opcode) ? clocks : 0, 0, clocks);
        ref uint register = ref _registers[8 + Upper(opcode)];
        switch (operation)
        {
            case AddLine:
                register += source;
                break;
            case SubtractLine:
                register -= source;
                break;
            default:
                SetCompareFlags(source, register, size: 4);
                break;
        }
    }

    private void ImmediateOperation(uint opcode)
    {
        int size = OperandSize(opcode);
        uint source = size == 4 ? FetchLong() : FetchWord() & SizeMask(size);
        int operation = Upper(opcode) switch
        {
            0 => OrLine,
            1 => AndLine,
            2 => SubtractLine,
            3 => AddLine,
            5 => ExclusiveOr,
            _ => CompareLine
        };

        int column = size == 4 ? M68030AddressTiming.FetchLong : M68030AddressTiming.FetchWord;
        uint destination = FetchOperand(opcode, size, column, operationHead: 2);
        if (IsRegister(opcode))
        {
            Charge(2, 0, 2);
            uint result = Operate(operation, source, destination, size);
            if (operation != CompareLine) { WriteData((int)opcode, result, size); }
        }
        else if (operation == CompareLine)
        {
            Charge(0, 0, 2);
            Operate(operation, source, destination, size);
        }
        else
        {
            Charge(0, 1, 3);
            OperateOnMemory(operation, source, destination, size);
        }
    }

    // ADDQ and SUBQ. To an address register they change all of it and no flags.
    private void AddQuick(uint opcode)
    {
        int size = OperandSize(opcode);
        uint source = (uint)(Upper(opcode) + 7 & 7) + 1;
        int operation = (opcode & 0x100) != 0 ? SubtractLine : AddLine;
        int mode = (int)(opcode >> 3) & 7;
        int register = (int)opcode & 7;
        if (mode == AddressDirect)
        {
            Charge(2, 0, 2);
            _registers[8 + register] += operation == AddLine ? source : 0 - source;
        }
        else if (mode == DataDirect)
        {
            Charge(2, 0, 2);
            WriteData(register, Operate(operation, source, _registers[register], size), size);
        }
        else
        {
            uint destination = FetchOperand(opcode, size);
            Charge(0, 1, 3);
            OperateOnMemory(operation, source, destination, size);
        }
    }

    // NEG, NEGX and NOT.
    private void Negate(uint opcode)
    {
        int size = OperandSize(opcode);
        bool isRegister = IsRegister(opcode);
        uint value = FetchOperand(opcode, size);
        if (isRegister) { Charge(2, 0, 2); } else { Charge(0, 1, 3); }
        int kind = Upper(opcode);
        uint result = kind switch
        {
            0 => 0 - value - _x,
            2 => 0 - value,
            _ => ~value
        };

        if (isRegister) { WriteData((int)opcode, result, size); } else { Write(_operandAddress, result, size); }
        switch (kind)
        {
            case 0:
                SubtractExtended(value, 0, size);
                break;
            case 2:
                Operate(SubtractLine, value, 0, size);
                break;
            default:
                SetLogicFlags(result, size);
                break;
        }
    }

    // Adds with X, and sets the flags as ADDX does: Z is only ever cleared.
    private uint AddExtended(uint source, uint destination, int size)
    {
        int shift = (4 - size) * 8;
        uint mask = SizeMask(size);
        ulong sum = (ulong)(source & mask) + (destination & mask) + _x;
        uint result = (uint)sum & mask;
        _c = (uint)(sum >> (size * 8)) & 1;
        _x = _c;
        _v = ((source ^ result) & (destination ^ result)) << shift;
        _n = result << shift;
        _z |= result;
        return result;
    }

    private uint SubtractExtended(uint source, uint destination, int size)
    {
        int shift = (4 - size) * 8;
        uint mask = SizeMask(size);
        ulong difference = (ulong)(destination & mask) - (source & mask) - _x;
        uint result = (uint)difference & mask;
        _c = (uint)(difference >> 63);
        _x = _c;
        _v = ((source ^ destination) & (destination ^ result)) << shift;
        _n = result << shift;
        _z |= result;
        return result;
    }

    private void OperateExtended(uint opcode)
    {
        int size = OperandSize(opcode);
        bool adds = opcode >> 12 == AddLine;
        int source = (int)opcode & 7;
        int destination = Upper(opcode);
        if ((opcode & 8) == 0)
        {
            Charge(2, 0, 2);
            uint result = adds
                ? AddExtended(_registers[source], _registers[destination], size)
                : SubtractExtended(_registers[source], _registers[destination], size);

            WriteData(destination, result, size);
            return;
        }

        uint value = FetchPair(source, destination, size, clocks: 9, out uint other, out uint address);
        uint sum = adds ? other + value + _x : other - value - _x;
        Write(address, sum, size);
        if (adds) { AddExtended(value, other, size); } else { SubtractExtended(value, other, size); }
    }

    // Decrements two address registers and reads from both, before a result goes to the second.
    private uint FetchPair(int source, int destination, int size, int clocks, out uint other, out uint address)
    {
        uint from = _registers[8 + source] - Adjustment(source, size);
        ChangeAddress(source, from);
        address = _registers[8 + destination] - Adjustment(destination, size);
        ChangeAddress(destination, address);
        Charge(2, 1, clocks - (2 * BusClocks));
        uint value = Read(from, size);
        _clocks += BusClocks;
        other = Read(address, size);
        _clocks += BusClocks;
        return value;
    }

    private void CompareMemory(uint opcode)
    {
        int size = OperandSize(opcode);
        int source = (int)opcode & 7;
        int destination = Upper(opcode);
        uint from = _registers[8 + source];
        ChangeAddress(source, from + Adjustment(source, size));
        uint to = _registers[8 + destination];
        ChangeAddress(destination, to + Adjustment(destination, size));
        Charge(0, 0, 8 - BusClocks);
        uint value = Read(from, size);
        _clocks += BusClocks;
        SetCompareFlags(value, Read(to, size), size);
    }

    private void OperateDecimal(uint opcode)
    {
        bool adds = opcode >> 12 == AndLine;
        int source = (int)opcode & 7;
        int destination = Upper(opcode);
        if ((opcode & 8) == 0)
        {
            Charge(0, 0, 4);
            uint value = _registers[source];
            uint other = _registers[destination];
            WriteData(destination, Decimal(adds, value & 0xFF, other & 0xFF, out M68030DecimalFlags flags), size: 1);
            SetDecimalFlags(flags);
            return;
        }

        uint from = FetchPair(source, destination, size: 1, clocks: 13, out uint to, out uint address);
        uint result = Decimal(adds, from, to, out M68030DecimalFlags resultFlags);
        Write(address, result, size: 1);
        SetDecimalFlags(resultFlags);
    }

    private void NegateDecimal(uint opcode)
    {
        uint value = FetchOperand(opcode, size: 1);
        uint result = Decimal(adds: false, value, 0, out M68030DecimalFlags flags);
        if (IsRegister(opcode))
        {
            Charge(0, 0, 6);
            WriteData((int)opcode, result, size: 1);
        }
        else
        {
            // The table has no line for memory. This is the register's time and the write's one clock more, as the
            // other single-operand instructions have.
            Charge(0, 1, 7);
            Write(_operandAddress, result, size: 1);
        }

        SetDecimalFlags(flags);
    }

    private void SetDecimalFlags(M68030DecimalFlags flags)
    {
        _c = flags.Carry;
        _x = flags.Carry;
        _z |= flags.Result;
        _n = flags.Result << 24;
        _v = flags.Overflow << 24;
    }

    // Adds or subtracts two bytes of two decimal digits, with X. The manual leaves N and V undefined. They are as the
    // 68000 has them here: N the result's top bit, and V set where correcting the digits changed the top bit from
    // clear to set, or for a subtraction from set to clear.
    private uint Decimal(bool adds, uint source, uint destination, out M68030DecimalFlags flags)
    {
        uint result;
        uint uncorrected;
        uint carry;
        if (adds)
        {
            uncorrected = destination + source + _x;
            uint low = (destination & 15) + (source & 15) + _x;
            result = uncorrected;
            if (low > 9) { result += 6; }
            carry = result > 0x9F ? 1u : 0;
            if (carry != 0) { result += 0x60; }
            flags = new(result & 0xFF, carry, ~uncorrected & result & 0x80);
            return result & 0xFF;
        }

        uncorrected = destination - source - _x;
        uint difference = (destination & 15) - (source & 15) - _x;
        result = uncorrected;
        if ((int)difference < 0) { result -= 6; }
        if ((int)uncorrected < 0) { result -= 0x60; }
        carry = (int)result < 0 ? 1u : 0;
        flags = new(result & 0xFF, carry, uncorrected & ~result & 0x80);
        return result & 0xFF;
    }

    private void Pack(uint opcode)
    {
        uint adjustment = FetchWord();
        int source = (int)opcode & 7;
        int destination = Upper(opcode);
        if ((opcode & 8) == 0)
        {
            Charge(6, 0, 6);
            WriteData(destination, PackDigits(_registers[source] + adjustment), size: 1);
            return;
        }

        uint from = _registers[8 + source] - 2;
        ChangeAddress(source, from);
        uint to = _registers[8 + destination] - Adjustment(destination, size: 1);
        ChangeAddress(destination, to);
        Charge(2, 1, 11 - BusClocks);
        uint value = Read(from, size: 2);
        _clocks += BusClocks;
        Write(to, PackDigits(value + adjustment), size: 1);
    }

    private static uint PackDigits(uint value) => (value >> 4 & 0xF0) | (value & 0x0F);

    private void Unpack(uint opcode)
    {
        uint adjustment = FetchWord();
        int source = (int)opcode & 7;
        int destination = Upper(opcode);
        if ((opcode & 8) == 0)
        {
            Charge(8, 0, 8);
            WriteData(destination, UnpackDigits(_registers[source]) + adjustment, size: 2);
            return;
        }

        uint from = _registers[8 + source] - Adjustment(source, size: 1);
        ChangeAddress(source, from);
        uint to = _registers[8 + destination] - 2;
        ChangeAddress(destination, to);
        Charge(2, 1, 11 - BusClocks);
        uint value = Read(from, size: 1);
        _clocks += BusClocks;
        Write(to, UnpackDigits(value) + adjustment & 0xFFFF, size: 2);
    }

    private static uint UnpackDigits(uint value) => (value << 4 & 0x0F00) | (value & 0x0F);

    // The manual gives multiplications and divisions their longest times only. An A4000 takes that for a MULU.W of a
    // number with every other bit set.
    private void Multiply(uint opcode)
    {
        uint source = FetchOperand(opcode, size: 2);
        Charge(2, 0, 28);
        ref uint data = ref _registers[Upper(opcode)];
        data = (opcode & 0x100) != 0
            ? (uint)((short)source * (short)data)
            : source * (data & 0xFFFF);

        SetLogicFlags(data, size: 4);
    }

    private void MultiplyLong(uint opcode)
    {
        uint extension = FetchWord();
        uint source = FetchOperand(opcode, size: 4, M68030AddressTiming.FetchWord, operationHead: 2);
        Charge(2, 0, 44);
        int low = (int)(extension >> 12) & 7;
        bool isSigned = (extension & 0x800) != 0;
        ulong product = isSigned
            ? (ulong)((long)(int)source * (int)_registers[low])
            : (ulong)source * _registers[low];

        if ((extension & 0x400) != 0)
        {
            // All 64 bits. With one register for both halves, the manual leaves the result undefined; the low half
            // stays here.
            _registers[(int)extension & 7] = (uint)(product >> 32);
            _registers[low] = (uint)product;
            _n = (uint)(product >> 32);
            _z = (uint)(product >> 32) | (uint)product;
            _v = 0;
        }
        else
        {
            _registers[low] = (uint)product;
            _n = (uint)product;
            _z = (uint)product;
            bool fits = isSigned ? (long)product == (int)product : product <= uint.MaxValue;
            _v = fits ? 0 : uint.MaxValue;
        }

        _c = 0;
    }

    private void Divide(uint opcode)
    {
        bool isSigned = (opcode & 0x100) != 0;
        uint divisor = FetchOperand(opcode, size: 2);
        int clocks = isSigned ? 56 : 44;
        if (divisor == 0)
        {
            DivideByZero();
            return;
        }

        if (IsRegister(opcode)) { Charge(2, 0, clocks); } else { Charge(0, 0, clocks); }
        ref uint data = ref _registers[Upper(opcode)];
        long quotient;
        long remainder;
        if (isSigned)
        {
            quotient = (int)data / (long)(short)divisor;
            remainder = (int)data % (long)(short)divisor;
        }
        else
        {
            quotient = data / divisor;
            remainder = data % divisor;
        }

        _c = 0;
        if (isSigned ? quotient != (short)quotient : quotient > ushort.MaxValue)
        {
            _v = uint.MaxValue;
            return;
        }

        data = ((uint)remainder << 16) | ((uint)quotient & 0xFFFF);
        SetLogicFlags((uint)quotient, size: 2);
    }

    private void DivideLong(uint opcode)
    {
        uint extension = FetchWord();
        bool isRegister = IsRegister(opcode);
        int head = isRegister ? 6 : 0;
        uint divisor = FetchOperand(opcode, size: 4, M68030AddressTiming.FetchWord, head);
        bool isSigned = (extension & 0x800) != 0;
        if (divisor == 0)
        {
            DivideByZero();
            return;
        }

        Charge(head, 0, isSigned ? 90 : 78);
        int low = (int)(extension >> 12) & 7;
        int high = (int)extension & 7;
        bool isWide = (extension & 0x400) != 0;
        uint quotient;
        uint remainder;
        bool fits;
        if (isSigned)
        {
            long dividend = isWide
                ? (long)(((ulong)_registers[high] << 32) | _registers[low])
                : (int)_registers[low];

            // The one quotient that .NET can't divide out is too large for the register too.
            long result = dividend == long.MinValue && (int)divisor == -1 ? long.MaxValue : dividend / (int)divisor;
            fits = result == (int)result;
            quotient = (uint)result;
            remainder = (uint)(dividend - (result * (int)divisor));
        }
        else
        {
            ulong dividend = isWide ? ((ulong)_registers[high] << 32) | _registers[low] : _registers[low];
            ulong result = dividend / divisor;
            fits = result <= uint.MaxValue;
            quotient = (uint)result;
            remainder = (uint)(dividend % divisor);
        }

        _c = 0;
        if (!fits)
        {
            _v = uint.MaxValue;
            return;
        }

        // The remainder goes first: with one register for both, only the quotient stays.
        _registers[high] = remainder;
        _registers[low] = quotient;
        SetLogicFlags(quotient, size: 4);
    }

    // The table has no line for this exception. It gets the time of TRAPcc's, whose frame is the same.
    private void DivideByZero()
    {
        _c = 0;
        Charge(2, 0, 22 - FrameClocks(6));
        TakeException(ZeroDivideVector, _pc, format: 2);
    }
}
