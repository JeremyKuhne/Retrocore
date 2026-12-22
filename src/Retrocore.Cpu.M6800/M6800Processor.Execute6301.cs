// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M6800;

public sealed partial class M6800Processor<TBus>
{
    // The HD6301V1's instructions, cycle by cycle as Table 3-3-1 of Hitachi's handbook lists them. Cycle 1 fetched the
    // opcode, which is the last cycle of the instruction before in the table; the table's cycle n is cycle n + 1 here.

    private void Advance6301(byte opcode, int cycle, int total)
    {
        if (opcode < 0x20 || opcode is >= 0x30 and <= 0x5F)
        {
            AdvanceInherent6301(opcode, cycle, total);
        }
        else if (opcode is >= 0x20 and <= 0x2F || opcode == 0x8D)
        {
            AdvanceRelative6301(opcode, cycle);
        }
        else if (opcode is 0x61 or 0x62 or 0x65 or 0x6B or 0x71 or 0x72 or 0x75 or 0x7B)
        {
            AdvanceBits6301(opcode, cycle);
        }
        else
        {
            AdvanceMemory6301(opcode, cycle);
        }
    }

    private void AdvanceRelative6301(byte opcode, int cycle)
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
                Push((byte)_state.Registers.PC);
                break;
            case 5:
                Push((byte)(_state.Registers.PC >> 8));
                _state.Registers.PC = (ushort)(_state.Registers.PC + (sbyte)_state.Temporary);
                break;
        }
    }

    private void AdvanceInherent6301(byte opcode, int cycle, int total)
    {
        ref M6800Registers r = ref _state.Registers;
        if (total == 1)
        {
            if (opcode is 0x04 or 0x05 or 0x3A) { ExecuteInherent6801(opcode); }
            else { AdvanceInherent(opcode, cycle, total); }
            return;
        }

        switch (opcode)
        {
            // The table has these fetch the next opcode first, and end with their other accesses.
            case 0x18 or 0x19 or 0x3D:
                ReadRestartVector();
                if (cycle != total) { return; }
                if (opcode == 0x18) { (D, r.X) = (r.X, D); }
                else if (opcode == 0x19) { DecimalAdjust(); }
                else { ExecuteInherent6801(opcode); }
                return;
            case 0x32 or 0x33:
                if (cycle == 2) { ReadRestartVector(); }
                else if (opcode == 0x32) { r.A = Pull(); }
                else { r.B = Pull(); }
                return;
            case 0x38:
                if (cycle == 2) { ReadRestartVector(); }
                else { r.X = cycle == 3 ? (ushort)(Pull() << 8) : (ushort)(r.X | Pull()); }
                return;
            case 0x3E:
                if (cycle == 2) { ReadRestartVector(); }
                else { PushFrameByte(cycle - 3); }
                if (cycle == total) { _state.Waiting = true; }
                return;
        }

        if (cycle == 2)
        {
            _ = Read(r.PC);
            return;
        }

        if (cycle == 3)
        {
            ReadRestartVector();

            // SLP stops here, unless a request is already there, and ends with one more cycle.
            if (opcode == 0x1A) { _state.Sleeping = true; }
            return;
        }

        int step = cycle - 4;
        switch (opcode)
        {
            case 0x1A:
                ReadRestartVector();
                break;
            case 0x36 or 0x37:
                Push(opcode == 0x36 ? r.A : r.B);
                break;
            case 0x39:
                r.PC = step == 0 ? (ushort)(Pull() << 8) : (ushort)(r.PC | Pull());
                break;
            case 0x3B:
                PullFrameByte(Pull(), step);
                break;
            case 0x3C:
                Push(step == 0 ? (byte)r.X : (byte)(r.X >> 8));
                break;
            case 0x3F:
                if (step < 7)
                {
                    PushFrameByte(step);
                }
                else if (step == 7)
                {
                    r.CC |= InterruptMask;
                    _state.Temporary = (ushort)(Read(0xFFFA) << 8);
                }
                else
                {
                    r.PC = (ushort)(_state.Temporary | Read(0xFFFB));
                }

                break;
            default:
                throw new InvalidOperationException($"Unsupported inherent opcode ${opcode:X2}.");
        }
    }

    // AIM, OIM, EIM and TIM: the immediate value, the address or offset, then the byte.
    private void AdvanceBits6301(byte opcode, int cycle)
    {
        bool indexed = opcode < 0x70;
        if (cycle == 2)
        {
            _state.Temporary = ReadPc();
            return;
        }

        if (cycle == 3)
        {
            byte operand = ReadPc();
            _state.Effective = indexed ? (ushort)(_state.Registers.X + operand) : operand;
            return;
        }

        switch (cycle - (indexed ? 1 : 0))
        {
            case 4:
                byte value = Read(_state.Effective);
                _state.Temporary = (opcode & 0x0F) switch
                {
                    0x02 => (byte)(value | _state.Temporary),
                    0x05 => (byte)(value ^ _state.Temporary),
                    _ => (byte)(value & _state.Temporary)
                };

                SetLoadFlags((byte)_state.Temporary);
                break;
            case 6:
                Write(_state.Effective, (byte)_state.Temporary);
                break;
            default:
                // The cycle after the offset, and the one between the read and the write.
                ReadRestartVector();
                break;
        }
    }

    private void AdvanceMemory6301(byte opcode, int cycle)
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
        bool store = !unary && (operation is 7 or 15 || (operation == 13 && !low));
        bool call = !unary && operation == 13 && low;
        bool jump = unary && operation == 14;

        if (cycle == 2)
        {
            byte operand = ReadPc();
            if (immediate)
            {
                if (!word) { ExecuteByte(opcode, operand); }
                _state.Temporary = (ushort)(operand << 8);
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

            return;
        }

        if (immediate)
        {
            ExecuteWord6801(opcode, (ushort)(_state.Temporary | ReadPc()));
            return;
        }

        if (cycle == 3 && !direct)
        {
            if (indexed) { ReadRestartVector(); }
            else { _state.Effective |= ReadPc(); }
            if (jump) { _state.Registers.PC = _state.Effective; }
            return;
        }

        // The cycles after the operand's address: from the third for a direct address, from the fourth for the others.
        int step = cycle - (direct ? 2 : 3);
        if (call)
        {
            // JSR reads $FFFF before it stacks the return address, which for an indexed address was the last cycle.
            if (indexed) { step++; }
            switch (step)
            {
                case 1:
                    ReadRestartVector();
                    break;
                case 2:
                    Push((byte)_state.Registers.PC);
                    break;
                case 3:
                    Push((byte)(_state.Registers.PC >> 8));
                    _state.Registers.PC = _state.Effective;
                    break;
            }

            return;
        }

        if (unary)
        {
            // CLR writes in the cycle after its read, the others one later. TST ends with its read.
            if (step == 1) { _state.Temporary = Unary(operation, Read(_state.Effective)); }
            else if (step == 2 && operation != 15) { ReadRestartVector(); }
            else { Write(_state.Effective, (byte)_state.Temporary); }
            return;
        }

        if (word)
        {
            ushort address = (ushort)(_state.Effective + step - 1);
            if (store)
            {
                ushort value = operation == 13 ? D : low ? _state.Registers.S : _state.Registers.X;
                if (step == 1) { SetLoadFlags(value); }
                Write(address, step == 1 ? (byte)(value >> 8) : (byte)value);
            }
            else if (step == 1)
            {
                _state.Temporary = (ushort)(Read(address) << 8);
            }
            else
            {
                ExecuteWord6801(opcode, (ushort)(_state.Temporary | Read(address)));
            }

            return;
        }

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
