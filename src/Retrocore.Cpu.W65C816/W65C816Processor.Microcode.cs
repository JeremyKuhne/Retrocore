// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.W65C816;

internal sealed partial class W65C816Processor<TBus>
{
    // WDC W65C816S data sheet, Table 5-7. Steps describe clock order; register-only transfers happen on completion.
    private void StartInstruction(byte opcode)
    {
        _state.Sequence = W65C816Sequence.Instruction;
        _state.Opcode = opcode;
        _state.NextStep = _state.StepCount = 0;
        _state.LinearStack = W65C816Stack.UsesLinearAddressing(opcode);
        switch (opcode)
        {
            case 0xEA: // NOP
            case 0x18: // CLC
            case 0x38: // SEC
            case 0x58: // CLI
            case 0x78: // SEI
            case 0xB8: // CLV
            case 0xD8: // CLD
            case 0xF8: // SED
            case 0xFB: // XCE
            case 0x1B: // TCS
            case 0x3B: // TSC
            case 0x5B: // TCD
            case 0x7B: // TDC
            case 0x88: // DEY
            case 0x8A: // TXA
            case 0x98: // TYA
            case 0x9A: // TXS
            case 0x9B: // TXY
            case 0xA8: // TAY
            case 0xAA: // TAX
            case 0xBA: // TSX
            case 0xBB: // TYX
            case 0xC8: // INY
            case 0xCA: // DEX
            case 0xE8: // INX
                AddSteps(MicroStep.Implied);
                break;
            case 0xEB: // XBA
                AddSteps(MicroStep.Idle, MicroStep.Implied);
                break;
            case 0xCB: // WAI
                AddSteps(MicroStep.Wait);
                break;
            case 0xDB: // STP
                AddSteps(MicroStep.Idle, MicroStep.Stop);
                break;
            case 0x42: // WDM
                AddSteps(MicroStep.SkipSignature);
                break;
            case 0x44: // MVP
            case 0x54: // MVN
                AddSteps(
                    MicroStep.OperandLow, MicroStep.OperandHigh, MicroStep.BlockRead,
                    MicroStep.BlockWrite, MicroStep.BlockIdle, MicroStep.BlockFinish);

                break;
            case 0xC2: // REP
            case 0xE2: // SEP
                AddSteps(MicroStep.OperandLow, MicroStep.StatusMask);
                break;
            case 0x20: // JSR a (1c)
                AddSteps(
                    MicroStep.OperandLow, MicroStep.OperandHigh, MicroStep.IdlePreviousProgram,
                    MicroStep.PushReturnHigh, MicroStep.JumpAfterPushReturnLow);

                break;
            case 0x00: // BRK
            case 0x02: // COP
                _state.Vector = (opcode, _state.Emulation) switch
                {
                    (0x00, true) => 0xFFFE,
                    (0x00, false) => 0xFFE6,
                    (_, true) => 0xFFF4,
                    _ => 0xFFE4
                };

                AddSteps(MicroStep.DiscardSignature);
                if (!_state.Emulation) { AddSteps(MicroStep.PushProgramBank); }
                AddSteps(
                    MicroStep.PushProgramHigh, MicroStep.PushProgramLow, MicroStep.PushInterruptStatus,
                    MicroStep.VectorLow, MicroStep.VectorHigh);

                break;
            case 0x40: // RTI (22g)
                AddSteps(
                    MicroStep.Idle, MicroStep.Idle, MicroStep.PullStatus,
                    MicroStep.PullProgramLow, MicroStep.PullProgramHigh);

                if (!_state.Emulation) { AddSteps(MicroStep.PullProgramBank); }
                break;
            default:
                if (!TryStartMemoryOperation(opcode) && !TryStartControlTransfer(opcode) && !TryStartStackTransfer(opcode))
                {
                    throw new InvalidOperationException($"Missing execution sequence for W65C816 opcode ${opcode:X2}.");
                }

                break;
        }
    }

    private void AddSteps(MicroStep first)
    {
        _state.Program[_state.StepCount++] = first;
    }

