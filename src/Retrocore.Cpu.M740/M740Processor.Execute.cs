// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M740;

public sealed partial class M740Processor<TBus>
{
    // Runs a cycle after the opcode's, by the timing diagrams of the software manual's Appendix 1.
    private void RunInstruction()
    {
        switch (_mode)
        {
            case M740Mode.Undefined:
                throw new InvalidOperationException($"The 740 has no instruction ${_opcode:X2}.");
            case M740Mode.Implied:
                _ = Read(ProgramCounter);
                End();
                RunImplied();
                break;
            case M740Mode.Accumulator:
                _ = Read(ProgramCounter);
                A = Modify(A);
                End();
                break;
            case M740Mode.Relative:
                RunBranch(offsetCycle: 2);
                break;
            case M740Mode.AccumulatorBitRelative:
                if (_cycle is 2 or 3)
                {
                    _ = Read(ProgramCounter);
                    _data = A;
                    break;
                }

                RunBranch(offsetCycle: 4);
                break;
            case M740Mode.ZeroPageBitRelative:
                RunZeroPageBitBranch();
                break;
            case M740Mode.ImmediateToZeroPage:
                RunLoadMemory();
                break;
            case M740Mode.JumpAbsolute:
            case M740Mode.JumpIndirect:
            case M740Mode.JumpZeroPageIndirect:
                RunJump();
                break;
            case M740Mode.CallAbsolute:
            case M740Mode.CallZeroPageIndirect:
            case M740Mode.CallSpecialPage:
                RunCall();
                break;
            case M740Mode.Push:
                RunPush();
                break;
            case M740Mode.Pull:
                RunPull();
                break;
            case M740Mode.ReturnFromSubroutine:
            case M740Mode.ReturnFromInterrupt:
                RunReturn();
                break;
            case M740Mode.Break:
                if (_cycle == 2) { _ = Fetch(); }
                Respond(isBreak: true);
                break;
            default:
                RunData();
                break;
        }
    }

    // An instruction that reads, writes or changes a byte of memory: first its address, then its data.
    private void RunData()
    {
        if (_addressed == 0)
        {
            RunAddress();
            return;
        }

        int cycle = _cycle - _addressed;
        if (_operation is >= M740Operation.STA and <= M740Operation.STY)
        {
            if (cycle == 2)
            {
                Write(_address, _operation switch { M740Operation.STA => A, M740Operation.STX => X, _ => Y });
                End();
            }
        }
        else if (_operation >= M740Operation.ASL)
        {
            int last = _operation == M740Operation.RRF ? 6 : 3;
            if (cycle == 1)
            {
                _data = Read(_address);
            }
            else if (cycle == last)
            {
                Write(_address, Modify(_data));
                End();
            }
        }
        else if (_toMemory)
        {
            RunToMemory(cycle);
        }
        else
        {
            Operand(Read(_address));
        }
    }

    private void RunAddress()
    {
        switch (_mode)
        {
            case M740Mode.Immediate:
                Operand(Fetch());
                break;
            case M740Mode.ZeroPage:
                _address = Fetch();
                _addressed = _cycle;
                break;
            case M740Mode.ZeroPageX:
            case M740Mode.ZeroPageY:
                if (_cycle == 2)
                {
                    _address = Fetch();
                    break;
                }

                _address = (byte)(_address + (_mode == M740Mode.ZeroPageX ? X : Y));
                _addressed = _cycle;
                break;
            case M740Mode.Absolute:
            case M740Mode.AbsoluteX:
            case M740Mode.AbsoluteY:
                if (_cycle == 2)
                {
                    _data = Fetch();
                }
                else if (_cycle == 3)
                {
                    _address = Word(_data, Fetch());
                    if (_mode == M740Mode.Absolute) { _addressed = _cycle; }
                }
                else
                {
                    _address += _mode == M740Mode.AbsoluteX ? X : Y;
                    _addressed = _cycle;
                }

                break;
            case M740Mode.IndirectX:
                if (_cycle == 2)
                {
                    _address = Fetch();
                }
                else if (_cycle == 3)
                {
                    _address = (byte)(_address + X);
                }
                else if (ReadPointer(4))
                {
                    _addressed = _cycle;
                }

                break;
            default:
                if (_cycle == 2)
                {
                    _address = Fetch();
                }
                else if (_cycle == 5)
                {
                    _address += Y;
                    _addressed = _cycle;
                }
                else
                {
                    _ = ReadPointer(3);
                }

                break;
        }
    }

