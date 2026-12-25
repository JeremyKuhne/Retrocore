// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Cpu.I8086;

public sealed partial class I8086Processor<TBus>
{
    private void PushValue(int value)
    {
        if (_state.Step == 0)
        {
            Next(4);
            return;
        }

        Push(value);
        _state.Phase = I8086Phase.FirstByte;
    }

    // PUSH SP pushes what SP holds after the push, where the 80286 pushes what it held before.
    private void PushRegister(int register)
    {
        if (_state.Step == 0)
        {
            Next(4);
            return;
        }

        Push(register == SP ? _state.Registers[SP] - 2 : _state.Registers[register]);
        _state.Phase = I8086Phase.FirstByte;
    }

    private void PopRegister(int register)
    {
        if (_state.Step == 0)
        {
            Next(1);
            return;
        }

        if (_state.Step == 1)
        {
            Pop();
            return;
        }

        _state.Registers[register] = _state.Operand;
        Finish(0);
    }

    // POP CS changes the segment and leaves the queue as it is. Interrupts wait for the next instruction, so that SS
    // and SP can change together.
    private void PopSegment(int segment)
    {
        if (_state.Step == 0)
        {
            Next(1);
            return;
        }

        if (_state.Step == 1)
        {
            Pop();
            return;
        }

        _state.Segments[segment] = _state.Operand;
        _state.InhibitInterrupts = true;
        Finish(0);
    }

    private void PopFlags()
    {
        if (_state.Step == 0)
        {
            Next(1);
            return;
        }

        if (_state.Step == 1)
        {
            Pop();
            return;
        }

        // The next instruction's first byte is taken, and interrupts and the trap decided, before the flags change.
        I8086Flags flags = (I8086Flags)_state.Operand & AllFlags;
        DelayInterrupts((flags & I8086Flags.InterruptEnable) != 0);
        Finish(0);
        _state.Flags = flags;
    }

    private void PopOperand()
    {
        switch (_state.Step)
        {
            case 0:
                Next(2);
                return;
            case 1:
                Pop();
                return;
            default:
                Store(word: true, _state.Operand, 1, 3);
                return;
        }
    }

    // MOV between AL or AX and a direct address.
    private void MoveAccumulator(byte opcode, bool word)
    {
        switch (_state.Step)
        {
            case 0:
                Next(1);
                return;
            case 1:
                if (!TryTake(out byte low)) { return; }
                _state.TemporaryB = low;
                Next(1);
                return;
            case 2:
                if (!TryTake(out byte high)) { return; }
                _state.TemporaryB |= (ushort)(high << 8);
                Next((opcode & 2) == 0 ? 1 : 2);
                return;
            case 3:
                if ((opcode & 2) == 0)
                {
                    Read(DataSegment, _state.TemporaryB, word);
                    return;
                }

                Write(DataSegment, _state.TemporaryB, word, _state.Registers[AX]);
                _state.Phase = I8086Phase.FirstByte;
                return;
            default:
                SetRegister(AX, word, _state.Operand);
                Finish(0);
                return;
        }
    }

    private int DataSegment => _state.HasOverride ? (int)_state.Override : DS;

    // LES and LDS. The operand's first word is loaded as any instruction's is.
    private void LoadPointer(int segment)
    {
        switch (_state.Step)
        {
            case 0:
                _state.TemporaryB = _state.Operand;
                Next(3);
                return;
            case 1:
                _state.OperandOffset += 2;
                Read((int)_state.OperandSegment, _state.OperandOffset, word: true);
                return;
            default:
                _state.Registers[RegisterField] = _state.TemporaryB;
                _state.Segments[segment] = _state.Operand;
                Finish(0);
                return;
        }
    }

    private void Translate()
    {
        if (_state.Step == 0)
        {
            Next(4);
            return;
        }

        if (_state.Step == 1)
        {
            Read(DataSegment, _state.Registers[BX] + GetByte(0), word: false);
            return;
        }

        SetByte(0, _state.Operand);
        Finish(0);
    }

    private void MoveToPort(byte opcode, bool word)
    {
        bool output = (opcode & 2) != 0;
        bool immediate = opcode < 0xE8;
        switch (_state.Step)
        {
            case 0:
                _state.TemporaryB = _state.Registers[DX];
                if (immediate)
                {
                    Next(1);
                }
                else
                {
                    GoTo(2, output ? 2 : 1);
                }

                return;
            case 1:
                if (!TryTake(out byte port)) { return; }
                _state.TemporaryB = port;
                Next(output ? 3 : 2);
                return;
            case 2:
                if (output)
                {
                    _state.Operand = _state.Registers[AX];
                    PortRequest(I8086BusCycle.IoWrite, word);
                    _state.Phase = I8086Phase.FirstByte;
                    return;
                }

                PortRequest(I8086BusCycle.IoRead, word);
                return;
            default:
                SetRegister(AX, word, _state.Operand);
                Finish(0);
                return;
        }
    }

    private void PortRequest(I8086BusCycle cycle, bool word) =>
        RequestAbsolute(cycle, _state.TemporaryB, word);

