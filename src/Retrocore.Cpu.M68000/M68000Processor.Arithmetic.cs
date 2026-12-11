// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68000;

public sealed partial class M68000Processor<TBus>
{
    // Data alterable: a data register or a memory operand that is not PC-relative.
    private static bool IsDataAlterable(int mode) => mode is DataDirect or (>= Indirect and <= AbsoluteLong);

    // Memory alterable: a memory operand that is not PC-relative.
    private static bool IsMemoryAlterable(int mode) => mode is >= Indirect and <= AbsoluteLong;

    // ORI, ANDI, SUBI, ADDI, EORI and CMPI, to a data register or memory.
    private bool ImmediateOperation(ushort opcode)
    {
        int size = (opcode >> 6) & 3;
        int mode = Mode((opcode >> 3) & 7, opcode & 7);
        if ((opcode & 0x100) != 0 || size == 3 || !IsDataAlterable(mode))
        {
            return false;
        }

        M68000Operation operation;
        switch ((opcode >> 9) & 7)
        {
            case 0:
                operation = M68000Operation.Or;
                break;
            case 1:
                operation = M68000Operation.And;
                break;
            case 2:
                operation = M68000Operation.Subtract;
                break;
            case 3:
                operation = M68000Operation.Add;
                break;
            case 5:
                operation = M68000Operation.ExclusiveOr;
                break;
            case 6:
                operation = M68000Operation.Compare;
                break;
            default:
                return false;
        }

        ReadOperand(Immediate, 0, size);
        Act(M68000Action.LatchSource);
        if (mode == DataDirect)
        {
            RegisterOperation(operation, size, opcode & 7, longIdle: operation == M68000Operation.Compare ? 2 : 4);
        }
        else
        {
            MemoryOperation(operation, size, mode, opcode & 7, prior: size == Long ? 4 : 2);
        }

        return true;
    }

    // ADDQ and SUBQ, and Scc.
    private bool QuickOperation(ushort opcode)
    {
        int size = (opcode >> 6) & 3;
        int mode = Mode((opcode >> 3) & 7, opcode & 7);
        int register = opcode & 7;
        if (size == 3)
        {
            if (!IsDataAlterable(mode)) { return false; }

            bool condition = Condition((opcode >> 8) & 15);
            if (mode == DataDirect)
            {
                Act(M68000Action.SetCondition, (opcode >> 8) & 15);
                Act(M68000Action.StoreData, register, Byte);
                Emit(M68000MicroKind.PrefetchLast);
                if (condition) { Idle(2); }
                return true;
            }

            ReadOperand(mode, register, Byte);
            Act(M68000Action.SetCondition, (opcode >> 8) & 15);
            Emit(M68000MicroKind.PrefetchLast);
            Emit(M68000MicroKind.Write, access: M68000Access.Byte);
            return true;
        }

        if (mode > AbsoluteLong || (mode == AddressDirect && size == Byte))
        {
            return false;
        }

        bool subtract = (opcode & 0x100) != 0;
        Act(M68000Action.LoadQuick);
        Act(M68000Action.LatchSource);
        switch (mode)
        {
            case DataDirect:
                RegisterOperation(subtract ? M68000Operation.Subtract : M68000Operation.Add, size, register, longIdle: 4);
                break;
            case AddressDirect:
                // The whole address register, whatever the size, and no flags.
                Act(M68000Action.LoadRegister, 8 + register);
                Act(M68000Action.Operate, (int)(subtract ? M68000Operation.SubtractAddress : M68000Operation.AddAddress), Long);
                Act(M68000Action.StoreAddress, 8 + register, Long);
                Emit(M68000MicroKind.PrefetchLast);
                Idle(4);
                break;
            default:
                MemoryOperation(subtract ? M68000Operation.Subtract : M68000Operation.Add, size, mode, register, prior: 0);
                break;
        }

        return true;
    }

