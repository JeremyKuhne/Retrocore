// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80186;

public sealed partial class I80186Processor<TBus>
{
    private void BeginInstruction()
    {
        _state.Operation = I80186Operation.Decode;
        _state.Instruction = new()
        {
            Start = _state.Registers.IP,
            Next = _state.Registers.IP,
            Override = -1
        };

        _state.Trapping = (_state.Registers.Flags & I8086Flags.Trap) != 0;
        _state.InhibitAll = false;
        _state.InhibitMaskable = false;
    }

    // Takes a byte from the queue, and reports whether it is the instruction's last.
    private bool DecodeByte()
    {
        ref I80186Instruction instruction = ref _state.Instruction;
        byte value = (byte)_state.Queue;
        _state.Queue >>= 8;
        _state.QueueCount--;
        _state.QueueByte = value;
        _state.QueueOperation = instruction.Length == 0
            ? I8086QueueOperation.FirstByte
            : I8086QueueOperation.SubsequentByte;

        instruction.Next++;
        if (instruction.Length == 0 && TakePrefix(ref instruction, value))
        {
            _state.ResumeClock = _state.ClockCount + PrefixClocks;
            return false;
        }

        instruction.Length++;
        int taken;
        if (instruction.Length == 1)
        {
            instruction.Opcode = value;
            instruction.Format = I80186InstructionFormat.Get(value);
            if ((instruction.Format & I80186InstructionFormat.HasModRM) != 0) { return false; }
            bool isDirect = value is >= 0xA0 and <= 0xA3;
            instruction.OperandLength = (byte)(instruction.Format & I80186InstructionFormat.ImmediateMask);
            taken = 0;
            if (isDirect) { instruction.Format = 0; }
        }
        else if (instruction.Length == 2 && (instruction.Format & I80186InstructionFormat.HasModRM) != 0)
        {
            instruction.ModRM = value;
            if (instruction.Opcode is 0xF6 or 0xF7)
            {
                instruction.Format = I80186InstructionFormat.GetUnary(instruction.Opcode, value);
            }

            int immediateLength = instruction.Format & I80186InstructionFormat.ImmediateMask;
            instruction.OperandLength = (byte)(I80186InstructionFormat.DisplacementLength(value) + immediateLength);

            taken = 0;
        }
        else
        {
            taken = instruction.Length - ((instruction.Format & I80186InstructionFormat.HasModRM) != 0 ? 2 : 1);
            instruction.Operands |= (ulong)value << (8 * (taken - 1));
        }

        if (taken != instruction.OperandLength) { return false; }
        EndDecoding(ref instruction);
        return true;
    }

    // Divides what follows the opcode into its operands, and starts the instruction. In the clock of its last byte it
    // has spent as many clocks as it has bytes.
    private void EndDecoding(ref I80186Instruction instruction)
    {
        ulong operands = instruction.Operands;
        int immediateLength = instruction.Format & I80186InstructionFormat.ImmediateMask;
        int displacementLength = instruction.OperandLength - immediateLength;
        instruction.Displacement = displacementLength switch
        {
            0 => 0,
            1 => (ushort)(sbyte)operands,
            _ => (ushort)operands
        };

        operands >>= 8 * displacementLength;
        instruction.Immediate = immediateLength switch
        {
            0 => 0,
            1 => (instruction.Format & I80186InstructionFormat.IsSigned) != 0
                ? (ushort)(sbyte)operands
                : (byte)operands,
            _ => (ushort)operands
        };

        instruction.Second = (ushort)(operands >> 16);
        _state.IsEscapeTrapped = _state.TrapsEscape;
        _state.Operation = I80186Operation.Instruction;
        _spent = instruction.Length;
        Commit(0);
    }

    private static bool TakePrefix(ref I80186Instruction instruction, byte value)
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
                instruction.Prefixes |= I80186Prefixes.Lock;
                return true;
            case 0xF2:
                instruction.Prefixes = instruction.Prefixes & ~I80186Prefixes.Repeat | I80186Prefixes.RepeatNotEqual;
                return true;
            case 0xF3:
                instruction.Prefixes = instruction.Prefixes & ~I80186Prefixes.RepeatNotEqual | I80186Prefixes.Repeat;
                return true;
            default:
                return false;
        }
    }
}
