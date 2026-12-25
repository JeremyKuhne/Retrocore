// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80286;

// The instructions that go elsewhere.
public sealed partial class I80286Processor<TBus>
{
    private bool Condition(int code)
    {
        I80286Flags flags = _state.Registers.Flags;
        bool less = (flags & I80286Flags.Sign) != 0 != ((flags & I80286Flags.Overflow) != 0);
        bool result = (code >> 1) switch
        {
            0 => (flags & I80286Flags.Overflow) != 0,
            1 => (flags & I80286Flags.Carry) != 0,
            2 => (flags & I80286Flags.Zero) != 0,
            3 => (flags & (I80286Flags.Carry | I80286Flags.Zero)) != 0,
            4 => (flags & I80286Flags.Sign) != 0,
            5 => (flags & I80286Flags.Parity) != 0,
            6 => less,
            _ => less || (flags & I80286Flags.Zero) != 0
        };

        return result != ((code & 1) != 0);
    }

    private void JumpIf(bool taken)
    {
        if (taken)
        {
            JumpNear((ushort)(_state.Registers.IP + _state.Instruction.Displacement));
            return;
        }

        _state.DecodeStopped = false;
        Finish(3);
    }

    // LOOPNE, LOOPE, LOOP and JCXZ.
    private void Loop(byte opcode)
    {
        bool zero = (_state.Registers.Flags & I80286Flags.Zero) != 0;
        ref ushort count = ref _state.Registers.Words[CX];
        if (opcode != 0xE3) { count--; }
        bool taken = opcode == 0xE3 ? count == 0 : count != 0 && (opcode == 0xE2 || zero == (opcode == 0xE1));
        if (!Pause(1)) { return; }

        // JCXZ is the one conditional jump that doesn't stop decoding.
        if (taken || opcode != 0xE3)
        {
            JumpIf(taken);
        }
        else
        {
            Finish(3);
        }
    }

    private bool CheckTarget(ushort offset) =>
        offset <= _state.Registers.Segments[CS].Limit || Fault(GeneralProtection, 0);

    private void JumpNear(ushort offset)
    {
        if (CheckTarget(offset)) { Jump(offset); }
    }

    private void CallNear(ushort offset)
    {
        if (!CheckTarget(offset) || !CheckPush(1)) { return; }
        ushort next = _state.Registers.IP;
        Jump(offset);
        if (Pause(1)) { Push(next); }
    }

    // CALL through a register or memory, which pushes before it knows where it goes.
    private void CallNearOperand()
    {
        ushort next = _state.Registers.IP;
        if (OperandIsRegister)
        {
            CallNear(_state.Registers.Words[OperandField]);
            return;
        }

        if (LocateOperand()
            && PostSegmentRead(_segment, _offset, word: true, out int step, I80286Lock.Continues)
            && Pause(2)
            && Push(next, I80286Lock.Ends)
            && Take(step, out ushort target)
            && Pause(1))
        {
            JumpNear(target);
        }
    }

    private void ReturnNear(ushort extra)
    {
        if (Pop(out ushort target, I80286Lock.Continues) && Pause(1) && CheckTarget(target))
        {
            _state.Registers.Words[SP] += extra;
            Jump(target);
        }
    }

    private void JumpFar(ushort selector, ushort offset, int clocks)
    {
        if (IsProtected)
        {
            JumpProtected(selector, offset, calls: false);
            return;
        }

        if (!Pause(clocks)) { return; }
        _state.Registers.Segments[CS] = RealSegment(selector);
        Jump(offset);
    }

    private void CallFar(ushort selector, ushort offset)
    {
        if (IsProtected)
        {
            JumpProtected(selector, offset, calls: true);
            return;
        }

        ushort next = _state.Registers.IP;
        ushort old = _state.Registers.Segments[CS].Selector;
        if (!CheckPush(2) || !Pause(2) || !Push(old, I80286Lock.Continues) || !Settle(3)) { return; }
        _state.Registers.Segments[CS] = RealSegment(selector);
        Jump(offset);
        if (Pause(1)) { Push(next); }
    }

    // CALL through a far pointer in memory, which pushes CS as soon as it has the pointer's first word.
    private void CallFarOperand()
    {
        if (OperandIsRegister)
        {
            InvalidOpcode();
            return;
        }

        if (IsProtected)
        {
            if (ReadPointer(I80286Lock.Continues, out ushort entry, out ushort gate)) { CallFar(gate, entry); }
            return;
        }

        ushort next = _state.Registers.IP;
        ushort old = _state.Registers.Segments[CS].Selector;
        if (!LocateOperand()
            || !PostSegmentRead(_segment, _offset, word: true, out int first, I80286Lock.Continues)
            || !PostSegmentRead(_segment, (ushort)(_offset + 2), word: true, out int second, I80286Lock.Continues)
            || !CheckPush(2)
            || !Take(first, out ushort offset)
            || !Pause(1)
            || !Push(old, I80286Lock.Continues)
            || !Settle(3)
            || !Take(second, out ushort selector))
        {
            return;
        }

        _state.Registers.Segments[CS] = RealSegment(selector);
        Jump(offset);
        if (Pause(1)) { Push(next); }
    }

    private void ReturnFar(ushort extra)
    {
        if (!PostPop(out int first, I80286Lock.Continues)
            || !PostPop(out int second, I80286Lock.Ends)
            || !Take(first, out ushort offset)
            || !Take(second, out ushort selector))
        {
            return;
        }

        if (IsProtected)
        {
            ReturnProtected(selector, offset, extra, flags: null);
            return;
        }

        if (!Pause(2)) { return; }
        _state.Registers.Words[SP] += extra;
        _state.Registers.Segments[CS] = RealSegment(selector);
        Jump(offset);
    }

