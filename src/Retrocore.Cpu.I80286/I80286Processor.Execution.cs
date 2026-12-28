// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80286;

// The instructions that move data and do arithmetic. Finish gives the clocks from an instruction's last step to its end,
// which make the totals of the Programmer's Reference Manual's appendix B, or the captures' where they differ.
public sealed partial class I80286Processor<TBus>
{
    // The memory operand's address, once LocateOperand has worked it out.
    private int _segment;
    private ushort _offset;

    private int RegisterField => _state.Instruction.ModRM >> 3 & 7;

    private int OperandField => _state.Instruction.ModRM & 7;

    private bool OperandIsRegister => _state.Instruction.ModRM >= 0xC0;

    private void Execute()
    {
        ref I80286Instruction instruction = ref _state.Instruction;
        if (instruction.Overruns)
        {
            // The instruction unit finds this one, with less for the execution unit to do.
            Fault(GeneralProtection, 0, clocks: 6);
            return;
        }

        if ((instruction.Prefixes & I80286Prefixes.Lock) != 0)
        {
            if (!CheckIoPrivilege()) { return; }
            _locked = true;
        }

        if (instruction.Extended)
        {
            ExecuteExtended();
            return;
        }

        byte opcode = instruction.Opcode;
        bool word = (opcode & 1) != 0;
        switch (opcode)
        {
            case < 0x40:
                ExecuteLow(opcode);
                return;
            case < 0x50:
                ref ushort counted = ref _state.Registers.Words[opcode & 7];
                counted = Increment(counted, word: true, down: opcode >= 0x48);
                Finish(2);
                return;
            case < 0x58:
                // PUSH SP pushes what SP was before it.
                if (Push(_state.Registers.Words[opcode & 7])) { Finish(3); }
                return;
            case < 0x60:
                if (Pop(out ushort popped))
                {
                    _state.Registers.Words[opcode & 7] = popped;
                    Finish(1);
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
            case 0x63:
                AdjustRequestedLevel();
                return;
            case 0x68:
            case 0x6A:
                if (Push(instruction.Immediate)) { Finish(3); }
                return;
            case 0x69:
            case 0x6B:
                if (ReadOperand(word: true, out ushort factor))
                {
                    _state.Registers.Words[RegisterField] = MultiplySigned(factor, instruction.Immediate);
                    Finish(OperandIsRegister ? 21 : 20);
                }

                return;
            case >= 0x6C and <= 0x6F:
            case >= 0xA4 and <= 0xA7:
            case >= 0xAA and <= 0xAF:
                ExecuteString(opcode);
                return;
            case >= 0x70 and <= 0x7F:
                JumpIf(Condition(opcode & 0x0F));
                return;
            case >= 0x80 and <= 0x83:
                // 83's immediate has its sign extended, and 82 is 80 again.
                ExecuteAlu(RegisterField, opcode == 0x81 || opcode == 0x83, instruction.Immediate);
                return;
            case 0x84:
            case 0x85:
                if (ReadOperand(word, out ushort tested))
                {
                    SetLogicFlags((ushort)(tested & GetRegister(RegisterField, word)), word);
                    Finish(2);
                }

                return;
            case 0x86:
            case 0x87:
                Exchange(word);
                return;
            case 0x88:
            case 0x89:
                if (WriteOperand(word, GetRegister(RegisterField, word))) { Finish(OperandIsRegister ? 2 : 3); }
                return;
            case 0x8A:
            case 0x8B:
                if (ReadOperand(word, out ushort moved))
                {
                    SetRegister(RegisterField, word, moved);
                    Finish(OperandIsRegister ? 2 : 1);
                }

                return;
            case 0x8C:
                if (RegisterField > DS)
                {
                    InvalidOpcode();
                }
                else if (WriteOperand(word: true, _state.Registers.Segments[RegisterField].Selector))
                {
                    Finish(OperandIsRegister ? 2 : 3);
                }

                return;
            case 0x8D:
                if (OperandIsRegister)
                {
                    InvalidOpcode();
                }
                else if (LocateOperand())
                {
                    _state.Registers.Words[RegisterField] = _offset;
                    Finish(3);
                }

                return;
            case 0x8E:
                MoveToSegment();
                return;
            case 0x8F:
                PopOperand();
                return;
            case >= 0x90 and < 0x98:
                (_state.Registers.Words[AX], _state.Registers.Words[opcode & 7]) =
                    (_state.Registers.Words[opcode & 7], _state.Registers.Words[AX]);

                Finish(3);
                return;
            case 0x98:
                _state.Registers.Words[AX] = (ushort)(sbyte)_state.Registers.Words[AX];
                Finish(2);
                return;
            case 0x99:
                _state.Registers.Words[DX] = (ushort)((short)_state.Registers.Words[AX] >> 15);
                Finish(2);
                return;
            case 0x9A:
                CallFar(instruction.Second, instruction.Immediate);
                return;
            case 0x9B:
                WaitForCoprocessor();
                return;
            case 0x9C:
                if (Push(PackedFlags)) { Finish(3); }
                return;
            case 0x9D:
                // Possible follow-up: SPK286 (section 7) says that on an Intel N80286-12 a POPF that turns IF on
                // holds maskable interrupts off for one instruction, as STI does. Section 10 still wants evidence that it
                // happens only when IF was off.
                if (Pop(out ushort flags))
                {
                    LoadFlags(flags);
                    Finish(2);
                }

                return;
            case 0x9E:
                const I80286Flags LowFlags = ArithmeticFlags & ~I80286Flags.Overflow;
                _state.Registers.Flags = _state.Registers.Flags & ~LowFlags
                    | (I80286Flags)(_state.Registers.Words[AX] >> 8) & LowFlags;

                Finish(2);
                return;
            case 0x9F:
                SetRegister(4, word: false, PackedFlags);
                Finish(2);
                return;
            case 0xA0:
            case 0xA1:
                if (ReadSegment(DataSegment, instruction.Displacement, word, out ushort loaded))
                {
                    SetRegister(AX, word, loaded);
                    Finish(1);
                }

                return;
            case 0xA2:
            case 0xA3:
                if (WriteSegment(DataSegment, instruction.Displacement, word, _state.Registers.Words[AX]))
                {
                    Finish(3);
                }

                return;
            case 0xA8:
            case 0xA9:
                SetLogicFlags((ushort)(GetRegister(AX, word) & instruction.Immediate), word);
                Finish(3);
                return;
            case >= 0xB0 and < 0xC0:
                SetRegister(opcode & 7, opcode >= 0xB8, instruction.Immediate);
                Finish(2);
                return;
            case 0xC0:
            case 0xC1:
                Shift(word, instruction.Immediate, single: false);
                return;
            case 0xC2:
            case 0xC3:
                ReturnNear(instruction.Immediate);
                return;
            case 0xC4:
                LoadPointer(ES);
                return;
            case 0xC5:
                LoadPointer(DS);
                return;
            case 0xC6:
            case 0xC7:
                if (RegisterField != 0)
                {
                    InvalidOpcode();
                }
                else if (WriteOperand(word, instruction.Immediate))
                {
                    Finish(OperandIsRegister ? 2 : 3);
                }

                return;
            case 0xC8:
                EnterFrame();
                return;
            case 0xC9:
                LeaveFrame();
                return;
            case 0xCA:
            case 0xCB:
                ReturnFar(instruction.Immediate);
                return;
            case 0xCC:
                RaiseInterrupt(3, clocks: 3);
                return;
            case 0xCD:
                RaiseInterrupt((byte)instruction.Immediate, clocks: 2);
                return;
            case 0xCE:
                if ((_state.Registers.Flags & I80286Flags.Overflow) != 0)
                {
                    // In protected mode it takes a clock more than INT.
                    if (!IsProtected || Pause(1)) { RaiseInterrupt(4, clocks: 3); }
                }
                else
                {
                    _state.DecodeStopped = false;
                    Finish(3);
                }

                return;
            case 0xCF:
                ReturnFromInterrupt();
                return;
            case 0xD0:
            case 0xD1:
                Shift(word, 1, single: true);
                return;
            case 0xD2:
            case 0xD3:
                Shift(word, (byte)_state.Registers.Words[CX], single: false);
                return;
            case 0xD4:
                AdjustAfterMultiply((byte)instruction.Immediate);
                return;
            case 0xD5:
                AdjustBeforeDivide((byte)instruction.Immediate);
                return;
            case 0xD6:
                // An undocumented opcode, which the captures show.
                bool carry = (_state.Registers.Flags & I80286Flags.Carry) != 0;
                SetRegister(AX, word: false, carry ? (ushort)0xFF : (ushort)0);
                Finish(carry ? 3 : 4);
                return;
            case 0xD7:
                if (ReadSegment(DataSegment, (ushort)(_state.Registers.Words[BX] + (byte)_state.Registers.Words[AX]), word: false, out ushort entry))
                {
                    SetRegister(AX, word: false, entry);
                    Finish(1);
                }

                return;
            case >= 0xD8 and <= 0xDF:
                Escape();
                return;
            case >= 0xE0 and <= 0xE3:
                Loop(opcode);
                return;
            case >= 0xE4 and <= 0xE7:
            case >= 0xEC and <= 0xEF:
                MovePort(opcode);
                return;
            case 0xE8:
                CallNear((ushort)(_state.Registers.IP + instruction.Displacement));
                return;
            case 0xE9:
            case 0xEB:
                JumpNear((ushort)(_state.Registers.IP + instruction.Displacement));
                return;
            case 0xEA:
                JumpFar(instruction.Second, instruction.Immediate, 4);
                return;
            case 0xF1:
                // The captures' documentation lists it as a prefix; it does nothing.
                Finish(2);
                return;
            case 0xF4:
                Halt();
                return;
            case 0xF5:
                _state.Registers.Flags ^= I80286Flags.Carry;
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
                InvalidOpcode();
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
                ExecuteAlu(operation, word, GetRegister(RegisterField, word));
                return;
            case 2:
            case 3:
                if (!ReadOperand(word, out ushort source)) { return; }
                ushort result = Alu(operation, GetRegister(RegisterField, word), source, word);
                if (operation != Compare) { SetRegister(RegisterField, word, result); }
                Finish(OperandIsRegister ? 2 : 3);
                return;
            case 4:
            case 5:
                result = Alu(operation, GetRegister(AX, word), _state.Instruction.Immediate, word);
                if (operation != Compare) { SetRegister(AX, word, result); }
                Finish(3);
                return;
        }

        switch (opcode)
        {
            case 0x06:
            case 0x0E:
            case 0x16:
            case 0x1E:
                if (Push(_state.Registers.Segments[opcode >> 3].Selector)) { Finish(3); }
                return;
            case 0x07:
            case 0x17:
            case 0x1F:
                if (!Pop(out ushort selector)) { return; }
                Finish(1);
                if (LoadSegment(opcode >> 3, selector)) { _inhibitsAll = opcode == 0x17; }
                return;
            case 0x27:
            case 0x2F:
                AdjustDecimal(subtracts: opcode == 0x2F);
                return;
            default:
                AdjustUnpacked(subtracts: opcode == 0x3F);
                return;
        }
    }

    // An operation on the operand with a register or an immediate, which goes back to the operand.
    private void ExecuteAlu(int operation, bool word, ushort source)
    {
        bool immediate = _state.Instruction.Opcode >= 0x80;
        if (operation == Compare)
        {
            if (!ReadOperand(word, out ushort compared)) { return; }
            Alu(Compare, compared, source, word);
            Finish(OperandIsRegister ? immediate ? 3 : 2 : 2);
            return;
        }

        if (!ReadOperandToChange(word, out ushort value)) { return; }
        ushort result = Alu(operation, value, source, word);
        if (WriteBack(word, result)) { Finish(OperandIsRegister && !immediate ? 2 : 3); }
    }

    private void ExecuteUnary(bool word)
    {
        int operation = RegisterField;
        switch (operation)
        {
            case 0:
            case 1:
                if (ReadOperand(word, out ushort tested))
                {
                    SetLogicFlags((ushort)(tested & _state.Instruction.Immediate), word);
                    Finish(OperandIsRegister ? 3 : 2);
                }

                return;
            case 2:
            case 3:
                if (!ReadOperandToChange(word, out ushort value)) { return; }
                ushort result = operation == 2 ? (ushort)~value : Subtract(0, value, 0, word);
                if (WriteBack(word, result)) { Finish(OperandIsRegister ? 2 : 3); }
                return;
            case 4:
            case 5:
                if (!ReadOperand(word, out ushort factor)) { return; }
                MultiplyAccumulator(factor, word, signed: operation == 5);
                Finish(word ? 21 : 13);
                return;
            default:
                if (ReadOperand(word, out ushort divisor)) { Divide(divisor, word, signed: operation == 7); }
                return;
        }
    }

    private void ExecuteCount(bool word)
    {
        switch (RegisterField)
        {
            case 0:
            case 1:
                if (!ReadOperandToChange(word, out ushort value)) { return; }
                ushort result = Increment(value, word, down: RegisterField == 1);
                if (WriteBack(word, result)) { Finish(OperandIsRegister ? 2 : 3); }
                return;
            case 2 when word:
                CallNearOperand();
                return;
            case 3 when word:
                CallFarOperand();
                return;
            case 4 when word:
                if (ReadOperand(word: true, out ushort target, I80286Lock.Continues)) { JumpNear(target); }
                return;
            case 5 when word && !OperandIsRegister:
                if (ReadPointer(I80286Lock.Ends, out ushort offset, out ushort selector))
                {
                    JumpFar(selector, offset, 2);
                }

                return;
            case 6 when word:
                if (ReadOperand(word: true, out ushort pushed, I80286Lock.Continues) && Push(pushed, OperandIsRegister ? I80286Lock.None : I80286Lock.Ends))
                {
                    Finish(3);
                }

                return;
            default:
                InvalidOpcode();
                return;
        }
    }

    private void ChangeFlag(byte opcode)
    {
        I80286Flags flag = opcode switch
        {
            0xF8 or 0xF9 => I80286Flags.Carry,
            0xFA or 0xFB => I80286Flags.InterruptEnable,
            _ => I80286Flags.Direction
        };

        if (flag == I80286Flags.InterruptEnable && !CheckIoPrivilege()) { return; }
        bool sets = (opcode & 1) != 0;
        _inhibitsMaskable = opcode == 0xFB && (_state.Registers.Flags & flag) == 0;
        _state.Registers.Flags = sets ? _state.Registers.Flags | flag : _state.Registers.Flags & ~flag;
        Finish(opcode == 0xFA ? 3 : 2);
    }

    private void Exchange(bool word)
    {
        ushort register = GetRegister(RegisterField, word);
        if (OperandIsRegister)
        {
            SetRegister(RegisterField, word, GetRegister(OperandField, word));
            SetRegister(OperandField, word, register);
            Finish(3);
            return;
        }

        _locked = true;
        if (!LocateOperand()
            || !CheckAccess(_segment, _offset, word, writes: true)
            || !PostSegmentRead(_segment, _offset, word, out int step, I80286Lock.Continues)
            || !Pause(2)
            || !WriteSegment(_segment, _offset, word, register, I80286Lock.Ends)
            || !Take(step, out ushort value))
        {
            return;
        }

        SetRegister(RegisterField, word, value);
        Finish(1);
    }

    private void MoveToSegment()
    {
        int segment = RegisterField;
        if (segment is CS or > DS)
        {
            InvalidOpcode();
            return;
        }

        if (!ReadOperand(word: true, out ushort selector)) { return; }
        Finish(OperandIsRegister ? 2 : 1);
        if (LoadSegment(segment, selector)) { _inhibitsAll = segment == SS; }
    }

    private void LoadPointer(int segment)
    {
        if (OperandIsRegister)
        {
            InvalidOpcode();
            return;
        }

        if (!ReadPointer(I80286Lock.Ends, out ushort offset, out ushort selector)) { return; }
        Finish(1);
        if (LoadSegment(segment, selector)) { _state.Registers.Words[RegisterField] = offset; }
    }

    // Reads a far pointer, both words asked for before either has come.
    private bool ReadPointer(I80286Lock locks, out ushort offset, out ushort selector)
    {
        offset = 0;
        selector = 0;
        return LocateOperand()
            && PostSegmentRead(_segment, _offset, word: true, out int first, I80286Lock.Continues)
            && PostSegmentRead(_segment, (ushort)(_offset + 2), word: true, out int second, locks)
            && Take(first, out offset)
            && Take(second, out selector);
    }

    private void PushAll()
    {
        // DI goes first, at the lowest address. Each word is checked only when its turn comes, so the words below a stack
        // segment's limit are written before one past it faults (SPK286, measured in protected mode; real mode is
        // taken to do the same).
        ref I80286WordRegisters words = ref _state.Registers.Words;
        ushort pointer = (ushort)(words[SP] - 16);
        for (int index = DI; index >= AX; index--)
        {
            I80286Lock locks = index == AX ? I80286Lock.Ends : I80286Lock.Continues;
            if (!WriteSegment(SS, (ushort)(pointer + 2 * (DI - index)), word: true, words[index], locks)) { return; }
        }

        words[SP] = pointer;
        Finish(4);
    }

    private void PopAll()
    {
        // AX comes first, from the highest address, and then the others up from DI.
        Span<int> steps = stackalloc int[8];
        if (!PostStackRead(14, out steps[AX], I80286Lock.Continues)) { return; }
        for (int index = DI; index > AX; index--)
        {
            I80286Lock locks = index == DI ? I80286Lock.Continues : index == SI ? I80286Lock.Ends : I80286Lock.None;
            if (!PostStackRead(2 * (DI - index), out steps[index], locks)) { return; }
        }

        ushort pointer = (ushort)(_state.Registers.Words[SP] + 16);
        for (int index = DI; index >= AX; index--)
        {
            if (!Take(steps[index], out ushort value)) { return; }

            // SP's word is thrown away.
            if (index != SP) { _state.Registers.Words[index] = value; }
        }

        _state.Registers.Words[SP] = pointer;
        Finish(1);
    }

    private void PopOperand()
    {
        if (RegisterField != 0)
        {
            InvalidOpcode();
            return;
        }

        if (OperandIsRegister)
        {
            if (Pop(out ushort register))
            {
                _state.Registers.Words[OperandField] = register;
                Finish(1);
            }

            return;
        }

        // Adding a base, an index and a displacement costs nothing here: the pop hides it.
        FindOperand();
        if (Pop(out ushort value, I80286Lock.Continues)
            && WriteSegment(_segment, _offset, word: true, value, I80286Lock.Ends))
        {
            Finish(3);
        }
        else if (_faulted && !IsProtected && _step != 0)
        {
            // In real mode the captures show the word popped even when its place can't be written.
            _state.Checkpoint.Words[SP] = _state.Registers.Words[SP];
        }
    }

    private void CheckBounds()
    {
        if (OperandIsRegister)
        {
            InvalidOpcode();
            return;
        }

        if (!ReadPointer(I80286Lock.Ends, out ushort lower, out ushort upper)) { return; }
        short index = (short)_state.Registers.Words[RegisterField];
        if (index < (short)lower || index > (short)upper)
        {
            Fault(5, clocks: index < (short)lower ? 5 : 8);
            return;
        }

        Finish(7);
    }

    private void EnterFrame()
    {
        int level = _state.Instruction.Second & 0x1F;
        ref I80286WordRegisters words = ref _state.Registers.Words;
        if (!Pause(1) || !Push(words[BP])) { return; }
        ushort frame = words[SP];
        if (level > 0)
        {
            ushort outer = words[BP];
            if (!Pause(4)) { return; }
            for (int index = 1; index < level; index++)
            {
                // Each outer frame pointer goes from one frame to the other without stopping in the processor.
                outer -= 2;
                ushort pointer = (ushort)(words[SP] - 2);
                if (!PostLatchedRead(SS, outer, word: true, I80286Lock.Continues)
                    || !Pause(2)
                    || !WriteSegment(SS, pointer, word: true, 0, I80286Lock.Continues, latched: true)
                    || !(index == level - 1 ? Settle(3) : Pause(2)))
                {
                    return;
                }

                words[SP] = pointer;
            }

            if (!Push(frame, level == 1 ? I80286Lock.None : I80286Lock.Ends)) { return; }
        }

        words[BP] = frame;
        words[SP] -= _state.Instruction.Immediate;
        if (!CheckAccess(SS, words[SP], word: true, writes: true)) { return; }
        Finish(level == 0 ? 9 : 8);
    }

    private void LeaveFrame()
    {
        ref I80286WordRegisters words = ref _state.Registers.Words;
        words[SP] = words[BP];
        if (Pop(out ushort value))
        {
            words[BP] = value;
            Finish(1);
        }
    }

    // Asks for a read whose data the write after it takes from the bus unit.
    private bool PostLatchedRead(int segment, ushort offset, bool word, I80286Lock locks) =>
        CheckAccess(segment, offset, word, writes: false)
            && Post(I80286BusCycle.MemoryRead, Physical(segment, offset), word, locks: locks);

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
        register = index < 4 ? (ushort)(register & 0xFF00 | (byte)value) : (ushort)((value << 8) | (byte)register);
    }

