// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M6800;

public sealed partial class M6800Processor<TBus>
{
    private void AdvanceInstruction()
    {
        int cycle = ++_state.Cycle;
        int total = _state.TotalCycles;
        byte opcode = _state.Opcode;
        if (Model == M6800Model.Mc6801)
        {
            Advance6801(opcode, cycle, total);
        }
        else if (Model == M6800Model.Hd6301V1)
        {
            Advance6301(opcode, cycle, total);
        }
        else if (opcode < 0x20 || opcode is >= 0x30 and <= 0x5F)
        {
            AdvanceInherent(opcode, cycle, total);
        }
        else if (opcode is >= 0x20 and <= 0x2F || opcode == 0x8D)
        {
            AdvanceRelative(opcode, cycle, total);
        }
        else
        {
            AdvanceMemory(opcode, cycle, total);
        }

        if (cycle == total)
        {
            _state.Sequence = M6800Sequence.Boundary;
        }
    }

    private void AdvanceRelative(byte opcode, int cycle, int total)
    {
        if (cycle == 2)
        {
            _state.Temporary = ReadPc();
        }

        if (opcode == 0x8D)
        {
            if (cycle == 4)
            {
                Push((byte)_state.Registers.PC);
            }
            else if (cycle == 5)
            {
                Push((byte)(_state.Registers.PC >> 8));
            }
            else if (cycle == total)
            {
                _state.Registers.PC = (ushort)(_state.Registers.PC + (sbyte)_state.Temporary);
            }

            return;
        }

        if (cycle == total && BranchTaken(opcode))
        {
            _state.Registers.PC = (ushort)(_state.Registers.PC + (sbyte)_state.Temporary);
        }
    }

    private bool BranchTaken(byte opcode)
    {
        byte cc = _state.Registers.CC;
        bool c = (cc & Carry) != 0;
        bool z = (cc & Zero) != 0;
        bool v = (cc & Overflow) != 0;
        bool n = (cc & Negative) != 0;
        return opcode switch
        {
            0x20 => true,
            0x22 => !c && !z,
            0x23 => c || z,
            0x24 => !c,
            0x25 => c,
            0x26 => !z,
            0x27 => z,
            0x28 => !v,
            0x29 => v,
            0x2A => !n,
            0x2B => n,
            0x2C => n == v,
            0x2D => n != v,
            0x2E => !z && n == v,
            0x2F => z || n != v,
            _ => throw new InvalidOperationException($"Not a branch: ${opcode:X2}.")
        };
    }

    private void AdvanceInherent(byte opcode, int cycle, int total)
    {
        if (cycle == 2)
        {
            _ = Read(_state.Registers.PC);
        }

        if (opcode is 0x3E or 0x3F)
        {
            if (cycle is >= 3 and <= 9)
            {
                PushFrameByte(cycle - 3);
            }
            else if (opcode == 0x3F && cycle == 11)
            {
                _state.Registers.CC |= InterruptMask;
                _state.Temporary = (ushort)(Read(0xFFFA) << 8);
            }
            else if (opcode == 0x3F && cycle == 12)
            {
                _state.Registers.PC = (ushort)(_state.Temporary | Read(0xFFFB));
            }

            if (opcode == 0x3E && cycle == total)
            {
                _state.Waiting = true;
            }

            return;
        }

        if (opcode is 0x36 or 0x37 && cycle == 3)
        {
            Push(opcode == 0x36 ? _state.Registers.A : _state.Registers.B);
            return;
        }

        if (opcode == 0x3B && cycle is >= 4 and <= 10)
        {
            byte value = Pull();
            switch (cycle)
            {
                case 4: _state.Registers.CC = (byte)(value | Reserved); break;
                case 5: _state.Registers.B = value; break;
                case 6: _state.Registers.A = value; break;
                case 7: _state.Registers.X = (ushort)(value << 8); break;
                case 8: _state.Registers.X |= value; break;
                case 9: _state.Registers.PC = (ushort)(value << 8); break;
                case 10: _state.Registers.PC |= value; break;
            }

            return;
        }

        if (opcode == 0x39 && cycle is 4 or 5)
        {
            byte value = Pull();
            if (cycle == 4)
            {
                _state.Registers.PC = (ushort)(value << 8);
            }
            else
            {
                _state.Registers.PC |= value;
            }

            return;
        }

        if (cycle != total)
        {
            return;
        }

        ref M6800Registers r = ref _state.Registers;
        switch (opcode)
        {
            case 0x01: break;
            case 0x06:
                if ((r.CC & InterruptMask) != 0 && (r.A & InterruptMask) == 0) { DelayInterrupt(); }
                r.CC = (byte)(r.A | Reserved);
                break;
            case 0x07: r.A = r.CC; break;
            case 0x08: r.X++; SetFlag(Zero, r.X == 0); break;
            case 0x09: r.X--; SetFlag(Zero, r.X == 0); break;
            case 0x0A: SetFlag(Overflow, set: false); break;
            case 0x0B: SetFlag(Overflow, set: true); break;
            case 0x0C: SetFlag(Carry, set: false); break;
            case 0x0D: SetFlag(Carry, set: true); break;
            case 0x0E:
                if ((r.CC & InterruptMask) != 0) { DelayInterrupt(); }
                SetFlag(InterruptMask, set: false);
                break;
            case 0x0F: SetFlag(InterruptMask, set: true); break;
            case 0x10: r.A = Subtract(r.A, r.B, withBorrow: false); break;
            case 0x11: _ = Subtract(r.A, r.B, withBorrow: false); break;
            case 0x16: r.B = r.A; SetLoadFlags(r.B); break;
            case 0x17: r.A = r.B; SetLoadFlags(r.A); break;
            case 0x19: DecimalAdjust(); break;
            case 0x1B: r.A = Add(r.A, r.B, withCarry: false); break;
            case 0x30: r.X = (ushort)(r.S + 1); break;
            case 0x31: r.S++; break;
            case 0x32: r.A = Pull(); break;
            case 0x33: r.B = Pull(); break;
            case 0x34: r.S--; break;
            case 0x35: r.S = (ushort)(r.X - 1); break;
            case 0x36 or 0x37: break;
            case 0x39 or 0x3B: break;
            default:
                if (opcode is >= 0x40 and <= 0x5F)
                {
                    bool accumulatorB = opcode >= 0x50;
                    byte value = accumulatorB ? r.B : r.A;
                    byte result = Unary(opcode & 0x0F, value);
                    if ((opcode & 0x0F) != 0x0D)
                    {
                        if (accumulatorB) { r.B = result; } else { r.A = result; }
                    }
                }
                else
                {
                    throw new InvalidOperationException($"Unsupported inherent opcode ${opcode:X2}.");
                }

                break;
        }
    }

