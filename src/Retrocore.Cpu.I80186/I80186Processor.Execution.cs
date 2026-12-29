// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80186;

public sealed partial class I80186Processor<TBus>
{
    // The memory operand's address, once LocateOperand has worked it out. Intel's clocks include doing so.
    private int _segment;
    private ushort _offset;

    private int RegisterField => _state.Instruction.ModRM >> 3 & 7;

    private int OperandField => _state.Instruction.ModRM & 7;

    private bool OperandIsRegister => _state.Instruction.ModRM >= 0xC0;

    // DS, or the segment an override names.
    private int DataSegment => _state.Instruction.Override < 0 ? DS : _state.Instruction.Override;

    // The clocks are those of table 2-9 in the iAPX 86/88, 186/188 User's Manual (210912-001), for a register and for
    // memory.
    private void Execute()
    {
        ref I80186Instruction instruction = ref _state.Instruction;
        ref I8086WordRegisters words = ref _state.Registers.Words;
        byte opcode = instruction.Opcode;
        bool word = (opcode & 1) != 0;
        switch (opcode)
        {
            case < 0x40:
                ExecuteLow(opcode);
                return;
            case < 0x50:
                ref ushort counted = ref words[opcode & 7];
                counted = Increment(counted, word: true, down: opcode >= 0x48);
                Finish(3);
                return;
            case < 0x58:
                // PUSH SP pushes what SP is after it, as on the 8086: the manuals don't list it with the differences.
                ushort pushed = opcode == 0x54 ? (ushort)(words[SP] - 2) : words[opcode & 7];
                PushAfter(10, pushed);
                return;
            case < 0x60:
                if (Pop(out ushort popped))
                {
                    words[opcode & 7] = popped;
                    Finish(10);
                }

                return;
            case 0x60:
                PushAll();
                return;
            case 0x61:
                PopAll();
                return;
            case 0x62:
                CheckBounds();
                return;
            case 0x68:
            case 0x6A:
                PushAfter(10, instruction.Immediate);
                return;
            case 0x69:
            case 0x6B:
                if (ReadOperand(word: true, out ushort factor))
                {
                    // The table has no clocks for memory. They are taken to be 6 more, as for MUL and IMUL.
                    words[RegisterField] = MultiplySigned(factor, instruction.Immediate);
                    Finish((opcode == 0x69 ? 32 : 25) + (OperandIsRegister ? 0 : 6));
                }

                return;
            case >= 0x6C and <= 0x6F:
            case >= 0xA4 and <= 0xA7:
            case >= 0xAA and <= 0xAF:
                ExecuteString(opcode);
                return;
            case >= 0x70 and <= 0x7F:
                Branch(Condition(opcode & 0x0F), 13, 4);
                return;
            case >= 0x80 and <= 0x83:
                ExecuteAlu(RegisterField, word, instruction.Immediate, 4, 16);
                return;
            case 0x84:
            case 0x85:
                if (ReadOperand(word, out ushort tested))
                {
                    SetLogicFlags((ushort)(tested & GetRegister(RegisterField, word)), word);
                    Finish(OperandIsRegister ? 3 : 10);
                }

                return;
            case 0x86:
            case 0x87:
                Exchange(word);
                return;
            case 0x88:
            case 0x89:
                WriteOperand(word, GetRegister(RegisterField, word), 2, 12);
                return;
            case 0x8A:
            case 0x8B:
                if (ReadOperand(word, out ushort moved))
                {
                    SetRegister(RegisterField, word, moved);
                    Finish(OperandIsRegister ? 2 : 9);
                }

                return;
            case 0x8C:
                WriteOperand(word: true, _state.Registers.Segments[RegisterField & 3], 2, 11);
                return;
            case 0x8D:
                if (OperandIsRegister)
                {
                    TakeException(InvalidOpcode);
                    return;
                }

                LocateOperand();
                words[RegisterField] = _offset;
                Finish(6);
                return;
            case 0x8E:
                MoveToSegment();
                return;
            case 0x8F:
                if (Pop(out ushort value)) { WriteOperand(word: true, value, 10, 20); }
                return;
            case >= 0x90 and < 0x98:
                (words[AX], words[opcode & 7]) = (words[opcode & 7], words[AX]);
                Finish(3);
                return;
            case 0x98:
                words[AX] = (ushort)(sbyte)words[AX];
                Finish(2);
                return;
            case 0x99:
                words[DX] = (ushort)((short)words[AX] >> 15);
                Finish(4);
                return;
            case 0x9A:
                CallFar(instruction.Second, instruction.Immediate, 23);
                return;
            case 0x9B:
                WaitForCoprocessor();
                return;
            case 0x9C:
                PushAfter(9, PackedFlags);
                return;
            case 0x9D:
                if (Pop(out ushort flags))
                {
                    _state.Registers.Flags = (I8086Flags)flags & AllFlags;
                    Finish(8);
                }

                return;
            case 0x9E:
                const I8086Flags LowFlags = ArithmeticFlags & ~I8086Flags.Overflow;
                _state.Registers.Flags = _state.Registers.Flags & ~LowFlags | (I8086Flags)(words[AX] >> 8) & LowFlags;
                Finish(3);
                return;
            case 0x9F:
                SetRegister(4, word: false, PackedFlags);
                Finish(2);
                return;
            case 0xA0:
            case 0xA1:
                if (ReadMemory(DataSegment, instruction.Displacement, word, out ushort loaded))
                {
                    SetRegister(AX, word, loaded);
                    Finish(9);
                }

                return;
            case 0xA2:
            case 0xA3:
                if (SpendTo(8 - LastWriteClocks, needsBus: true)
                    && WriteMemory(DataSegment, instruction.Displacement, word, words[AX], isLast: true))
                {
                    Finish(8);
                }

                return;
            case 0xA8:
            case 0xA9:
                SetLogicFlags((ushort)(GetRegister(AX, word) & instruction.Immediate), word);
                Finish(word ? 4 : 3);
                return;
            case >= 0xB0 and < 0xC0:
                SetRegister(opcode & 7, opcode >= 0xB8, instruction.Immediate);
                Finish(opcode >= 0xB8 ? 4 : 3);
                return;
            case 0xC0:
            case 0xC1:
                Shift(word, instruction.Immediate, single: false);
                return;
            case 0xC2:
            case 0xC3:
                Return(instruction.Immediate, word ? 16 : 18, far: false);
                return;
            case 0xC4:
                LoadPointer(ES);
                return;
            case 0xC5:
                LoadPointer(DS);
                return;
            case 0xC6:
            case 0xC7:
                WriteOperand(word, instruction.Immediate, word ? 13 : 12, word ? 13 : 12);
                return;
            case 0xC8:
                EnterFrame();
                return;
            case 0xC9:
                words[SP] = words[BP];
                if (Pop(out ushort frame))
                {
                    words[BP] = frame;
                    Finish(8);
                }

                return;
            case 0xCA:
            case 0xCB:
                Return(instruction.Immediate, word ? 22 : 25, far: true);
                return;
            case 0xCC:
                TakeSoftwareInterrupt(3, 45);
                return;
            case 0xCD:
                TakeSoftwareInterrupt((byte)instruction.Immediate, 47);
                return;
            case 0xCE:
                if ((_state.Registers.Flags & I8086Flags.Overflow) != 0)
                {
                    TakeSoftwareInterrupt(4, 48);
                }
                else
                {
                    Finish(4);
                }

                return;
            case 0xCF:
                _state.FetchStopped = true;
                if (Pop(out ushort target) && Pop(out ushort segment) && Pop(out ushort restored))
                {
                    _state.Registers.Flags = (I8086Flags)restored & AllFlags;
                    JumpAfter(28, segment, target);
                }

                return;
            case 0xD0:
            case 0xD1:
                Shift(word, 1, single: true);
                return;
            case 0xD2:
            case 0xD3:
                Shift(word, (byte)words[CX], single: false);
                return;
            case 0xD4:
                AdjustAfterMultiply((byte)instruction.Immediate);
                return;
            case 0xD5:
                AdjustBeforeDivide((byte)instruction.Immediate);
                return;
            case 0xD6:
                // The 8086 runs this undocumented opcode as SBB AL,AL without changing the flags.
                bool carry = (_state.Registers.Flags & I8086Flags.Carry) != 0;
                SetRegister(AX, word: false, carry ? (ushort)0xFF : (ushort)0);
                Finish(3);
                return;
            case 0xD7:
                if (ReadMemory(DataSegment, (ushort)(words[BX] + (byte)words[AX]), word: false, out ushort entry))
                {
                    SetRegister(AX, word: false, entry);
                    Finish(11);
                }

                return;
            case >= 0xD8 and <= 0xDF:
                Escape();
                return;
            case >= 0xE0 and <= 0xE3:
                Loop(opcode);
                return;
            case >= 0xE4 and <= 0xE7:
                MovePort(instruction.Immediate, word, opcode >= 0xE6, opcode >= 0xE6 ? 9 : 10);
                return;
            case 0xE8:
                CallNear((ushort)(_state.Registers.IP + instruction.Immediate), 15);
                return;
            case 0xE9:
            case 0xEB:
                JumpAfter(14, (ushort)(_state.Registers.IP + instruction.Immediate));
                return;
            case 0xEA:
                JumpAfter(14, instruction.Second, instruction.Immediate);
                return;
            case >= 0xEC and <= 0xEF:
                MovePort(words[DX], word, opcode >= 0xEE, opcode >= 0xEE ? 7 : 8);
                return;
            case 0xF4:
                _state.FetchStopped = true;
                _state.HaltDue = true;
                _halts = true;
                Finish(2);
                return;
            case 0xF5:
                _state.Registers.Flags ^= I8086Flags.Carry;
                Finish(2);
                return;
            case 0xF6:
            case 0xF7:
                ExecuteUnary(word);
                return;
            case >= 0xF8 and <= 0xFD:
                ChangeFlag(opcode);
                return;
            case 0xFE:
            case 0xFF:
                ExecuteCount(word);
                return;
            default:
                // 0F, 63 to 67 and F1. The 80C186XL User's Manual calls the interrupt a trap, one that returns to the
                // next instruction. What the next one is, it doesn't say: this core returns to the byte after those it
                // took.
                TakeException(InvalidOpcode);
                return;
        }
    }

