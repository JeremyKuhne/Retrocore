// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I8086;

public sealed partial class I8086Processor<TBus>
{
    // The registers as instructions number them.
    private const int AX = 0;
    private const int CX = 1;
    private const int DX = 2;
    private const int BX = 3;
    private const int SP = 4;
    private const int BP = 5;
    private const int SI = 6;
    private const int DI = 7;
    private const int ES = 0;
    private const int CS = 1;
    private const int SS = 2;
    private const int DS = 3;

    // Gives the execution unit its clock.
    private void RunExecution()
    {
        _state.AtBoundary = false;
        if (_state.WaitingForBus) { return; }
        if (_state.Delay != 0)
        {
            _state.Delay--;
            return;
        }

        switch (_state.Phase)
        {
            case I8086Phase.FirstByte:
                TakeFirstByte();
                return;
            case I8086Phase.Decode:
                Decode();
                return;
            case I8086Phase.Address:
                FindOperand();
                return;
            case I8086Phase.Execute:
                Execute();
                return;
            case I8086Phase.Interrupt:
                Interrupt();
                return;
            case I8086Phase.Acknowledge:
                Acknowledge();
                return;
            case I8086Phase.Halted:
                Halted();
                return;
        }
    }

    // Goes on to the next step after a number of clocks.
    private void Next(int clocks)
    {
        _state.Step++;
        _state.Delay = (ushort)(clocks - 1);
    }

    private void GoTo(int step, int clocks)
    {
        _state.Step = (byte)step;
        _state.Delay = (ushort)(clocks - 1);
    }

    private void Enter(I8086Phase phase, int step, int clocks)
    {
        _state.Phase = phase;
        GoTo(step, clocks);
    }

    // Ends the instruction. The next one's first byte leaves the queue after a number of clocks, or, with none, in this
    // one.
    private void Finish(int clocks)
    {
        _state.Phase = I8086Phase.FirstByte;
        if (clocks == 0)
        {
            TakeFirstByte();
            return;
        }

        _state.Delay = (ushort)(clocks - 1);
    }

    // Takes a byte of the instruction from the queue. When there is none, the step that asked runs again next clock.
    private bool TryTake(out byte value)
    {
        value = (byte)_state.Queue;
        if (_state.QueueCount == 0) { return false; }
        _state.Queue >>= 8;
        _state.QueueCount--;
        _state.InstructionPointer++;
        _state.QueueByte = value;
        _state.QueueOperation = I8086QueueOperation.SubsequentByte;
        return true;
    }

    // Asks for a read. The next step runs in its T4, or a number of clocks later.
    private void Read(int segment, int offset, bool word, int clocks = 0) =>
        Request(I8086BusCycle.MemoryRead, segment, offset, word, clocks);

    // Asks for a write. The next step runs in its last T3 or Tw, or a number of clocks later.
    private void Write(int segment, int offset, bool word, int value, int clocks = 0)
    {
        _state.Operand = (ushort)value;
        Request(I8086BusCycle.MemoryWrite, segment, offset, word, clocks);
    }

    private void Request(I8086BusCycle cycle, int segment, int offset, bool word, int clocks)
    {
        _state.Request = cycle;
        _state.RequestSegment = (I8086Segment)segment;
        _state.RequestBase = _state.Segments[segment];
        _state.RequestOffset = (ushort)offset;
        _state.RequestWord = word;
        _state.WaitingForBus = true;
        _state.RequestIsNew = true;
        _state.Step++;
        _state.Delay = (ushort)clocks;
    }

    // Asks for a cycle outside any segment, at a port or a vector or to acknowledge an interrupt. S4 and S3 say CS.
    private void RequestAbsolute(I8086BusCycle cycle, int address, bool word)
    {
        Request(cycle, CS, address, word, 0);
        _state.RequestBase = 0;
    }

    private void Push(int value, bool word = true)
    {
        _state.Registers[SP] -= 2;
        Write(SS, _state.Registers[SP], word, value);
    }

    private void Pop(int clocks = 0)
    {
        Read(SS, _state.Registers[SP], word: true, clocks);
        _state.Registers[SP] += 2;
    }

