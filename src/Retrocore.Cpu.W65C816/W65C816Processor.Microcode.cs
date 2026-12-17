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
                AddSteps(MicroStep.Implied);
                break;
            case 0xEB: // XBA
                AddSteps(MicroStep.Idle, MicroStep.Implied);
                break;
            case 0xC2: // REP
            case 0xE2: // SEP
                AddSteps(MicroStep.OperandLow, MicroStep.StatusMask);
                break;
            case 0xA9: // LDA #
            case 0xA2: // LDX #
            case 0xA0: // LDY #
                AddSteps(MicroStep.LoadImmediateLow);
                if (!ImmediateIsByte) { AddSteps(MicroStep.LoadImmediateHigh); }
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
            case 0xEE: // INC a (1d)
                AddSteps(MicroStep.OperandLow, MicroStep.OperandHigh, MicroStep.ReadLockedLow);
                if (!AccumulatorIsByte) { AddSteps(MicroStep.ReadLockedHigh); }
                AddSteps(MicroStep.IncrementLocked);
                if (!AccumulatorIsByte) { AddSteps(MicroStep.WriteLockedHigh); }
                AddSteps(MicroStep.WriteLockedLow);
                break;
            default:
                throw new NotSupportedException($"W65C816 opcode ${opcode:X2} is not implemented.");
        }
    }

    private bool ImmediateIsByte => _opcode == 0xA9 ? AccumulatorIsByte : IndexIsByte;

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
                _access = W65C816BusAccess.OpcodeFetch;
                break;
            case MicroStep.OperandLow:
            case MicroStep.OperandHigh:
            case MicroStep.LoadImmediateLow:
            case MicroStep.LoadImmediateHigh:
            case MicroStep.DiscardSignature:
                _access = W65C816BusAccess.Program;
                break;
            case MicroStep.StatusMask:
            case MicroStep.IdlePreviousProgram:
                _busAddress = PriorProgramAddress;
                break;
            case MicroStep.PushReturnHigh:
                PrepareWrite(_s, (byte)(unchecked((ushort)(_pc - 1)) >> 8));
                break;
            case MicroStep.JumpAfterPushReturnLow:
                PrepareWrite(_s, unchecked((byte)(_pc - 1)));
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
            case MicroStep.VectorLow:
            case MicroStep.VectorHigh:
                _busAddress = step == MicroStep.VectorLow ? _vector : _vector + 1u;
                _access = W65C816BusAccess.Data | W65C816BusAccess.VectorPull;
                break;
            case MicroStep.PullStatus:
            case MicroStep.PullProgramLow:
            case MicroStep.PullProgramHigh:
            case MicroStep.PullProgramBank:
                _busAddress = AddStack(1);
                _access = W65C816BusAccess.Data;
                break;
            case MicroStep.ReadLockedLow:
            case MicroStep.ReadLockedHigh:
                _busAddress = step == MicroStep.ReadLockedLow ? DataAddress : NextDataAddress;
                _access = W65C816BusAccess.Data | W65C816BusAccess.MemoryLock;
                break;
            case MicroStep.IncrementLocked:
                _busAddress = AccumulatorIsByte ? DataAddress : NextDataAddress;
                _access = W65C816BusAccess.MemoryLock;
                // Table 5-7 note 17: emulation drives RWB low, but no memory access is qualified.
                _rwbLow = _emulation;
                if (_emulation) { _busValue = (byte)_data; }
                break;
            case MicroStep.WriteLockedHigh:
                PrepareWrite(NextDataAddress, (byte)(_data >> 8), W65C816BusAccess.MemoryLock);
                break;
            case MicroStep.WriteLockedLow:
                PrepareWrite(DataAddress, (byte)_data, W65C816BusAccess.MemoryLock);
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
            case MicroStep.OperandLow:
                _operand = _busValue;
                AdvanceProgram();
                break;
            case MicroStep.OperandHigh:
                _operand |= (ushort)(_busValue << 8);
                AdvanceProgram();
                break;
            case MicroStep.LoadImmediateLow:
                _operand = _busValue;
                AdvanceProgram();
                if (ImmediateIsByte) { LoadImmediate(); }
                break;
            case MicroStep.LoadImmediateHigh:
                _operand |= (ushort)(_busValue << 8);
                AdvanceProgram();
                LoadImmediate();
                break;
            case MicroStep.StatusMask:
                SetStatus(_opcode == 0xE2 ? (byte)(_p | _operand) : (byte)(_p & ~_operand));
                break;
            case MicroStep.DiscardSignature:
                AdvanceProgram();
                break;
            case MicroStep.PushReturnHigh:
            case MicroStep.PushProgramBank:
            case MicroStep.PushProgramHigh:
            case MicroStep.PushProgramLow:
                _s = AddStack(-1);
                break;
            case MicroStep.JumpAfterPushReturnLow:
                _s = AddStack(-1);
                _pc = _operand;
                break;
            case MicroStep.PushInterruptStatus:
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
                _pulledStatus = _busValue;
                break;
            case MicroStep.PullProgramLow:
                _s = AddStack(1);
                _operand = _busValue;
                break;
            case MicroStep.PullProgramHigh:
                _s = AddStack(1);
                _pc = (ushort)(_operand | (_busValue << 8));
                if (_emulation) { SetStatus(_pulledStatus); }
                break;
            case MicroStep.PullProgramBank:
                _s = AddStack(1);
                _pbr = _busValue;
                SetStatus(_pulledStatus);
                break;
            case MicroStep.ReadLockedLow:
                _data = _busValue;
                break;
            case MicroStep.ReadLockedHigh:
                _data |= (ushort)(_busValue << 8);
                break;
            case MicroStep.IncrementLocked:
                _data = unchecked((ushort)(_data + 1));
                SetNz(_data, AccumulatorIsByte);
                break;
        }
    }

    private void LoadImmediate()
    {
        switch (_opcode)
        {
            case 0xA9: _a = AccumulatorIsByte ? (ushort)((_a & 0xFF00) | _operand) : _operand;
                break;
            case 0xA2: _x = _operand;
                break;
            case 0xA0: _y = _operand;
                break;
        }

        SetNz(_operand, ImmediateIsByte);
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
}
