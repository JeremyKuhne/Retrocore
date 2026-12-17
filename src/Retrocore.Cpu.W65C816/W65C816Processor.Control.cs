// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.W65C816;

internal sealed partial class W65C816Processor<TBus>
{
    // WDC W65C816S Table 5-7, rows 1b, 2a/b, 3a/b, 4b/c, 20/21, and 22h/i.
    private bool TryStartControlTransfer(byte opcode)
    {
        switch (opcode)
        {
            case 0x10 or 0x30 or 0x50 or 0x70 or 0x80 or 0x90 or 0xB0 or 0xD0 or 0xF0:
                AddSteps(MicroStep.BranchOffset);
                break;
            case 0x82: // BRL
                AddSteps(MicroStep.OperandLow, MicroStep.OperandHigh, MicroStep.BranchLong);
                break;
            case 0x4C: // JMP a
                AddSteps(MicroStep.OperandLow, MicroStep.JumpWordHigh);
                break;
            case 0x5C: // JML al
                AddSteps(MicroStep.OperandLow, MicroStep.OperandHigh, MicroStep.JumpLongBank);
                break;
            case 0x22: // JSL al
                AddSteps(
                    MicroStep.OperandLow, MicroStep.OperandHigh, MicroStep.PushProgramBank, MicroStep.IdleLastPush,
                    MicroStep.CallBank, MicroStep.PushReturnHigh, MicroStep.JumpLongAfterPushReturnLow);

                break;
            case 0x6C: // JMP (a)
            case 0xDC: // JML [a]
            case 0x7C: // JMP (a,X)
                AddSteps(MicroStep.OperandLow, MicroStep.OperandHigh);
                if (opcode == 0x7C) { AddSteps(MicroStep.IdlePreviousProgram); }
                AddSteps(MicroStep.IndirectTargetLow, MicroStep.IndirectTargetHigh);
                if (opcode == 0xDC) { AddSteps(MicroStep.IndirectTargetBank); }
                break;
            case 0xFC: // JSR (a,X)
                AddSteps(
                    MicroStep.OperandLow, MicroStep.PushProgramHigh, MicroStep.PushProgramLow, MicroStep.OperandHigh,
                    MicroStep.IdlePreviousProgram, MicroStep.IndirectTargetLow, MicroStep.IndirectTargetHigh);

                break;
            case 0x60: // RTS
            case 0x6B: // RTL
                AddSteps(
                    MicroStep.Idle, MicroStep.Idle, MicroStep.PullProgramLow, MicroStep.PullProgramHigh,
                    opcode == 0x60 ? MicroStep.ReturnWithinBank : MicroStep.PullProgramBank);

                break;
            default:
                return false;
        }

        return true;
    }

    private void PrepareIndirectTarget(MicroStep step)
    {
        int byteOffset = step switch
        {
            MicroStep.IndirectTargetLow => 0,
            MicroStep.IndirectTargetHigh => 1,
            _ => 2
        };

        // Section 7.9 and rows 2a/b put indexed tables in PBR, despite the prose in section 3.5.2.
        bool indexed = _state.Opcode is 0x7C or 0xFC;
        ushort offset = unchecked((ushort)(_state.Operand + (indexed ? _state.X : 0) + byteOffset));
        _state.BusAddress = indexed ? ((uint)_state.Pbr << 16) | offset : offset;
        _state.Access = indexed ? W65C816BusAccess.Program : W65C816BusAccess.Data;
    }

    private void CompleteBranchOffset()
    {
        AdvanceProgram();
        bool taken = _state.Opcode switch
        {
            0x10 => (_state.P & Negative) == 0,
            0x30 => (_state.P & Negative) != 0,
            0x50 => (_state.P & Overflow) == 0,
            0x70 => (_state.P & Overflow) != 0,
            0x80 => true,
            0x90 => (_state.P & Carry) == 0,
            0xB0 => (_state.P & Carry) != 0,
            0xD0 => (_state.P & Zero) == 0,
            0xF0 => (_state.P & Zero) != 0,
            _ => throw new InvalidOperationException("The opcode is not a short branch.")
        };

        if (!taken) { return; }
        _state.Operand = unchecked((ushort)(_state.Pc + (sbyte)_state.BusValue));
        if (_state.Emulation && (_state.Pc & 0xFF00) != (_state.Operand & 0xFF00))
        {
            AddSteps(MicroStep.IdlePreviousProgram);
        }

        AddSteps(MicroStep.BranchShort);
    }
}
