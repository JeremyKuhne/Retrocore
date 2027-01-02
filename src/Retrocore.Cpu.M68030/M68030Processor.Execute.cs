// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;
using static Retrocore.Cpu.M68030.M68030AddressTiming;

namespace Retrocore.Cpu.M68030;

public sealed partial class M68030Processor<TBus>
{
    // Runs an instruction whose opcode word has been taken from the pipe.
    private void Execute(uint opcode)
    {
        switch (M68030Decoder.Operations[opcode])
        {
            case M68030Operation.Move:
                Move(opcode);
                break;
            case M68030Operation.MoveAddress:
                MoveAddress(opcode);
                break;
            case M68030Operation.MoveQuick:
                MoveQuick(opcode);
                break;
            case M68030Operation.Branch:
                Branch(opcode);
                break;
            case M68030Operation.DecrementAndBranch:
                DecrementAndBranch(opcode);
                break;
            case M68030Operation.BranchToSubroutine:
                BranchToSubroutine(opcode);
                break;
            case M68030Operation.OperateToData:
                OperateToData(opcode);
                break;
            case M68030Operation.OperateFromData:
                OperateFromData(opcode);
                break;
            case M68030Operation.OperateToAddress:
                OperateToAddress(opcode);
                break;
            case M68030Operation.AddQuick:
                AddQuick(opcode);
                break;
            case M68030Operation.ImmediateOperation:
                ImmediateOperation(opcode);
                break;
            case M68030Operation.Test:
                Test(opcode);
                break;
            case M68030Operation.Clear:
                Clear(opcode);
                break;
            case M68030Operation.LoadAddress:
                LoadAddress(opcode);
                break;
            case M68030Operation.PushAddress:
                PushAddress(opcode);
                break;
            case M68030Operation.Shift:
                Shift(opcode);
                break;
            case M68030Operation.ShiftMemory:
                ShiftMemory(opcode);
                break;
            case M68030Operation.Bit:
                Bit(opcode);
                break;
            case M68030Operation.BitField:
                BitField(opcode);
                break;
            case M68030Operation.JumpToSubroutine:
                JumpToSubroutine(opcode);
                break;
            case M68030Operation.Jump:
                JumpTo(opcode);
                break;
            case M68030Operation.Return:
                Return();
                break;
            case M68030Operation.ReturnAndDeallocate:
                ReturnAndDeallocate();
                break;
            case M68030Operation.ReturnAndRestore:
                ReturnAndRestore();
                break;
            case M68030Operation.ReturnFromException:
                ReturnFromException();
                break;
            case M68030Operation.Link:
                Link(opcode);
                break;
            case M68030Operation.Unlink:
                Unlink(opcode);
                break;
            case M68030Operation.StoreRegisters:
                StoreRegisters(opcode);
                break;
            case M68030Operation.LoadRegisters:
                LoadRegisters(opcode);
                break;
            case M68030Operation.SetOnCondition:
                SetOnCondition(opcode);
                break;
            case M68030Operation.SignExtend:
                SignExtendData(opcode);
                break;
            case M68030Operation.Swap:
                Swap(opcode);
                break;
            case M68030Operation.Negate:
            case M68030Operation.NegateExtended:
            case M68030Operation.Not:
                Negate(opcode);
                break;
            case M68030Operation.OperateExtended:
                OperateExtended(opcode);
                break;
            case M68030Operation.OperateDecimal:
                OperateDecimal(opcode);
                break;
            case M68030Operation.NegateDecimal:
                NegateDecimal(opcode);
                break;
            case M68030Operation.CompareMemory:
                CompareMemory(opcode);
                break;
            case M68030Operation.Multiply:
                Multiply(opcode);
                break;
            case M68030Operation.MultiplyLong:
                MultiplyLong(opcode);
                break;
            case M68030Operation.Divide:
                Divide(opcode);
                break;
            case M68030Operation.DivideLong:
                DivideLong(opcode);
                break;
            case M68030Operation.Exchange:
                Exchange(opcode);
                break;
            case M68030Operation.Pack:
                Pack(opcode);
                break;
            case M68030Operation.Unpack:
                Unpack(opcode);
                break;
            case M68030Operation.ImmediateToStatus:
                ImmediateToStatus(opcode);
                break;
            case M68030Operation.MoveFromStatus:
                MoveFromStatus(opcode);
                break;
            case M68030Operation.MoveToConditionCodes:
                MoveToConditionCodes(opcode);
                break;
            case M68030Operation.MoveToStatus:
                MoveToStatus(opcode);
                break;
            case M68030Operation.MoveUserStack:
                MoveUserStack(opcode);
                break;
            case M68030Operation.MoveControl:
                MoveControl(opcode);
                break;
            case M68030Operation.MoveSpace:
                MoveSpace(opcode);
                break;
            case M68030Operation.MovePeripheral:
                MovePeripheral(opcode);
                break;
            case M68030Operation.TestAndSet:
                TestAndSet(opcode);
                break;
            case M68030Operation.CompareAndSwap:
                CompareAndSwap(opcode);
                break;
            case M68030Operation.CompareAndSwapPair:
                CompareAndSwapPair(opcode);
                break;
            case M68030Operation.CompareBounds:
                CompareBounds(opcode);
                break;
            case M68030Operation.Check:
                Check(opcode);
                break;
            case M68030Operation.Trap:
                // A frame of four words: the next instruction's address.
                Charge(0, 0, 18 - FrameClocks(4));
                TakeException(TrapVector + (opcode & 15), _pc, format: 0);
                break;
            case M68030Operation.TrapOnOverflow:
                TrapIf((int)_v < 0, extraWords: 0);
                break;
            case M68030Operation.TrapOnCondition:
                TrapOnCondition(opcode);
                break;
            case M68030Operation.Breakpoint:
                Breakpoint(opcode);
                break;
            case M68030Operation.ResetDevices:
                if (!IsPrivileged()) { break; }
                Charge(0, 0, 518);
                _coprocessor?.Reset();
                DevicesReset?.Invoke();
                break;
            case M68030Operation.NoOperation:
                // Waits until the bus has done what it was given (MC68030UM 7.6).
                Charge(0, 0, 2);
                _clocks = Math.Max(_clocks, _busFree);
                break;
            case M68030Operation.Stop:
                Stop();
                break;
            case M68030Operation.LineA:
                TakeUnimplemented(LineAVector);
                break;
            case M68030Operation.LineF:
                ExecuteTranslation(opcode);
                break;
            default:
                TakeUnimplemented(IllegalVector);
                break;
        }
    }