    // 00 to 3F: eight operations in six forms each, and pushes, pops and decimal adjustments in what is left.
    private void ExecuteLow(byte opcode)
    {
        int operation = opcode >> 3;
        bool word = (opcode & 1) != 0;
        switch (opcode & 7)
        {
            case 0:
            case 1:
                ExecuteAlu(operation, word, GetRegister(RegisterField, word), 3, 10);
                return;
            case 2:
            case 3:
                if (!ReadOperand(word, out ushort source)) { return; }
                ushort result = Alu(operation, GetRegister(RegisterField, word), source, word);
                if (operation != Compare) { SetRegister(RegisterField, word, result); }
                Finish(OperandIsRegister ? 3 : 10);
                return;
            case 4:
            case 5:
                result = Alu(operation, GetRegister(AX, word), _state.Instruction.Immediate, word);
                if (operation != Compare) { SetRegister(AX, word, result); }
                Finish(word ? 4 : 3);
                return;
        }

        switch (opcode)
        {
            case 0x06:
            case 0x0E:
            case 0x16:
            case 0x1E:
                PushAfter(9, _state.Registers.Segments[opcode >> 3]);
                return;
            case 0x07:
            case 0x17:
            case 0x1F:
                if (Pop(out ushort selector))
                {
                    _state.Registers.Segments[opcode >> 3] = selector;
                    _inhibitsAll = true;
                    Finish(8);
                }

                return;
            case 0x27:
            case 0x2F:
                AdjustDecimal(subtracts: opcode == 0x2F);
                return;
            case 0x37:
            case 0x3F:
                AdjustUnpacked(subtracts: opcode == 0x3F);
                return;
            default:
                // 0F, the 8086's POP CS.
                TakeException(InvalidOpcode);
                return;
        }
    }

