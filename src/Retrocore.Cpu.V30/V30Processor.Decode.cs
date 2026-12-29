// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.V30;

public sealed partial class V30Processor<TBus>
{
    private const byte RepeatNotCarry = 0x64;
    private const byte RepeatCarry = 0x65;
    private const byte RepeatNotEqual = 0xF2;
    private const byte RepeatEqual = 0xF3;

    // The bytes a routine can take: those in the queue, and those that get there in the next clock.
    private int VisibleBytes => _state.QueueCount + (_state.ArrivalDelay == 1 ? _state.ArrivingBytes : 0);

    // One clock of the execution unit. It decodes the next opcode in the clock of an instruction's last step, unless the
    // bus was still busy for the instruction a step before.
    private void RunExecution()
    {
        _state.AtBoundary = false;

        // With a request behind another the execution unit stops until the first one's last bus cycle is past its T1.
        if (_state.HasQueuedRequest && !IsLastCycleRunning) { return; }

        if (_state.Delay != 0)
        {
            _state.Delay--;
            return;
        }

        switch (_state.Phase)
        {
            case V30Phase.Opcode:
                TakeOpcode();
                return;
            case V30Phase.Prefix:
                _state.Phase = V30Phase.Opcode;
                return;
            case V30Phase.ModRM:
                if (TryTakeModRM()) { RunStep(); }
                return;
            case V30Phase.DisplacementGap:
                if (_state.QueueCount == 0)
                {
                    _state.DisplacementStalled = true;
                    return;
                }

                _state.Phase = V30Phase.Displacement;
                return;
            case V30Phase.Displacement:
                if (TryTakeDisplacement()) { RunStep(); }
                return;
            case V30Phase.Address:
                if (--_state.AddressDelay == 0) { BeginMemoryOperand(); }
                return;
            case V30Phase.OperandRead:
                if (_state.HasRequest) { return; }
                LatchRead();
                _state.Phase = V30Phase.Execute;
                return;
            case V30Phase.Finish:
                Finish();
                return;
            default:
                RunStep();
                return;
        }
    }

    private bool IsLastCycleRunning =>
        _state.Cycle != I8086BusCycle.Fetch
            && _state.BusState is (I8086BusState.T2 or I8086BusState.T3 or I8086BusState.Wait)
            && IsLastCycleOfRequest;

    private void TakeOpcode()
    {
        if (_state.QueueCount == 0 || _state.QueueOperation != I8086QueueOperation.None) { return; }
        if (!_state.InInstruction)
        {
            _state.LockHeld = false;
            _state.InstructionStart = _state.InstructionPointer;
            _state.InInstruction = true;
            _state.AtBoundary = true;
            _state.IsStarting = false;
            _state.InhibitInterrupts = false;
            _state.BoundaryAllowsIntr = true;
            _state.IsNative = HasFlag(V30Flags.Native);
            _state.InstructionTrap = StartsTrap;
            _state.HasBoundary = false;
            _state.HardwareInterrupt = false;
        }

        _state.Opcode = TakeByte(isEarly: false);
        _state.QueueOperation = _state.IsExtended ? I8086QueueOperation.SubsequentByte : I8086QueueOperation.FirstByte;
        _state.QueueByte = _state.Opcode;
        _state.Info = (_state.IsNative
            ? _state.IsExtended ? V30Decoder.Extended : V30Decoder.Native
            : _state.IsExtended ? V30Decoder.EmulationExtended : V30Decoder.Emulation)[_state.Opcode];

        _state.HasOpcode = true;
    }

    // Decodes the opcode that the last clock took. That clock can be an instruction boundary, where the registers have to
    // show, and can still be given, what the instruction starts with.
    private void DecodeOpcode()
    {
        _state.HasOpcode = false;
        if ((_state.Info.Traits & V30OpcodeTraits.Immediate) != 0)
        {
            RunImmediate();
        }
        else if (_state.Info.HasModRM)
        {
            _state.Phase = V30Phase.ModRM;
        }
        else
        {
            BeginRoutine();
        }
    }