    // A condition code field's condition.
    private bool Condition(uint condition) => (condition & 15) switch
    {
        0 => true,
        1 => false,
        2 => _c == 0 && _z != 0,
        3 => _c != 0 || _z == 0,
        4 => _c == 0,
        5 => _c != 0,
        6 => _z != 0,
        7 => _z == 0,
        8 => (int)_v >= 0,
        9 => (int)_v < 0,
        10 => (int)_n >= 0,
        11 => (int)_n < 0,
        12 => (int)(_n ^ _v) >= 0,
        13 => (int)(_n ^ _v) < 0,
        14 => (int)(_n ^ _v) >= 0 && _z != 0,
        _ => (int)(_n ^ _v) < 0 || _z == 0
    };

    // The size field that most instructions have, as bytes.
    private static int OperandSize(uint opcode) => 1 << ((int)(opcode >> 6) & 3);

    private static int Upper(uint opcode) => (int)(opcode >> 9) & 7;

    private static bool IsRegister(uint opcode) => (opcode & 0x30) == 0;

    // Sets N and Z from a result, and clears V and C.
    private void SetLogicFlags(uint value, int size)
    {
        uint top = value << ((4 - size) * 8);
        _n = top;
        _z = top;
        _v = 0;
        _c = 0;
    }

    // Changes the low bytes of a data register.
    private void WriteData(int register, uint value, int size)
    {
        ref uint data = ref _registers[register & 7];
        uint mask = SizeMask(size);
        data = (data & ~mask) | (value & mask);
    }