    private void AddSteps(MicroStep first, MicroStep second)
    {
        int count = _state.StepCount;
        _state.Program[count] = first;
        _state.Program[count + 1] = second;
        _state.StepCount = count + 2;
    }

    private void AddSteps(MicroStep first, MicroStep second, MicroStep third)
    {
        int count = _state.StepCount;
        _state.Program[count] = first;
        _state.Program[count + 1] = second;
        _state.Program[count + 2] = third;
        _state.StepCount = count + 3;
    }

    private void AddSteps(params ReadOnlySpan<MicroStep> steps)
    {
        Span<MicroStep> program = _state.Program;
        steps.CopyTo(program[_state.StepCount..]);
        _state.StepCount += steps.Length;
    }

    private void PrepareCycle(MicroStep step)
    {
        _state.BusAddress = ProgramAddress;
        _state.Access = W65C816BusAccess.None;
        _state.BusValue = 0;
        _state.RwbLow = false;
        switch (step)
        {
            case MicroStep.Opcode:
            case MicroStep.DiscardOpcode:
                _state.Access = W65C816BusAccess.OpcodeFetch;
                break;
            case MicroStep.OperandLow:
            case MicroStep.OperandHigh:
            case MicroStep.LoadImmediateLow:
            case MicroStep.LoadImmediateHigh:
            case MicroStep.DiscardSignature:
            case MicroStep.JumpWordHigh:
            case MicroStep.JumpLongBank:
            case MicroStep.CallBank:
            case MicroStep.BranchOffset:
            case MicroStep.MemoryOffset:
            case MicroStep.MemoryAddressHigh:
            case MicroStep.MemoryAddressBank:
                _state.Access = W65C816BusAccess.Program;
                break;
            case MicroStep.StatusMask:
            case MicroStep.IdlePreviousProgram:
            case MicroStep.BranchShort:
            case MicroStep.BranchLong:
            case MicroStep.RelativeStackAddress:
                _state.BusAddress = PriorProgramAddress;
                break;
            case MicroStep.IdleLastPush:
                _state.BusAddress = AddStack(1);
                break;
            case MicroStep.ReturnWithinBank:
                _state.BusAddress = _state.S;
                break;
            case MicroStep.IndexedMemoryIdle:
                _state.BusAddress = _state.IndexedIdleAddress;
                break;
            case MicroStep.PushReturnHigh:
                PrepareWrite(_state.S, (byte)(unchecked((ushort)(_state.Pc - 1)) >> 8));
                break;
            case MicroStep.JumpAfterPushReturnLow:
            case MicroStep.JumpLongAfterPushReturnLow:
                PrepareWrite(_state.S, unchecked((byte)(_state.Pc - 1)));
                break;
            case MicroStep.IndirectTargetLow:
            case MicroStep.IndirectTargetHigh:
            case MicroStep.IndirectTargetBank:
                PrepareIndirectTarget(step);
                break;
            case MicroStep.PushProgramBank:
                PrepareWrite(_state.S, _state.Pbr);
                break;
            case MicroStep.PushProgramHigh:
                PrepareWrite(_state.S, (byte)(_state.Pc >> 8));
                break;
            case MicroStep.PushProgramLow:
                PrepareWrite(_state.S, (byte)_state.Pc);
                break;
            case MicroStep.PushInterruptStatus:
                PrepareWrite(_state.S, _state.P);
                break;
            case MicroStep.PushHardwareStatus:
                // In emulation bit 4 of the stacked status denotes a software break, not X.
                PrepareWrite(_state.S, _state.Emulation ? (byte)(_state.P & ~Index8) : _state.P);
                break;
            case MicroStep.ResetStackRead:
                _state.BusAddress = _state.S;
                _state.Access = W65C816BusAccess.Data;
                break;
            case MicroStep.PushValueHigh:
                PrepareWrite(_state.S, (byte)(StackValue >> 8));
                break;
            case MicroStep.PushValueLow:
                PrepareWrite(_state.S, (byte)StackValue);
                break;
            case MicroStep.VectorLow:
            case MicroStep.VectorHigh:
                _state.BusAddress = step == MicroStep.VectorLow ? _state.Vector : _state.Vector + 1u;
                _state.Access = W65C816BusAccess.Data | W65C816BusAccess.VectorPull;
                break;
            case MicroStep.PullStatus:
            case MicroStep.PullProgramLow:
            case MicroStep.PullProgramHigh:
            case MicroStep.PullProgramBank:
            case MicroStep.PullValueLow:
            case MicroStep.PullValueHigh:
                _state.BusAddress = AddStack(1);
                _state.Access = W65C816BusAccess.Data;
                break;
            case MicroStep.DirectStackPointerLow:
            case MicroStep.DirectStackPointerHigh:
                _state.BusAddress = unchecked((ushort)(_state.D + _state.Operand + (step == MicroStep.DirectStackPointerHigh ? 1 : 0)));
                _state.Access = W65C816BusAccess.Data;
                break;
            case MicroStep.MemoryPointerLow:
            case MicroStep.MemoryPointerHigh:
            case MicroStep.MemoryPointerBank:
                _state.BusAddress = PointerByteAddress(step == MicroStep.MemoryPointerLow ? 0 : step == MicroStep.MemoryPointerHigh ? 1 : 2);
                _state.Access = W65C816BusAccess.Data;
                break;
            case MicroStep.ReadMemoryLow:
            case MicroStep.ReadMemoryHigh:
                _state.BusAddress = step == MicroStep.ReadMemoryLow ? _state.MemoryAddress : NextMemoryAddress;
                _state.Access = W65C816BusAccess.Data;
                break;
            case MicroStep.WriteMemoryLow:
                PrepareWrite(_state.MemoryAddress, (byte)MemoryStoreValue);
                break;
            case MicroStep.WriteMemoryHigh:
                PrepareWrite(NextMemoryAddress, (byte)(MemoryStoreValue >> 8));
                break;
            case MicroStep.BlockRead:
                _state.BusAddress = ((uint)(_state.Operand & 0xFF00) << 8) | _state.X;
                _state.Access = W65C816BusAccess.Data;
                break;
            case MicroStep.BlockWrite:
                PrepareWrite(BlockDestination, (byte)_state.Data);
                break;
            case MicroStep.BlockIdle:
            case MicroStep.BlockFinish:
                _state.BusAddress = BlockDestination;
                break;
            case MicroStep.ReadLockedLow:
            case MicroStep.ReadLockedHigh:
                _state.BusAddress = step == MicroStep.ReadLockedLow ? _state.MemoryAddress : NextMemoryAddress;
                _state.Access = W65C816BusAccess.Data | W65C816BusAccess.MemoryLock;
                break;
            case MicroStep.ModifyLocked:
                // Table 5-7, which gives the word's clocks, repeats the address of the read before, the high byte's.
                // A byte has no such read, so its own address is taken to stay, as emulation's second write needs.
                _state.BusAddress = _state.MemoryWide ? NextMemoryAddress : _state.MemoryAddress;
                _state.Access = W65C816BusAccess.MemoryLock;
                // Table 5-7 note 17: emulation drives RWB low, but no memory access is qualified.
                _state.RwbLow = _state.Emulation;
                if (_state.Emulation) { _state.BusValue = (byte)_state.Data; }
                break;
            case MicroStep.WriteLockedHigh:
                PrepareWrite(NextMemoryAddress, (byte)(_state.Data >> 8), W65C816BusAccess.MemoryLock);
                break;
            case MicroStep.WriteLockedLow:
                PrepareWrite(_state.MemoryAddress, (byte)_state.Data, W65C816BusAccess.MemoryLock);
                break;
        }
    }