    // NBCD, NEGX, CLR, NEG, NOT, TST, EXT, SWAP and PEA.
    private bool UnaryOperation(ushort opcode)
    {
        int size = (opcode >> 6) & 3;
        int mode = Mode((opcode >> 3) & 7, opcode & 7);
        int register = opcode & 7;
        switch (opcode & 0xFFC0)
        {
            case 0x4880:
            case 0x48C0:
                if (mode != DataDirect) { return false; }

                Act(M68000Action.LoadRegister, register);
                Act(M68000Action.Operate, (int)M68000Operation.Extend, size == 2 ? Word : Long);
                Act(M68000Action.StoreData, register, size == 2 ? Word : Long);
                Emit(M68000MicroKind.PrefetchLast);
                return true;
            case 0x4840:
                if (mode == DataDirect)
                {
                    Act(M68000Action.LoadRegister, register);
                    Act(M68000Action.Operate, (int)M68000Operation.Swap, Long);
                    Act(M68000Action.StoreData, register, Long);
                    Emit(M68000MicroKind.PrefetchLast);
                    return true;
                }

                if (!IsControl(mode)) { return false; }

                // PEA: an absolute address pushes before the last prefetch, the others after it.
                EffectiveAddress(mode, register, Long);
                Act(M68000Action.AddressToData);
                bool absolute = mode is AbsoluteShort or AbsoluteLong;
                if (!absolute)
                {
                    if (mode is Indexed or ProgramIndexed) { Idle(2); }
                    Emit(M68000MicroKind.PrefetchLast);
                }

                Act(M68000Action.Push);
                Emit(M68000MicroKind.Write, access: M68000Access.High);
                Emit(M68000MicroKind.Write, access: M68000Access.Next);
                if (absolute) { Emit(M68000MicroKind.PrefetchLast); }
                return true;
        }

        if (size == 3)
        {
            return false;
        }

        if ((opcode & 0xFFC0) == 0x4800)
        {
            // NBCD: a byte, which idles after its register form.
            if (!IsDataAlterable(mode)) { return false; }

            if (mode == DataDirect)
            {
                RegisterOperation(M68000Operation.NegateDecimal, Byte, register, longIdle: 0);
                Idle(2);
            }
            else
            {
                MemoryOperation(M68000Operation.NegateDecimal, Byte, mode, register, prior: 0);
            }

            return true;
        }

        M68000Operation operation;
        switch (opcode & 0xFF00)
        {
            case 0x4000:
                operation = M68000Operation.NegateExtended;
                break;
            case 0x4200:
                operation = M68000Operation.Clear;
                break;
            case 0x4400:
                operation = M68000Operation.Negate;
                break;
            case 0x4600:
                operation = M68000Operation.Not;
                break;
            case 0x4A00:
                operation = M68000Operation.Test;
                break;
            default:
                return false;
        }

        if (!IsDataAlterable(mode))
        {
            return false;
        }

        if (mode == DataDirect)
        {
            RegisterOperation(operation, size, register, longIdle: operation == M68000Operation.Test ? 0 : 2);
        }
        else
        {
            MemoryOperation(operation, size, mode, register, prior: 0);
        }

        return true;
    }