    private void Move(uint opcode)
    {
        // The size field is the byte's 1, the word's 3 or the long's 2.
        int size = (opcode >> 12) switch { 1 => 1, 3 => 2, _ => 4 };
        uint value = FetchOperand(opcode, size);
        int mode = (int)(opcode >> 6) & 7;
        bool fromRegister = IsRegister(opcode);
        if (mode == DataDirect)
        {
            if (fromRegister) { Charge(2, 0, 2); } else { Charge(0, 0, 2); }
            WriteData(Upper(opcode), value, size);
        }
        else
        {
            uint address = Address(mode, Upper(opcode), size);
            if (!fromRegister || _mode > Predecrement)
            {
                ChargeAddress(M68030AddressTiming.Move, 0);
            }
            else if (_mode == Predecrement)
            {
                Charge(0, 2, 4);
            }
            else
            {
                Charge(0, 1, 3);
            }

            Write(address, value, size);
        }

        SetLogicFlags(value, size);
    }

    private void MoveAddress(uint opcode)
    {
        int size = opcode >> 12 == 3 ? 2 : 4;
        uint value = FetchOperand(opcode, size);
        if (IsRegister(opcode)) { Charge(2, 0, 2); } else { Charge(0, 0, 2); }
        _registers[8 + Upper(opcode)] = SignExtend(value, size);
    }

    private void MoveQuick(uint opcode)
    {
        Charge(2, 0, 2);
        uint value = (uint)(sbyte)opcode;
        _registers[Upper(opcode)] = value;
        SetLogicFlags(value, size: 4);
    }

    private void Test(uint opcode)
    {
        int size = OperandSize(opcode);
        uint value = FetchOperand(opcode, size);
        Charge(0, 0, 2);
        SetLogicFlags(value, size);
    }

    private void Clear(uint opcode)
    {
        int size = OperandSize(opcode);
        if (IsRegister(opcode))
        {
            Charge(2, 0, 2);
            WriteData((int)opcode, 0, size);
        }
        else
        {
            uint address = CalculateAddress(opcode, size, Calculate, operationHead: 0);
            Charge(0, 1, 3);
            Write(address, 0, size);
        }

        SetLogicFlags(0, size);
    }

    private void LoadAddress(uint opcode)
    {
        uint address = CalculateAddress(opcode, size: 4, Calculate, operationHead: 2);
        Charge(2, 0, 2);
        _registers[8 + Upper(opcode)] = address;
    }

    private void PushAddress(uint opcode)
    {
        uint address = CalculateAddress(opcode, size: 4, Calculate, operationHead: 0);
        Charge(0, 2, 4);
        Push(address);
    }

    // Writes a long below the stack pointer, and then moves the pointer to it.
    private void Push(uint value)
    {
        uint address = _registers[A7] - 4;
        Write(address, value, size: 4);
        _registers[A7] = address;
    }

    private void Exchange(uint opcode)
    {
        Charge(4, 0, 4);
        int first = Upper(opcode) + ((opcode & 0xF8) == 0x48 ? 8 : 0);
        int second = (int)(opcode & 15);
        (_registers[first], _registers[second]) = (_registers[second], _registers[first]);
    }

    private void Swap(uint opcode)
    {
        Charge(4, 0, 4);
        ref uint data = ref _registers[(int)opcode & 7];
        data = BitOperations.RotateLeft(data, 16);
        SetLogicFlags(data, size: 4);
    }