    private void PrepareWrite(uint address, byte value, W65C816BusAccess extra = W65C816BusAccess.None)
    {
        _state.BusAddress = address;
        _state.Access = W65C816BusAccess.Data | extra;
        _state.BusValue = value;
        _state.RwbLow = true;
    }

    private void CompleteCycle(MicroStep step)
    {
        if (step == MicroStep.Opcode)
        {
            // Only a block move can queue another opcode before its boundary. A changed opcode ends that move.
            _state.StartedInstruction = _state.NextStep == _state.StepCount || _state.BusValue != _state.Opcode;
            AdvanceProgram();
            StartInstruction(_state.BusValue);
            _state.FetchedOpcode = true;
            return;
        }

        _state.NextStep++;
        switch (step)
        {
            case MicroStep.Implied:
                CompleteImplied();
                break;
            case MicroStep.Wait:
                _state.Status = ProcessorExecutionStatus.Waiting;
                if (InterruptRequested) { BeginWakeDelay(); }
                break;
            case MicroStep.Stop:
                _state.Status = ProcessorExecutionStatus.Stopped;
                break;
            case MicroStep.OperandLow:
                _state.Operand = _state.BusValue;
                AdvanceProgram();
                break;
            case MicroStep.OperandHigh:
                _state.Operand |= (ushort)(_state.BusValue << 8);
                AdvanceProgram();
                break;
            case MicroStep.LoadImmediateLow:
                _state.Data = _state.BusValue;
                AdvanceProgram();
                if (!_state.MemoryWide) { ApplyOperand(_state.Data); }
                break;
            case MicroStep.LoadImmediateHigh:
                _state.Data |= (ushort)(_state.BusValue << 8);
                AdvanceProgram();
                ApplyOperand(_state.Data);
                break;
            case MicroStep.StatusMask:
                SetStatus(_state.Opcode == 0xE2 ? (byte)(_state.P | _state.Operand) : (byte)(_state.P & ~_state.Operand));
                break;
            case MicroStep.DiscardSignature:
            case MicroStep.SkipSignature:
                AdvanceProgram();
                break;
            case MicroStep.PushReturnHigh:
            case MicroStep.PushProgramBank:
            case MicroStep.PushProgramHigh:
            case MicroStep.PushProgramLow:
            case MicroStep.PushValueHigh:
            case MicroStep.PushValueLow:
            case MicroStep.ResetStackRead:
                _state.S = AddStack(-1);
                break;
            case MicroStep.JumpAfterPushReturnLow:
            case MicroStep.JumpLongAfterPushReturnLow:
                _state.S = AddStack(-1);
                _state.Pc = _state.Operand;
                if (step == MicroStep.JumpLongAfterPushReturnLow) { _state.Pbr = (byte)_state.Data; }
                break;
            case MicroStep.JumpWordHigh:
                _state.Pc = (ushort)(_state.Operand | (_state.BusValue << 8));
                break;
            case MicroStep.JumpLongBank:
                _state.Pc = _state.Operand;
                _state.Pbr = _state.BusValue;
                break;
            case MicroStep.CallBank:
                _state.Data = _state.BusValue;
                AdvanceProgram();
                break;
            case MicroStep.PushInterruptStatus:
            case MicroStep.PushHardwareStatus:
                _state.S = AddStack(-1);
                SetStatus((byte)((_state.P | InterruptDisable) & ~Decimal));
                _state.Pbr = 0;
                break;
            case MicroStep.VectorLow:
                _state.Operand = _state.BusValue;
                break;
            case MicroStep.VectorHigh:
                _state.Pc = (ushort)(_state.Operand | (_state.BusValue << 8));
                break;
            case MicroStep.PullStatus:
                _state.S = AddStack(1);
                SetStatus(_state.BusValue);
                break;
            case MicroStep.PullProgramLow:
                _state.S = AddStack(1);
                _state.Operand = _state.BusValue;
                break;
            case MicroStep.PullProgramHigh:
                _state.S = AddStack(1);
                _state.Operand |= (ushort)(_state.BusValue << 8);
                if (_state.Opcode == 0x40)
                {
                    _state.Pc = _state.Operand;
                }

                break;
            case MicroStep.PullProgramBank:
                _state.S = AddStack(1);
                _state.Pbr = _state.BusValue;
                if (_state.Opcode != 0x40) { _state.Pc = unchecked((ushort)(_state.Operand + 1)); }
                break;
            case MicroStep.ReturnWithinBank:
                _state.Pc = unchecked((ushort)(_state.Operand + 1));
                break;
            case MicroStep.PullValueLow:
                _state.S = AddStack(1);
                _state.Data = _state.BusValue;
                if (_state.NextStep == _state.StepCount) { FinishPull(); }
                break;
            case MicroStep.PullValueHigh:
                _state.S = AddStack(1);
                _state.Data |= (ushort)(_state.BusValue << 8);
                FinishPull();
                break;
            case MicroStep.RelativeStackAddress:
                _state.Data = unchecked((ushort)(_state.Pc + (short)_state.Operand));
                break;
            case MicroStep.DirectStackPointerLow:
                _state.Data = _state.BusValue;
                break;
            case MicroStep.DirectStackPointerHigh:
                _state.Data |= (ushort)(_state.BusValue << 8);
                break;
            case MicroStep.MemoryOffset:
                ResolveMemoryOffset();
                break;
            case MicroStep.MemoryAddressHigh:
                _state.Operand |= (ushort)(_state.BusValue << 8);
                AdvanceProgram();
                ushort index = _state.MemoryAddressing switch
                {
                    MemoryAddressing.AbsoluteIndexedX => _state.X,
                    MemoryAddressing.AbsoluteIndexedY => _state.Y,
                    _ => 0
                };

                ScheduleIndexedMemoryTransfer(
                    DataAddress, index, conditionalPenalty: _state.MemoryAddressing != MemoryAddressing.Absolute);

                break;
            case MicroStep.MemoryAddressBank:
                AdvanceProgram();
                ScheduleIndexedMemoryTransfer(
                    ((uint)_state.BusValue << 16) | _state.Operand, _state.MemoryAddressing == MemoryAddressing.AbsoluteLongIndexedX ? _state.X : (ushort)0,
                    conditionalPenalty: false);

                break;
            case MicroStep.MemoryPointerLow:
                _state.Operand = _state.BusValue;
                break;
            case MicroStep.MemoryPointerHigh:
                _state.Operand |= (ushort)(_state.BusValue << 8);
                if (_state.MemoryAddressing is not (MemoryAddressing.DirectPageIndirectLong or MemoryAddressing.DirectPageIndirectLongIndexedY))
                {
                    ResolveMemoryPointer(longPointer: false);
                }

                break;
            case MicroStep.MemoryPointerBank:
                ResolveMemoryPointer(longPointer: true);
                break;
            case MicroStep.ReadMemoryLow:
                _state.Data = _state.BusValue;
                if (!_state.MemoryWide) { ApplyOperand(_state.Data); }
                break;
            case MicroStep.ReadMemoryHigh:
                _state.Data |= (ushort)(_state.BusValue << 8);
                ApplyOperand(_state.Data);
                break;
            case MicroStep.BlockRead:
                _state.Data = _state.BusValue;
                break;
            case MicroStep.BlockFinish:
                CompleteBlockByte();
                break;
            case MicroStep.IndirectTargetLow:
                _state.Data = _state.BusValue;
                break;
            case MicroStep.IndirectTargetHigh:
                _state.Data |= (ushort)(_state.BusValue << 8);
                if (_state.Opcode != 0xDC) { _state.Pc = _state.Data; }
                break;
            case MicroStep.IndirectTargetBank:
                _state.Pc = _state.Data;
                _state.Pbr = _state.BusValue;
                break;
            case MicroStep.BranchOffset:
                CompleteBranchOffset();
                break;
            case MicroStep.BranchShort:
                _state.Pc = _state.Operand;
                break;
            case MicroStep.BranchLong:
                _state.Pc = unchecked((ushort)(_state.Pc + (short)_state.Operand));
                break;
            case MicroStep.ReadLockedLow:
                _state.Data = _state.BusValue;
                break;
            case MicroStep.ReadLockedHigh:
                _state.Data |= (ushort)(_state.BusValue << 8);
                break;
            case MicroStep.ModifyLocked:
                _state.Data = ModifyValue(_state.Data);
                break;
            case MicroStep.ModifyAccumulator:
                WriteAccumulator(ModifyValue(_state.A));
                break;
        }

        if (_state.LinearStack && _state.Emulation && _state.NextStep == _state.StepCount)
        {
            SetStackPointer(_state.S);
        }
    }