    // An operation on the operand with a register or an immediate, which goes back to the operand.
    private void ExecuteAlu(int operation, bool word, ushort source, int clocks, int memoryClocks)
    {
        if (!ReadOperand(word, out ushort value)) { return; }
        ushort result = Alu(operation, value, source, word);
        if (operation == Compare)
        {
            // CMP with an immediate has other clocks than the rest.
            Finish(OperandIsRegister ? 3 : 10);
        }
        else
        {
            WriteBack(word, result, clocks, memoryClocks);
        }
    }

    private void ExecuteUnary(bool word)
    {
        int operation = RegisterField;
        if (!ReadOperand(word, out ushort value)) { return; }
        int memory = OperandIsRegister ? 0 : 6;
        switch (operation)
        {
            case 0:
            case 1:
                SetLogicFlags((ushort)(value & _state.Instruction.Immediate), word);
                Finish(OperandIsRegister ? 4 : 10);
                return;
            case 2:
            case 3:
                // The table's 3 clocks can only be a register's. Memory's are taken to be those of INC, whose register
                // form takes as many.
                WriteBack(word, operation == 2 ? (ushort)~value : Subtract(0, value, 0, word), 3, 15);
                return;
            case 4:
            case 5:
                MultiplyAccumulator(value, word, signed: operation == 5);
                Finish((word ? 37 : 28) + memory);
                return;
            case 6:
                Divide(value, word, signed: false, (word ? 38 : 29) + memory);
                return;
            default:
                Divide(value, word, signed: true, (word ? 61 : 52) + memory);
                return;
        }
    }