    private void ReturnFromInterrupt()
    {
        if (IsProtected && (_state.Registers.Flags & I80286Flags.NestedTask) != 0)
        {
            ReturnToTask();
            return;
        }

        if (!Pause(1)
            || !PostStackRead(4, out int third, I80286Lock.Continues)
            || !PostStackRead(0, out int first, I80286Lock.Continues)
            || !PostStackRead(2, out int second, I80286Lock.Ends)
            || !Take(third, out ushort flags)
            || !Take(first, out ushort offset)
            || !Take(second, out ushort selector))
        {
            return;
        }

        _state.Registers.Words[SP] += 6;
        if (IsProtected)
        {
            ReturnProtected(selector, offset, extra: 0, flags);
            return;
        }

        if (!Pause(2)) { return; }
        LoadFlags(flags);
        _state.Registers.Segments[CS] = RealSegment(selector);
        _state.NmiMasked = false;
        Jump(offset);
    }

    // Checks that the stack has room for some words, before anything can no longer be undone.
    private bool CheckPush(int words)
    {
        for (int index = 1; index <= words; index++)
        {
            if (!CheckAccess(SS, (ushort)(_state.Registers.Words[SP] - 2 * index), word: true, writes: true))
            {
                return false;
            }
        }

        return true;
    }

    private void Halt()
    {
        if (IsProtected && _state.Registers.Level != 0)
        {
            Fault(GeneralProtection, 0);
            return;
        }

        if (Post(I80286BusCycle.Halt, 2, word: true)) { _halts = true; }
    }

    // WAIT, which interrupts can come into.
    private void WaitForCoprocessor()
    {
        const I80286MachineStatus Switched = I80286MachineStatus.MonitorCoprocessor | I80286MachineStatus.TaskSwitched;
        if ((_state.Registers.Status & Switched) == Switched)
        {
            Fault(7);
            return;
        }

        if ((_state.SampledSignals & I80286Signals.Busy) != 0)
        {
            Repeat(1);
            return;
        }

        bool emulates = (_state.Registers.Status & I80286MachineStatus.Emulate) != 0;
        if (!emulates && (_state.SampledSignals & I80286Signals.CoprocessorError) != 0)
        {
            Fault(16);
            return;
        }

        Finish(7);
    }

    // ESC hands the 80287 its instruction, and where it and its memory operand are, through ports F8 and FC.
    private void Escape()
    {
        if ((_state.Registers.Status & (I80286MachineStatus.Emulate | I80286MachineStatus.TaskSwitched)) != 0)
        {
            Fault(7);
            return;
        }

        ref I80286Instruction instruction = ref _state.Instruction;

        // It looks at the 80287 once, before it begins: the command makes the 80287 busy.
        if (_step < _state.StepCount)
        {
            _step++;
        }
        else
        {
            if (WaitsForCoprocessor(instruction.Opcode, instruction.ModRM))
            {
                if ((_state.SampledSignals & I80286Signals.Busy) != 0)
                {
                    Repeat(1);
                    return;
                }

                if ((_state.SampledSignals & I80286Signals.CoprocessorError) != 0)
                {
                    Fault(16);
                    return;
                }
            }

            AddStep();
        }

        const uint CommandPort = 0xF8;
        const uint PointerPort = 0xFC;
        ushort command = (ushort)(instruction.ModRM << 8 | instruction.Opcode);
        ushort code = _state.Registers.Segments[CS].Selector;
        if (OperandIsRegister)
        {
            if (Pause(5)
                && WritePort(CommandPort, command)
                && WritePort(PointerPort, instruction.Start)
                && WritePort(PointerPort, code))
            {
                Finish(7);
            }

            return;
        }

        if (LocateOperand()
            && Pause(11)
            && CheckAccess(_segment, _offset, word: true, writes: false)
            && Pause(2)
            && WritePort(CommandPort, command)
            && Pause(3)
            && WritePort(PointerPort, instruction.Start)
            && WritePort(PointerPort, code)
            && WritePort(PointerPort, _offset)
            && WritePort(PointerPort, _state.Registers.Segments[_segment].Selector))
        {
            Finish(7);
        }
    }

    // Whether an ESC waits for the 80287 and minds its error. FNSTENV, FNSTCW, FNCLEX, FNINIT, FSETPM, FNSAVE, FNSTSW and
    // FNSTSW AX don't (80286 Programmer's Reference Manual, appendix B, on #MF).
    private static bool WaitsForCoprocessor(byte opcode, byte operand)
    {
        int operation = operand >> 3 & 7;
        bool isRegister = operand >= 0xC0;
        return opcode switch
        {
            0xD9 or 0xDD => isRegister || operation < 6,
            0xDB => operand is < 0xE2 or > 0xE4,
            0xDF => operand != 0xE0,
            _ => true
        };
    }

    private bool WritePort(uint port, ushort value) => Post(I80286BusCycle.IoWrite, port, word: true, value);

    // IN and OUT.
    private void MovePort(byte opcode)
    {
        if (!CheckIoPrivilege()) { return; }
        bool word = (opcode & 1) != 0;
        ushort port = opcode < 0xE8 ? _state.Instruction.Immediate : _state.Registers.Words[DX];
        if ((opcode & 2) != 0)
        {
            if (Post(I80286BusCycle.IoWrite, port, word, _state.Registers.Words[AX])) { Finish(3); }
            return;
        }

        int step = _step;
        if (Post(I80286BusCycle.IoRead, port, word, isRead: true) && Take(step, out ushort value))
        {
            SetRegister(AX, word, value);
            Finish(1);
        }
    }
}