    // OR, SUB, CMP, EOR, AND and ADD, with ADDA, SUBA, CMPA, ADDX, SUBX, CMPM and EXG.
    private bool DyadicOperation(ushort opcode)
    {
        int group = opcode >> 12;
        int opmode = (opcode >> 6) & 7;
        int mode = Mode((opcode >> 3) & 7, opcode & 7);
        int register = opcode & 7;
        int data = (opcode >> 9) & 7;
        int size = opmode & 3;
        M68000Operation operation = group switch
        {
            0x8 => M68000Operation.Or,
            0x9 => M68000Operation.Subtract,
            0xB => opmode < 4 ? M68000Operation.Compare : M68000Operation.ExclusiveOr,
            0xC => M68000Operation.And,
            _ => M68000Operation.Add
        };

        if (opmode is 3 or 7)
        {
            if (group is 0x8 or 0xC)
            {
                return MultiplyOrDivide(opcode);
            }

            if (mode > Immediate)
            {
                return false;
            }

            // ADDA, SUBA, CMPA: the whole address register, the source sign-extended from a word.
            int addressSize = opmode == 3 ? Word : Long;
            ReadOperand(mode, register, addressSize);
            Act(M68000Action.LatchSource);
            Act(M68000Action.LoadRegister, 8 + data);
            M68000Operation address = group switch
            {
                0x9 => M68000Operation.SubtractAddress,
                0xB => M68000Operation.CompareAddress,
                _ => M68000Operation.AddAddress
            };

            Act(M68000Action.Operate, (int)address, addressSize);
            if (group != 0xB) { Act(M68000Action.StoreAddress, 8 + data, Long); }
            Emit(M68000MicroKind.PrefetchLast);
            bool register32 = addressSize == Long && mode is (DataDirect or AddressDirect or Immediate);
            Idle(group == 0xB ? 2 : addressSize == Word || register32 ? 4 : 2);
            return true;
        }

        if (group is 0x8 or 0xC && DecimalOperation(opcode))
        {
            return true;
        }

        if (opmode < 4 || (group == 0xB && mode == DataDirect))
        {
            // <ea>,Dn; or EOR Dn,Dn, which is Dn,<ea> with a register destination.
            if (mode > Immediate || (mode == AddressDirect && (size == Byte || group is 0x8 or 0xC)))
            {
                return false;
            }

            if (opmode >= 4)
            {
                Act(M68000Action.LoadRegister, data);
                Act(M68000Action.LatchSource);
                RegisterOperation(operation, size, register, longIdle: 4);
                return true;
            }

            ReadOperand(mode, register, size);
            Act(M68000Action.LatchSource);
            bool fromRegister = mode is DataDirect or AddressDirect or Immediate;
            RegisterOperation(operation, size, data, longIdle: operation == M68000Operation.Compare || !fromRegister ? 2 : 4);
            return true;
        }

        if (mode is DataDirect or AddressDirect)
        {
            return group switch
            {
                0x9 or 0xD => Extended(
                    operation == M68000Operation.Add ? M68000Operation.AddExtended : M68000Operation.SubtractExtended,
                    size,
                    mode,
                    register,
                    data),
                0xB => CompareMemory(size, register, data),
                0xC => Exchange(opcode),
                _ => false
            };
        }

        if (!IsMemoryAlterable(mode))
        {
            return false;
        }

        Act(M68000Action.LoadRegister, data);
        Act(M68000Action.LatchSource);
        MemoryOperation(operation, size, mode, register, prior: 0);
        return true;
    }

    // ADDX, SUBX, ABCD and SBCD, register to register or -(An) to -(An); a decimal one idles after its register form.
    private bool Extended(M68000Operation operation, int size, int mode, int source, int destination)
    {
        if (mode == DataDirect)
        {
            Act(M68000Action.LoadRegister, source);
            Act(M68000Action.LatchSource);
            RegisterOperation(operation, size, destination, longIdle: 4);
            if (operation is M68000Operation.AddDecimal or M68000Operation.SubtractDecimal) { Idle(2); }
            return true;
        }

        FaultProgramCounter(0);
        Idle(2);
        ReadPredecremented(source, size);
        Act(M68000Action.LatchSource);
        ReadPredecremented(destination, size);
        Act(M68000Action.Operate, (int)operation, size);
        if (size == Long)
        {
            Emit(M68000MicroKind.Write, access: M68000Access.Next);
            Emit(M68000MicroKind.PrefetchLast);
            Emit(M68000MicroKind.Write, access: M68000Access.High);
        }
        else
        {
            Emit(M68000MicroKind.PrefetchLast);
            WriteMemory(size, lowFirst: true);
        }

        return true;
    }