    // FE and FF.
    private void ExecuteCount(bool word)
    {
        int operation = RegisterField;
        switch (operation)
        {
            case 0:
            case 1:
                if (ReadOperand(word, out ushort value))
                {
                    WriteBack(word, Increment(value, word, down: operation == 1), 3, 15);
                }

                return;
            case 2:
                _state.FetchStopped = true;
                if (ReadOperand(word: true, out ushort called)) { CallNear(called, OperandIsRegister ? 13 : 19); }
                return;
            case 4:
                _state.FetchStopped = true;
                if (ReadOperand(word: true, out ushort target)) { JumpAfter(OperandIsRegister ? 11 : 17, target); }
                return;
            case 3 when !OperandIsRegister:
            case 5 when !OperandIsRegister:
                _state.FetchStopped = true;
                if (!ReadPointer(out ushort offset, out ushort segment)) { return; }
                if (operation == 3)
                {
                    CallFar(segment, offset, 38);
                }
                else
                {
                    JumpAfter(26, segment, offset);
                }

                return;
            case 6:
                if (!ReadOperand(word: true, out ushort pushed)) { return; }

                // PUSH SP by its long form pushes what the short one does.
                if (OperandIsRegister && OperandField == SP) { pushed -= 2; }
                PushAfter(OperandIsRegister ? 10 : 16, pushed);
                return;
            default:
                TakeException(InvalidOpcode);
                return;
        }
    }

    private void ChangeFlag(byte opcode)
    {
        I8086Flags flag = opcode switch
        {
            0xF8 or 0xF9 => I8086Flags.Carry,
            0xFA or 0xFB => I8086Flags.InterruptEnable,
            _ => I8086Flags.Direction
        };

        // STI allows interrupts after the instruction that follows it.
        _inhibitsMaskable = opcode == 0xFB && (_state.Registers.Flags & flag) == 0;
        _state.Registers.Flags = (opcode & 1) != 0 ? _state.Registers.Flags | flag : _state.Registers.Flags & ~flag;
        Finish(2);
    }

    private void Exchange(bool word)
    {
        if (!ReadOperand(word, out ushort value)) { return; }
        ushort register = GetRegister(RegisterField, word);
        SetRegister(RegisterField, word, value);
        WriteBack(word, register, 4, 17);
    }

    private void MoveToSegment()
    {
        int segment = RegisterField & 3;
        if (segment == CS)
        {
            TakeException(InvalidOpcode);
            return;
        }

        if (!ReadOperand(word: true, out ushort selector)) { return; }
        _state.Registers.Segments[segment] = selector;
        _inhibitsAll = true;
        Finish(OperandIsRegister ? 2 : 9);
    }

    private void LoadPointer(int segment)
    {
        if (OperandIsRegister)
        {
            TakeException(InvalidOpcode);
            return;
        }

        if (!ReadPointer(out ushort offset, out ushort selector)) { return; }
        _state.Registers.Words[RegisterField] = offset;
        _state.Registers.Segments[segment] = selector;
        Finish(18);
    }

    private bool ReadPointer(out ushort offset, out ushort segment)
    {
        LocateOperand();
        segment = 0;
        return ReadMemory(_segment, _offset, word: true, out offset)
            && ReadMemory(_segment, (ushort)(_offset + 2), word: true, out segment);
    }

    private void PushAfter(int clocks, ushort value)
    {
        if (SpendTo(clocks - LastWriteClocks, needsBus: true) && Push(value, isLast: true)) { Finish(clocks); }
    }

    private void PushAll()
    {
        // SP is pushed as it was before the instruction.
        ushort pointer = _state.Registers.Words[SP];
        for (int index = AX; index <= DI; index++)
        {
            if (!Push(index == SP ? pointer : _state.Registers.Words[index], isLast: index == DI)) { return; }
        }

        Finish(36);
    }

