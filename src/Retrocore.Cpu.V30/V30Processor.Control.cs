// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.V30;

public sealed partial class V30Processor<TBus>
{
    private const int TrapType = 1;
    private const int NonMaskableType = 2;
    private const int BreakpointType = 3;
    private const int OverflowType = 4;
    private const int BoundType = 5;

    // The last step but one of a jump: goes to an address that has just been added up.
    private void JumpToSum(int target)
    {
        if (!CanFlush(isEnding: true, isFromOperand: false)) { return; }
        Flush((ushort)target, isEnding: true, isFromSum: true);
        End();
    }

    // The same for an address that has been there for longer.
    private void JumpTo(ushort target)
    {
        if (!CanFlush(isEnding: true, isFromOperand: false)) { return; }
        Flush(target, isEnding: true);
        End();
    }

    // The same for one that a read brings.
    private void JumpToOperand()
    {
        if (!CanFlush(isEnding: true, isFromOperand: true) || !TryTakeOperand(out ushort target)) { return; }
        Flush(target, isEnding: true, isFromOperand: true);
        End();
    }

    private bool IsConditionTrue(int condition)
    {
        bool isLess = HasFlag(I8086Flags.Sign) != HasFlag(I8086Flags.Overflow);
        bool result = (condition >> 1) switch
        {
            0 => HasFlag(I8086Flags.Overflow),
            1 => HasFlag(I8086Flags.Carry),
            2 => HasFlag(I8086Flags.Zero),
            3 => HasFlag(I8086Flags.Carry) || HasFlag(I8086Flags.Zero),
            4 => HasFlag(I8086Flags.Sign),
            5 => HasFlag(I8086Flags.Parity),
            6 => isLess,
            _ => isLess || HasFlag(I8086Flags.Zero)
        };

        return result == ((condition & 1) == 0);
    }

    private void JumpConditional()
    {
        switch (_state.Step)
        {
            case 0:
                _ = TryTakeLowB();
                break;
            case 1:
                if (IsConditionTrue(_state.Opcode & 0xF)) { Jump(4); }
                break;
            case 2:
                End();
                break;
            case 4:
                _state.A = GetPointer();
                Suspend();
                break;
            case 5:
                JumpToSum(_state.A + _state.B);
                break;
        }
    }

    // LOOP, LOOPE, LOOPNE and JCXZ take their jump here.
    private void LoopJump(int step)
    {
        switch (step)
        {
            case 0:
                Suspend();
                break;
            case 1:
                _state.B = GetPointer();
                break;
            case 2:
                JumpToSum(_state.B + _state.A);
                break;
        }
    }

    // LOOPNE and LOOPE
    private void LoopWhile()
    {
        switch (_state.Step)
        {
            case 0:
                _state.Count = _state.Registers[CX];
                break;
            case 2:
                if (!TryTakeLowA()) { return; }
                if (--_state.Count != 0 && HasFlag(I8086Flags.Zero) == ((_state.Opcode & 1) != 0)) { Jump(4); }
                break;
            case 3:
                End();
                break;
            case 4:
                _state.Registers[CX] = _state.Count;
                break;
            default:
                LoopJump(_state.Step - 5);
                break;
        }
    }

    private void Loop()
    {
        switch (_state.Step)
        {
            case 0:
                _ = TryTakeLowA();
                break;
            case 1:
                _state.Registers[CX]--;
                break;
            case 2:
                if (_state.Registers[CX] != 0) { Jump(5); }
                break;
            case 3:
                End();
                break;
            default:
                LoopJump(_state.Step - 5);
                break;
        }
    }

    // JCXZ
    private void JumpCountZero()
    {
        switch (_state.Step)
        {
            case 0:
                _ = TryTakeLowA();
                break;
            case 2:
                if (_state.Registers[CX] == 0) { Jump(5); }
                break;
            case 3:
                End();
                break;
            default:
                LoopJump(_state.Step - 5);
                break;
        }
    }

    // JMP rel16
    private void JumpNear()
    {
        switch (_state.Step)
        {
            case 0:
                _ = TryTakeLowB();
                break;
            case 1:
                TakeHighB();
                if (!_state.Stalled) { Jump(2); }
                break;
            case 2:
                _state.A = GetPointer();
                Suspend();
                break;
            case 3:
                JumpToSum(_state.A + _state.B);
                break;
        }
    }

    // JMP rel8
    private void JumpShort()
    {
        switch (_state.Step)
        {
            case 0:
                _ = TryTakeLowB();
                break;
            case 1:
                Suspend();
                break;
            case 2:
                _state.A = GetPointer();
                break;
            case 3:
                JumpToSum(_state.A + _state.B);
                break;
        }
    }

