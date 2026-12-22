// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M6800;

public sealed partial class M6800Processor<TBus>
{
    // The MC6801's instructions, cycle by cycle as Table F-1 of the MC6801 Reference Manual (1983) lists them.
    // Cycle 1 fetched the opcode. "Address Bus FFFF" cycles read $FFFF, which returns the low byte of the restart
    // vector.

    private void Advance6801(byte opcode, int cycle, int total)
    {
        if (opcode < 0x20 || opcode is >= 0x30 and <= 0x5F)
        {
            AdvanceInherent6801(opcode, cycle, total);
        }
        else if (opcode is >= 0x20 and <= 0x2F || opcode == 0x8D)
        {
            AdvanceRelative6801(opcode, cycle);
        }
        else
        {
            AdvanceMemory6801(opcode, cycle, total);
        }
    }

    private void ReadRestartVector() => _ = Read(0xFFFF);

    private void AdvanceRelative6801(byte opcode, int cycle)
    {
        switch (cycle)
        {
            case 2:
                _state.Temporary = ReadPc();
                break;
            case 3:
                ReadRestartVector();
                if (opcode != 0x8D && opcode != 0x21 && BranchTaken(opcode))
                {
                    _state.Registers.PC = (ushort)(_state.Registers.PC + (sbyte)_state.Temporary);
                }

                break;
            case 4:
                // BSR reads the subroutine's first opcode, then stacks the return address.
                _state.Effective = (ushort)(_state.Registers.PC + (sbyte)_state.Temporary);
                _ = Read(_state.Effective);
                break;
            case 5:
                Push((byte)_state.Registers.PC);
                break;
            case 6:
                Push((byte)(_state.Registers.PC >> 8));
                _state.Registers.PC = _state.Effective;
                break;
        }
    }

    private void AdvanceInherent6801(byte opcode, int cycle, int total)
    {
        ref M6800Registers r = ref _state.Registers;
        if (total == 2)
        {
            // The two-cycle inherent instructions are the MC6800's, bus activity included.
            AdvanceInherent(opcode, cycle, total);
            return;
        }

        if (cycle == 2)
        {
            _ = Read(r.PC);
        }

        switch (opcode)
        {
            case 0x3E or 0x3F:
                if (cycle is >= 3 and <= 9)
                {
                    PushFrameByte(cycle - 3);
                }

                if (opcode == 0x3E)
                {
                    if (cycle == total) { _state.Waiting = true; }
                }
                else if (cycle == 10)
                {
                    _ = Read(r.S);
                }
                else if (cycle == 11)
                {
                    r.CC |= InterruptMask;
                    _state.Temporary = (ushort)(Read(0xFFFA) << 8);
                }
                else if (cycle == 12)
                {
                    r.PC = (ushort)(_state.Temporary | Read(0xFFFB));
                }

                return;
            case 0x36 or 0x37:
                if (cycle == 3) { Push(opcode == 0x36 ? r.A : r.B); }
                return;
            case 0x3C:
                if (cycle == 3) { Push((byte)r.X); }
                else if (cycle == 4) { Push((byte)(r.X >> 8)); }
                return;
            case 0x30 or 0x31 or 0x34:
                if (cycle == 3)
                {
                    // TSX, INS and DES read the stack pointer's value, before INS or DES changes it.
                    _ = Read(r.S);
                    if (opcode == 0x30) { r.X = (ushort)(r.S + 1); }
                    else if (opcode == 0x31) { r.S++; }
                    else { r.S--; }
                }

                return;
            case 0x32 or 0x33 or 0x38 or 0x39 or 0x3B:
                AdvancePull6801(opcode, cycle);
                return;
        }

        if (cycle == 3 || (opcode == 0x3D && cycle > 3))
        {
            ReadRestartVector();
        }

        if (cycle == total)
        {
            ExecuteInherent6801(opcode);
        }
    }