    // Reads the pointer at _address, within its page, into _address, in two cycles. True after the second.
    private bool ReadPointer(int firstCycle)
    {
        if (_cycle == firstCycle)
        {
            _data = Read(_address);
            return false;
        }

        _address = Word(_data, Read((ushort)((_address & 0xFF00) | (byte)(_address + 1))));
        return true;
    }

    // Takes a read's operand. With T set, LDA and the arithmetic go on to the byte X points at.
    private void Operand(byte value)
    {
        if (!Has(MemoryMode) || _operation > M740Operation.CMP)
        {
            End();
            switch (_operation)
            {
                case M740Operation.CMP:
                    Compare(A, value);
                    break;
                case M740Operation.CPX:
                    Compare(X, value);
                    break;
                case M740Operation.CPY:
                    Compare(Y, value);
                    break;
                case M740Operation.LDX:
                    X = Flags(value);
                    break;
                case M740Operation.LDY:
                    Y = Flags(value);
                    break;
                case M740Operation.TST:
                    Flags(value);
                    break;
                case M740Operation.BIT:
                    Set(Zero, (A & value) == 0);
                    Set(Negative, (value & 0x80) != 0);
                    Set(Overflow, (value & 0x40) != 0);
                    break;
                default:
                    A = Calculate(A, value);
                    break;
            }

            return;
        }

        _toMemory = true;
        _data = value;
        _addressed = _cycle;
    }

    private void RunToMemory(int cycle)
    {
        switch (_operation)
        {
            case M740Operation.CMP:
                Compare(Read(X), _data);
                End();
                break;
            case M740Operation.LDA when cycle == 2:
                Write(X, Flags(_data));
                End();
                break;
            case M740Operation.LDA:
                break;
            default:
                if (cycle == 1)
                {
                    _address = Read(X);
                }
                else if (cycle == 3)
                {
                    Write(X, Calculate((byte)_address, _data));
                    End();
                }

                break;
        }
    }

    private void RunBranch(int offsetCycle)
    {
        if (_cycle == offsetCycle)
        {
            byte offset = Fetch();
            _address = (ushort)((ProgramCounter + (sbyte)offset) & _addressMask);
            if (!Taken()) { End(); }
        }
        else if (_cycle == offsetCycle + 2)
        {
            ProgramCounter = _address;
            End();
        }
    }

    private bool Taken() => _operation switch
    {
        M740Operation.BPL => !Has(Negative),
        M740Operation.BMI => Has(Negative),
        M740Operation.BVC => !Has(Overflow),
        M740Operation.BVS => Has(Overflow),
        M740Operation.BCC => !Has(Carry),
        M740Operation.BCS => Has(Carry),
        M740Operation.BNE => !Has(Zero),
        M740Operation.BEQ => Has(Zero),
        M740Operation.BBS => (_data & Bit) != 0,
        M740Operation.BBC => (_data & Bit) == 0,
        _ => true
    };

    // The bit that SEB, CLB, BBS and BBC name in their opcode.
    private int Bit => 1 << (_opcode >> 5);

    private void RunZeroPageBitBranch()
    {
        switch (_cycle)
        {
            case 2:
                _address = Fetch();
                break;
            case 3:
                _data = Read(_address);
                break;
            case 4:
                _ = Read(ProgramCounter);
                break;
            default:
                RunBranch(offsetCycle: 5);
                break;
        }
    }