    // EXT.W, EXT.L and EXTB.L, which are opcode modes 2, 3 and 7.
    private void SignExtendData(uint opcode)
    {
        Charge(4, 0, 4);
        int register = (int)opcode & 7;
        uint value = _registers[register];
        int mode = (int)(opcode >> 6) & 7;
        value = mode == 3 ? (uint)(short)value : (uint)(sbyte)value;
        int size = mode == 2 ? 2 : 4;
        WriteData(register, value, size);
        SetLogicFlags(value, size);
    }

    private void Link(uint opcode)
    {
        bool isLong = (opcode & 0x600) == 0;
        uint displacement = isLong ? FetchLong() : SignExtendWord(FetchWord());
        if (isLong) { Charge(2, 0, 6); } else { Charge(0, 0, 4); }
        int register = 8 + ((int)opcode & 7);
        uint frame = _registers[A7] - 4;

        // LINK A7 stores A7 as it is once it is decremented.
        Write(frame, register == A7 ? frame : _registers[register], size: 4);
        _registers[register] = frame;
        _registers[A7] = frame + displacement;
    }

    private void Unlink(uint opcode)
    {
        Charge(0, 0, 5);
        int register = 8 + ((int)opcode & 7);
        uint frame = _registers[register];
        uint value = Read(frame, size: 4);
        _registers[A7] = frame + 4;
        _registers[register] = value;
    }

    // MOVEM to memory. What is done already, if a bus fault stopped the instruction, is in _progress.
    private void StoreRegisters(uint opcode)
    {
        uint list = FetchWord();
        int size = (opcode & 0x40) != 0 ? 4 : 2;
        int mode = (int)(opcode >> 3) & 7;
        bool descends = mode == PredecrementMode;
        uint address;
        if (descends)
        {
            _mode = Predecrement;
            address = _registers[8 + ((int)opcode & 7)];
            ChargeAddress(CalculateWord, 2);
        }
        else
        {
            address = CalculateAddress(opcode, size, CalculateWord, 2);
        }

        Charge(2, 0, 4);
        int done = _progress;
        int count = 0;
        while (list != 0)
        {
            int bit = BitOperations.TrailingZeroCount(list);
            list &= list - 1;
            if (descends) { address -= (uint)size; }
            if (count++ >= done)
            {
                // Each write waits for the bus (11.6.7), which a loop timed on the chip shows for the last one too.
                _clocks = Math.Max(_clocks, _busFree) + BusClocks;
                int register = descends ? 15 - bit : bit;
                uint value = _registers[register];

                // The address register itself goes out as if one register had been stored (MC68030UM 3.3, MOVEM).
                if (descends && register == 8 + ((int)opcode & 7)) { value -= (uint)size; }
                Write(address, value, size);
                FinishRegister(count);
            }

            if (!descends) { address += (uint)size; }
        }

        if (descends) { _registers[8 + ((int)opcode & 7)] = address; }
    }

    // A register of MOVEM is done: the next one's bus cycle is the same step again, and a real one.
    private void FinishRegister(int count)
    {
        _step--;
        _replay = Math.Min(_replay, _step);
        _progress = count;
    }

    private void LoadRegisters(uint opcode)
    {
        uint list = FetchWord();
        int size = (opcode & 0x40) != 0 ? 4 : 2;
        int mode = (int)(opcode >> 3) & 7;
        uint address;
        if (mode == PostincrementMode)
        {
            _mode = Postincrement;
            _isProgramAddress = false;
            address = _registers[8 + ((int)opcode & 7)];
            ChargeAddress(CalculateWord, 2);
        }
        else
        {
            address = CalculateAddress(opcode, size, CalculateWord, 2);
        }

        // The registers loaded before a fault stay loaded, so the address they may have been in is kept.
        address = Remember(address);
        int space = _isProgramAddress ? ProgramSpace : DataSpace;
        Charge(2, 0, 8);
        int done = _progress;
        int count = 0;
        while (list != 0)
        {
            int register = BitOperations.TrailingZeroCount(list);
            list &= list - 1;
            if (count++ >= done)
            {
                // Two wait states fit in the four clocks a register takes (11.6.7).
                _clocks += BusClocks;
                uint value = Read(address, size, space, locked: false);
                _clocks += Math.Max(2 - _waited, 0);
                _registers[register] = SignExtend(value, size);
                FinishRegister(count);
            }

            address += (uint)size;
        }

        // The address register keeps the address, even if the list has it. Section 3 says that it gets what was loaded
        // and the operand's length, which Motorola's later Programmer's Reference Manual doesn't.
        if (mode == PostincrementMode) { _registers[8 + ((int)opcode & 7)] = address; }
    }

