// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80286;

public sealed partial class I80286Processor<TBus>
{
    // The longest instruction, prefixes included (80286 Programmer's Reference Manual, appendix B, "Instruction
    // Length").
    private const int MaximumLength = 10;

    // What follows an opcode.
    private const byte HasModRM = 0x01;
    private const byte HasByte = 0x02;
    private const byte HasWord = 0x04;
    private const byte HasSignedByte = 0x08;
    private const byte HasSecond = 0x10;
    private const byte HasByteTarget = 0x20;
    private const byte HasWordTarget = 0x40;

    // The instruction may go elsewhere, so decoding and prefetching stop until it has run.
    private const byte Transfers = 0x80;

    private static ReadOnlySpan<byte> Shapes =>
    [
        // 00
        0x01, 0x01, 0x01, 0x01, 0x02, 0x04, 0x00, 0x00, 0x01, 0x01, 0x01, 0x01, 0x02, 0x04, 0x00, 0x00,
        0x01, 0x01, 0x01, 0x01, 0x02, 0x04, 0x00, 0x00, 0x01, 0x01, 0x01, 0x01, 0x02, 0x04, 0x00, 0x00,
        0x01, 0x01, 0x01, 0x01, 0x02, 0x04, 0x00, 0x00, 0x01, 0x01, 0x01, 0x01, 0x02, 0x04, 0x00, 0x00,
        0x01, 0x01, 0x01, 0x01, 0x02, 0x04, 0x00, 0x00, 0x01, 0x01, 0x01, 0x01, 0x02, 0x04, 0x00, 0x00,

        // 40
        0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
        0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
        0x00, 0x00, 0x01, 0x01, 0x00, 0x00, 0x00, 0x00, 0x04, 0x05, 0x08, 0x09, 0x00, 0x00, 0x00, 0x00,
        0xA0, 0xA0, 0xA0, 0xA0, 0xA0, 0xA0, 0xA0, 0xA0, 0xA0, 0xA0, 0xA0, 0xA0, 0xA0, 0xA0, 0xA0, 0xA0,

        // 80
        0x03, 0x05, 0x03, 0x09, 0x01, 0x01, 0x01, 0x01, 0x01, 0x01, 0x01, 0x01, 0x01, 0x01, 0x01, 0x01,
        0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x94, 0x00, 0x00, 0x00, 0x00, 0x00,
        0x40, 0x40, 0x40, 0x40, 0x00, 0x00, 0x00, 0x00, 0x02, 0x04, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
        0x02, 0x02, 0x02, 0x02, 0x02, 0x02, 0x02, 0x02, 0x04, 0x04, 0x04, 0x04, 0x04, 0x04, 0x04, 0x04,

        // C0
        0x03, 0x03, 0x84, 0x80, 0x01, 0x01, 0x03, 0x05, 0x14, 0x00, 0x84, 0x80, 0x80, 0x82, 0x80, 0x80,
        0x01, 0x01, 0x01, 0x01, 0x02, 0x02, 0x00, 0x00, 0x01, 0x01, 0x01, 0x01, 0x01, 0x01, 0x01, 0x01,
        0xA0, 0xA0, 0xA0, 0x20, 0x02, 0x02, 0x02, 0x02, 0xC0, 0xC0, 0x94, 0xA0, 0x00, 0x00, 0x00, 0x00,
        0x00, 0x00, 0x00, 0x00, 0x80, 0x00, 0x01, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x01, 0x01
    ];

    private static byte Shape(in I80286Instruction instruction)
    {
        if (instruction.Extended) { return instruction.Opcode <= 3 ? HasModRM : (byte)0; }
        byte shape = Shapes[instruction.Opcode];
        int register = instruction.ModRM >> 3 & 7;
        return instruction.Opcode switch
        {
            // TEST is the only one of its group with an immediate.
            0xF6 when register <= 1 => HasModRM | HasByte,
            0xF7 when register <= 1 => HasModRM | HasWord,
            0xFF when register is >= 2 and <= 5 => HasModRM | Transfers,
            _ => shape
        };
    }