    // Runs what the decoder does alone: a prefix, which takes another clock, or an instruction of two clocks.
    private void RunImmediate()
    {
        _state.Phase = V30Phase.Prefix;
        switch (_state.Opcode)
        {
            case 0x26 or 0x2E or 0x36 or 0x3E:
                _state.HasOverride = true;
                _state.Override = (I8086Segment)((_state.Opcode >> 3) & 3);
                return;
            case 0x0F or 0xED:
                _state.IsExtended = true;
                return;
            case RepeatNotCarry or RepeatCarry or RepeatNotEqual or RepeatEqual when _state.IsNative:
                _state.Repeat = _state.Opcode;
                return;
            case 0xF0 or 0xF1:
                _state.Locked = true;
                return;
            case 0xF4 or 0x76:
                Halt();
                return;
        }

        _state.Phase = V30Phase.Finish;
        switch (_state.Opcode)
        {
            case 0xFD:
                CurrentFlags |= I8086Flags.Direction;
                return;
            case 0xFC:
                CurrentFlags &= ~I8086Flags.Direction;
                return;
            case 0xFB:
                // An interrupt can't follow until the next instruction, which the last clock's flags still decide.
                _state.NewFlags = CurrentFlags | I8086Flags.InterruptEnable;
                _state.HasNewFlags = true;
                return;
            case 0xFA or 0xF3:
                CurrentFlags &= ~I8086Flags.InterruptEnable;
                return;
            case 0xF9 or 0x37:
                CurrentFlags |= I8086Flags.Carry;
                return;
            case 0xF8:
                CurrentFlags &= ~I8086Flags.Carry;
                return;
            default:
                CurrentFlags ^= I8086Flags.Carry;
                return;
        }
    }

    // The flags as the instruction before leaves them, which can still be on their way to the register.
    private ref I8086Flags CurrentFlags => ref _state.HasNewFlags ? ref _state.NewFlags : ref _state.Flags;

    // A register operand is there at once, so the routine's first step runs in the same clock.
    private bool TryTakeModRM()
    {
        if (_state.QueueCount == 0) { return false; }
        _state.ModRM = TakeOperandByte();
        int mode = _state.ModRM >> 6;
        if (mode == 3)
        {
            BeginRoutine();
            return true;
        }

        _state.HasMemory = true;
        _state.DisplacementBytes = (byte)(mode == 1 ? 1 : mode == 2 || (_state.ModRM & 7) == 6 ? 2 : 0);
        _state.Displacement = 0;
        _state.DisplacementTaken = 0;
        _state.DisplacementStalled = false;
        if (_state.DisplacementBytes != 0)
        {
            _state.Phase = _state.DisplacementBytes == 1 ? V30Phase.DisplacementGap : V30Phase.Displacement;
        }
        else if (_state.Info.UsesOperandFirst)
        {
            // The clock in which fetched bytes are about to reach the queue saves one.
            _state.AddressDelay = (byte)(_state.ArrivalDelay == 1 ? 3 : 4);
            _state.Phase = V30Phase.Address;
        }
        else
        {
            BeginMemoryOperand();
        }

        return false;
    }

    // Reports whether the routine's first step runs in this clock, as it does when nothing has to be transferred first.
    private bool TryTakeDisplacement()
    {
        if (_state.QueueCount == 0)
        {
            _state.DisplacementStalled = true;
            return false;
        }

        _state.Displacement |= (ushort)(TakeOperandByte() << (8 * _state.DisplacementTaken++));
        if (_state.DisplacementTaken != _state.DisplacementBytes)
        {
            _state.Phase = V30Phase.DisplacementGap;
            return false;
        }

        if (_state.DisplacementBytes == 1) { _state.Displacement = (ushort)(sbyte)_state.Displacement; }
        if (!_state.Info.UsesOperandFirst)
        {
            BeginMemoryOperand();
            return true;
        }

        // Waiting for the queue costs the address a clock.
        _state.AddressDelay = (byte)(_state.DisplacementStalled ? 3 : 2);
        _state.Phase = V30Phase.Address;
        return false;
    }