    // The offset goes to A and the segment to B.
    private void TakePointer(int step)
    {
        switch (step)
        {
            case 0:
                _ = TryTakeLowA();
                break;
            case 1:
                _ = TryTakeHighA();
                break;
            case 2:
                _ = TryTakeLowB();
                break;
            case 3:
                TakeHighB();
                break;
        }
    }

    private void JumpFar()
    {
        switch (_state.Step)
        {
            case 4:
                SetSegment(CS, _state.B);
                Suspend();
                break;
            case 5:
                JumpTo(_state.A);
                break;
            default:
                TakePointer(_state.Step);
                break;
        }
    }

    private void JumpOperand()
    {
        if (_state.Step != 0 || !CanFlush(isEnding: true, isFromOperand: false)) { return; }
        Flush(GetOperand(), isEnding: true);
        End();
    }

    private void JumpFarOperand()
    {
        switch (_state.Step)
        {
            case 0:
                if (TryTakeOperand(out ushort offset)) { _state.B = offset; }
                break;
            case 1:
                if (!TryRequest()) { return; }
                Suspend();
                SetOffset(_state.EffectiveAddress + 2);
                RequestMemory(isWrite: false);
                break;
            case 2:
                if (TryTakeOperand(out ushort segment)) { SetSegment(CS, segment, isFromOperand: true); }
                break;
            case 3:
                JumpTo(_state.B);
                break;
        }
    }

    // CALL rel16
    private void CallNear()
    {
        switch (_state.Step)
        {
            case 0:
                _ = TryTakeLowA();
                break;
            case 1:
                _ = TryTakeHighA();
                break;
            case 2:
                _state.Registers[SP] -= 2;
                SetOffset(_state.Registers[SP]);
                Suspend();
                break;
            case 3:
                _state.B = GetPointer();
                break;
            case 4:
                if (!CanFlush(isEnding: false, isFromOperand: false)) { return; }
                Flush((ushort)(_state.B + _state.A), isEnding: false, isFromSum: true);
                break;
            case 5:
                if (!TryRequest()) { return; }
                SetOperand(_state.B);
                RequestStack(isWrite: true);
                End();
                break;
        }
    }

    private void CallOperand()
    {
        switch (_state.Step)
        {
            case 0:
                _state.A = GetPointer();
                break;
            case 1:
                if (!CanFlush(isEnding: false, isFromOperand: false)) { return; }
                SetOffset(_state.Registers[SP] - 2);
                Flush(GetOperand(), isEnding: false);
                break;
            case 2:
                if (!TryRequest()) { return; }
                _state.Registers[SP] -= 2;
                RequestStack(isWrite: true);
                break;
            case 3:
                SetOperand(_state.A);
                End();
                break;
        }
    }

    // CALL seg:offset
    private void CallFar()
    {
        TakePointer(_state.Step);
        if (_state.Step == 3 && !_state.Stalled) { Continue(V30Routine.PushAndJumpFar); }
    }

    private void CallFarOperand()
    {
        switch (_state.Step)
        {
            case 0:
                Suspend();
                break;
            case 1:
                if (TryTakeOperand(out ushort offset)) { _state.A = offset; }
                break;
            case 2:
                if (!TryRequest()) { return; }
                SetOffset(_state.EffectiveAddress + 2);
                RequestMemory(isWrite: false);
                break;
            case 3:
                if (!TryTakeOperand(out ushort segment)) { return; }
                _state.B = segment;
                Continue(V30Routine.PushAndJumpFar);
                break;
        }
    }

    private void PushAndJumpFar()
    {
        switch (_state.Step)
        {
            case 0:
                Suspend();
                break;
            case 1:
                if (TrySynchronize()) { SetOperand(_state.Segments[CS]); }
                break;
            case 2:
                if (!TryRequest()) { return; }
                SetOffset(_state.Registers[SP] - 2);
                RequestStack(isWrite: true);
                break;
            case 3:
                if (TrySynchronize()) { SetOperand(GetPointer()); }
                break;
            case 4:
                if (!TryRequest()) { return; }
                SetSegment(CS, _state.B);
                SetOffset(_state.Registers[SP] - 4);
                RequestStack(isWrite: true);
                break;
            case 5:
                JumpTo(_state.A);
                break;
            case 6:
                _state.Registers[SP] -= 4;
                break;
        }
    }

    // RET
    private void Return()
    {
        switch (_state.Step)
        {
            case 0:
                _ = TryBeginReturn();
                break;
            case 2:
                _state.Registers[SP] += 2;
                break;
            case 3:
                JumpToOperand();
                break;
        }
    }