    private void MovePeripheral(uint opcode)
    {
        uint address = _registers[8 + ((int)opcode & 7)] + SignExtendWord(FetchWord());
        int bytes = (opcode & 0x40) != 0 ? 4 : 2;
        int further = (bytes - 1) * BusClocks;
        int register = Upper(opcode);
        if ((opcode & 0x80) != 0)
        {
            Charge(4, 0, 6 + (bytes * 2) - further);
            for (int i = bytes - 1; i >= 0; i--)
            {
                Write(address, _registers[register] >> (i * 8) & 0xFF, size: 1);
                address += 2;
                if (i != 0) { _clocks += BusClocks; }
            }

            return;
        }

        Charge(2, 0, 6 + (bytes * 2) - further);
        uint value = 0;
        for (int i = bytes - 1; i >= 0; i--)
        {
            value = (value << 8) | Read(address, size: 1);
            address += 2;
            if (i != 0) { _clocks += BusClocks; }
        }

        WriteData(register, value, bytes);
    }

    // Branches count from the word after the opcode.
    private void Branch(uint opcode)
    {
        uint start = _pc;
        uint displacement = BranchDisplacement(opcode);
        if (Condition(opcode >> 8))
        {
            Charge(6, 0, 6);
            Jump(start + displacement);
        }
        else if (_pc == start)
        {
            Charge(4, 0, 4);
        }
        else
        {
            Charge(6, 0, 6);
        }
    }

    private uint BranchDisplacement(uint opcode) => (opcode & 0xFF) switch
    {
        0 => SignExtendWord(FetchWord()),
        0xFF => FetchLong(),
        uint value => (uint)(sbyte)value
    };

    private void BranchToSubroutine(uint opcode)
    {
        uint start = _pc;
        uint displacement = BranchDisplacement(opcode);
        Charge(2, 0, 6);
        Push(_pc);
        Jump(start + displacement);
    }

    private void DecrementAndBranch(uint opcode)
    {
        uint start = _pc;
        uint displacement = SignExtendWord(FetchWord());
        if (Condition(opcode >> 8))
        {
            Charge(6, 0, 6);
            return;
        }

        int register = (int)opcode & 7;
        uint count = _registers[register] - 1 & 0xFFFF;
        WriteData(register, count, size: 2);
        if (count == 0xFFFF)
        {
            Charge(10, 0, 10);
            return;
        }

        Charge(6, 0, 6);
        Jump(start + displacement);
    }

    private void JumpTo(uint opcode)
    {
        uint address = CalculateAddress(opcode, size: 4, M68030AddressTiming.Jump, operationHead: 4);
        Charge(4, 0, 4);
        Jump(address);
    }

    private void JumpToSubroutine(uint opcode)
    {
        uint address = CalculateAddress(opcode, size: 4, M68030AddressTiming.Jump, operationHead: 0);
        Charge(0, 0, 4);
        Push(_pc);
        Jump(address);
    }

    private void Return()
    {
        Charge(1, 0, 9);
        uint target = Read(_registers[A7], size: 4);
        _registers[A7] += 4;
        Jump(target);
    }

    private void ReturnAndDeallocate()
    {
        uint displacement = SignExtendWord(FetchWord());
        Charge(2, 0, 10);
        uint target = Read(_registers[A7], size: 4);
        _registers[A7] += 4 + displacement;
        Jump(target);
    }