    // Empties the queue and starts to fetch from CS:IP.
    private void FlushQueue(int instructionPointer)
    {
        _state.InstructionPointer = (ushort)instructionPointer;
        _state.FetchPointer = (ushort)instructionPointer;
        _state.Queue = 0;
        _state.QueueCount = 0;
        _state.Suspended = false;
        _state.QueueOperation = I8086QueueOperation.Flush;
    }

    private void ClearPrefixes()
    {
        _state.HasOverride = false;
        _state.Repeat = 0;
        _state.Locked = false;
    }

    // Takes the next instruction's first byte, or an interrupt in its place.
    private void TakeFirstByte()
    {
        if (!_state.AfterPrefix && TryTakeInterrupt()) { return; }
        if (!TryTake(out byte value)) { return; }
        if (!_state.AfterPrefix)
        {
            ClearPrefixes();
            _state.InstructionStart = (ushort)(_state.InstructionPointer - 1);
            _state.PendingTrap = (_state.Flags & I8086Flags.Trap) != 0;
            _state.InterruptsDelayed = false;
            _state.InhibitInterrupts = false;
            _state.HardwareInterrupt = false;
            _state.IsStarting = false;
            _state.AtBoundary = true;
        }

        _state.QueueOperation = I8086QueueOperation.FirstByte;
        _state.Opcode = value;
        Enter(I8086Phase.Decode, 0, 1);
    }

    private void Decode()
    {
        switch (_state.Opcode)
        {
            case 0x26 or 0x2E or 0x36 or 0x3E:
                _state.HasOverride = true;
                _state.Override = (I8086Segment)((_state.Opcode >> 3) & 3);
                FinishPrefix();
                return;
            case 0xF0 or 0xF1:
                _state.Locked = true;
                FinishPrefix();
                return;
            case 0xF2 or 0xF3:
                _state.Repeat = _state.Opcode;
                FinishPrefix();
                return;
        }

        _state.AfterPrefix = false;
        if (!HasModRM(_state.Opcode))
        {
            _state.HasMemory = false;
            Enter(I8086Phase.Execute, 0, 1);
            Execute();
            return;
        }

        if (!TryTake(out byte modRM)) { return; }
        _state.ModRM = modRM;
        _state.HasMemory = modRM < 0xC0;
        if (!_state.HasMemory)
        {
            // The undefined register forms of the instructions that read a pointer read it at the offset the last
            // memory operand left, in the data segment.
            _state.OperandSegment = (I8086Segment)DataSegment;
            Enter(I8086Phase.Execute, 0, 1);
            Execute();
            return;
        }

        StartAddress();
    }

    private void FinishPrefix()
    {
        _state.AfterPrefix = true;
        _state.Phase = I8086Phase.FirstByte;
        _state.Delay = 0;
    }

    private static bool HasModRM(byte opcode) => opcode switch
    {
        < 0x40 => (opcode & 7) < 4,
        < 0x80 => false,
        < 0x90 => true,
        >= 0xC4 and <= 0xC7 => true,
        >= 0xD0 and <= 0xD3 => true,
        >= 0xD8 and <= 0xDF => true,
        0xF6 or 0xF7 or 0xFE or 0xFF => true,
        _ => false
    };

    // Whether an instruction with a memory operand starts by reading it.
    private static bool LoadsOperand(byte opcode) =>
        opcode is not (0x88 or 0x89 or 0x8C or 0x8D or 0x8F or 0xC6 or 0xC7);

    // Whether an instruction's operand is a word.
    private static bool HasWordOperand(byte opcode) =>
        opcode is (0x8C or 0x8E or 0xC4 or 0xC5) or >= 0xD8 and <= 0xDF || (opcode & 1) != 0;

