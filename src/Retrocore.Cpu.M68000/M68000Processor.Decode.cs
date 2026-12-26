// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using static Retrocore.Cpu.M68000.M68000StatusBits;

namespace Retrocore.Cpu.M68000;

public sealed partial class M68000Processor<TBus>
{
    // Effective address modes, with mode 7's registers as 7 to 11.
    private const int DataDirect = 0;
    private const int AddressDirect = 1;
    private const int Indirect = 2;
    private const int Postincrement = 3;
    private const int Predecrement = 4;
    private const int Displacement = 5;
    private const int Indexed = 6;
    private const int AbsoluteShort = 7;
    private const int AbsoluteLong = 8;
    private const int ProgramDisplacement = 9;
    private const int ProgramIndexed = 10;
    private const int Immediate = 11;

    // Builds the micro-program of the instruction whose first word is the opcode.
    private void Decode(ushort opcode)
    {
        switch (opcode >> 12)
        {
            case 0x0:
                if (StatusImmediate(opcode) || ImmediateOperation(opcode) || MovePeripheral(opcode) || BitInstruction(opcode))
                {
                    return;
                }

                break;
            case 0x1:
                if (Move(opcode, Byte)) { return; }
                break;
            case 0x2:
                if (Move(opcode, Long)) { return; }
                break;
            case 0x3:
                if (Move(opcode, Word)) { return; }
                break;
            case 0x4:
                if (Miscellaneous(opcode) || SystemControl(opcode) || Check(opcode) || MultipleOrUnary(opcode))
                {
                    return;
                }

                break;
            case 0x5:
                if ((opcode & 0xF8) == 0xC8)
                {
                    DecrementAndBranch(opcode);
                    return;
                }

                if (QuickOperation(opcode)) { return; }
                break;
            case 0x6:
                Branch(opcode);
                return;
            case 0x7:
                if ((opcode & 0x100) == 0)
                {
                    Act(M68000Action.SignedOpcodeByte);
                    Act(M68000Action.StoreData, (opcode >> 9) & 7, Long);
                    Act(M68000Action.MoveFlags, second: Long);
                    Emit(M68000MicroKind.PrefetchLast);
                    return;
                }

                break;
            case 0xE:
                if (ShiftOperation(opcode)) { return; }
                break;
            case 0x8:
            case 0x9:
            case 0xB:
            case 0xC:
            case 0xD:
                if (DyadicOperation(opcode)) { return; }
                break;
        }

        Illegal(opcode);
    }

    private void FaultProgramCounter(int offset) => Act(M68000Action.FaultProgramCounter, (byte)(sbyte)offset);

    private static int Mode(int mode, int register) => mode == 7 ? 7 + register : mode;

    private bool Miscellaneous(ushort opcode)
    {
        if (opcode == 0x4E71)
        {
            Emit(M68000MicroKind.PrefetchLast);
            return true;
        }

        if (opcode == 0x4E75)
        {
            Act(M68000Action.Pop);
            Emit(M68000MicroKind.Read, access: M68000Access.High);
            Emit(M68000MicroKind.Read, access: M68000Access.Next);
            Act(M68000Action.DataToAddress);
            Act(M68000Action.Jump);
            Emit(M68000MicroKind.Prefetch);
            Emit(M68000MicroKind.PrefetchLast);
            return true;
        }

        if ((opcode & 0xFFF0) == 0x4E50)
        {
            Link(opcode);
            return true;
        }

        int mode = Mode((opcode >> 3) & 7, opcode & 7);
        if ((opcode & 0xFFC0) is 0x4EC0 or 0x4E80 && IsControl(mode))
        {
            bool call = (opcode & 0x40) == 0;
            if (call) { FaultProgramCounter(mode == Indirect ? -2 : mode == AbsoluteLong ? 2 : 0); }
            JumpAddress(mode, opcode & 7);
            Act(M68000Action.Jump);
            if (call)
            {
                // The return address goes on the stack after the target's first fetch.
                Act(M68000Action.ReturnAddress);
                Emit(M68000MicroKind.Prefetch);
                Act(M68000Action.Push);
                Emit(M68000MicroKind.Write, access: M68000Access.High);
                Emit(M68000MicroKind.Write, access: M68000Access.Next);
                Emit(M68000MicroKind.PrefetchLast);
            }
            else
            {
                Emit(M68000MicroKind.Prefetch);
                Emit(M68000MicroKind.PrefetchLast);
            }

            return true;
        }

        if ((opcode & 0xF1C0) == 0x41C0 && IsControl(mode))
        {
            EffectiveAddress(mode, opcode & 7, Long);
            if (mode is Indexed or ProgramIndexed) { Idle(2); }
            Act(M68000Action.LoadEffectiveAddress, 8 + ((opcode >> 9) & 7));
            Emit(M68000MicroKind.PrefetchLast);
            return true;
        }

        return false;
    }