    private void RunLoadMemory()
    {
        switch (_cycle)
        {
            case 2:
                _data = Fetch();
                break;
            case 3:
                _address = Fetch();
                break;
            default:
                Write(_address, _data);
                End();
                break;
        }
    }

    private void RunJump()
    {
        if (_cycle == 2)
        {
            _address = Fetch();
            return;
        }

        if (_mode != M740Mode.JumpZeroPageIndirect && _cycle == 3)
        {
            _address = Word((byte)_address, Fetch());
            if (_mode == M740Mode.JumpIndirect) { return; }
        }
        else if (!ReadPointer(_mode == M740Mode.JumpIndirect ? 4 : 3))
        {
            return;
        }

        ProgramCounter = _address;
        End();
    }

    // The return address on the stack is that of the instruction's last byte.
    private void RunCall()
    {
        switch (_cycle)
        {
            case 2:
                _address = Fetch();
                if (_mode != M740Mode.CallAbsolute)
                {
                    ProgramCounter = (ushort)((ProgramCounter - 1) & _addressMask);
                }

                return;
            case 3:
                return;
            case 4:
                Push((byte)(ProgramCounter >> 8));
                return;
            case 5:
                Push((byte)ProgramCounter);
                if (_mode != M740Mode.CallSpecialPage) { return; }
                _address = (ushort)((SpecialPage | _address) & _addressMask);
                break;
            default:
                if (_mode == M740Mode.CallAbsolute)
                {
                    _address = Word((byte)_address, Read(ProgramCounter));
                }
                else if (!ReadPointer(6))
                {
                    return;
                }

                break;
        }

        ProgramCounter = _address;
        End();
    }

    private void RunPush()
    {
        if (_cycle == 2)
        {
            _ = Read(ProgramCounter);
            return;
        }

        Push(_operation == M740Operation.PHA ? A : Status);
        End();
    }

    private void RunPull()
    {
        if (_cycle == 2)
        {
            _ = Read(ProgramCounter);
        }
        else if (_cycle == 4)
        {
            if (_operation == M740Operation.PLA)
            {
                A = Flags(Pull());
            }
            else
            {
                Status = Pull();
            }

            End();
        }
    }

    private void RunReturn()
    {
        bool fromInterrupt = _mode == M740Mode.ReturnFromInterrupt;
        switch (_cycle)
        {
            case 2:
                _ = Read(ProgramCounter);
                break;
            case 3:
                break;
            case 4 when fromInterrupt:
                Status = Pull();
                break;
            case 4:
            case 5 when fromInterrupt:
                _data = Pull();
                break;
            case 5:
                ProgramCounter = Word(_data, Pull());
                break;
            default:
                ProgramCounter = fromInterrupt
                    ? Word(_data, Pull())
                    : (ushort)((ProgramCounter + 1) & _addressMask);

                End();
                break;
        }
    }

    private void RunImplied()
    {
        switch (_operation)
        {
            case M740Operation.TAX:
                X = Flags(A);
                break;
            case M740Operation.TAY:
                Y = Flags(A);
                break;
            case M740Operation.TSX:
                X = Flags(S);
                break;
            case M740Operation.TXA:
                A = Flags(X);
                break;
            case M740Operation.TXS:
                S = X;
                break;
            case M740Operation.TYA:
                A = Flags(Y);
                break;
            case M740Operation.INX:
                X = Flags((byte)(X + 1));
                break;
            case M740Operation.INY:
                Y = Flags((byte)(Y + 1));
                break;
            case M740Operation.DEX:
                X = Flags((byte)(X - 1));
                break;
            case M740Operation.DEY:
                Y = Flags((byte)(Y - 1));
                break;
            case M740Operation.CLC:
                Set(Carry, value: false);
                break;
            case M740Operation.CLD:
                Set(Decimal, value: false);
                break;
            case M740Operation.CLI:
                Set(InterruptDisable, value: false);
                break;
            case M740Operation.CLT:
                Set(MemoryMode, value: false);
                break;
            case M740Operation.CLV:
                Set(Overflow, value: false);
                break;
            case M740Operation.SEC:
                Set(Carry, value: true);
                break;
            case M740Operation.SED:
                Set(Decimal, value: true);
                break;
            case M740Operation.SEI:
                Set(InterruptDisable, value: true);
                break;
            case M740Operation.SET:
                Set(MemoryMode, value: true);
                break;
            case M740Operation.STP:
                _sequence = M740Sequence.Stopped;
                break;
            default:
                // NOP; and FST and SLW, which connect a resistor to the clock's RC circuit and take it away.
                break;
        }
    }