    private void ReturnAndRestore()
    {
        uint stack = _registers[A7];
        Charge(1, 0, 12 - BusClocks);
        uint conditionCodes = Read(stack, size: 2);
        _clocks += BusClocks;
        uint target = Read(stack + 2, size: 4);
        ConditionCodes = conditionCodes;
        _registers[A7] = stack + 6;
        Jump(target);
    }

    private void SetOnCondition(uint opcode)
    {
        uint value = Condition(opcode >> 8) ? 0xFFu : 0;
        if (IsRegister(opcode))
        {
            Charge(4, 0, 4);
            WriteData((int)opcode, value, size: 1);
            return;
        }

        uint address = CalculateAddress(opcode, size: 1, Calculate, operationHead: 0);
        Charge(0, 1, 5);
        Write(address, value, size: 1);
    }

    private void TestAndSet(uint opcode)
    {
        if (IsRegister(opcode))
        {
            Charge(4, 0, 4);
            uint data = _registers[(int)opcode & 7];
            SetLogicFlags(data, size: 1);
            WriteData((int)opcode, data | 0x80, size: 1);
            return;
        }

        uint address = CalculateAddress(opcode, size: 1, Calculate, operationHead: 3);
        Charge(3, 0, 12 - BusClocks);
        uint value = Read(address, size: 1, DataSpace, locked: true);
        _clocks += BusClocks;
        WriteLocked(address, value | 0x80, size: 1);
        SetLogicFlags(value, size: 1);
    }

    private void CompareAndSwap(uint opcode)
    {
        uint extension = FetchWord();
        int size = 1 << ((int)((opcode >> 9) & 3) - 1);
        uint address = CalculateAddress(opcode, size, CalculateWord, operationHead: 1);
        Charge(1, 0, 11);
        uint value = Read(address, size, DataSpace, locked: true);
        int compared = (int)extension & 7;
        uint expected = _registers[compared] & SizeMask(size);
        if (value == expected)
        {
            _clocks += BusClocks;
            WriteLocked(address, _registers[(int)(extension >> 6) & 7], size);
            SetCompareFlags(expected, value, size);
            return;
        }

        SetCompareFlags(expected, value, size);
        WriteData(compared, value, size);
    }

    private void CompareAndSwapPair(uint opcode)
    {
        uint first = FetchWord();
        uint second = FetchWord();
        int size = (opcode & 0x200) != 0 ? 4 : 2;
        uint address1 = _registers[(int)(first >> 12)];
        uint address2 = _registers[(int)(second >> 12)];
        int compared1 = (int)first & 7;
        int compared2 = (int)second & 7;
        Charge(2, 0, 24 - (3 * BusClocks));
        uint value1 = Read(address1, size, DataSpace, locked: true);
        _clocks += BusClocks;
        uint value2 = Read(address2, size, DataSpace, locked: true);
        uint expected1 = _registers[compared1] & SizeMask(size);
        uint expected2 = _registers[compared2] & SizeMask(size);
        bool same1 = value1 == expected1;
        _clocks += BusClocks;
        if (same1 && value2 == expected2)
        {
            WriteLocked(address1, _registers[(int)(first >> 6) & 7], size);
            _clocks += BusClocks;
            WriteLocked(address2, _registers[(int)(second >> 6) & 7], size);
            SetCompareFlags(expected2, value2, size);
            return;
        }

        // The flags are the first comparison that fails'.
        _clocks += BusClocks;
        if (same1) { SetCompareFlags(expected2, value2, size); } else { SetCompareFlags(expected1, value1, size); }
        WriteData(compared2, value2, size);
        WriteData(compared1, value1, size);
    }

