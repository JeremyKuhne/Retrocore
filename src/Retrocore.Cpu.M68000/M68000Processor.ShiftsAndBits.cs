// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68000;

public sealed partial class M68000Processor<TBus>
{
    // ASL, ASR, LSL, LSR, ROXL, ROXR, ROL and ROR, on a data register or a memory word.
    private bool ShiftOperation(ushort opcode)
    {
        int size = (opcode >> 6) & 3;
        bool left = (opcode & 0x100) != 0;
        if (size == 3)
        {
            // A memory word by one: 1110 0tt d 11 <ea>.
            int mode = Mode((opcode >> 3) & 7, opcode & 7);
            if ((opcode & 0x800) != 0 || !IsMemoryAlterable(mode))
            {
                return false;
            }

            int memoryKind = (((opcode >> 9) & 3) << 1) | (left ? 1 : 0) | 8;
            ReadModifyWrite(mode, opcode & 7, Word, prior: 0, M68000Action.Shift, memoryKind, write: true);
            return true;
        }

        // A data register by an immediate count (1 to 8) or a register's (modulo 64): two clocks a bit.
        int register = opcode & 7;
        int count;
        if ((opcode & 0x20) != 0)
        {
            _cacheable = false;
            count = (int)(_registers[(opcode >> 9) & 7] & 63);
            Act(M68000Action.LoadRegister, (opcode >> 9) & 7);
        }
        else
        {
            count = (opcode >> 9) & 7;
            if (count == 0) { count = 8; }
            Act(M68000Action.LoadQuick);
        }

        Act(M68000Action.LatchSource);
        Act(M68000Action.LoadRegister, register);
        Act(M68000Action.Shift, (((opcode >> 3) & 3) << 1) | (left ? 1 : 0), size);
        Act(M68000Action.StoreData, register, size);
        Emit(M68000MicroKind.PrefetchLast);
        Idle((size == Long ? 4 : 2) + (2 * count));
        return true;
    }

    // BTST, BCHG, BCLR and BSET, numbering the bit by a data register or an immediate byte.
    private bool BitInstruction(ushort opcode)
    {
        int mode = Mode((opcode >> 3) & 7, opcode & 7);
        int register = opcode & 7;
        int operation = (opcode >> 6) & 3;
        bool dynamic = (opcode & 0x100) != 0;
        if (dynamic ? mode == AddressDirect : (opcode & 0xFF00) != 0x0800)
        {
            // Not a bit instruction: a register bit number with An direct is MOVEP, which decodes before this.
            return false;
        }

        // BTST reads any data operand (with a register bit number, even an immediate one); the others change it.
        bool valid = operation == 0
            ? mode != AddressDirect && mode <= Immediate && (dynamic || mode != Immediate)
            : IsDataAlterable(mode);

        if (!valid)
        {
            return false;
        }

        uint bit;
        if (dynamic)
        {
            bit = _registers[(opcode >> 9) & 7];
            Act(M68000Action.LoadRegister, (opcode >> 9) & 7);
        }
        else
        {
            bit = _irc;
            ReadOperand(Immediate, 0, Byte);
        }

        Act(M68000Action.LatchSource);
        if (mode == DataDirect)
        {
            _cacheable = false;
            Act(M68000Action.LoadRegister, register);
            Act(M68000Action.BitOperation, operation, Long);
            if (operation != 0) { Act(M68000Action.StoreData, register, Long); }
            Emit(M68000MicroKind.PrefetchLast);

            // A bit in the high word takes two more clocks to change; BCLR takes two more again.
            bool high = (bit & 31) >= 16;
            Idle(operation switch
            {
                0 => 2,
                2 => high ? 6 : 4,
                _ => high ? 4 : 2
            });

            return true;
        }

        if (mode == Immediate)
        {
            // BTST Dn,#: the operand is the immediate byte.
            ReadOperand(Immediate, 0, Byte);
            Act(M68000Action.BitOperation, 0, Byte);
            Emit(M68000MicroKind.PrefetchLast);
            Idle(2);
            return true;
        }

        ReadModifyWrite(mode, register, Byte, prior: dynamic ? 0 : 2, M68000Action.BitOperation, operation, write: operation != 0);
        return true;
    }

    // 0x4880 and 0x48C0 (and their loads at 0x4C80 and 0x4CC0) are MOVEM, except that mode 0 of the first two is EXT.
    private bool MultipleOrUnary(ushort opcode) =>
        (opcode & 0xFB80) == 0x4880 && (opcode & 0x38) != 0 ? MoveMultiple(opcode) : UnaryOperation(opcode);

    // MOVEM, registers to memory (a control alterable address, not PC-relative, or -(An)) or memory to registers (a
    // control address or (An)+).
    private bool MoveMultiple(ushort opcode)
    {
        int mode = Mode((opcode >> 3) & 7, opcode & 7);
        int register = opcode & 7;
        bool load = (opcode & 0x400) != 0;
        int size = (opcode & 0x40) != 0 ? Long : Word;
        if (load ? !(IsControl(mode) || mode == Postincrement) : !((IsControl(mode) && mode < ProgramDisplacement) || mode == Predecrement))
        {
            return false;
        }

        // The register list is the word after the opcode, in IRC as the instruction starts.
        _cacheable = false;
        ushort list = _irc;
        int step = size == Long ? 4 : 2;

        // An address error stacks the program counter two bytes past the end of the instruction (the list word and the
        // address's extension words).
        FaultProgramCounter(2 + mode switch
        {
            AbsoluteLong => 4,
            >= Displacement => 2,
            _ => 0
        });

        Act(M68000Action.TakeExtension);
        Emit(M68000MicroKind.Prefetch);
        if (mode is Postincrement or Predecrement)
        {
            Act(M68000Action.AddressRegister, 8 + register);
        }
        else
        {
            EffectiveAddress(mode, register, size);
        }

        M68000Access space = mode is ProgramDisplacement or ProgramIndexed ? M68000Access.Program : 0;
        for (int bit = 0; bit < 16; bit++)
        {
            if ((list & (1 << bit)) == 0)
            {
                continue;
            }

            if (mode == Predecrement)
            {
                // Bit 0 is A7: the registers go out from A7 down to D0, each long's low word first.
                Act(M68000Action.LoadRegister, 15 - bit);
                Act(M68000Action.StepAddress, -2);
                Emit(M68000MicroKind.Write);
                if (size == Long)
                {
                    Act(M68000Action.StepAddress, -2);
                    Emit(M68000MicroKind.Write, access: M68000Access.High);
                }

                continue;
            }

            if (load)
            {
                ReadMemory(size, space);
                Act(M68000Action.StoreAddress, bit, size);
            }
            else
            {
                Act(M68000Action.LoadRegister, bit);
                WriteMemory(size, lowFirst: false);
            }

            Act(M68000Action.StepAddress, step);
        }

        if (load)
        {
            // A load reads one word past the last register.
            ReadMemory(Word, space);
        }

        if (mode is Postincrement or Predecrement)
        {
            Act(M68000Action.LoadEffectiveAddress, 8 + register);
        }

        Emit(M68000MicroKind.PrefetchLast);
        return true;
    }
}
