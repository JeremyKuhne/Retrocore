// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using static Retrocore.Cpu.I80286.I80286InstructionShape;

namespace Retrocore.Cpu.I80286;

public sealed partial class I80286Processor<TBus>
{
    // The longest instruction, prefixes included (80286 Programmer's Reference Manual, appendix B, "Instruction
    // Length").
    private const int MaximumLength = 10;

    private int DecodedTail => (_state.DecodedHead + _state.DecodedCount) & I80286InstructionQueue.Mask;

    private void BeginDecoding()
    {
        _state.DecodeStage = I80286DecodeStage.Opcode;
        _state.Decoded[DecodedTail] = new() { Start = (ushort)_state.DecodeOffset, Override = -1 };
    }

    // Decodes for a clock: takes a byte from the prefetch queue, or extends a sign.
    private void RunDecoder()
    {
        if (_state.DecodeStopped) { return; }
        int tail = DecodedTail;
        if (_state.DecodedCount != 0 && _state.Decoded[(tail - 1) & I80286InstructionQueue.Mask].Overruns)
        {
            // The captures show one fetch more than when a transfer stops decoding.
            _state.DecodeStopped = true;
            return;
        }

        if (_state.DecodedCount == I80286InstructionQueue.Capacity) { return; }
        ref I80286Instruction instruction = ref _state.Decoded[tail];
        if (_state.DecodeStage == I80286DecodeStage.DisplacementSign)
        {
            instruction.Displacement = (ushort)(sbyte)instruction.Displacement;
            MoveOn(ref instruction);
            return;
        }

        if (_state.DecodeStage == I80286DecodeStage.ImmediateSign)
        {
            instruction.Immediate = (ushort)(sbyte)instruction.Immediate;
            MoveOn(ref instruction);
            return;
        }

        if (instruction.Length == MaximumLength || _state.DecodeOffset > _state.Registers.Segments[CS].Limit)
        {
            if (instruction.Length == MaximumLength)
            {
                // What the queue holds is of no use, and the fetches on their way go on.
                _state.QueueReserved -= _state.QueueCount;
                _state.QueueCount = 0;
                _state.Queue = 0;
            }

            instruction.Overruns = true;
            EndDecoding(ref instruction, stops: false);
            return;
        }

        if (_state.QueueCount == 0) { return; }
        byte value = (byte)_state.Queue;
        _state.Queue >>= 8;
        _state.QueueCount--;
        _state.QueueReserved--;
        _state.DecodeOffset++;
        instruction.Length++;
        switch (_state.DecodeStage)
        {
            case I80286DecodeStage.Opcode:
                if (TakePrefix(ref instruction, value)) { return; }
                if (value == 0x0F)
                {
                    instruction.Extended = true;
                    _state.DecodeStage = I80286DecodeStage.ExtendedOpcode;
                    return;
                }

                instruction.Opcode = value;
                _state.DecodeShape = Shape(value);
                break;
            case I80286DecodeStage.ExtendedOpcode:
                instruction.Opcode = value;
                _state.DecodeShape = value <= 3 ? HasModRM : (byte)0;
                break;
            case I80286DecodeStage.ModRM:
                instruction.ModRM = value;
                if (instruction.Opcode is 0xF6 or 0xF7 or 0xFF)
                {
                    _state.DecodeShape = GroupShape(instruction.Opcode, value);
                }

                break;
            case I80286DecodeStage.DisplacementLow:
                instruction.Displacement = value;
                break;
            case I80286DecodeStage.DisplacementHigh:
                instruction.Displacement |= (ushort)(value << 8);
                break;
            case I80286DecodeStage.ImmediateLow:
                instruction.Immediate = value;
                break;
            case I80286DecodeStage.ImmediateHigh:
                instruction.Immediate |= (ushort)(value << 8);
                break;
            case I80286DecodeStage.SecondLow:
                instruction.Second = value;
                break;
            case I80286DecodeStage.SecondHigh:
                instruction.Second |= (ushort)(value << 8);
                break;
        }

        MoveOn(ref instruction);
    }

    // Chooses what follows the stage that has just ended.
    private void MoveOn(ref I80286Instruction instruction)
    {
        byte shape = _state.DecodeShape;
        I80286DecodeStage stage = _state.DecodeStage;
        if (stage <= I80286DecodeStage.ExtendedOpcode && (shape & HasModRM) != 0)
        {
            _state.DecodeStage = I80286DecodeStage.ModRM;
            return;
        }

        if (stage <= I80286DecodeStage.ModRM)
        {
            if (DisplacementLength(instruction.ModRM, shape) != 0)
            {
                _state.DecodeStage = I80286DecodeStage.DisplacementLow;
                return;
            }
        }
        else if (stage == I80286DecodeStage.DisplacementLow)
        {
            _state.DecodeStage = DisplacementLength(instruction.ModRM, shape) == 2
                ? I80286DecodeStage.DisplacementHigh
                : I80286DecodeStage.DisplacementSign;

            return;
        }

        if (stage <= I80286DecodeStage.DisplacementSign)
        {
            if ((shape & (HasByte | HasWord | HasSignedByte)) != 0)
            {
                _state.DecodeStage = I80286DecodeStage.ImmediateLow;
                return;
            }
        }
        else if (stage == I80286DecodeStage.ImmediateLow && (shape & HasByte) == 0)
        {
            _state.DecodeStage = (shape & HasWord) != 0 ? I80286DecodeStage.ImmediateHigh : I80286DecodeStage.ImmediateSign;
            return;
        }

        if (stage <= I80286DecodeStage.ImmediateSign && (shape & HasSecond) != 0)
        {
            _state.DecodeStage = I80286DecodeStage.SecondLow;
            return;
        }

        if (stage == I80286DecodeStage.SecondLow && (shape & Transfers) != 0)
        {
            _state.DecodeStage = I80286DecodeStage.SecondHigh;
            return;
        }

        EndDecoding(ref instruction, (shape & Transfers) != 0);
    }

    // The execution unit can have the instruction three clocks after the one that decoded its last byte.
    private void EndDecoding(ref I80286Instruction instruction, bool stops)
    {
        instruction.ReadyClock = _state.ClockCount + 3;
        _state.DecodedCount++;
        if (stops) { _state.DecodeStopped = true; }
        BeginDecoding();
    }
}
