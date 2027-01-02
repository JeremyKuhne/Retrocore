// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;

namespace Retrocore.Cpu.M68030;

public sealed partial class M68030Processor<TBus>
{
    private const int ArithmeticShift = 0;
    private const int LogicalShift = 1;
    private const int ExtendedRotate = 2;
    private const int Rotate = 3;

    // Shifts or rotates a data register by 1 to 8, or by a data register's low six bits.
    private void Shift(uint opcode)
    {
        int size = OperandSize(opcode);
        int kind = (int)(opcode >> 3) & 3;
        bool isLeft = (opcode & 0x100) != 0;
        bool byRegister = (opcode & 0x20) != 0;
        int count = byRegister ? (int)_registers[Upper(opcode)] & 63 : ((Upper(opcode) + 7) & 7) + 1;
        bool isLong = count > size * 8;
        switch (kind)
        {
            case ArithmeticShift when isLeft:
                if (byRegister) { Charge(4, 0, 8); } else { Charge(2, 0, 6); }
                break;
            case ArithmeticShift or LogicalShift when !byRegister:
                Charge(4, 0, 4);
                break;
            case ArithmeticShift or LogicalShift when !isLong:
                Charge(6, 0, 6);
                break;
            case ArithmeticShift:
                Charge(10, 0, 10);
                break;
            case LogicalShift:
                Charge(8, 0, 8);
                break;
            case ExtendedRotate:
                Charge(10, 0, 12);
                break;
            default:
                if (byRegister) { Charge(6, 0, 8); } else { Charge(4, 0, 6); }
                break;
        }

        int register = (int)opcode & 7;
        WriteData(register, Shift(_registers[register] & SizeMask(size), count, kind, isLeft, size), size);
    }

    private void ShiftMemory(uint opcode)
    {
        uint value = FetchOperand(opcode, size: 2);
        int kind = Upper(opcode) & 3;
        bool isLeft = (opcode & 0x100) != 0;
        int clocks = kind == Rotate || (kind == ArithmeticShift && isLeft) ? 6 : 4;
        Charge(0, 0, clocks);

        // The flags are kept in case the write fails.
        uint flags = ConditionCodes;
        uint result = Shift(value, 1, kind, isLeft, size: 2);
        uint after = ConditionCodes;
        ConditionCodes = flags;
        Write(_operandAddress, result, size: 2);
        ConditionCodes = after;
    }

    // Shifts a value whose upper bytes are zero, and sets the flags. A count of zero clears C, or for the rotates with
    // X copies X to it, and leaves X.
    private uint Shift(uint value, int count, int kind, bool isLeft, int size)
    {
        int bits = size * 8;
        uint mask = SizeMask(size);
        uint sign = 1u << (bits - 1);
        uint result = value;
        _v = 0;
        _c = kind == ExtendedRotate ? _x : 0;
        if (count != 0)
        {
            switch (kind)
            {
                case ArithmeticShift when isLeft:
                {
                    // V is set if the top bit changes at any time.
                    result = count < bits ? value << count & mask : 0;
                    _c = count <= bits ? value >> (bits - count) & 1 : 0;
                    uint passed = count < bits ? mask & ~(uint)((ulong)mask >> (count + 1)) : mask;
                    uint top = value & passed;
                    bool changes = count < bits ? top != 0 && top != passed : value != 0;
                    _v = changes ? uint.MaxValue : 0;
                    _x = _c;
                    break;
                }

                case ArithmeticShift:
                {
                    int signed = (int)(value << (32 - bits)) >> (32 - bits);
                    result = (uint)(signed >> Math.Min(count, 31)) & mask;
                    _c = (uint)(signed >> Math.Min(count - 1, 31)) & 1;
                    _x = _c;
                    break;
                }

                case LogicalShift when isLeft:
                    result = count < bits ? value << count & mask : 0;
                    _c = count <= bits ? value >> (bits - count) & 1 : 0;
                    _x = _c;
                    break;
                case LogicalShift:
                    result = count < bits ? value >> count : 0;
                    _c = count <= bits ? value >> (count - 1) & 1 : 0;
                    _x = _c;
                    break;
                case ExtendedRotate:
                {
                    // X is one bit more of the value.
                    int width = bits + 1;
                    int distance = count % width;
                    if (!isLeft) { distance = (width - distance) % width; }
                    ulong wide = ((ulong)_x << bits) | value;
                    if (distance != 0) { wide = (wide << distance) | (wide >> (width - distance)); }
                    result = (uint)wide & mask;
                    _x = (uint)(wide >> bits) & 1;
                    _c = _x;
                    break;
                }

                default:
                {
                    int distance = count & (bits - 1);
                    if (!isLeft) { distance = bits - distance & (bits - 1); }
                    if (distance != 0) { result = (value << distance | value >> (bits - distance)) & mask; }
                    _c = isLeft ? result & 1 : (result & sign) != 0 ? 1u : 0;
                    break;
                }
            }
        }

        _n = result << (32 - bits);
        _z = result;
        return result;
    }

