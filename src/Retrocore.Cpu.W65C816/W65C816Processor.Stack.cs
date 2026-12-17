// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.W65C816;

internal sealed partial class W65C816Processor<TBus>
{
    private ushort StackValue => _state.Opcode == 0xF4 ? _state.Operand : _state.Data;

    // WDC W65C816S Table 5-7, rows 22b-f: word pushes write high first; pulls read low first.
    private bool TryStartStackTransfer(byte opcode)
    {
        switch (opcode)
        {
            case 0x08: // PHP
                Push(_state.P, narrow: true);
                break;
            case 0x0B: // PHD
                Push(_state.D, narrow: false);
                break;
            case 0x48: // PHA
                Push(_state.A, AccumulatorIsByte);
                break;
            case 0x4B: // PHK
                Push(_state.Pbr, narrow: true);
                break;
            case 0x5A: // PHY
                Push(_state.Y, IndexIsByte);
                break;
            case 0x8B: // PHB
                Push(_state.Dbr, narrow: true);
                break;
            case 0xDA: // PHX
                Push(_state.X, IndexIsByte);
                break;
            case 0x28 or 0x2B or 0x68 or 0x7A or 0xAB or 0xFA: // PLP/D/A/Y/B/X
                AddSteps(MicroStep.Idle, MicroStep.Idle, MicroStep.PullValueLow);
                bool wide = opcode switch
                {
                    0x2B => true,
                    0x68 => !AccumulatorIsByte,
                    0x7A or 0xFA => !IndexIsByte,
                    _ => false
                };

                if (wide) { AddSteps(MicroStep.PullValueHigh); }
                break;
            case 0x62: // PER
                AddSteps(
                    MicroStep.OperandLow, MicroStep.OperandHigh, MicroStep.RelativeStackAddress,
                    MicroStep.PushValueHigh, MicroStep.PushValueLow);

                break;
            case 0xD4: // PEI
                AddSteps(MicroStep.OperandLow);
                if ((_state.D & byte.MaxValue) != 0) { AddSteps(MicroStep.IdlePreviousProgram); }
                AddSteps(
                    MicroStep.DirectStackPointerLow, MicroStep.DirectStackPointerHigh,
                    MicroStep.PushValueHigh, MicroStep.PushValueLow);

                break;
            case 0xF4: // PEA
                AddSteps(MicroStep.OperandLow, MicroStep.OperandHigh, MicroStep.PushValueHigh, MicroStep.PushValueLow);
                break;
            default:
                return false;
        }

        return true;
    }

    private void Push(ushort value, bool narrow)
    {
        _state.Data = value;
        AddSteps(MicroStep.Idle);
        if (!narrow) { AddSteps(MicroStep.PushValueHigh); }
        AddSteps(MicroStep.PushValueLow);
    }

    private void FinishPull()
    {
        switch (_state.Opcode)
        {
            case 0x28: SetStatus((byte)_state.Data); // PLP
                break;
            case 0x2B: _state.D = _state.Data; // PLD
                SetNz(_state.D, narrow: false);
                break;
            case 0x68: WriteAccumulator(_state.Data); // PLA
                SetNz(_state.A, AccumulatorIsByte);
                break;
            case 0x7A: _state.Y = _state.Data; // PLY
                SetNz(_state.Y, IndexIsByte);
                break;
            case 0xAB: _state.Dbr = (byte)_state.Data; // PLB
                SetNz(_state.Dbr, narrow: true);
                break;
            case 0xFA: _state.X = _state.Data; // PLX
                SetNz(_state.X, IndexIsByte);
                break;
        }
    }
}