    // SEB, CLB and RRF leave the flags alone.
    private byte Modify(byte value)
    {
        int carry = Status & Carry;
        switch (_operation)
        {
            case M740Operation.ASL:
                Set(Carry, (value & 0x80) != 0);
                return Flags((byte)(value << 1));
            case M740Operation.LSR:
                Set(Carry, (value & 0x01) != 0);
                return Flags((byte)(value >> 1));
            case M740Operation.ROL:
                Set(Carry, (value & 0x80) != 0);
                return Flags((byte)((value << 1) | carry));
            case M740Operation.ROR:
                Set(Carry, (value & 0x01) != 0);
                return Flags((byte)((value >> 1) | (carry << 7)));
            case M740Operation.INC:
                return Flags((byte)(value + 1));
            case M740Operation.DEC:
                return Flags((byte)(value - 1));
            case M740Operation.COM:
                return Flags((byte)~value);
            case M740Operation.RRF:
                return (byte)((value >> 4) | (value << 4));
            case M740Operation.SEB:
                return (byte)(value | Bit);
            default:
                return (byte)(value & ~Bit);
        }
    }

    private byte Calculate(byte left, byte right)
    {
        switch (_operation)
        {
            case M740Operation.LDA:
                return Flags(right);
            case M740Operation.ORA:
                return Flags((byte)(left | right));
            case M740Operation.AND:
                return Flags((byte)(left & right));
            case M740Operation.EOR:
                return Flags((byte)(left ^ right));
            case M740Operation.ADC:
                return Add(left, right);
            default:
                return Subtract(left, right);
        }
    }

    private byte Add(byte left, byte right)
    {
        int carry = Status & Carry;
        int sum = left + right + carry;
        Set(Overflow, (~(left ^ right) & (left ^ sum) & 0x80) != 0);
        _ = Flags((byte)sum);
        if (Has(Decimal))
        {
            int low = (left & 0x0F) + (right & 0x0F) + carry;
            sum = (left & 0xF0) + (right & 0xF0) + low;
            if (low > 0x09) { sum += 0x06; }
            if (sum > 0x9F) { sum += 0x60; }
        }

        Set(Carry, sum > 0xFF);
        return (byte)sum;
    }

    private byte Subtract(byte left, byte right)
    {
        int borrow = 1 - (Status & Carry);
        int difference = left - right - borrow;
        Set(Overflow, ((left ^ right) & (left ^ difference) & 0x80) != 0);
        _ = Flags((byte)difference);
        Set(Carry, difference >= 0);
        if (Has(Decimal))
        {
            if ((left & 0x0F) - (right & 0x0F) - borrow < 0) { difference -= 0x06; }
            if (!Has(Carry)) { difference -= 0x60; }
        }

        return (byte)difference;
    }

    private void Compare(byte left, byte right)
    {
        Set(Carry, left >= right);
        _ = Flags((byte)(left - right));
    }

    private byte Flags(byte value)
    {
        Set(Zero, value == 0);
        Set(Negative, (value & 0x80) != 0);
        return value;
    }
}