    // BFTST, BFEXTU, BFCHG, BFEXTS, BFCLR, BFFFO, BFSET and BFINS, in the order of their opcodes.
    private void BitField(uint opcode)
    {
        int operation = (int)(opcode >> 8) & 7;
        uint extension = FetchWord();
        uint offset = (extension & 0x800) != 0
            ? _registers[(int)(extension >> 6) & 7]
            : extension >> 6 & 31;

        uint widthField = (extension & 0x20) != 0 ? _registers[(int)extension & 7] : extension;
        int width = ((int)widthField - 1 & 31) + 1;
        int register = (int)(extension >> 12) & 7;
        uint mask = uint.MaxValue << (32 - width);

        // The field, at the top of a long.
        uint field;
        if (IsRegister(opcode))
        {
            int clocks = operation switch { 0 => 8, 1 or 3 => 10, 5 => 20, 7 => 12, _ => 14 };
            Charge(clocks, 0, clocks);
            int start = (int)offset & 31;
            ref uint data = ref _registers[(int)opcode & 7];
            field = BitOperations.RotateLeft(data, start) & mask;
            if (ChangesField(operation))
            {
                uint changed = ChangeField(operation, field, mask, _registers[register] << (32 - width));
                uint inPlace = BitOperations.RotateRight(mask, start);
                data = (data & ~inPlace) | (BitOperations.RotateRight(changed, start) & inPlace);
                if (operation == 7) { field = changed; }
            }
        }
        else
        {
            field = MemoryField(opcode, operation, offset, width, mask, register);
        }

        switch (operation)
        {
            case 1:
                _registers[register] = field >> (32 - width);
                break;
            case 3:
                _registers[register] = (uint)((int)field >> (32 - width));
                break;
            case 5:
                _registers[register] = offset + (uint)Math.Min(BitOperations.LeadingZeroCount(field), width);
                break;
        }

        _n = field;
        _z = field;
        _v = 0;
        _c = 0;
    }

    private static bool ChangesField(int operation) => operation is 2 or 4 or 6 or 7;

    private static uint ChangeField(int operation, uint field, uint mask, uint inserted) => operation switch
    {
        2 => ~field & mask,
        4 => 0,
        6 => mask,
        _ => inserted
    };

    // A bit field in memory. The offset counts bits from the address's byte, and can be negative.
    private uint MemoryField(uint opcode, int operation, uint offset, int width, uint mask, int register)
    {
        uint address = CalculateAddress(opcode, size: 1, M68030AddressTiming.CalculateWord, operationHead: 6);
        int space = _isProgramAddress ? ProgramSpace : DataSpace;
        address += (uint)((int)offset >> 3);
        int start = (int)offset & 7;
        int bytes = (start + width + 7) >> 3;
        bool isLong = bytes == 5;
        bool changes = ChangesField(operation);
        int clocks = operation switch
        {
            0 => isLong ? 14 : 10,
            1 or 3 => isLong ? 18 : 12,
            5 => isLong ? 28 : 22,
            7 => isLong ? 18 : 12,
            _ => isLong ? 22 : 14
        };

        int cycles = (isLong ? 2 : 1) * (changes ? 2 : 1);
        Charge(6, 0, clocks - ((cycles - 1) * BusClocks));
        int first = Math.Min(bytes, 4);
        ulong value = (ulong)Read(address, first, space, locked: false) << (64 - (first * 8));
        if (isLong)
        {
            _clocks += BusClocks;
            value |= (ulong)Read(address + 4, size: 1, space, locked: false) << 24;
        }

        uint field = (uint)(value << start >> 32) & mask;
        if (!changes) { return field; }

        uint changed = ChangeField(operation, field, mask, _registers[register] << (32 - width));
        ulong wideMask = (ulong)mask << 32 >> start;
        value = (value & ~wideMask) | ((ulong)changed << 32 >> start);
        _clocks += BusClocks;
        Write(address, (uint)(value >> (64 - (first * 8))), first);
        if (isLong)
        {
            _clocks += BusClocks;
            Write(address + 4, (uint)(value >> 24) & 0xFF, size: 1);
        }

        return operation == 7 ? changed : field;
    }
}