    // LINK An,#d16 pushes the register, points it at the stack and moves the stack by the displacement; UNLK An
    // reverses that.
    private void Link(ushort opcode)
    {
        int register = 8 + (opcode & 7);
        if ((opcode & 8) == 0)
        {
            Act(M68000Action.TakeExtension);
            Emit(M68000MicroKind.Prefetch);
            Act(M68000Action.LoadRegister, register);
            Act(M68000Action.Push);
            Emit(M68000MicroKind.Write, access: M68000Access.High);
            Emit(M68000MicroKind.Write, access: M68000Access.Next);
            Act(M68000Action.LoadEffectiveAddress, register);
            Act(M68000Action.LoadImmediate, second: Word);
            Act(M68000Action.LatchSource);
            Act(M68000Action.LoadRegister, 15);
            Act(M68000Action.Operate, (int)M68000Operation.AddAddress, Word);
            Act(M68000Action.StoreAddress, 15, Long);
            Emit(M68000MicroKind.PrefetchLast);
            return;
        }

        // The stack pointer takes the register's value only once both words are read, so a fault leaves it alone.
        FaultProgramCounter(0);
        Act(M68000Action.AddressRegister, register);
        Emit(M68000MicroKind.Read, access: M68000Access.High);
        Emit(M68000MicroKind.Read, access: M68000Access.Next);
        Act(M68000Action.LoadEffectiveAddress, 15);
        Act(M68000Action.Increment, 15, Long);
        Act(M68000Action.StoreAddress, register, Long);
        Emit(M68000MicroKind.PrefetchLast);
    }

    // MOVEP Dn,(d16,An) and (d16,An),Dn: a word's or long's bytes, highest first, at every other address.
    private bool MovePeripheral(ushort opcode)
    {
        if ((opcode & 0x138) != 0x108)
        {
            return false;
        }

        int data = (opcode >> 9) & 7;
        bool write = (opcode & 0x80) != 0;
        int bytes = (opcode & 0x40) != 0 ? 4 : 2;
        Act(M68000Action.TakeExtension);
        Emit(M68000MicroKind.Prefetch);
        Act(M68000Action.DisplacedRegister, 8 + (opcode & 7));
        for (int index = bytes - 1; index >= 0; index--)
        {
            if (write)
            {
                Act(M68000Action.RegisterByte, data, 8 * index);
                Emit(M68000MicroKind.Write, access: M68000Access.Byte);
            }
            else
            {
                Emit(M68000MicroKind.Read, access: M68000Access.Byte);
                Act(M68000Action.StoreByte, data, 8 * index);
            }

            if (index != 0) { Act(M68000Action.StepAddress, 2); }
        }

        Emit(M68000MicroKind.PrefetchLast);
        return true;
    }

    // Control addresses: memory operands that neither step a register nor are immediate.
    private static bool IsControl(int mode) =>
        mode is Indirect or (>= Displacement and <= ProgramIndexed);