    // Adds up the base and index registers. The time that takes depends on which they are, and a displacement adds four
    // clocks (8086 Family User's Manual, table 2-20), less what taking it from the queue overlaps.
    private void StartAddress()
    {
        const int DisplacementLow = 0;
        const int Finished = 2;

        ref I8086WordRegisters registers = ref _state.Registers;
        int mode = _state.ModRM >> 6;
        int rm = _state.ModRM & 7;
        bool direct = mode == 0 && rm == 6;
        _state.OperandOffset = direct
            ? (ushort)0
            : (ushort)(rm switch
            {
                0 => registers[BX] + registers[SI],
                1 => registers[BX] + registers[DI],
                2 => registers[BP] + registers[SI],
                3 => registers[BP] + registers[DI],
                4 => registers[SI],
                5 => registers[DI],
                6 => registers[BP],
                _ => registers[BX]
            });

        _state.OperandSegment = _state.HasOverride
            ? _state.Override
            : rm is 2 or 3 || (rm == 6 && !direct) ? I8086Segment.Stack : I8086Segment.Data;

        int clocks = direct ? 3 : rm switch { 0 or 3 => 7, 1 or 2 => 8, _ => 5 };
        if (direct || mode != 0)
        {
            Enter(I8086Phase.Address, DisplacementLow, clocks - 1);
        }
        else
        {
            Enter(I8086Phase.Address, Finished, clocks - 1);
        }
    }

    private void FindOperand()
    {
        switch (_state.Step)
        {
            case 0:
                if (!TryTake(out byte low)) { return; }
                if (_state.ModRM >> 6 == 1)
                {
                    _state.OperandOffset += (ushort)(sbyte)low;
                    GoTo(2, 4);
                    return;
                }

                _state.OperandOffset += low;
                Next(1);
                return;
            case 1:
                if (!TryTake(out byte high)) { return; }
                _state.OperandOffset += (ushort)(high << 8);
                Next(_state.ModRM >> 6 == 0 ? 2 : 3);
                return;
            case 2:
                if (!LoadsOperand(_state.Opcode))
                {
                    Enter(I8086Phase.Execute, 0, 1);
                    return;
                }

                Read((int)_state.OperandSegment, _state.OperandOffset, HasWordOperand(_state.Opcode), 1);
                return;
            case 3:
                Enter(I8086Phase.Execute, 0, 1);
                Execute();
                return;
        }
    }

    private byte GetByte(int register)
    {
        ushort value = _state.Registers[register & 3];
        return (byte)(register < 4 ? value : value >> 8);
    }

    private void SetByte(int register, int value)
    {
        ref ushort target = ref _state.Registers[register & 3];
        target = register < 4
            ? (ushort)((target & 0xFF00) | (byte)value)
            : (ushort)((target & 0xFF) | ((byte)value << 8));
    }

    private int GetRegister(int register, bool word) => word ? _state.Registers[register] : GetByte(register);

    private void SetRegister(int register, bool word, int value)
    {
        if (word)
        {
            _state.Registers[register] = (ushort)value;
        }
        else
        {
            SetByte(register, value);
        }
    }

    // The ModR/M byte's register field.
    private int RegisterField => (_state.ModRM >> 3) & 7;

    // The ModR/M operand: the register, or what was read from memory.
    private int GetOperand(bool word) =>
        !_state.HasMemory ? GetRegister(_state.ModRM & 7, word) : word ? _state.Operand : (byte)_state.Operand;

    // Writes the ModR/M operand, held in TemporaryC, back to memory, which ends the instruction.
    private void WriteBack(bool word)
    {
        Write((int)_state.OperandSegment, _state.OperandOffset, word, _state.TemporaryC);
        _state.Phase = I8086Phase.FirstByte;
    }

    // Puts a result in the ModR/M operand and ends the instruction: after some clocks for a register, or once a write
    // asked for after some clocks is done. The step after the caller's must be StoreStep.
    private void Store(bool word, int value, int registerClocks, int memoryClocks)
    {
        if (!_state.HasMemory)
        {
            SetRegister(_state.ModRM & 7, word, value);
            Finish(registerClocks);
            return;
        }

        _state.TemporaryC = (ushort)value;
        GoTo(StoreStep, memoryClocks);
    }

    // The step, in every instruction that uses Store, that writes the result to memory.
    private const int StoreStep = 15;