    private void PopAll()
    {
        for (int index = DI; index >= AX; index--)
        {
            if (!Pop(out ushort value)) { return; }

            // SP's word is thrown away.
            if (index != SP) { _state.Registers.Words[index] = value; }
        }

        Finish(51);
    }

    private void CheckBounds()
    {
        if (OperandIsRegister)
        {
            TakeException(InvalidOpcode);
            return;
        }

        if (!ReadPointer(out ushort lower, out ushort upper)) { return; }
        short index = (short)_state.Registers.Words[RegisterField];
        if (index >= (short)lower && index <= (short)upper)
        {
            Finish(35);
        }
        else if (SpendTo(35))
        {
            TakeException(5);
        }
    }

    // ENTER takes 15 clocks at level 0, 25 at level 1, and 22 and 16 for each level but the first above that.
    private void EnterFrame()
    {
        const byte Copying = 1;
        ref I8086WordRegisters words = ref _state.Registers.Words;
        int level = _state.Instruction.Second;
        if (_state.Stage != Copying)
        {
            if (!Push(words[BP])) { return; }
            _state.Frame = words[SP];
            _state.Levels = (byte)Math.Max(level - 1, 0);
            Commit(Copying);
        }

        while (_state.Levels != 0)
        {
            int start = _spent;
            words[BP] -= 2;
            if (!ReadMemory(SS, words[BP], word: true, out ushort outer)
                || !Push(outer)
                || !SpendTo(start + 16, needsBus: true))
            {
                return;
            }

            _state.Levels--;
            Commit(Copying);
        }

        int clocks = level switch
        {
            0 => 15,
            1 => 25,
            _ => 22 + 16 * (level - 1)
        };

        if (level != 0
            && (!SpendTo(clocks - LastWriteClocks, needsBus: true) || !Push(_state.Frame, isLast: true)))
        {
            return;
        }

        words[BP] = _state.Frame;
        words[SP] -= _state.Instruction.Immediate;
        Finish(clocks);
    }

    // Tests the pin every five clocks (80186 Hardware Reference Manual, "TEST"), and ends a clock later, which makes
    // the table's 6 for one test. An interrupt comes between two tests, and returns to the instruction, but not once
    // the pin has let it go on (210912-001, "Interrupt Latency").
    private void WaitForCoprocessor()
    {
        do
        {
            if (!SpendTo(5)) { return; }
            if ((_state.SampledSignals & I8086Signals.Busy) == 0)
            {
                _state.Registers.IP = _state.Instruction.Next;
                _inhibitsAll = true;
                Finish(6);
                return;
            }
        }
        while (Repeat());
    }

    // The coprocessor sees the instruction on the bus, and the operand that the processor reads for it.
    private void Escape()
    {
        if (_state.IsEscapeTrapped)
        {
            _state.Registers.IP = _state.Instruction.Start;
            TakeException(7);
        }
        else if (ReadOperand(word: true, out _))
        {
            Finish(6);
        }
    }

    private void MovePort(ushort port, bool word, bool writes, int clocks)
    {
        ref ushort accumulator = ref _state.Registers.Words[AX];
        ushort value = accumulator;
        if (writes)
        {
            if (SpendTo(clocks - LastWriteClocks, needsBus: true)
                && Transfer(I8086BusCycle.IoWrite, port, I8086Segment.Code, word, ref value, isLast: true))
            {
                Finish(clocks);
            }
        }
        else if (Transfer(I8086BusCycle.IoRead, port, I8086Segment.Code, word, ref value))
        {
            SetRegister(AX, word, value);
            Finish(clocks);
        }
    }

    private bool Condition(int code)
    {
        I8086Flags flags = _state.Registers.Flags;
        bool sign = (flags & I8086Flags.Sign) != 0;
        bool overflow = (flags & I8086Flags.Overflow) != 0;
        bool holds = (code >> 1) switch
        {
            0 => overflow,
            1 => (flags & I8086Flags.Carry) != 0,
            2 => (flags & I8086Flags.Zero) != 0,
            3 => (flags & (I8086Flags.Carry | I8086Flags.Zero)) != 0,
            4 => sign,
            5 => (flags & I8086Flags.Parity) != 0,
            6 => sign != overflow,
            _ => sign != overflow || (flags & I8086Flags.Zero) != 0
        };

        return holds != ((code & 1) != 0);
    }