    // A jump's target: JMP and JSR take their extension words and idle as the address needs.
    private void JumpAddress(int mode, int register)
    {
        switch (mode)
        {
            case Displacement:
            case ProgramDisplacement:
            case AbsoluteShort:
                Idle(2);
                break;
            case Indexed:
            case ProgramIndexed:
                Idle(6);
                break;
        }

        ExtensionAddress(mode, register, Long, prefetch: false);
    }

    // The address of a memory operand, with its extension words and their prefetches.
    private void EffectiveAddress(int mode, int register, int size)
    {
        if (mode is Indexed or ProgramIndexed) { Idle(2); }
        ExtensionAddress(mode, register, size, prefetch: true);
    }

    // Takes a mode's extension words, refilling the prefetch after each where it does, then forms its address.
    private void ExtensionAddress(int mode, int register, int size, bool prefetch)
    {
        switch (mode)
        {
            case Indirect:
                Act(M68000Action.AddressRegister, 8 + register);
                return;
            case Postincrement:
                Act(M68000Action.PostIncrement, 8 + register, size);
                return;
            case Predecrement:
                Act(M68000Action.PreDecrement, 8 + register, size);
                return;
            case AbsoluteLong:
                Act(M68000Action.TakeExtensionHigh);
                Emit(M68000MicroKind.Prefetch);
                Act(M68000Action.TakeExtensionLow);
                if (prefetch) { Emit(M68000MicroKind.Prefetch); }
                Act(M68000Action.AbsoluteLong);
                return;
        }

        Act(M68000Action.TakeExtension);
        if (prefetch) { Emit(M68000MicroKind.Prefetch); }
        Act(mode switch
        {
            Displacement => M68000Action.DisplacedRegister,
            Indexed => M68000Action.IndexedRegister,
            AbsoluteShort => M68000Action.AbsoluteShort,
            ProgramDisplacement => M68000Action.DisplacedProgram,
            _ => M68000Action.IndexedProgram
        }, 8 + register);
    }

    // The program counter an address error on a memory operand's read stacks: past the words an immediate before it
    // took, past an absolute address's words, and two further for a byte or word -(An).
    private void FaultBeforeRead(int mode, int size, int prior) => FaultProgramCounter(-2 + prior + mode switch
    {
        AbsoluteShort => 2,
        AbsoluteLong => 4,
        Predecrement when size != Long => 2,
        _ => 0
    });

    // Reads a source operand into the data latch.
    private void ReadOperand(int mode, int register, int size)
    {
        switch (mode)
        {
            case DataDirect:
                Act(M68000Action.LoadRegister, register);
                return;
            case AddressDirect:
                Act(M68000Action.LoadRegister, 8 + register);
                return;
            case Immediate:
                if (size == Long)
                {
                    Act(M68000Action.TakeExtensionHigh);
                    Emit(M68000MicroKind.Prefetch);
                    Act(M68000Action.TakeExtensionLow);
                }
                else
                {
                    Act(M68000Action.TakeExtension);
                }

                Emit(M68000MicroKind.Prefetch);
                Act(M68000Action.LoadImmediate, second: size);
                return;
            case Predecrement:
                Idle(2);
                break;
        }

        FaultBeforeRead(mode, size, prior: 0);
        EffectiveAddress(mode, register, size);
        ReadMemory(size, mode is ProgramDisplacement or ProgramIndexed ? M68000Access.Program : 0);
        if (mode == Postincrement && size == Long) { Act(M68000Action.Increment, 8 + register, Long); }
    }

    private void ReadMemory(int size, M68000Access space)
    {
        switch (size)
        {
            case Byte:
                Emit(M68000MicroKind.Read, access: space | M68000Access.Byte);
                break;
            case Word:
                Emit(M68000MicroKind.Read, access: space);
                break;
            default:
                Emit(M68000MicroKind.Read, access: space | M68000Access.High);
                Emit(M68000MicroKind.Read, access: space | M68000Access.Next);
                break;
        }
    }