    private byte TakeOperandByte()
    {
        byte value = TakeByte(isEarly: false);
        _state.QueueOperation = I8086QueueOperation.SubsequentByte;
        _state.QueueByte = value;
        return value;
    }

    // The memory operand's address is there: starts its transfer, or the routine.
    private void BeginMemoryOperand()
    {
        int form = _state.ModRM & 7;
        bool isDirect = _state.ModRM >> 6 == 0 && form == 6;
        ref I8086WordRegisters r = ref _state.Registers;
        int address = isDirect
            ? 0
            : form switch
            {
                0 => r[BX] + r[SI],
                1 => r[BX] + r[DI],
                2 => r[BP] + r[SI],
                3 => r[BP] + r[DI],
                4 => r[SI],
                5 => r[DI],
                6 => r[BP],
                _ => r[BX]
            };

        _state.EffectiveAddress = (ushort)(address + _state.Displacement);
        _state.OperandSegment = form is 2 or 3 || (form == 6 && !isDirect) ? I8086Segment.Stack : I8086Segment.Data;
        SetOffset(_state.EffectiveAddress);
        BeginRoutine();
        if ((_state.Info.Traits & V30OpcodeTraits.Reads) != 0)
        {
            RequestMemory(isWrite: false, delay: 0);
            _state.Phase = V30Phase.OperandRead;
        }
        else if ((_state.Info.Traits & V30OpcodeTraits.Writes) != 0)
        {
            RequestMemory(isWrite: true, delay: 0);
            _state.WriteReserved = true;
        }
    }

    // Everything is there for the routine to run.
    private void BeginRoutine()
    {
        V30OpcodeInfo info = _state.Info;
        _state.IsWord = (info.Traits & V30OpcodeTraits.Word) != 0;
        _state.Phase = V30Phase.Execute;
        _state.Routine = info.Routine;
        _state.Step = 0;
        if (!_state.IsNative)
        {
            if (!_state.IsExtended) { BeginEmulationRoutine(); }
            return;
        }

        if ((info.Traits & V30OpcodeTraits.Segment) != 0) { _state.InhibitInterrupts = true; }
        int selector = (((_state.Opcode & 0x80) != 0 ? _state.ModRM : _state.Opcode) >> 3) & 7;
        _state.Operation = (V30Operation)selector;
        if ((info.Traits & V30OpcodeTraits.Group) != 0)
        {
            _state.Decoding = 1;
            _state.Routine = (_state.Opcode & 8) == 0 ? ArithmeticGroup(selector) : CountGroup(selector);
            _state.WholeRegister = _state.Opcode == 0xFE && selector >= 2;
        }
        else if (_state.Repeat != 0 && !_state.IsExtended)
        {
            _state.Routine = Repeated(_state.Routine);
        }
        else if (_state.Opcode == 0xD6 && !_state.IsExtended)
        {
            // The chip's microcode has nothing for D6. It runs on for 16 clocks, to the next opcode's routine, XLAT.
            _state.Decoding = 16;
        }
    }

    private static V30Routine ArithmeticGroup(int selector) =>
        selector switch
        {
            0 or 1 => V30Routine.TestImmediate,
            2 => V30Routine.Not,
            3 => V30Routine.Negate,
            4 => V30Routine.Multiply,
            5 => V30Routine.MultiplySigned,
            6 => V30Routine.Divide,
            _ => V30Routine.DivideSigned
        };

    private static V30Routine CountGroup(int selector) =>
        selector switch
        {
            0 or 1 => V30Routine.Count,
            2 => V30Routine.CallOperand,
            3 => V30Routine.CallFarOperand,
            4 => V30Routine.JumpOperand,
            5 => V30Routine.JumpFarOperand,
            _ => V30Routine.PushOperand
        };

    private static V30Routine Repeated(V30Routine routine) =>
        routine switch
        {
            V30Routine.InputString => V30Routine.RepeatInputString,
            V30Routine.OutputString => V30Routine.RepeatOutputString,
            V30Routine.MoveString => V30Routine.RepeatMoveString,
            V30Routine.CompareString => V30Routine.RepeatCompareString,
            V30Routine.StoreString => V30Routine.RepeatStoreString,
            V30Routine.LoadString => V30Routine.RepeatLoadString,
            V30Routine.ScanString => V30Routine.RepeatScanString,
            _ => routine
        };