    private bool Condition(int code)
    {
        I8086Flags flags = _state.Flags;
        bool less = (flags & I8086Flags.Sign) != 0 != ((flags & I8086Flags.Overflow) != 0);
        bool result = (code >> 1) switch
        {
            0 => (flags & I8086Flags.Overflow) != 0,
            1 => (flags & I8086Flags.Carry) != 0,
            2 => (flags & I8086Flags.Zero) != 0,
            3 => (flags & (I8086Flags.Carry | I8086Flags.Zero)) != 0,
            4 => (flags & I8086Flags.Sign) != 0,
            5 => (flags & I8086Flags.Parity) != 0,
            6 => less,
            _ => less || (flags & I8086Flags.Zero) != 0
        };

        return result != ((code & 1) != 0);
    }

    // The conditional jumps. The displacement leaves the queue some clocks after the opcode, whether or not they jump.
    private void JumpIf(bool condition, int displacementClock, int suspendClocks, int untakenClocks = 2)
    {
        switch (_state.Step)
        {
            case 0:
                Next(displacementClock - 1);
                return;
            default:
                if (!TryTake(out byte displacement)) { return; }
                if (!condition)
                {
                    Finish(untakenClocks);
                    return;
                }

                _state.TemporaryB = (ushort)(sbyte)displacement;
                Next(suspendClocks);
                return;
        }
    }

    // Once the bus is free, adds TemporaryB to IP.
    private void JumpRelative(int firstStep)
    {
        if (_state.Step == firstStep)
        {
            if (TrySuspend()) { Next(4); }
            return;
        }

        FlushQueue(_state.InstructionPointer + _state.TemporaryB);
        Finish(0);
    }

    private void JumpOnCondition(byte opcode)
    {
        if (_state.Step < 2)
        {
            JumpIf(Condition(opcode & 15), 2, 3);
            return;
        }

        JumpRelative(2);
    }

    private void Loop(byte opcode)
    {
        if (_state.Step >= 2)
        {
            JumpRelative(2);
            return;
        }

        if (_state.Step == 0 && opcode != 0xE3) { _state.Registers[CX]--; }
        ushort count = _state.Registers[CX];
        bool zero = (_state.Flags & I8086Flags.Zero) != 0;
        bool jumps = opcode switch
        {
            0xE0 => count != 0 && !zero,
            0xE1 => count != 0 && zero,
            0xE2 => count != 0,
            _ => count == 0
        };

        if (opcode == 0xE2)
        {
            JumpIf(jumps, 4, 2, 1);
            return;
        }

        JumpIf(jumps, 4, 3);
    }

    private void JumpNear(bool word)
    {
        if (_state.Step < 3)
        {
            if (!TryTakeImmediate(word, out int displacement)) { return; }
            _state.TemporaryB = (ushort)(word ? displacement : (sbyte)displacement);
            GoTo(3, word ? 1 : 2);
            return;
        }

        JumpRelative(3);
    }

    private void CallNear()
    {
        if (_state.Step < 3)
        {
            if (!TryTakeImmediate(word: true, out int displacement)) { return; }
            _state.TemporaryB = (ushort)displacement;
            GoTo(3, 1);
            return;
        }

        if (!TrySuspend()) { return; }
        _state.TemporaryB += _state.InstructionPointer;
        _state.TemporaryC = _state.Segments[CS];
        Enter(I8086Phase.Interrupt, InterruptJump, 4);
    }

    // Takes a far pointer: the offset in TemporaryB and the segment in TemporaryC. The step after it is 5.
    private void TakePointer()
    {
        if (_state.Step == 0)
        {
            Next(1);
            return;
        }

        if (!TryTake(out byte value)) { return; }
        switch (_state.Step)
        {
            case 1:
                _state.TemporaryB = value;
                break;
            case 2:
                _state.TemporaryB |= (ushort)(value << 8);
                break;
            case 3:
                _state.TemporaryC = value;
                break;
            default:
                _state.TemporaryC |= (ushort)(value << 8);
                break;
        }

        Next(1);
    }

    private void JumpFar()
    {
        switch (_state.Step)
        {
            case < 5:
                TakePointer();
                return;
            case 5:
                if (TrySuspend()) { Next(2); }
                return;
            default:
                _state.Segments[CS] = _state.TemporaryC;
                FlushQueue(_state.TemporaryB);
                Finish(0);
                return;
        }
    }

    private void CallFar()
    {
        if (_state.Step < 5)
        {
            TakePointer();
            return;
        }

        if (_state.Step == 5)
        {
            Next(1);
            return;
        }

        if (TrySuspend()) { Enter(I8086Phase.Interrupt, InterruptPushSegment, 3); }
    }