    private void Execute()
    {
        byte opcode = _state.Opcode;
        bool word = (opcode & 1) != 0;
        if (_state.Step == StoreStep)
        {
            WriteBack(opcode is 0x8C or 0x8F || word);
            return;
        }

        if (opcode < 0x40)
        {
            switch (opcode & 7)
            {
                case < 4:
                    ArithmeticWithRegister(opcode, word);
                    return;
                case 4 or 5:
                    ArithmeticWithAccumulator((opcode >> 3) & 7, word);
                    return;
                case 6:
                    PushValue(_state.Segments[(opcode >> 3) & 3]);
                    return;
                default:
                    if (opcode < 0x20)
                    {
                        PopSegment((opcode >> 3) & 3);
                    }
                    else
                    {
                        AdjustDecimal(opcode);
                    }

                    return;
            }
        }

        if (opcode < 0x80)
        {
            int register = opcode & 7;
            switch (opcode >> 3)
            {
                case 8:
                    _state.Registers[register] = (ushort)Increment(_state.Registers[register], word: true);
                    Finish(1);
                    return;
                case 9:
                    _state.Registers[register] = (ushort)Decrement(_state.Registers[register], word: true);
                    Finish(1);
                    return;
                case 10:
                    PushRegister(register);
                    return;
                case 11:
                    PopRegister(register);
                    return;
                default:
                    JumpOnCondition(opcode);
                    return;
            }
        }

        switch (opcode)
        {
            case 0x80 or 0x81 or 0x82 or 0x83:
                ArithmeticWithImmediate(opcode, word);
                return;
            case 0x84 or 0x85:
                Logic(GetRegister(RegisterField, word) & GetOperand(word), word);
                Finish(2);
                return;
            case 0x86 or 0x87:
                {
                    int register = GetRegister(RegisterField, word);
                    int operand = GetOperand(word);
                    SetRegister(RegisterField, word, operand);
                    Store(word, register, 3, 5);
                    return;
                }

            case 0x88 or 0x89:
                Store(word, GetRegister(RegisterField, word), 1, 3);
                return;
            case 0x8A or 0x8B:
                SetRegister(RegisterField, word, GetOperand(word));
                Finish(1);
                return;
            case 0x8C:
                Store(word: true, _state.Segments[RegisterField & 3], 1, 2);
                return;
            case 0x8D:
                _state.Registers[RegisterField] = _state.OperandOffset;
                Finish(1);
                return;
            case 0x8E:
                _state.Segments[RegisterField & 3] = (ushort)GetOperand(word: true);
                _state.InhibitInterrupts = true;
                Finish(1);
                return;
            case 0x8F:
                PopOperand();
                return;
            case >= 0x90 and <= 0x97:
                {
                    ref ushort register = ref _state.Registers[opcode & 7];
                    (register, _state.Registers[AX]) = (_state.Registers[AX], register);
                    Finish(2);
                    return;
                }

            case 0x98:
                _state.Registers[AX] = (ushort)(sbyte)_state.Registers[AX];
                Finish(1);
                return;
            case 0x99:
                {
                    bool negative = (_state.Registers[AX] & 0x8000) != 0;
                    _state.Registers[DX] = negative ? (ushort)0xFFFF : (ushort)0;
                    Finish(negative ? 5 : 4);
                    return;
                }

            case 0x9A:
                CallFar();
                return;
            case 0x9B:
                WaitForTest();
                return;
            case 0x9C:
                PushValue((ushort)_state.Flags | FixedFlags);
                return;
            case 0x9D:
                PopFlags();
                return;
            case 0x9E:
                {
                    const I8086Flags Low = I8086Flags.Carry
                        | I8086Flags.Parity
                        | I8086Flags.Auxiliary
                        | I8086Flags.Zero
                        | I8086Flags.Sign;

                    _state.Flags = (_state.Flags & ~Low) | ((I8086Flags)GetByte(4) & Low);
                    Finish(3);
                    return;
                }

            case 0x9F:
                SetByte(4, (int)_state.Flags | FixedFlags);
                Finish(1);
                return;
            case >= 0xA0 and <= 0xA3:
                MoveAccumulator(opcode, word);
                return;
            case >= 0xA4 and <= 0xA7 or >= 0xAA and <= 0xAF:
                RunString(opcode, word);
                return;
            case 0xA8 or 0xA9:
                if (!TryTakeImmediate(word, out int mask)) { return; }
                Logic(GetRegister(AX, word) & mask, word);
                Finish(word ? 1 : 2);
                return;
            case >= 0xB0 and <= 0xB7:
                if (!TryTakeImmediate(word: false, out int byteValue)) { return; }
                SetByte(opcode & 7, byteValue);
                Finish(2);
                return;
            case >= 0xB8 and <= 0xBF:
                if (!TryTakeImmediate(word: true, out int wordValue)) { return; }
                _state.Registers[opcode & 7] = (ushort)wordValue;
                Finish(1);
                return;
            case >= 0xC0 and <= 0xC3:
                ReturnNear(popsArguments: !word);
                return;
            case 0xC4 or 0xC5:
                LoadPointer(word ? DS : ES);
                return;
            case 0xC6 or 0xC7:
                if (!TryTakeImmediate(word, out int immediate)) { return; }
                Store(word, immediate, word ? 1 : 2, word ? 2 : 3);
                return;
            case >= 0xC8 and <= 0xCB:
                ReturnFar(popsArguments: !word);
                return;
            case 0xCC or 0xCD or 0xCE:
                SoftwareInterrupt(opcode);
                return;
            case 0xCF:
                ReturnFromInterrupt();
                return;
            case >= 0xD0 and <= 0xD3:
                ShiftOperand(opcode, word);
                return;
            case 0xD4:
                AdjustAfterMultiply();
                return;
            case 0xD5:
                AdjustBeforeDivide();
                return;
            case 0xD6:
                {
                    bool carry = (_state.Flags & I8086Flags.Carry) != 0;
                    SetByte(0, carry ? 0xFF : 0);
                    Finish(carry ? 3 : 2);
                    return;
                }

            case 0xD7:
                Translate();
                return;
            case >= 0xD8 and <= 0xDF:
                Finish(1);
                return;
            case >= 0xE0 and <= 0xE3:
                Loop(opcode);
                return;
            case >= 0xE4 and <= 0xE7 or >= 0xEC and <= 0xEF:
                MoveToPort(opcode, word);
                return;
            case 0xE8:
                CallNear();
                return;
            case 0xE9 or 0xEB:
                JumpNear(word: opcode == 0xE9);
                return;
            case 0xEA:
                JumpFar();
                return;
            case 0xF4:
                Halt();
                return;
            case 0xF5:
                _state.Flags ^= I8086Flags.Carry;
                Finish(1);
                return;
            case 0xF6 or 0xF7:
                RunUnaryGroup(word);
                return;
            case 0xF8 or 0xF9:
                SetFlag(I8086Flags.Carry, word);
                Finish(1);
                return;
            case 0xFA or 0xFB:
                SetInterruptEnable(word);
                Finish(1);
                return;
            case 0xFC or 0xFD:
                SetFlag(I8086Flags.Direction, word);
                Finish(1);
                return;
            default:
                RunControlGroup(word);
                return;
        }
    }

    private void SetFlag(I8086Flags flag, bool value) =>
        _state.Flags = value ? _state.Flags | flag : _state.Flags & ~flag;

    // Takes an immediate over an instruction's first steps, and succeeds in the clock that takes its last byte.
    private bool TryTakeImmediate(bool word, out int value, int clocks = 1)
    {
        value = 0;
        switch (_state.Step)
        {
            case 0:
                Next(clocks);
                return false;
            case 1:
                if (!TryTake(out byte low)) { return false; }
                if (!word)
                {
                    value = low;
                    return true;
                }

                _state.TemporaryB = low;
                Next(1);
                return false;
            default:
                if (!TryTake(out byte high)) { return false; }
                value = (high << 8) | _state.TemporaryB;
                return true;
        }
    }
}