    private uint BlockDestination => ((uint)(byte)_state.Operand << 16) | _state.Y;

    private void CompleteBlockByte()
    {
        int delta = _state.Opcode == 0x54 ? 1 : -1;
        int mask = IndexIsByte ? byte.MaxValue : ushort.MaxValue;
        _state.X = (ushort)((_state.X + delta) & mask);
        _state.Y = (ushort)((_state.Y + delta) & mask);
        _state.Dbr = (byte)_state.Operand;
        _state.A = unchecked((ushort)(_state.A - 1));
        if (_state.A != ushort.MaxValue)
        {
            // WDC Table 5-7, 9a/b: refetch all three program bytes without retiring the instruction.
            _state.Pc = unchecked((ushort)(_state.Pc - 3));
            AddSteps(MicroStep.Opcode);
        }
    }

    private void CompleteImplied()
    {
        switch (_state.Opcode)
        {
            case 0x18: _state.P &= unchecked((byte)~Carry);
                break;
            case 0x38: _state.P |= Carry;
                break;
            case 0x58: _state.P &= unchecked((byte)~InterruptDisable);
                break;
            case 0x78: _state.P |= InterruptDisable;
                break;
            case 0xB8: _state.P &= unchecked((byte)~Overflow);
                break;
            case 0xD8: _state.P &= unchecked((byte)~Decimal);
                break;
            case 0xF8: _state.P |= Decimal;
                break;
            case 0x1B: SetStackPointer(_state.A); // TCS
                break;
            case 0x3B: _state.A = _state.S; // TSC
                SetNz(_state.A, narrow: false);
                break;
            case 0x5B: _state.D = _state.A; // TCD
                SetNz(_state.D, narrow: false);
                break;
            case 0x7B: _state.A = _state.D; // TDC
                SetNz(_state.A, narrow: false);
                break;
            case 0x8A: WriteAccumulator(_state.X); // TXA
                SetNz(_state.A, AccumulatorIsByte);
                break;
            case 0x98: WriteAccumulator(_state.Y); // TYA
                SetNz(_state.A, AccumulatorIsByte);
                break;
            case 0x9A: SetStackPointer(_state.X); // TXS
                break;
            case 0x88: WriteIndex(ref _state.Y, unchecked((ushort)(_state.Y - 1))); // DEY
                break;
            case 0x9B: WriteIndex(ref _state.Y, _state.X); // TXY
                break;
            case 0xA8: WriteIndex(ref _state.Y, _state.A); // TAY
                break;
            case 0xAA: WriteIndex(ref _state.X, _state.A); // TAX
                break;
            case 0xBA: WriteIndex(ref _state.X, _state.S); // TSX
                break;
            case 0xBB: WriteIndex(ref _state.X, _state.Y); // TYX
                break;
            case 0xC8: WriteIndex(ref _state.Y, unchecked((ushort)(_state.Y + 1))); // INY
                break;
            case 0xCA: WriteIndex(ref _state.X, unchecked((ushort)(_state.X - 1))); // DEX
                break;
            case 0xE8: WriteIndex(ref _state.X, unchecked((ushort)(_state.X + 1))); // INX
                break;
            case 0xEB:
                _state.A = (ushort)((_state.A << 8) | (_state.A >> 8));
                SetNz(_state.A, narrow: true);
                break;
            case 0xFB:
                bool oldEmulation = _state.Emulation;
                _state.Emulation = (_state.P & Carry) != 0;
                SetStatus(oldEmulation ? (byte)(_state.P | Carry) : (byte)(_state.P & ~Carry));
                break;
        }
    }

    private void WriteIndex(ref ushort register, ushort value)
    {
        register = IndexIsByte ? (byte)value : value;
        SetNz(register, IndexIsByte);
    }
}