    // After CLI, or TAP clearing the I bit, one more instruction runs before an interrupt; on the HD6301V1 two more
    // cycles must pass (the handbook's question on "CLI Instruction and Interrupt Operation").
    private void DelayInterrupt() => _state.IrqDelay = Model == M6800Model.Hd6301V1 ? (byte)2 : (byte)1;

    private void AdvanceMemory(byte opcode, int cycle, int total)
    {
        int group = opcode >> 4;
        int operation = opcode & 0x0F;
        bool unary = group is 6 or 7;
        bool immediate = group is 8 or 12;
        bool direct = group is 9 or 13;
        bool indexed = group is 6 or 10 or 14;
        bool extended = group is 7 or 11 or 15;
        bool word = !unary && operation is 12 or 14 or 15;
        bool store = !unary && operation is 7 or 15;
        bool jump = unary && operation == 14;
        bool call = !unary && operation == 13;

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
            else if (extended)
            {
                _state.Effective = (ushort)(operand << 8);
            }
        }
        else if (cycle == 3 && extended)
        {
            _state.Effective |= ReadPc();
        }
        else if (cycle == 3 && immediate && word)
        {
            _state.Temporary |= ReadPc();
        }

        if (immediate)
        {
            if (cycle == total)
            {
                if (word) { ExecuteWord(opcode, _state.Temporary); }
                else { ExecuteByte(opcode, (byte)_state.Temporary); }
            }

            return;
        }

        if (jump)
        {
            if (cycle == total) { _state.Registers.PC = _state.Effective; }
            return;
        }

        if (call)
        {
            int push = indexed ? 4 : 5;
            if (extended && cycle == 4)
            {
                _ = Read(_state.Effective);
            }
            else if (cycle == push)
            {
                Push((byte)_state.Registers.PC);
            }
            else if (cycle == push + 1)
            {
                Push((byte)(_state.Registers.PC >> 8));
            }
            else if (cycle == total)
            {
                if (extended)
                {
                    _state.Effective = (ushort)((_state.Effective & 0xFF00) | Read((ushort)(_state.Registers.PC - 1)));
                }

                _state.Registers.PC = _state.Effective;
            }

            return;
        }

        if (unary)
        {
            if (cycle == total - 2)
            {
                _state.Temporary = Unary(operation, Read(_state.Effective));
            }
            else if (cycle == total && operation != 13)
            {
                Write(_state.Effective, (byte)_state.Temporary);
            }

            return;
        }

        if (word)
        {
            if (store)
            {
                ushort value = group < 12 ? _state.Registers.S : _state.Registers.X;
                if (cycle == total - 1)
                {
                    SetLoadFlags(value);
                    Write(_state.Effective, (byte)(value >> 8));
                }
                else if (cycle == total)
                {
                    Write((ushort)(_state.Effective + 1), (byte)value);
                }
            }
            else if (cycle == total - 1)
            {
                _state.Temporary = (ushort)(Read(_state.Effective) << 8);
            }
            else if (cycle == total)
            {
                _state.Temporary |= Read((ushort)(_state.Effective + 1));
                ExecuteWord(opcode, _state.Temporary);
            }

            return;
        }

        if (cycle == total)
        {
            if (store)
            {
                byte value = group < 12 ? _state.Registers.A : _state.Registers.B;
                SetLoadFlags(value);
                Write(_state.Effective, value);
            }
            else
            {
                ExecuteByte(opcode, Read(_state.Effective));
            }
        }
    }
}