    // The register work of the inherent instructions the MC6801 adds, or runs in more than two cycles.
    private void ExecuteInherent6801(byte opcode)
    {
        ref M6800Registers r = ref _state.Registers;
        switch (opcode)
        {
            case 0x04:
            {
                ushort value = D;
                ushort result = (ushort)(value >> 1);
                D = result;
                SetFlag(Negative, set: false);
                SetFlag(Zero, result == 0);
                SetFlag(Carry, (value & 1) != 0);
                SetFlag(Overflow, (value & 1) != 0);
                break;
            }

            case 0x05:
            {
                ushort value = D;
                ushort result = (ushort)(value << 1);
                D = result;
                bool negative = (result & 0x8000) != 0;
                bool carry = (value & 0x8000) != 0;
                SetFlag(Negative, negative);
                SetFlag(Zero, result == 0);
                SetFlag(Carry, carry);
                SetFlag(Overflow, negative != carry);
                break;
            }

            case 0x08: r.X++; SetFlag(Zero, r.X == 0); break;
            case 0x09: r.X--; SetFlag(Zero, r.X == 0); break;
            case 0x35: r.S = (ushort)(r.X - 1); break;
            case 0x3A: r.X = (ushort)(r.X + r.B); break;
            case 0x3D:
                D = (ushort)(r.A * r.B);
                SetFlag(Carry, (r.B & 0x80) != 0);
                break;
            default:
                throw new InvalidOperationException($"Unsupported inherent opcode ${opcode:X2}.");
        }
    }

    private void AdvancePull6801(byte opcode, int cycle)
    {
        ref M6800Registers r = ref _state.Registers;
        if (cycle == 3)
        {
            _ = Read(r.S);
            return;
        }

        if (cycle < 4)
        {
            return;
        }

        byte value = Pull();
        switch (opcode)
        {
            case 0x32: r.A = value; break;
            case 0x33: r.B = value; break;
            case 0x38:
                r.X = cycle == 4 ? (ushort)(value << 8) : (ushort)(r.X | value);
                break;
            case 0x39:
                r.PC = cycle == 4 ? (ushort)(value << 8) : (ushort)(r.PC | value);
                break;
            default:
                PullFrameByte(value, cycle - 4);

                break;
        }
    }

    // Takes the byte RTI pulled at an index of the seven it pulls.
    private void PullFrameByte(byte value, int index)
    {
        ref M6800Registers r = ref _state.Registers;
        switch (index)
        {
            case 0: r.CC = (byte)(value | Reserved); break;
            case 1: r.B = value; break;
            case 2: r.A = value; break;
            case 3: r.X = (ushort)(value << 8); break;
            case 4: r.X |= value; break;
            case 5: r.PC = (ushort)(value << 8); break;
            default: r.PC |= value; break;
        }
    }

