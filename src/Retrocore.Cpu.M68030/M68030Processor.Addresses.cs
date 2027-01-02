// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using static Retrocore.Cpu.M68030.M68030AddressTiming;

namespace Retrocore.Cpu.M68030;

public sealed partial class M68030Processor<TBus>
{
    // The mode field's values.
    private const int DataDirect = 0;
    private const int AddressDirect = 1;
    private const int PostincrementMode = 3;
    private const int PredecrementMode = 4;
    private const int OtherMode = 7;

    // The register field's value for immediate data, with OtherMode.
    private const int ImmediateData = 4;

    // The line of the timing tables that the last address has, and the function code of an operand there: program
    // space for one relative to the PC.
    private int _mode;
    private bool _isProgramAddress;

    // Works out the address of an operand in memory, and changes an address register that is incremented or
    // decremented.
    private uint Address(int mode, int register, int size)
    {
        _isProgramAddress = false;
        switch (mode)
        {
            case 2:
                _mode = Indirect;
                return _registers[8 + register];
            case PostincrementMode:
            {
                _mode = Postincrement;
                uint address = _registers[8 + register];
                ChangeAddress(register, address + Adjustment(register, size));
                return address;
            }

            case PredecrementMode:
            {
                _mode = Predecrement;
                uint address = _registers[8 + register] - Adjustment(register, size);
                ChangeAddress(register, address);
                return address;
            }

            case 5:
                _mode = Displacement;
                return _registers[8 + register] + SignExtendWord(FetchWord());
            case 6:
                return IndexedAddress(_registers[8 + register]);
        }

        switch (register)
        {
            case 0:
                _mode = AbsoluteWord;
                return SignExtendWord(FetchWord());
            case 1:
                _mode = AbsoluteLong;
                return FetchLong();
            case 2:
            {
                // Relative to the extension word.
                _mode = Displacement;
                _isProgramAddress = true;
                uint pc = _pc;
                return pc + SignExtendWord(FetchWord());
            }

            default:
                _isProgramAddress = true;
                return IndexedAddress(_pc);
        }
    }

    // A7 stays even: a byte moves it by two.
    private static uint Adjustment(int register, int size) => size == 1 && register == 7 ? 2u : (uint)size;

    // An address with an index, in the brief or the full format (2.2). The program counter is that of the extension
    // word.
    private uint IndexedAddress(uint register)
    {
        uint extension = FetchWord();
        uint index = _registers[(int)(extension >> 12)];
        if ((extension & 0x800) == 0) { index = SignExtendWord(index); }
        index <<= (int)(extension >> 9) & 3;
        if ((extension & 0x100) == 0)
        {
            _mode = Brief;
            return register + index + (uint)(sbyte)extension;
        }

        return FullAddress(register, index, extension);
    }

    private uint FullAddress(uint register, uint index, uint extension)
    {
        bool suppressed = (extension & 0x80) != 0;
        bool hasIndex = (extension & 0x40) == 0;
        if (suppressed) { register = 0; }
        if (!hasIndex) { index = 0; }

        int size = (int)(extension >> 4) & 3;
        uint displacement = size switch
        {
            2 => SignExtendWord(FetchWord()),
            3 => FetchLong(),
            _ => 0
        };

        int indirection = (int)extension & 7;
        uint outer = (indirection & 3) switch
        {
            2 => SignExtendWord(FetchWord()),
            3 => FetchLong(),
            _ => 0
        };

        bool isWordFromRegister = size == 2 && !suppressed;
        if (indirection == 0)
        {
            _mode = !isWordFromRegister ? FullBase + (Math.Max(size - 1, 0) * 4) : hasIndex ? Full + 1 : Full;
            return register + displacement + index;
        }

        int line = Math.Max((indirection & 3) - 1, 0);
        _mode = (isWordFromRegister ? Full + 2 : FullBase + 1 + (Math.Max(size - 1, 0) * 4)) + line;
        int space = _isProgramAddress ? ProgramSpace : DataSpace;
        bool postindexed = (indirection & 4) != 0;
        uint pointer = register + displacement + (postindexed ? 0 : index);

        // The pointer and the operand both come from program space when the base is the PC. The manual doesn't say;
        // it gives the address a program space reference as a whole.
        //
        // The address's clocks are counted when it is all known, and the head of them is over before this read.
        int head = M68030AddressTiming.Clocks[Fetch + _mode] & 0xFF;
        int before = head - Math.Min(head, _tail) + BusClocks;
        _clocks += before;
        uint indirect = Read(pointer, size: 4, space, locked: false);
        _clocks -= before;
        return indirect + (postindexed ? index : 0) + outer;
    }

    // Counts an address's clocks. Where the operation's head counts as part of the address's, it is given here.
    private void ChargeAddress(int column, int operationHead)
    {
        int entry = M68030AddressTiming.Clocks[column + _mode];
        int head = entry & 0xFF;
        if ((entry & (1 << 24)) != 0) { head += operationHead; }
        Charge(head, entry >> 8 & 0xFF, entry >> 16 & 0xFF);
    }

    // Works out an address and counts the clocks for it.
    private uint CalculateAddress(uint opcode, int size, int column, int operationHead)
    {
        uint address = Address((int)(opcode >> 3) & 7, (int)opcode & 7, size);
        ChargeAddress(column, operationHead);
        return address;
    }

    // Reads the operand of an addressing mode, and counts the clocks for its address and the read. A word or byte
    // comes with zeros above it. Keeps the address in _operandAddress for an instruction that writes the result back.
    private uint FetchOperand(int mode, int register, int size, int column, int operationHead)
    {
        if (mode <= AddressDirect)
        {
            // Fetching a register takes no time, and the operation still runs in the tail before it.
            if (column != Fetch)
            {
                _mode = Register;
                ChargeAddress(column, operationHead);
            }

            return _registers[(mode << 3) + register] & SizeMask(size);
        }

        if (mode == OtherMode && register == ImmediateData)
        {
            uint value = size == 4 ? FetchLong() : FetchWord() & SizeMask(size);
            _mode = size == 4 ? ImmediateLong : ImmediateWord;
            ChargeAddress(column, operationHead);
            return value;
        }

        uint address = Address(mode, register, size);
        ChargeAddress(column, operationHead);
        _operandAddress = address;
        int space = _isProgramAddress ? ProgramSpace : DataSpace;
        uint operand = Read(address, size, space, locked: false);
        if (_usedBus)
        {
            // Wait states lengthen the tail (11.5, rules 1a and 1c).
            _tail += _waited;
        }
        else if (_tail != 0)
        {
            // What the data cache has shortens it (11.4).
            int saved = Math.Max(_tail - 1, 1);
            _tail -= saved;
            _clocks -= saved;
        }

        return operand;
    }

    private uint _operandAddress;

    private uint FetchOperand(uint opcode, int size, int column = Fetch, int operationHead = 0) =>
        FetchOperand((int)(opcode >> 3) & 7, (int)opcode & 7, size, column, operationHead);

    // Changes an address register while the instruction may still fail, keeping what it was.
    private void ChangeAddress(int register, uint value)
    {
        _undo[_undoCount & 3] = (8 + register, _registers[8 + register]);
        _undoCount++;
        _registers[8 + register] = value;
    }

    private static uint SignExtendWord(uint value) => (uint)(short)value;

    private static uint SignExtend(uint value, int size) => size switch
    {
        1 => (uint)(sbyte)value,
        2 => (uint)(short)value,
        _ => value
    };

    // The bits of a byte, a word or a long.
    private static uint SizeMask(int size) => uint.MaxValue >> (32 - (size * 8));
}