    // DS, or the segment an override names.
    private int DataSegment => _state.Instruction.Override < 0 ? DS : _state.Instruction.Override;

    // Works out the memory operand's address, which takes a clock more when it adds a base, an index and a displacement.
    private bool LocateOperand()
    {
        FindOperand();
        return Pause(OperandField < 4 && _state.Instruction.ModRM >> 6 != 0 ? 1 : 0);
    }

    private void FindOperand()
    {
        ref I80286Instruction instruction = ref _state.Instruction;
        ref I80286WordRegisters words = ref _state.Registers.Words;
        int mode = instruction.ModRM >> 6;
        int form = instruction.ModRM & 7;
        bool direct = mode == 0 && form == 6;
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
    private bool ReadOperand(bool word, out ushort value, I80286Lock locks = I80286Lock.None)
    {
        value = 0;
        return (OperandIsRegister || LocateOperand()) && ReadOperandAt(word, out value, locks);
    }

    private bool ReadOperandAt(bool word, out ushort value, I80286Lock locks)
    {
        if (!OperandIsRegister) { return ReadSegment(_segment, _offset, word, out value, locks); }
        value = GetRegister(OperandField, word);
        return true;
    }

    // Reads the operand for an instruction that writes it back, and holds the bus for that.
    private bool ReadOperandToChange(bool word, out ushort value)
    {
        value = 0;
        return (OperandIsRegister || (LocateOperand() && CheckAccess(_segment, _offset, word, writes: true)))
            && ReadOperandAt(word, out value, I80286Lock.Continues);
    }

    // Writes what ReadOperand read.
    private bool WriteBack(bool word, ushort value, I80286Lock locks = I80286Lock.Ends)
    {
        if (!OperandIsRegister) { return WriteSegment(_segment, _offset, word, value, locks); }
        SetRegister(OperandField, word, value);
        return true;
    }

    private bool WriteOperand(bool word, ushort value) =>
        (OperandIsRegister || LocateOperand()) && WriteBack(word, value, I80286Lock.None);

    private ushort PackedFlags => (ushort)((ushort)_state.Registers.Flags | FixedFlags);

    // POPF: only level 0 changes IOPL, and only a level IOPL allows changes IF.
    private void LoadFlags(ushort value)
    {
        I80286Flags kept = I80286Flags.None;
        if (!IsProtected)
        {
            kept = AllFlags & ~RealFlags;
        }
        else if (_state.Registers.Level != 0)
        {
            kept = I80286Flags.IoPrivilege;
            if (_state.Registers.Level > IoPrivilegeLevel) { kept |= I80286Flags.InterruptEnable; }
        }

        _state.Registers.Flags = _state.Registers.Flags & kept | (I80286Flags)value & AllFlags & ~kept;
    }

    private int IoPrivilegeLevel => (int)(_state.Registers.Flags & I80286Flags.IoPrivilege) >> 12;

    // The instructions that reach the I/O space, the interrupt flag or LOCK need a level IOPL allows.
    private bool CheckIoPrivilege() => !IsProtected || _state.Registers.Level <= IoPrivilegeLevel || Fault(GeneralProtection, 0);
}