    // Reads -(An) for ADDX and SUBX: a long operand's low word first, its register stepping once that word is read; a
    // byte or word one steps before its read.
    private void ReadPredecremented(int register, int size)
    {
        if (size == Long)
        {
            Act(M68000Action.PreDecrementLater, 8 + register, Long);
            Emit(M68000MicroKind.Read, access: M68000Access.Next);
            Act(M68000Action.LoadEffectiveAddress, 8 + register);
            Emit(M68000MicroKind.Read, access: M68000Access.High);
        }
        else
        {
            Act(M68000Action.PreDecrement, 8 + register, size);
            ReadMemory(size, 0);
        }
    }

    // CMPM (Ay)+,(Ax)+.
    private bool CompareMemory(int size, int source, int destination)
    {
        FaultProgramCounter(0);
        // A long source steps by a word before its first read and again after; a byte or word one steps before its read.
        // The destination steps only after its reads.
        if (size == Long)
        {
            Act(M68000Action.AddressRegister, 8 + source);
            Act(M68000Action.Increment, 8 + source, Word);
            ReadMemory(Long, 0);
            Act(M68000Action.Increment, 8 + source, Word);
        }
        else
        {
            Act(M68000Action.PostIncrement, 8 + source, size);
            ReadMemory(size, 0);
        }

        Act(M68000Action.LatchSource);
        Act(M68000Action.AddressRegister, 8 + destination);
        ReadMemory(size, 0);
        Act(M68000Action.Increment, 8 + destination, size);
        Act(M68000Action.Operate, (int)M68000Operation.Compare, size);
        Emit(M68000MicroKind.PrefetchLast);
        return true;
    }

    // EXG Dx,Dy, Ax,Ay or Dx,Ay.
    private bool Exchange(ushort opcode)
    {
        int x = (opcode >> 9) & 7;
        int y = opcode & 7;
        switch ((opcode >> 3) & 0x3F)
        {
            case 0x28:
                Act(M68000Action.Exchange, x, y);
                break;
            case 0x29:
                Act(M68000Action.Exchange, 8 + x, 8 + y);
                break;
            case 0x31:
                Act(M68000Action.Exchange, x, 8 + y);
                break;
            default:
                return false;
        }

        Emit(M68000MicroKind.PrefetchLast);
        Idle(2);
        return true;
    }

    // An operation on a data register with the source latch; a long one idles after its prefetch.
    private void RegisterOperation(M68000Operation operation, int size, int register, int longIdle)
    {
        Act(M68000Action.LoadRegister, register);
        Act(M68000Action.Operate, (int)operation, size);
        if (operation is not (M68000Operation.Compare or M68000Operation.Test))
        {
            Act(M68000Action.StoreData, register, size);
        }

        Emit(M68000MicroKind.PrefetchLast);
        if (size == Long && longIdle != 0) { Idle(longIdle); }
    }

    // An operation on a memory operand with the source latch: read, prefetch, then write back unless it compares or tests.
    private void MemoryOperation(M68000Operation operation, int size, int mode, int register, int prior) =>
        ReadModifyWrite(
            mode,
            register,
            size,
            prior,
            M68000Action.Operate,
            (int)operation,
            write: operation is not (M68000Operation.Compare or M68000Operation.Test));

    // Reads a memory operand, applies an action to it, prefetches, then writes it back if asked.
    private void ReadModifyWrite(int mode, int register, int size, int prior, M68000Action action, int first, bool write)
    {
        FaultBeforeRead(mode, size, prior);
        if (mode == Predecrement) { Idle(2); }
        EffectiveAddress(mode, register, size);
        ReadMemory(size, mode is ProgramDisplacement or ProgramIndexed ? M68000Access.Program : 0);
        if (mode == Postincrement && size == Long) { Act(M68000Action.Increment, 8 + register, Long); }
        Act(action, first, size);
        Emit(M68000MicroKind.PrefetchLast);
        if (write) { WriteMemory(size, lowFirst: true); }
    }
}