    private void WriteMemory(int size, bool lowFirst)
    {
        switch (size)
        {
            case Byte:
                Emit(M68000MicroKind.Write, access: M68000Access.Byte);
                break;
            case Word:
                Emit(M68000MicroKind.Write);
                break;
            default:
                if (lowFirst)
                {
                    Emit(M68000MicroKind.Write, access: M68000Access.Next);
                    Emit(M68000MicroKind.Write, access: M68000Access.High);
                }
                else
                {
                    Emit(M68000MicroKind.Write, access: M68000Access.High);
                    Emit(M68000MicroKind.Write, access: M68000Access.Next);
                }

                break;
        }
    }

    private bool Move(ushort opcode, int size)
    {
        int source = Mode((opcode >> 3) & 7, opcode & 7);
        int destination = Mode((opcode >> 6) & 7, (opcode >> 9) & 7);
        int destinationRegister = (opcode >> 9) & 7;
        if (destination is ProgramDisplacement or ProgramIndexed or Immediate or > Immediate
            || (destination == AddressDirect && size == Byte)
            || (source == AddressDirect && size == Byte)
            || source > Immediate)
        {
            return false;
        }

        // The program counter an address error stacks moves on as the 68000's microcode advances it.
        ReadOperand(source, opcode & 7, size);
        FaultProgramCounter(source switch
        {
            DataDirect or AddressDirect or Indirect or Postincrement or Predecrement => 0,
            AbsoluteLong => 4,
            Immediate => size == Long ? 4 : 2,
            _ => 2
        } + (destination == AbsoluteLong && source is DataDirect or AddressDirect or Immediate ? 2 : 0));

        switch (destination)
        {
            case DataDirect:
                Act(M68000Action.MoveFlags, second: size);
                Act(M68000Action.StoreData, destinationRegister, size);
                Emit(M68000MicroKind.PrefetchLast);
                return true;
            case AddressDirect:
                Act(M68000Action.StoreAddress, 8 + destinationRegister, size);
                Emit(M68000MicroKind.PrefetchLast);
                return true;
            case Predecrement:
                if (size == Long)
                {
                    // The low word goes first, then the high word. IR keeps this opcode until both are written, and
                    // the register steps only once the first write is done, so a fault leaves both as they were.
                    Act(M68000Action.PreDecrementLater, 8 + destinationRegister, size);
                    Emit(M68000MicroKind.PrefetchLast, access: M68000Access.Held);
                    Act(M68000Action.MoveFlags, second: size);
                    Emit(M68000MicroKind.Write, access: M68000Access.Next);
                    Act(M68000Action.LoadEffectiveAddress, 8 + destinationRegister);
                    Emit(M68000MicroKind.Write, access: M68000Access.High | M68000Access.Release);
                }
                else
                {
                    Act(M68000Action.PreDecrement, 8 + destinationRegister, size);
                    Emit(M68000MicroKind.PrefetchLast);
                    Act(M68000Action.MoveFlags, second: size);
                    WriteMemory(size, lowFirst: false);
                }

                return true;
        }

        if (destination is Indexed) { Idle(2); }

        // From memory, a long absolute destination takes both its words first, but the prefetch that would refill the
        // queue behind its second one waits until the write is done.
        bool memory = source is not (DataDirect or AddressDirect or Immediate);
        bool late = destination == AbsoluteLong && memory;
        if (destination == Postincrement)
        {
            // A destination register steps only once its write is done, so a faulting write leaves it alone.
            Act(M68000Action.AddressRegister, 8 + destinationRegister);
        }
        else
        {
            ExtensionAddress(destination, destinationRegister, size, prefetch: !late);
        }

        if (size == Long)
        {
            // What the flags show at the first write depends on the path the microcode took to it; all of them
            // follow the long value once it is written.
            if (destination is Indirect or Postincrement || late)
            {
                if (memory) { Act(M68000Action.LowWordFlags); }
            }
            else if (!memory && destination is Displacement or Indexed)
            {
                Act(M68000Action.NegativeZero);
            }
            else
            {
                Act(M68000Action.MoveFlags, second: size);
            }

            Emit(M68000MicroKind.Write, access: M68000Access.High);
            Act(M68000Action.MoveFlags, second: size);
            Emit(M68000MicroKind.Write, access: M68000Access.Next);
        }
        else
        {
            Act(M68000Action.MoveFlags, second: size);
            WriteMemory(size, lowFirst: false);
        }

        if (destination == Postincrement) { Act(M68000Action.Increment, 8 + destinationRegister, size); }
        if (late) { Emit(M68000MicroKind.Prefetch); }
        Emit(M68000MicroKind.PrefetchLast);
        return true;
    }