    private void BeginDecoding()
    {
        _state.DecodeStage = I80286DecodeStage.Opcode;
        _state.Decoding = new() { Start = (ushort)_state.DecodeOffset, Override = -1 };
    }

    // Decodes for a clock: takes a byte from the prefetch queue, or extends a sign.
    private void RunDecoder()
    {
        if (_state.DecodeStopped) { return; }
        if (_state.DecodedCount != 0 && _state.Decoded[_state.DecodedCount - 1].Overruns)
        {
            // The captures show one fetch more than when a transfer stops decoding.
            _state.DecodeStopped = true;
            return;
        }

        if (_state.DecodedCount == I80286InstructionQueue.Length) { return; }
        ref I80286Instruction instruction = ref _state.Decoding;
        if (_state.DecodeStage == I80286DecodeStage.DisplacementSign)
        {
            instruction.Displacement = (ushort)(sbyte)instruction.Displacement;
            MoveOn();
            return;
        }

        if (_state.DecodeStage == I80286DecodeStage.ImmediateSign)
        {
            instruction.Immediate = (ushort)(sbyte)instruction.Immediate;
            MoveOn();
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
            EndDecoding(stops: false);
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
                break;
            case I80286DecodeStage.ExtendedOpcode:
                instruction.Opcode = value;
                break;
            case I80286DecodeStage.ModRM:
                instruction.ModRM = value;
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

        MoveOn();
    }

    private static bool TakePrefix(ref I80286Instruction instruction, byte value)
    {
        switch (value)
        {
            case 0x26:
            case 0x2E:
            case 0x36:
            case 0x3E:
                instruction.Override = (sbyte)(value >> 3 & 3);
                return true;
            case 0xF0:
                instruction.Prefixes |= I80286Prefixes.Lock;
                return true;
            case 0xF2:
                instruction.Prefixes = instruction.Prefixes & ~I80286Prefixes.Repeat | I80286Prefixes.RepeatNotEqual;
                return true;
            case 0xF3:
                instruction.Prefixes = instruction.Prefixes & ~I80286Prefixes.RepeatNotEqual | I80286Prefixes.Repeat;
                return true;
            default:
                return false;
        }
    }

    // Chooses what follows the stage that has just ended.
    private void MoveOn()
    {
        ref I80286Instruction instruction = ref _state.Decoding;
        byte shape = Shape(instruction);
        I80286DecodeStage stage = _state.DecodeStage;
        if (stage <= I80286DecodeStage.ExtendedOpcode && (shape & HasModRM) != 0)
        {
            _state.DecodeStage = I80286DecodeStage.ModRM;
            return;
        }

        if (stage <= I80286DecodeStage.ModRM)
        {
            if (DisplacementLength(instruction, shape) != 0)
            {
                _state.DecodeStage = I80286DecodeStage.DisplacementLow;
                return;
            }
        }
        else if (stage == I80286DecodeStage.DisplacementLow)
        {
            _state.DecodeStage = DisplacementLength(instruction, shape) == 2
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

        EndDecoding((shape & Transfers) != 0);
    }

    private static int DisplacementLength(in I80286Instruction instruction, byte shape)
    {
        if ((shape & HasModRM) == 0)
        {
            return (shape & HasByteTarget) != 0 ? 1 : (shape & HasWordTarget) != 0 ? 2 : 0;
        }

        return (instruction.ModRM >> 6) switch
        {
            0 => (instruction.ModRM & 7) == 6 ? 2 : 0,
            1 => 1,
            2 => 2,
            _ => 0
        };
    }

    // The execution unit can have the instruction three clocks after the one that decoded its last byte.
    private void EndDecoding(bool stops)
    {
        _state.Decoding.ReadyClock = _state.ClockCount + 3;
        _state.Decoded[_state.DecodedCount++] = _state.Decoding;
        if (stops) { _state.DecodeStopped = true; }
        BeginDecoding();
    }
}