    private void Branch(bool taken, int takenClocks, int clocks)
    {
        if (taken)
        {
            JumpAfter(takenClocks, (ushort)(_state.Registers.IP + _state.Instruction.Immediate));
        }
        else
        {
            Finish(clocks);
        }
    }

    // LOOPNE, LOOPE, LOOP and JCXZ. Table 2-9 has their clocks beside the wrong lines. These are table 1-16's.
    private void Loop(byte opcode)
    {
        ref ushort count = ref _state.Registers.Words[CX];
        bool zero = (_state.Registers.Flags & I8086Flags.Zero) != 0;
        if (opcode != 0xE3) { count--; }
        switch (opcode)
        {
            case 0xE0:
                Branch(count != 0 && !zero, 16, 5);
                return;
            case 0xE1:
                Branch(count != 0 && zero, 16, 6);
                return;
            case 0xE2:
                Branch(count != 0, 15, 5);
                return;
            default:
                Branch(count == 0, 16, 5);
                return;
        }
    }

    private void CallNear(ushort target, int clocks)
    {
        _state.FetchStopped = true;
        if (SpendTo(clocks - 2 * BusClocks) && Push(_state.Registers.IP)) { JumpAfter(clocks, target); }
    }

    private void CallFar(ushort segment, ushort offset, int clocks)
    {
        _state.FetchStopped = true;
        if (SpendTo(clocks - 3 * BusClocks)
            && Push(_state.Registers.Segments[CS])
            && Push(_state.Registers.IP))
        {
            JumpAfter(clocks, segment, offset);
        }
    }

    private void Return(ushort discarded, int clocks, bool far)
    {
        _state.FetchStopped = true;
        ushort segment = _state.Registers.Segments[CS];
        if (!Pop(out ushort offset) || (far && !Pop(out segment))) { return; }
        _state.Registers.Words[SP] += discarded;
        JumpAfter(clocks, segment, offset);
    }

    // AL, CL, DL, BL, AH, CH, DH and BH are how the byte forms number the registers.
    private ushort GetRegister(int index, bool word)
    {
        if (word) { return _state.Registers.Words[index]; }
        ushort value = _state.Registers.Words[index & 3];
        return (byte)(index < 4 ? value : value >> 8);
    }

    private void SetRegister(int index, bool word, ushort value)
    {
        if (word)
        {
            _state.Registers.Words[index] = value;
            return;
        }

        ref ushort register = ref _state.Registers.Words[index & 3];
        register = index < 4 ? (ushort)(register & 0xFF00 | (byte)value) : (ushort)(value << 8 | (byte)register);
    }

    private void LocateOperand()
    {
        ref I80186Instruction instruction = ref _state.Instruction;
        ref I8086WordRegisters words = ref _state.Registers.Words;
        int form = instruction.ModRM & 7;
        bool direct = instruction.ModRM >> 6 == 0 && form == 6;
        bool usesStack = form is 2 or 3 || (form == 6 && !direct);
        int address = form switch
        {
            0 => words[BX] + words[SI],
            1 => words[BX] + words[DI],
            2 => words[BP] + words[SI],
            3 => words[BP] + words[DI],
            4 => words[SI],
            5 => words[DI],
            6 => direct ? 0 : words[BP],
            _ => words[BX]
        };

        _offset = (ushort)(address + instruction.Displacement);
        _segment = instruction.Override >= 0 ? instruction.Override : usesStack ? SS : DS;
    }

    // Reads the operand from its register or from memory.
    private bool ReadOperand(bool word, out ushort value)
    {
        if (OperandIsRegister)
        {
            value = GetRegister(OperandField, word);
            return true;
        }

        LocateOperand();
        return ReadMemory(_segment, _offset, word, out value);
    }

    // Writes what ReadOperand read, as the last thing the instruction does.
    private void WriteBack(bool word, ushort value, int clocks, int memoryClocks)
    {
        if (OperandIsRegister)
        {
            SetRegister(OperandField, word, value);
            Finish(clocks);
        }
        else if (SpendTo(memoryClocks - LastWriteClocks, needsBus: true)
            && WriteMemory(_segment, _offset, word, value, isLast: true))
        {
            Finish(memoryClocks);
        }
    }

    private void WriteOperand(bool word, ushort value, int clocks, int memoryClocks)
    {
        if (!OperandIsRegister) { LocateOperand(); }
        WriteBack(word, value, clocks, memoryClocks);
    }
}