    private void AdvanceMemory6801(byte opcode, int cycle, int total)
    {
        int group = opcode >> 4;
        int operation = opcode & 0x0F;
        bool unary = group is 6 or 7;
        bool immediate = group is 8 or 12;
        bool direct = group is 9 or 13;
        bool indexed = group is 6 or 10 or 14;
        bool low = group < 12;

        // Word operations: SUBD/ADDD (3), CPX/LDD (12), STD (13), LDS/LDX (14) and STS/STX (15).
        bool word = !unary && (operation is 3 or 12 or 14 or 15 || (operation == 13 && !low));
        bool arithmetic = word && (operation == 3 || (operation == 12 && low));
        bool store = !unary && (operation is 7 or 15 || (operation == 13 && !low));
        bool call = !unary && operation == 13 && low;
        bool jump = unary && operation == 14;

        if (cycle == 2)
        {
            byte operand = ReadPc();
            if (immediate)
            {
                _state.Temporary = word ? (ushort)(operand << 8) : operand;
            }
            else if (direct)
            {
                _state.Effective = operand;
            }
            else if (indexed)
            {
                _state.Effective = (ushort)(_state.Registers.X + operand);
            }
            else
            {
                _state.Effective = (ushort)(operand << 8);
            }
        }
        else if (cycle == 3 && immediate && word)
        {
            _state.Temporary |= ReadPc();
        }
        else if (cycle == 3 && indexed)
        {
            ReadRestartVector();
        }
        else if (cycle == 3 && !immediate && !direct)
        {
            _state.Effective |= ReadPc();
        }

        if (immediate)
        {
            if (cycle == 4)
            {
                ReadRestartVector();
            }

            if (cycle == total)
            {
                if (word) { ExecuteWord6801(opcode, _state.Temporary); }
                else { ExecuteByte(opcode, (byte)_state.Temporary); }
            }

            return;
        }

        // Cycles after the operand address: direct addresses take one byte, indexed and extended two cycles.
        int step = cycle - (direct ? 2 : 3);
        if (jump)
        {
            if (step == 0) { _state.Registers.PC = _state.Effective; }
            return;
        }

        if (call)
        {
            switch (step)
            {
                case 1: _ = Read(_state.Effective); break;
                case 2: Push((byte)_state.Registers.PC); break;
                case 3:
                    Push((byte)(_state.Registers.PC >> 8));
                    _state.Registers.PC = _state.Effective;
                    break;
            }

            return;
        }

        if (unary)
        {
            switch (step)
            {
                case 1:
                    _state.Temporary = Unary(operation, Read(_state.Effective));
                    break;
                case 2:
                    ReadRestartVector();
                    break;
                case 3:
                    // Table F-1 lists TST with the instructions whose last cycle writes the result, and marks the indexed
                    // row with a footnote it never prints. TST changes nothing, so that cycle is left idle here.
                    if (operation != 13) { Write(_state.Effective, (byte)_state.Temporary); }
                    break;
            }

            return;
        }

        if (word)
        {
            ushort address = (ushort)(_state.Effective + step - 1);
            if (store)
            {
                ushort value = operation == 13 ? D : low ? _state.Registers.S : _state.Registers.X;
                if (step == 1)
                {
                    SetLoadFlags(value);
                    Write(address, (byte)(value >> 8));
                }
                else if (step == 2)
                {
                    Write(address, (byte)value);
                }
            }
            else if (step == 1)
            {
                _state.Temporary = (ushort)(Read(address) << 8);
            }
            else if (step == 2)
            {
                _state.Temporary |= Read(address);
            }
            else if (step == 3 && arithmetic)
            {
                ReadRestartVector();
            }

            if (!store && cycle == total)
            {
                ExecuteWord6801(opcode, _state.Temporary);
            }

            return;
        }

        if (step == 1)
        {
            if (store)
            {
                byte value = low ? _state.Registers.A : _state.Registers.B;
                SetLoadFlags(value);
                Write(_state.Effective, value);
            }
            else
            {
                ExecuteByte(opcode, Read(_state.Effective));
            }
        }
    }

    private ushort D
    {
        get => (ushort)((_state.Registers.A << 8) | _state.Registers.B);
        set
        {
            _state.Registers.A = (byte)(value >> 8);
            _state.Registers.B = (byte)value;
        }
    }

    private void ExecuteWord6801(byte opcode, ushort operand)
    {
        ref M6800Registers r = ref _state.Registers;
        bool low = opcode < 0xC0;
        switch (opcode & 15)
        {
            case 3 when low:
                D = SubtractWord(D, operand);
                break;
            case 3:
            {
                ushort left = D;
                int sum = left + operand;
                ushort result = (ushort)sum;
                D = result;
                SetFlag(Negative, (result & 0x8000) != 0);
                SetFlag(Zero, result == 0);
                SetFlag(Overflow, (~(left ^ operand) & (left ^ result) & 0x8000) != 0);
                SetFlag(Carry, sum > 0xFFFF);
                break;
            }

            case 12 when low:
                _ = SubtractWord(r.X, operand);
                break;
            case 12:
                D = operand;
                SetLoadFlags(operand);
                break;
            default:
                if (low) { r.S = operand; } else { r.X = operand; }
                SetLoadFlags(operand);
                break;
        }
    }

    private ushort SubtractWord(ushort left, ushort right)
    {
        int difference = left - right;
        ushort result = (ushort)difference;
        SetFlag(Negative, (result & 0x8000) != 0);
        SetFlag(Zero, result == 0);
        SetFlag(Overflow, ((left ^ right) & (left ^ result) & 0x8000) != 0);
        SetFlag(Carry, difference < 0);
        return result;
    }
}