    private bool Condition(int condition)
    {
        bool c = (_status & Carry) != 0;
        bool v = (_status & Overflow) != 0;
        bool z = (_status & Zero) != 0;
        bool n = (_status & Negative) != 0;
        return condition switch
        {
            0 => true,
            1 => false,
            2 => !c && !z,
            3 => c || z,
            4 => !c,
            5 => c,
            6 => !z,
            7 => z,
            8 => !v,
            9 => v,
            10 => !n,
            11 => n,
            12 => n == v,
            13 => n != v,
            14 => !z && n == v,
            _ => z || n != v
        };
    }

    private void Branch(ushort opcode)
    {
        int condition = (opcode >> 8) & 15;
        bool word = (opcode & 0xFF) == 0;
        if (condition == 1)
        {
            // BSR: the return address goes on the stack, then the branch is taken.
            Idle(2);
            if (word) { Act(M68000Action.TakeExtension); }
            Act(M68000Action.ReturnAddress);
            Act(M68000Action.Push);
            WriteMemory(Long, lowFirst: false);
            Act(word ? M68000Action.BranchWord : M68000Action.BranchShort);
            Act(M68000Action.FaultAtAddress);
            Act(M68000Action.Jump);
            Emit(M68000MicroKind.Prefetch);
            Emit(M68000MicroKind.PrefetchLast);
            return;
        }

        if (Condition(condition))
        {
            Idle(2);
            if (word) { Act(M68000Action.TakeExtension); }
            Act(word ? M68000Action.BranchWord : M68000Action.BranchShort);
            Act(M68000Action.Jump);
            Emit(M68000MicroKind.Prefetch);
            Emit(M68000MicroKind.PrefetchLast);
            return;
        }

        Idle(4);
        if (word) { Emit(M68000MicroKind.Prefetch); }
        Emit(M68000MicroKind.PrefetchLast);
    }

    private void DecrementAndBranch(ushort opcode)
    {
        _cacheable = false;
        int register = opcode & 7;
        FaultProgramCounter(0);
        Act(M68000Action.TakeExtension);
        if (Condition((opcode >> 8) & 15))
        {
            Idle(4);
            Emit(M68000MicroKind.Prefetch);
            Emit(M68000MicroKind.PrefetchLast);
            return;
        }

        Idle(2);
        if ((ushort)_registers[register] != 0)
        {
            // The counter's new value is written once the target's first word is in.
            Act(M68000Action.BranchWord);
            Act(M68000Action.Jump);
            Emit(M68000MicroKind.Prefetch);
            Act(M68000Action.DecrementCounter, register);
            Emit(M68000MicroKind.PrefetchLast);
            return;
        }

        // The counter ran out: a read of the word after the displacement, discarded, then on.
        Act(M68000Action.DecrementCounter, register);
        Act(M68000Action.CounterExpired);
        Emit(M68000MicroKind.Read, access: M68000Access.Program);
        Emit(M68000MicroKind.Prefetch);
        Emit(M68000MicroKind.PrefetchLast);
    }
}