    // CMP2 and CHK2: whether a register lies between the two bounds in memory.
    private void CompareBounds(uint opcode)
    {
        uint extension = FetchWord();
        int size = 1 << ((int)(opcode >> 9) & 3);
        uint lower = FetchOperand(opcode, size, M68030AddressTiming.FetchWord, operationHead: 2);
        bool traps = (extension & 0x800) != 0;
        Charge(2, 0, traps ? 18 : 20);
        int space = _isProgramAddress ? ProgramSpace : DataSpace;
        uint upper = Read(_operandAddress + (uint)size, size, space, locked: false);
        uint value = _registers[(int)(extension >> 12)];
        bool isAddress = (extension & 0x8000) != 0;
        if (isAddress)
        {
            // The bounds are sign-extended, and the whole register compared.
            lower = SignExtend(lower, size);
            upper = SignExtend(upper, size);
        }
        else
        {
            value &= SizeMask(size);
        }

        uint mask = isAddress ? uint.MaxValue : SizeMask(size);
        bool outside = (value - lower & mask) > (upper - lower & mask);
        _z = value == lower || value == upper ? 0u : 1;
        _c = outside ? 1u : 0;
        if (traps && outside)
        {
            _clocks += 40 - 18 - FrameClocks(6);
            TakeException(CheckVector, _pc, format: 2);
        }
    }

    private void Check(uint opcode)
    {
        int size = (opcode & 0x80) != 0 ? 2 : 4;
        uint bound = SignExtend(FetchOperand(opcode, size), size);
        uint value = SignExtend(_registers[Upper(opcode)], size);
        bool isNegative = (int)value < 0;
        bool outside = isNegative || (int)value > (int)bound;
        bool fromRegister = IsRegister(opcode);
        if (!outside)
        {
            if (fromRegister) { Charge(8, 0, 8); } else { Charge(0, 0, 8); }
            return;
        }

        _n = isNegative ? uint.MaxValue : 0;
        if (fromRegister) { Charge(4, 0, 28 - FrameClocks(6)); } else { Charge(0, 0, 28 - FrameClocks(6)); }
        TakeException(CheckVector, _pc, format: 2);
    }

    private void TrapOnCondition(uint opcode)
    {
        int words = ((int)opcode & 7) switch { 2 => 1, 3 => 2, _ => 0 };
        for (int i = 0; i < words; i++) { _ = FetchWord(); }
        TrapIf(Condition(opcode >> 8), words);
    }

    private void TrapIf(bool taken, int extraWords)
    {
        if (!taken)
        {
            int clocks = 4 + (extraWords * 2);
            Charge(clocks, 0, clocks);
            return;
        }

        int head = extraWords switch { 0 => 2, 1 => 5, _ => 6 };
        Charge(head, 0, 22 + (extraWords * 2) - FrameClocks(6));
        TakeException(TrapOnConditionVector, _pc, format: 2);
    }

    private void Bit(uint opcode)
    {
        bool isImmediate = (opcode & 0x100) == 0;
        uint number = isImmediate ? FetchWord() : _registers[Upper(opcode)];
        int operation = (int)(opcode >> 6) & 3;
        if (IsRegister(opcode))
        {
            int clocks = operation == 0 ? 4 : 6;
            Charge(clocks, 0, clocks);
            ref uint data = ref _registers[(int)opcode & 7];
            uint bit = 1u << (int)(number & 31);
            _z = data & bit;
            data = ChangeBit(data, bit, operation);
            return;
        }

        uint value = FetchOperand(opcode, size: 1, isImmediate ? M68030AddressTiming.FetchWord : Fetch);
        uint mask = 1u << (int)(number & 7);
        Charge(0, 0, operation == 0 ? 4 : 6);
        if (operation != 0) { Write(_operandAddress, ChangeBit(value, mask, operation), size: 1); }
        _z = value & mask;
    }

    private static uint ChangeBit(uint value, uint bit, int operation) => operation switch
    {
        0 => value,
        1 => value ^ bit,
        2 => value & ~bit,
        _ => value | bit
    };
}
