// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.W65C816;

internal sealed partial class W65C816Processor<TBus>
{
    // WDC W65C816S data sheet, Table 5-7. Steps describe clock order; register-only transfers happen on completion.
    private void StartInstruction(byte opcode)
    {
        _opcode = opcode;
        _nextStep = _stepCount = 0;
        // WDC §7.1 lists the multibyte exceptions; the pinned AB trace also shows a full-width PLB pull.
        _linearStack = opcode is 0x0B or 0x22 or 0x2B or 0x62 or 0x6B or 0xAB or 0xD4 or 0xF4 or 0xFC;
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
                _vector = (opcode, _emulation) switch
                {
                    (0x00, true) => 0xFFFE,
                    (0x00, false) => 0xFFE6,
                    (_, true) => 0xFFF4,
                    _ => 0xFFE4
                };

                AddSteps(MicroStep.DiscardSignature);
                if (!_emulation) { AddSteps(MicroStep.PushProgramBank); }
                AddSteps(
                    MicroStep.PushProgramHigh, MicroStep.PushProgramLow, MicroStep.PushInterruptStatus,
                    MicroStep.VectorLow, MicroStep.VectorHigh);

                break;
            case 0x40: // RTI (22g)
                AddSteps(
                    MicroStep.Idle, MicroStep.Idle, MicroStep.PullStatus,
                    MicroStep.PullProgramLow, MicroStep.PullProgramHigh);

                if (!_emulation) { AddSteps(MicroStep.PullProgramBank); }
                break;
            default:
                if (!TryStartMemoryOperation(opcode) && !TryStartControlTransfer(opcode) && !TryStartStackTransfer(opcode))
                {
                    throw new InvalidOperationException($"Missing execution sequence for W65C816 opcode ${opcode:X2}.");
                }

                break;
        }
    }

    private void AddSteps(params ReadOnlySpan<MicroStep> steps)
    {
        Span<MicroStep> program = _program;
        steps.CopyTo(program[_stepCount..]);
        _stepCount += steps.Length;
    }

    private void PrepareCycle(MicroStep step)
    {
        _busAddress = ProgramAddress;
        _access = W65C816BusAccess.None;
        _busValue = 0;
        _rwbLow = false;
        switch (step)
        {
            case MicroStep.Opcode:
            case MicroStep.DiscardOpcode:
                _access = W65C816BusAccess.OpcodeFetch;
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
                _access = W65C816BusAccess.Program;
                break;
            case MicroStep.StatusMask:
            case MicroStep.IdlePreviousProgram:
            case MicroStep.BranchShort:
            case MicroStep.BranchLong:
            case MicroStep.RelativeStackAddress:
                _busAddress = PriorProgramAddress;
                break;
            case MicroStep.IdleLastPush:
                _busAddress = AddStack(1);
                break;
            case MicroStep.ReturnWithinBank:
                _busAddress = _s;
                break;
            case MicroStep.IndexedMemoryIdle:
                _busAddress = _indexedIdleAddress;
                break;
            case MicroStep.PushReturnHigh:
                PrepareWrite(_s, (byte)(unchecked((ushort)(_pc - 1)) >> 8));
                break;
            case MicroStep.JumpAfterPushReturnLow:
            case MicroStep.JumpLongAfterPushReturnLow:
                PrepareWrite(_s, unchecked((byte)(_pc - 1)));
                break;
            case MicroStep.IndirectTargetLow:
            case MicroStep.IndirectTargetHigh:
            case MicroStep.IndirectTargetBank:
                PrepareIndirectTarget(step);
                break;
            case MicroStep.PushProgramBank:
                PrepareWrite(_s, _pbr);
                break;
            case MicroStep.PushProgramHigh:
                PrepareWrite(_s, (byte)(_pc >> 8));
                break;
            case MicroStep.PushProgramLow:
                PrepareWrite(_s, (byte)_pc);
                break;
            case MicroStep.PushInterruptStatus:
                PrepareWrite(_s, _p);
                break;
            case MicroStep.PushHardwareStatus:
                // In emulation bit 4 of the stacked status denotes a software break, not X.
                PrepareWrite(_s, _emulation ? (byte)(_p & ~Index8) : _p);
                break;
            case MicroStep.ResetStackRead:
                _busAddress = _s;
                _access = W65C816BusAccess.Data;
                break;
            case MicroStep.PushValueHigh:
                PrepareWrite(_s, (byte)(StackValue >> 8));
                break;
            case MicroStep.PushValueLow:
                PrepareWrite(_s, (byte)StackValue);
                break;
            case MicroStep.VectorLow:
            case MicroStep.VectorHigh:
                _busAddress = step == MicroStep.VectorLow ? _vector : _vector + 1u;
                _access = W65C816BusAccess.Data | W65C816BusAccess.VectorPull;
                break;
            case MicroStep.PullStatus:
            case MicroStep.PullProgramLow:
            case MicroStep.PullProgramHigh:
            case MicroStep.PullProgramBank:
            case MicroStep.PullValueLow:
            case MicroStep.PullValueHigh:
                _busAddress = AddStack(1);
                _access = W65C816BusAccess.Data;
                break;
            case MicroStep.DirectStackPointerLow:
            case MicroStep.DirectStackPointerHigh:
                _busAddress = unchecked((ushort)(_d + _operand + (step == MicroStep.DirectStackPointerHigh ? 1 : 0)));
                _access = W65C816BusAccess.Data;
                break;
            case MicroStep.MemoryPointerLow:
            case MicroStep.MemoryPointerHigh:
            case MicroStep.MemoryPointerBank:
                _busAddress = PointerByteAddress(step == MicroStep.MemoryPointerLow ? 0 : step == MicroStep.MemoryPointerHigh ? 1 : 2);
                _access = W65C816BusAccess.Data;
                break;
            case MicroStep.ReadMemoryLow:
            case MicroStep.ReadMemoryHigh:
                _busAddress = step == MicroStep.ReadMemoryLow ? _memoryAddress : NextMemoryAddress;
                _access = W65C816BusAccess.Data;
                break;
            case MicroStep.WriteMemoryLow:
                PrepareWrite(_memoryAddress, (byte)MemoryStoreValue);
                break;
            case MicroStep.WriteMemoryHigh:
                PrepareWrite(NextMemoryAddress, (byte)(MemoryStoreValue >> 8));
                break;
            case MicroStep.BlockRead:
                _busAddress = ((uint)(_operand & 0xFF00) << 8) | _x;
                _access = W65C816BusAccess.Data;
                break;
            case MicroStep.BlockWrite:
                PrepareWrite(BlockDestination, (byte)_data);
                break;
            case MicroStep.BlockIdle:
            case MicroStep.BlockFinish:
                _busAddress = BlockDestination;
                break;
            case MicroStep.ReadLockedLow:
            case MicroStep.ReadLockedHigh:
                _busAddress = step == MicroStep.ReadLockedLow ? _memoryAddress : NextMemoryAddress;
                _access = W65C816BusAccess.Data | W65C816BusAccess.MemoryLock;
                break;
            case MicroStep.ModifyLocked:
                // Table 5-7 rows 1d, 6b, 10b and 16b drive the next address even for byte operands.
                _busAddress = NextMemoryAddress;
                _access = W65C816BusAccess.MemoryLock;
                // Table 5-7 note 17: emulation drives RWB low, but no memory access is qualified.
                _rwbLow = _emulation;
                if (_emulation) { _busValue = (byte)_data; }
                break;
            case MicroStep.WriteLockedHigh:
                PrepareWrite(NextMemoryAddress, (byte)(_data >> 8), W65C816BusAccess.MemoryLock);
                break;
            case MicroStep.WriteLockedLow:
                PrepareWrite(_memoryAddress, (byte)_data, W65C816BusAccess.MemoryLock);
                break;
        }
    }

    private void PrepareWrite(uint address, byte value, W65C816BusAccess extra = W65C816BusAccess.None)
    {
        _busAddress = address;
        _access = W65C816BusAccess.Data | extra;
        _busValue = value;
        _rwbLow = true;
    }

    private void CompleteCycle(MicroStep step)
    {
        if (step == MicroStep.Opcode)
        {
            AdvanceProgram();
            StartInstruction(_busValue);
            _fetchedOpcode = true;
            return;
        }

        _nextStep++;
        switch (step)
        {
            case MicroStep.Implied:
                CompleteImplied();
                break;
            case MicroStep.Wait:
                if (InterruptRequested)
                {
                    _wakeIrqPending = IrqEligible;
                    AddSteps(MicroStep.Idle);
                }
                else { Status = ProcessorExecutionStatus.Waiting; }
                break;
            case MicroStep.Stop:
                Status = ProcessorExecutionStatus.Stopped;
                break;
            case MicroStep.OperandLow:
                _operand = _busValue;
                AdvanceProgram();
                break;
            case MicroStep.OperandHigh:
                _operand |= (ushort)(_busValue << 8);
                AdvanceProgram();
                break;
            case MicroStep.LoadImmediateLow:
                _data = _busValue;
                AdvanceProgram();
                if (!_memoryWide) { ApplyOperand(_data); }
                break;
            case MicroStep.LoadImmediateHigh:
                _data |= (ushort)(_busValue << 8);
                AdvanceProgram();
                ApplyOperand(_data);
                break;
            case MicroStep.StatusMask:
                SetStatus(_opcode == 0xE2 ? (byte)(_p | _operand) : (byte)(_p & ~_operand));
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
                _s = AddStack(-1);
                break;
            case MicroStep.JumpAfterPushReturnLow:
            case MicroStep.JumpLongAfterPushReturnLow:
                _s = AddStack(-1);
                _pc = _operand;
                if (step == MicroStep.JumpLongAfterPushReturnLow) { _pbr = (byte)_data; }
                break;
            case MicroStep.JumpWordHigh:
                _pc = (ushort)(_operand | (_busValue << 8));
                break;
            case MicroStep.JumpLongBank:
                _pc = _operand;
                _pbr = _busValue;
                break;
            case MicroStep.CallBank:
                _data = _busValue;
                AdvanceProgram();
                break;
            case MicroStep.PushInterruptStatus:
            case MicroStep.PushHardwareStatus:
                _s = AddStack(-1);
                SetStatus((byte)((_p | InterruptDisable) & ~Decimal));
                _pbr = 0;
                break;
            case MicroStep.VectorLow:
                _operand = _busValue;
                break;
            case MicroStep.VectorHigh:
                _pc = (ushort)(_operand | (_busValue << 8));
                break;
            case MicroStep.PullStatus:
                _s = AddStack(1);
                SetStatus(_busValue);
                break;
            case MicroStep.PullProgramLow:
                _s = AddStack(1);
                _operand = _busValue;
                break;
            case MicroStep.PullProgramHigh:
                _s = AddStack(1);
                _operand |= (ushort)(_busValue << 8);
                if (_opcode == 0x40) { _pc = _operand; }
                break;
            case MicroStep.PullProgramBank:
                _s = AddStack(1);
                _pbr = _busValue;
                if (_opcode != 0x40) { _pc = unchecked((ushort)(_operand + 1)); }
                break;
            case MicroStep.ReturnWithinBank:
                _pc = unchecked((ushort)(_operand + 1));
                break;
            case MicroStep.PullValueLow:
                _s = AddStack(1);
                _data = _busValue;
                if (_nextStep == _stepCount) { FinishPull(); }
                break;
            case MicroStep.PullValueHigh:
                _s = AddStack(1);
                _data |= (ushort)(_busValue << 8);
                FinishPull();
                break;
            case MicroStep.RelativeStackAddress:
                _data = unchecked((ushort)(_pc + (short)_operand));
                break;
            case MicroStep.DirectStackPointerLow:
                _data = _busValue;
                break;
            case MicroStep.DirectStackPointerHigh:
                _data |= (ushort)(_busValue << 8);
                break;
            case MicroStep.MemoryOffset:
                ResolveMemoryOffset();
                break;
            case MicroStep.MemoryAddressHigh:
                _operand |= (ushort)(_busValue << 8);
                AdvanceProgram();
                ushort index = _memoryAddressing switch
                {
                    MemoryAddressing.AbsoluteIndexedX => _x,
                    MemoryAddressing.AbsoluteIndexedY => _y,
                    _ => 0
                };

                ScheduleIndexedMemoryTransfer(
                    DataAddress, index, conditionalPenalty: _memoryAddressing != MemoryAddressing.Absolute);

                break;
            case MicroStep.MemoryAddressBank:
                AdvanceProgram();
                ScheduleIndexedMemoryTransfer(
                    ((uint)_busValue << 16) | _operand, _memoryAddressing == MemoryAddressing.AbsoluteLongIndexedX ? _x : (ushort)0,
                    conditionalPenalty: false);

                break;
            case MicroStep.MemoryPointerLow:
                _operand = _busValue;
                break;
            case MicroStep.MemoryPointerHigh:
                _operand |= (ushort)(_busValue << 8);
                if (_memoryAddressing is not (MemoryAddressing.DirectPageIndirectLong or MemoryAddressing.DirectPageIndirectLongIndexedY))
                {
                    ResolveMemoryPointer(longPointer: false);
                }

                break;
            case MicroStep.MemoryPointerBank:
                ResolveMemoryPointer(longPointer: true);
                break;
            case MicroStep.ReadMemoryLow:
                _data = _busValue;
                if (!_memoryWide) { ApplyOperand(_data); }
                break;
            case MicroStep.ReadMemoryHigh:
                _data |= (ushort)(_busValue << 8);
                ApplyOperand(_data);
                break;
            case MicroStep.BlockRead:
                _data = _busValue;
                break;
            case MicroStep.BlockFinish:
                CompleteBlockByte();
                break;
            case MicroStep.IndirectTargetLow:
                _data = _busValue;
                break;
            case MicroStep.IndirectTargetHigh:
                _data |= (ushort)(_busValue << 8);
                if (_opcode != 0xDC) { _pc = _data; }
                break;
            case MicroStep.IndirectTargetBank:
                _pc = _data;
                _pbr = _busValue;
                break;
            case MicroStep.BranchOffset:
                CompleteBranchOffset();
                break;
            case MicroStep.BranchShort:
                _pc = _operand;
                break;
            case MicroStep.BranchLong:
                _pc = unchecked((ushort)(_pc + (short)_operand));
                break;
            case MicroStep.ReadLockedLow:
                _data = _busValue;
                break;
            case MicroStep.ReadLockedHigh:
                _data |= (ushort)(_busValue << 8);
                break;
            case MicroStep.ModifyLocked:
                _data = ModifyValue(_data);
                break;
            case MicroStep.ModifyAccumulator:
                WriteAccumulator(ModifyValue(_a));
                break;
        }

        if (_linearStack && _emulation && _nextStep == _stepCount)
        {
            SetStackPointer(_s);
        }
    }

    private uint BlockDestination => ((uint)(byte)_operand << 16) | _y;

    private void CompleteBlockByte()
    {
        int delta = _opcode == 0x54 ? 1 : -1;
        int mask = IndexIsByte ? byte.MaxValue : ushort.MaxValue;
        _x = (ushort)((_x + delta) & mask);
        _y = (ushort)((_y + delta) & mask);
        _dbr = (byte)_operand;
        _a = unchecked((ushort)(_a - 1));
        if (_a != ushort.MaxValue)
        {
            // WDC Table 5-7, 9a/b: refetch all three program bytes without retiring the instruction.
            _pc = unchecked((ushort)(_pc - 3));
            AddSteps(MicroStep.Opcode);
        }
    }

    private void CompleteImplied()
    {
        switch (_opcode)
        {
            case 0x18: _p &= unchecked((byte)~Carry);
                break;
            case 0x38: _p |= Carry;
                break;
            case 0x58: _p &= unchecked((byte)~InterruptDisable);
                break;
            case 0x78: _p |= InterruptDisable;
                break;
            case 0xB8: _p &= unchecked((byte)~Overflow);
                break;
            case 0xD8: _p &= unchecked((byte)~Decimal);
                break;
            case 0xF8: _p |= Decimal;
                break;
            case 0x1B: SetStackPointer(_a); // TCS
                break;
            case 0x3B: _a = _s; // TSC
                SetNz(_a, narrow: false);
                break;
            case 0x5B: _d = _a; // TCD
                SetNz(_d, narrow: false);
                break;
            case 0x7B: _a = _d; // TDC
                SetNz(_a, narrow: false);
                break;
            case 0x8A: WriteAccumulator(_x); // TXA
                SetNz(_a, AccumulatorIsByte);
                break;
            case 0x98: WriteAccumulator(_y); // TYA
                SetNz(_a, AccumulatorIsByte);
                break;
            case 0x9A: SetStackPointer(_x); // TXS
                break;
            case 0x88: WriteIndex(ref _y, unchecked((ushort)(_y - 1))); // DEY
                break;
            case 0x9B: WriteIndex(ref _y, _x); // TXY
                break;
            case 0xA8: WriteIndex(ref _y, _a); // TAY
                break;
            case 0xAA: WriteIndex(ref _x, _a); // TAX
                break;
            case 0xBA: WriteIndex(ref _x, _s); // TSX
                break;
            case 0xBB: WriteIndex(ref _x, _y); // TYX
                break;
            case 0xC8: WriteIndex(ref _y, unchecked((ushort)(_y + 1))); // INY
                break;
            case 0xCA: WriteIndex(ref _x, unchecked((ushort)(_x - 1))); // DEX
                break;
            case 0xE8: WriteIndex(ref _x, unchecked((ushort)(_x + 1))); // INX
                break;
            case 0xEB:
                _a = (ushort)((_a << 8) | (_a >> 8));
                SetNz(_a, narrow: true);
                break;
            case 0xFB:
                bool oldEmulation = _emulation;
                _emulation = (_p & Carry) != 0;
                SetStatus(oldEmulation ? (byte)(_p | Carry) : (byte)(_p & ~Carry));
                break;
        }
    }

    private void WriteIndex(ref ushort register, ushort value)
    {
        register = IndexIsByte ? (byte)value : value;
        SetNz(register, IndexIsByte);
    }
}