    // The group FE and FF: INC, DEC, CALL, JMP and PUSH. FE has only the first two; its others run as FF's do, but move
    // bytes on the bus. A far CALL or JMP that names a register takes IP from the last word read or written instead.
    private void RunControlGroup(bool word)
    {
        int operation = RegisterField;
        if (operation < 2)
        {
            int value = GetOperand(word);
            Store(word, operation == 0 ? Increment(value, word) : Decrement(value, word), 2, 3);
            return;
        }

        if (_state.Step == 0)
        {
            int register = _state.ModRM & 7;
            _state.TemporaryB = _state.HasMemory || operation is 3 or 5
                ? _state.Operand
                : _state.Registers[word ? register : register & 3];

            if (!word && !_state.HasMemory && register > 3 && operation is not (3 or 5))
            {
                _state.TemporaryB = BinaryPrimitives.ReverseEndianness(_state.TemporaryB);
            }
        }

        switch (operation)
        {
            case 2:
                CallOperand();
                return;
            case 3:
                CallFarOperand(word);
                return;
            case 4:
                JumpOperand();
                return;
            case 5:
                JumpFarOperand(word);
                return;
            default:
                if (_state.Step == 0)
                {
                    Next(_state.HasMemory ? 4 : 5);
                    return;
                }

                bool stackPointer = word && !_state.HasMemory && (_state.ModRM & 7) == SP;
                Push(stackPointer ? _state.TemporaryB - 2 : _state.TemporaryB, word);
                _state.Phase = I8086Phase.FirstByte;
                return;
        }
    }

    private void CallOperand()
    {
        if (_state.Step == 0)
        {
            Next(_state.HasMemory ? 1 : 2);
            return;
        }

        if (!TrySuspend()) { return; }
        _state.TemporaryC = _state.Segments[CS];
        Enter(I8086Phase.Interrupt, InterruptJump, 4);
    }

    private void JumpOperand()
    {
        switch (_state.Step)
        {
            case 0:
                    Next(_state.HasMemory ? 1 : 2);
                return;
            case 1:
                if (TrySuspend()) { Next(1); }
                return;
            default:
                FlushQueue(_state.TemporaryB);
                Finish(0);
                return;
        }
    }

    private void CallFarOperand(bool word)
    {
        switch (_state.Step)
        {
            case 0:
                Next(_state.HasMemory ? 2 : 3);
                return;
            case 1:
                _state.OperandOffset += 2;
                Read((int)_state.OperandSegment, _state.OperandOffset, word, 1);
                return;
            default:
                if (!TrySuspend()) { return; }
                _state.TemporaryC = _state.Operand;
                Enter(I8086Phase.Interrupt, InterruptPushSegment, 3);
                return;
        }
    }

    private void JumpFarOperand(bool word)
    {
        switch (_state.Step)
        {
            case 0:
                Next(_state.HasMemory ? 2 : 3);
                return;
            case 1:
                if (TrySuspend()) { Next(1); }
                return;
            case 2:
                _state.OperandOffset += 2;
                Read((int)_state.OperandSegment, _state.OperandOffset, word);
                return;
            default:
                _state.Segments[CS] = _state.Operand;
                FlushQueue(_state.TemporaryB);
                Finish(0);
                return;
        }
    }

    private void ReturnNear(bool popsArguments)
    {
        switch (_state.Step)
        {
            case < 3:
                if (!popsArguments)
                {
                    GoTo(3, 1);
                    return;
                }

                if (!TryTakeImmediate(word: true, out int bytes)) { return; }
                _state.TemporaryB = (ushort)bytes;
                GoTo(3, 2);
                return;
            case 3:
                _state.Suspended = true;
                Pop(popsArguments ? 2 : 1);
                return;
            default:
                if (popsArguments) { _state.Registers[SP] += _state.TemporaryB; }
                FlushQueue(_state.Operand);
                Finish(popsArguments ? 3 : 1);
                return;
        }
    }

    private void ReturnFar(bool popsArguments)
    {
        switch (_state.Step)
        {
            case < 3:
                if (!popsArguments)
                {
                    GoTo(3, 3);
                    return;
                }

                if (!TryTakeImmediate(word: true, out int bytes)) { return; }
                _state.TemporaryC = (ushort)bytes;
                GoTo(3, 2);
                return;
            case 3:
                _state.Suspended = true;
                Pop(3);
                return;
            case 4:
                _state.TemporaryB = _state.Operand;
                Pop();
                return;
            default:
                _state.Segments[CS] = _state.Operand;
                if (popsArguments) { _state.Registers[SP] += _state.TemporaryC; }
                FlushQueue(_state.TemporaryB);
                Finish(popsArguments ? 3 : 2);
                return;
        }
    }

    private void ReturnFromInterrupt()
    {
        switch (_state.Step)
        {
            case 0:
                Next(3);
                return;
            case 1:
                _state.Suspended = true;
                Pop(3);
                return;
            case 2:
                _state.TemporaryB = _state.Operand;
                Pop();
                return;
            case 3:
                _state.Segments[CS] = _state.Operand;
                FlushQueue(_state.TemporaryB);
                Next(2);
                return;
            case 4:
                Pop();
                return;
            default:
                _state.Flags = (I8086Flags)_state.Operand & AllFlags;
                Finish(1);
                return;
        }
    }
}