    // Reads the return address.
    private bool TryBeginReturn()
    {
        if (!TryRequest()) { return false; }
        Suspend();
        SetOffset(_state.Registers[SP]);
        RequestStack(isWrite: false);
        return true;
    }

    // RET imm16, and RETF imm16 as far as its second word.
    private void ReturnAndDrop()
    {
        bool isFar = _state.Opcode == 0xCA;
        switch (_state.Step)
        {
            case 0:
                _ = TryTakeLowB();
                break;
            case 1:
                TakeHighB();
                break;
            case 2:
                _ = TryBeginReturn();
                break;
            case 4:
                if (isFar) { ReadReturnSegment(); }
                break;
            case 5:
                if (isFar)
                {
                    Continue(V30Routine.EndReturnFar);
                }
                else
                {
                    _state.Registers[SP] += (ushort)(_state.B + 2);
                }

                break;
            case 6:
                JumpToOperand();
                break;
        }
    }

    private void ReadReturnSegment()
    {
        if (!TryRequest()) { return; }
        SetOffset(_state.Registers[SP] + 2);
        RequestStack(isWrite: false);
    }

    private void ReturnFar()
    {
        switch (_state.Step)
        {
            case 0:
                _ = TryBeginReturn();
                break;
            case 1:
                _state.B = 0;
                break;
            case 2:
                ReadReturnSegment();
                break;
            case 3:
                Continue(V30Routine.EndReturnFar);
                break;
        }
    }

    private void EndReturnFar()
    {
        switch (_state.Step)
        {
            case 0:
                if (TryTakeOperand(out ushort offset)) { _state.C = offset; }
                break;
            case 1:
                _state.Registers[SP] += (ushort)(_state.B + 4);
                break;
            case 2:
                if (TryTakeOperand(out ushort segment)) { SetSegment(CS, segment, isFromOperand: true); }
                break;
            case 3:
                JumpTo(_state.C);
                break;
        }
    }

    private void ReturnFromInterrupt()
    {
        if (_state.Step == 0)
        {
            _ = TryBeginReturn();
        }
        else
        {
            Continue(V30Routine.EndReturnFromInterrupt);
        }
    }

    private void EndReturnFromInterrupt()
    {
        switch (_state.Step)
        {
            case 1:
                if (!TryRequest()) { return; }
                Suspend();
                SetOffset(_state.Registers[SP] + 2);
                RequestStack(isWrite: false);
                break;
            case 2:
                if (TryTakeOperand(out ushort offset)) { _state.InstructionPointer = offset; }
                break;
            case 3:
                if (!TryRequest()) { return; }
                SetOffset(_state.Registers[SP] + 4);
                RequestStack(isWrite: false);
                break;
            case 4:
                if (!CanFlush(isEnding: false, isFromOperand: true) || !TryTakeOperand(out ushort segment)) { return; }
                SetSegment(CS, segment, isFromOperand: true);
                Flush(_state.InstructionPointer, isEnding: false, isFromOperand: true);
                break;
            case 5:
                _state.Registers[SP] += 6;
                break;
            case 6:
                if (!TryTakeOperand(out ushort flags)) { return; }
                LoadFlags(flags);
                End();
                break;
        }
    }

    // INT 3
    private void Breakpoint()
    {
        if (_state.Step == 0)
        {
            Suspend();
        }
        else
        {
            BeginInterruptRoutine(BreakpointType);
        }
    }

    // INT imm8
    private void SoftwareInterrupt()
    {
        if (TryTakeByte(out byte type)) { BeginInterruptRoutine(type); }
    }

    // INTO
    private void InterruptOnOverflow()
    {
        switch (_state.Step)
        {
            case 0:
                if (HasFlag(I8086Flags.Overflow)) { Jump(3); }
                break;
            case 1:
                End();
                break;
            case 3:
                BeginInterruptRoutine(OverflowType);
                break;
        }
    }

    // Raises interrupt 5 when the register is, as a signed number, outside the two bounds at the operand.
    private void Bound()
    {
        switch (_state.Step)
        {
            case 0:
                if (TryTakeOperand(out ushort lower)) { _state.C = lower; }
                break;
            case 1:
                if (!TryRequest()) { return; }
                SetOffset(_state.EffectiveAddress + 2);
                RequestMemory(isWrite: false);
                break;
            case 4:
                if ((short)_state.Registers[RegisterField] < (short)_state.C) { Jump(10); }
                break;
            case 5 or 10:
                if (TryTakeOperand(out ushort upper)) { _state.C = upper; }
                break;
            case 7:
                if ((short)_state.C < (short)_state.Registers[RegisterField]) { Jump(11); }
                break;
            case 8:
                End();
                break;
            case 11:
                BeginInterruptRoutine(BoundType);
                break;
        }
    }