    // Runs a step of the routine, or runs it again when it could not finish.
    private void RunStep()
    {
        if (_state.Decoding != 0)
        {
            _state.Decoding--;
            return;
        }

        bool isLast = _state.Ending;
        _state.AfterWriteWait = _state.AwaitingOperand && _state.WriteAccepted;
        _state.AwaitingOperand = false;
        _state.Stalled = false;
        byte next = (byte)(_state.Step + 1);
        _state.NextStep = next;
        V30Routine routine = _state.Routine;
        RunRoutine();
        if (_state.Stalled) { return; }
        _state.Step = _state.NextStep;
        _state.AfterWriteWaitStep = _state.AfterWriteWait && _state.NextStep == next && _state.Routine == routine;
        if (isLast)
        {
            EndRoutine();
        }
        else if (_state.Ending)
        {
            _state.EndedOnRequest = _state.HasRequest;
            if (!_state.HasRequest && _state.FlushWait == V30FlushWait.None)
            {
                ChooseBoundary(canDecode: _state.QueueCount != 0);
            }
        }
    }

    // The routine's last step has run. The next opcode is taken in the same clock when nothing holds it up.
    private void EndRoutine()
    {
        bool overlaps = !_state.EndedOnRequest
            && !_state.HasRequest
            && !_state.WriteAccepted
            && _state.QueueOperation == I8086QueueOperation.None
            && _state.NextQueueOperation == I8086QueueOperation.None;

        if (overlaps
            && _state.QueueCount != 0
            && _state.FlushWait == V30FlushWait.None
            && !_state.HasBoundary
            && !_state.InhibitInterrupts)
        {
            SetBoundary(DueInterrupt(_state.InstructionTrap));
        }

        _state.Phase = V30Phase.Finish;

        // A write that ends in this clock takes the next.
        if (!_state.WriteAccepted) { FinishRoutine(); }
        if (overlaps && (_state.InhibitInterrupts || DueInterrupt(_state.PendingTrap) == V30Interrupt.None))
        {
            RunExecution();
        }
    }

    private void Finish()
    {
        if ((_state.Info.Traits & V30OpcodeTraits.Immediate) != 0 && !_state.HardwareInterrupt)
        {
            _state.BoundaryAllowsIntr = (_state.DecodeFlags & I8086Flags.InterruptEnable) != 0;
            ChooseBoundary(canDecode: _state.QueueCount != 0);
        }

        FinishRoutine();
    }

    // Ends the instruction once the bus unit is done with its request and its flush.
    private void FinishRoutine()
    {
        if (_state.HasRequest || (_state.FlushWait != V30FlushWait.None && !_state.FlushOverlapsInterrupt)) { return; }
        EndInstruction();
    }

    private void EndInstruction()
    {
        _state.PendingTrap = _state.InstructionTrap;
        if (_state.InhibitInterrupts) { _state.HasBoundary = false; }
        ClearInstruction();
    }

    private void ClearInstruction()
    {
        _state.HasOpcode = false;
        _state.Phase = V30Phase.Opcode;
        _state.Info = default;
        _state.InInstruction = false;
        _state.IsExtended = false;
        _state.Locked = false;
        _state.Repeat = 0;
        _state.HasOverride = false;
        _state.OperandSegment = I8086Segment.Data;
        _state.HasMemory = false;
        _state.WholeRegister = false;
        _state.WriteReserved = false;
        _state.HasOperand = false;
        _state.HasWriteData = false;
        _state.LatchRead = false;
        _state.HasOffset = false;
        _state.ReadCount = 0;
        _state.ReadResults = 0;
        _state.Delay = 0;
        _state.Decoding = 0;
        _state.Step = 0;
        _state.Ending = false;
        _state.EndedOnRequest = false;
        _state.AwaitingOperand = false;
        _state.AfterWriteWaitStep = false;
        _state.Nonzero = false;
    }
}