    // The trap and NMI
    private void BeginHardwareInterrupt(int type)
    {
        if (_state.Step == 0)
        {
            Suspend();
        }
        else
        {
            BeginInterruptRoutine(type);
        }
    }

    // INTR: two acknowledge cycles, the second of which reads the type.
    private void BeginMaskableInterrupt()
    {
        switch (_state.Step)
        {
            case 0:
                if (!TryRequest()) { return; }
                Suspend();
                RequestAcknowledge();
                break;
            case 1:
                _ = TryTakeOperand(out _);
                break;
            case 2:
                if (TryRequest()) { RequestAcknowledge(); }
                break;
            case 3:
                if (TryTakeOperand(out ushort type)) { BeginInterruptRoutine(type); }
                break;
        }
    }

    private void RequestAcknowledge()
    {
        SetOffset(0);
        Request(I8086BusCycle.InterruptAcknowledge, I8086Segment.Code, segmentBase: 0);
    }

    private void BeginInterruptRoutine(int type)
    {
        _state.B = (byte)type;
        Continue(V30Routine.Interrupt);
    }

    // Any interrupt, and BRKEM and CALLN, which leave IF and TF alone and choose the mode.
    private void RunInterrupt()
    {
        bool isEmulation = _state.Routine == V30Routine.EmulationInterrupt;
        switch (_state.Step)
        {
            case 1:
                _state.IsWord = true;
                Suspend();
                break;
            case 2:
                RequestVector(_state.B * 4);
                break;
            case 4:
                RequestVector((_state.B * 4) + 2);
                break;
            case 5:
                if (TryTakeOperand(out ushort offset)) { _state.C = offset; }
                break;
            case 7:
                if (TryTakeOperand(out ushort segment)) { _state.A = segment; }
                break;
            case 8:
                if (TrySynchronize()) { SetOperand(FlagsWord); }
                break;
            case 9:
                if (!TryRequest()) { return; }
                SetOffset(_state.Registers[SP] - 2);
                RequestStack(isWrite: true);
                if (isEmulation)
                {
                    _state.Flags |= V30Flags.Native;
                }
                else
                {
                    _state.Flags &= ~(I8086Flags.Trap | I8086Flags.InterruptEnable);
                }

                break;
            case 10:
                if (!TrySynchronize()) { return; }
                SetOperand(_state.Segments[CS]);
                SetOffset(_state.Registers[SP] - 4);
                if (!isEmulation)
                {
                    _state.Flags |= V30Flags.Native;
                }
                else if (_state.Opcode != 0xFF)
                {
                    Jump(12);
                }

                break;
            case 11:
                if (isEmulation) { EnterEmulationMode(); }
                break;
            case 13:
                if (!TryRequest()) { return; }
                SetSegment(CS, _state.A);
                RequestStack(isWrite: true);
                break;
            case 14:
                if (!TrySynchronize()) { return; }
                SetOperand(_state.InstructionPointer);
                SetOffset(_state.Registers[SP] - 6);
                break;
            case 15:
                if (!TryRequest()) { return; }
                RequestStack(isWrite: true);
                break;
            case 16:
                if (!CanFlush(isEnding: true, isFromOperand: false)) { return; }
                _state.Registers[SP] -= 6;
                Flush(_state.C, isEnding: true);
                End();
                break;
        }
    }

    // Reads a word of the vector table, which is in no segment.
    private void RequestVector(int address)
    {
        if (!TryRequest()) { return; }
        SetOffset(address);
        Request(I8086BusCycle.MemoryRead, I8086Segment.Code, segmentBase: 0);
    }

    // WAIT looks at POLL every few clocks, and at interrupts, which come back to it.
    private void Wait()
    {
        switch (_state.Step)
        {
            case 0:
                if ((_state.SampledSignals & I8086Signals.Busy) != 0) { Jump(3); }
                break;
            case 1:
                End();
                break;
            case 3:
                if (IsInterruptPending) { Jump(5); }
                break;
            case 4:
                Jump(0);
                break;
            case 5:
                Suspend();
                break;
            case 6:
                _state.B = GetPointer();
                break;
            case 7:
                JumpToSum(_state.B - 1);
                break;
        }
    }

    private void Nothing()
    {
        if (_state.Step == 0) { End(); }
    }
}
