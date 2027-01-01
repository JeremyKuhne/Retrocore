// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Mcs96;

public sealed partial class Intel8098<TBus>
{
    private void Execute(byte opcode)
    {
        switch (opcode)
        {
            case < 0x20:
                ExecuteSingle(opcode);
                break;
            case < 0x30:
                ExecuteShortJump(opcode);
                break;
            case < 0x40:
                ExecuteBitJump(opcode);
                break;
            case < 0x60:
                ExecuteThreeOperands(opcode);
                break;
            case < 0xC0:
                ExecuteTwoOperands(opcode);
                break;
            case < 0xD0:
                ExecuteStore(opcode);
                break;
            case < 0xE0:
                _states += 4;
                JumpIf(Condition(opcode), (sbyte)FetchByte());
                break;
            case 0xFE:
                ExecuteSigned(FetchByte());
                break;
            default:
                ExecuteControl(opcode);
                break;
        }
    }

    private void JumpIf(bool condition, int distance)
    {
        if (!condition) { return; }
        _states += 4;
        Jump((ushort)(_pc + distance));
    }

    private bool Has(Mcs96Status flag) => (_status & flag) != 0;

    private bool Condition(byte opcode)
    {
        bool result = (opcode & 7) switch
        {
            0 => Has(Mcs96Status.Sticky),
            1 => Has(Mcs96Status.Carry) && !Has(Mcs96Status.Zero),
            2 => Has(Mcs96Status.Negative) || Has(Mcs96Status.Zero),
            3 => Has(Mcs96Status.Carry),
            4 => TestOverflowTrap(),
            5 => Has(Mcs96Status.Overflow),
            6 => Has(Mcs96Status.Negative),
            _ => Has(Mcs96Status.Zero)
        };

        return result == ((opcode & 8) != 0);

        bool TestOverflowTrap()
        {
            bool trapped = Has(Mcs96Status.OverflowTrap);
            _status &= ~Mcs96Status.OverflowTrap;
            return trapped;
        }
    }

    private void ExecuteShortJump(byte opcode)
    {
        int distance = ((opcode & 7) << 8) | FetchByte();
        distance = (distance << 21) >> 21;
        ushort target = (ushort)(_pc + distance);
        if (opcode < 0x28) { _states += 8; }
        else
        {
            // The handbook's 13 states, or 16 with the stack outside, which the write adds here.
            _states += 13;
            Call();
        }

        Jump(target);
    }

    private void Call()
    {
        int states = _states;
        Push(_pc);

        // A write of a word adds 4 and the narrow bus 2, where a call's table adds 3 for the former.
        if (_states != states) { _states--; }
    }

    private void ExecuteBitJump(byte opcode)
    {
        byte value = ReadRegister(FetchByte());
        sbyte distance = (sbyte)FetchByte();
        _states += 5;
        JumpIf(((value >> (opcode & 7)) & 1) == ((opcode >> 3) & 1), distance);
    }

    private void ExecuteControl(byte opcode)
    {
        int states = _states;
        switch (opcode)
        {
            case 0xE0:
                int counter = FetchByte();
                sbyte distance = (sbyte)FetchByte();
                byte count = (byte)(ReadRegister(counter) - 1);
                WriteRegister(counter, count);
                _states += 5;
                JumpIf(count != 0, distance);
                break;
            case 0xE3:
                _states += 8;
                Jump(ReadRegisterWord(FetchByte()));
                break;
            case 0xE7:
                _states += 8;
                int offset = FetchWord();
                Jump((ushort)(_pc + offset));
                break;
            case 0xEF:
                _states += 13;
                offset = FetchWord();
                Call();
                Jump((ushort)(_pc + offset));
                break;
            case 0xF0:
                ushort target = Pop();
                SetStackTime(states, inside: 12, outside: 17);
                Jump(target);
                break;
            case 0xF2:
                Push(StatusWord);
                SetStackTime(states, inside: 8, outside: 14);
                _status = Mcs96Status.None;
                Mask = Mcs96Interrupts.None;
                _holdsInterrupts = true;
                break;
            case 0xF3:
                ushort word = Pop();
                SetStackTime(states, inside: 9, outside: 14);
                _status = (Mcs96Status)(word & 0xFB00);
                Mask = (Mcs96Interrupts)word;
                _holdsInterrupts = true;
                break;
            case 0xF7:
                // TRAP's vector is at 2010h.
                CallVector(8);
                break;
            case 0xF8:
                _states += 4;
                _status &= ~Mcs96Status.Carry;
                break;
            case 0xF9:
                _states += 4;
                _status |= Mcs96Status.Carry;
                break;
            case 0xFA:
                _states += 4;
                _status &= ~Mcs96Status.Interrupts;
                _holdsInterrupts = true;
                break;
            case 0xFB:
                _states += 4;
                _status |= Mcs96Status.Interrupts;
                _holdsInterrupts = true;
                break;
            case 0xFC:
                _states += 4;
                _status &= ~Mcs96Status.OverflowTrap;
                break;
            case 0xFF:
                _states += 16;
                Reset();
                break;
            default:
                // FDh is NOP. What the others do isn't documented.
                _states += 4;
                break;
        }
    }

    // Takes a stack instruction's time. The one outside has what the narrow bus adds to the tables': a state for a word
    // read and two for one written.
    private void SetStackTime(int before, int inside, int outside)
    {
        bool isOutside = _states != before;
        _states = before + (isOutside ? outside : inside);
    }

    private void ExecuteStore(byte opcode)
    {
        int mode = opcode & 3;
        switch (opcode)
        {
            case >= 0xCC:
                // POP. Its register is counted up first, as an address may be by it.
                ushort stack = ReadRegisterWord(StackPointerRegister);
                ushort popped = Pop();
                int popTime = stack < 0x100 ? 12 : 15;
                if (mode == 0)
                {
                    WriteRegisterWord(FetchByte(), popped);
                    _states = popTime;
                }
                else
                {
                    // Unlike the other instructions', an odd register takes no longer.
                    ushort place = FetchAddress(mode, 2);
                    _states = popTime + 2;
                    WriteWord(place, popped);
                }

                break;
            case >= 0xC8:
                _states += 8;
                ushort pushed = FetchWordOperand(mode);

                // A word in the instruction takes no longer, and one in the registers by its address a state more.
                if (mode == 1) { _states--; }
                else if (mode >= 2 && _dataStates == 0) { _states++; }
                Push(pushed);
                break;
            case 0xC0 or 0xC4:
                _states += 4;
                int target = FetchByte();
                if (opcode == 0xC0) { WriteRegisterWord(target, ReadRegisterWord(FetchByte())); }
                else { WriteRegister(target, ReadRegister(FetchByte())); }
                break;
            case 0xC2 or 0xC3 or 0xC6 or 0xC7:
                _states += 7;
                ushort address = FetchAddress(mode, opcode < 0xC4 ? 2 : 1);
                if (opcode < 0xC4) { WriteWord(address, ReadRegisterWord(FetchByte())); }
                else { WriteByte(address, ReadRegister(FetchByte())); }
                break;
            default:
                _states += 4;
                break;
        }
    }

    private void ExecuteSingle(byte opcode)
    {
        int operand = FetchByte();
        switch (opcode & 0x0F)
        {
            case 0x01 or 0x02 or 0x03 or 0x05 or 0x07:
                _states += 4;
                if (opcode < 0x10)
                {
                    WriteRegisterWord(operand, (ushort)Single(opcode, ReadRegisterWord(operand), 16));
                }
                else
                {
                    WriteRegister(operand, (byte)Single(opcode, ReadRegister(operand), 8));
                }

                break;
            case 0x06:
                _states += 4;
                int extended;
                if (opcode < 0x10)
                {
                    extended = (short)ReadRegisterWord(operand);
                    WriteRegisterLong(operand, (uint)extended);
                }
                else
                {
                    extended = (sbyte)ReadRegister(operand & 0xFE);
                    WriteRegisterWord(operand, (ushort)extended);
                }

                SetLogicFlags(extended, 32);
                break;
            case >= 0x08 and <= 0x0E when opcode is not (0x0B or 0x1B or >= 0x1C):
                ExecuteShift(opcode, operand);
                break;
            case 0x0F when opcode == 0x0F:
                Normalize(operand);
                break;
            default:
                // 00h is SKIP. The manual's map of opcodes has XCH at 04h and XCHB at 14h, which nothing else there describes.
                _states += 4;
                break;
        }
    }

    private int Single(byte opcode, int value, int bits)
    {
        switch (opcode & 7)
        {
            case 1:
                SetLogicFlags(0, bits);
                return 0;
            case 2:
                SetLogicFlags(~value, bits);
                return ~value;
            case 3:
                return Subtract(0, value, 1, bits);
            case 5:
                return Subtract(value, 1, 1, bits);
            default:
                return Add(value, 1, 0, bits);
        }
    }

    private void ExecuteShift(byte opcode, int operand)
    {
        int count = (operand < 16 ? operand : ReadRegister(operand)) & 31;
        int register = FetchByte();
        _states += Math.Max(8, 7 + count);
        int bits = opcode >= 0x10 ? 8 : (opcode & 7) < 4 ? 16 : 32;
        uint value = bits switch
        {
            8 => ReadRegister(register),
            16 => ReadRegisterWord(register),
            _ => ReadRegisterLong(register)
        };

        uint top = 1u << (bits - 1);
        bool carry = false;
        bool sticky = false;
        bool overflow = false;
        int kind = opcode & 3;
        for (int i = 0; i < count; i++)
        {
            if (kind == 1)
            {
                carry = (value & top) != 0;
                value <<= 1;
                overflow |= carry != ((value & top) != 0);
            }
            else
            {
                sticky |= carry;
                carry = (value & 1) != 0;
                value = (value >> 1) | (kind == 2 ? value & top : 0);
            }
        }

        switch (bits)
        {
            case 8:
                WriteRegister(register, (byte)value);
                break;
            case 16:
                WriteRegisterWord(register, (ushort)value);
                break;
            default:
                WriteRegisterLong(register, value);
                break;
        }

        SetLogicFlags((int)value, bits);
        if (carry) { _status |= Mcs96Status.Carry; }
        if (overflow) { _status |= Mcs96Status.Overflow | Mcs96Status.OverflowTrap; }
        if (kind != 1)
        {
            _status = sticky ? _status | Mcs96Status.Sticky : _status & ~Mcs96Status.Sticky;
        }
    }

    private void Normalize(int counter)
    {
        int register = FetchByte();
        uint value = ReadRegisterLong(register);
        int count = Math.Min(31, BitOperations.LeadingZeroCount(value));
        value <<= count;
        _states += 11 + count;
        WriteRegisterLong(register, value);
        WriteRegister(counter, (byte)count);
        _status &= ~(Mcs96Status.Zero | Mcs96Status.Carry);
        if (value == 0) { _status |= Mcs96Status.Zero; }
    }

    private void ExecuteThreeOperands(byte opcode)
    {
        int mode = opcode & 3;
        bool isByte = opcode >= 0x50;
        _states += 5;
        int source = isByte ? FetchByteOperand(mode) : FetchWordOperand(mode);
        int first = FetchByte();
        int value = isByte ? ReadRegister(first) : ReadRegisterWord(first);
        int target = FetchByte();
        int bits = isByte ? 8 : 16;
        int result;
        switch ((opcode >> 2) & 3)
        {
            case 0:
                result = value & source;
                SetLogicFlags(result, bits);
                break;
            case 1:
                result = Add(value, source, 0, bits);
                break;
            case 2:
                result = Subtract(value, source, 1, bits);
                break;
            default:
                Multiply(target, value, source, isByte);
                return;
        }

        if (isByte) { WriteRegister(target, (byte)result); }
        else { WriteRegisterWord(target, (ushort)result); }
    }

    private void Multiply(int target, int value, int source, bool isByte)
    {
        uint product = (uint)value * (uint)source;
        if (isByte)
        {
            _states += 13;
            WriteRegisterWord(target, (ushort)product);
        }
        else
        {
            _states += 21;
            WriteRegisterLong(target, product);
        }
    }

    private void ExecuteTwoOperands(byte opcode)
    {
        int mode = opcode & 3;
        int operation = opcode & 0xFC;
        _states += 4;

        // LDBZE and LDBSE take a byte to a word. The other operations of 7xh, 9xh and Bxh are on bytes.
        if (operation is 0xAC or 0xBC)
        {
            byte loaded = FetchByteOperand(mode);
            WriteRegisterWord(FetchByte(), operation == 0xAC ? loaded : (ushort)(sbyte)loaded);
            return;
        }

        bool isByte = (opcode & 0x10) != 0;
        int source = isByte ? FetchByteOperand(mode) : FetchWordOperand(mode);
        int target = FetchByte();
        if (operation is 0xA0 or 0xB0)
        {
            Store(source);
            return;
        }

        if (operation is 0x8C or 0x9C)
        {
            AddDivideTime(mode);
            Divide(target, (uint)source, isByte);
            return;
        }

        int value = isByte ? ReadRegister(target) : ReadRegisterWord(target);
        int bits = isByte ? 8 : 16;
        switch (operation & 0xEC)
        {
            case 0x60:
                SetLogicFlags(value & source, bits);
                Store(value & source);
                break;
            case 0x64:
                Store(Add(value, source, 0, bits));
                break;
            case 0x68:
                Store(Subtract(value, source, 1, bits));
                break;
            case 0x6C:
                Multiply(target, value, source, isByte);
                break;
            case 0x80:
                SetLogicFlags(value | source, bits);
                Store(value | source);
                break;
            case 0x84:
                SetLogicFlags(value ^ source, bits);
                Store(value ^ source);
                break;
            case 0x88:
                Subtract(value, source, 1, bits);
                break;
            case 0xA4 or 0xA8:
                bool wasZero = Has(Mcs96Status.Zero);
                int carry = Has(Mcs96Status.Carry) ? 1 : 0;
                bool adds = (operation & 0x0C) == 4;
                int result = adds ? Add(value, source, carry, bits) : Subtract(value, source, carry, bits);
                if (!wasZero)
                {
                    _status &= ~Mcs96Status.Zero;
                }

                Store(result);
                break;
        }

        void Store(int result)
        {
            if (isByte)
            {
                WriteRegister(target, (byte)result);
            }
            else
            {
                WriteRegisterWord(target, (ushort)result);
            }
        }
    }

    private void Divide(int target, uint divisor, bool isByte)
    {
        _states += isByte ? 13 : 21;
        uint value = isByte ? ReadRegisterWord(target) : ReadRegisterLong(target);
        uint quotient = divisor == 0 ? uint.MaxValue : value / divisor;
        uint remainder = divisor == 0 ? value : value % divisor;
        SetDivideOverflow(quotient > (isByte ? 0xFFu : 0xFFFFu));
        WriteQuotient(target, quotient, remainder, isByte);
    }

    // A divisor in the registers by its address takes a state more than another operand there.
    private void AddDivideTime(int mode)
    {
        if (mode >= 2 && _dataStates == 0) { _states++; }
    }

    private void SetDivideOverflow(bool overflow) => _status = overflow
        ? _status | Mcs96Status.Overflow | Mcs96Status.OverflowTrap
        : _status & ~Mcs96Status.Overflow;

    private void WriteQuotient(int target, uint quotient, uint remainder, bool isByte)
    {
        if (isByte)
        {
            WriteRegisterWord(target, (ushort)((quotient & 0xFF) | (remainder << 8)));
        }
        else { WriteRegisterLong(target, (quotient & 0xFFFF) | (remainder << 16)); }
    }

    // What follows FEh is a multiplication or a division of signed numbers.
    private void ExecuteSigned(byte opcode)
    {
        int mode = opcode & 3;
        bool isByte = (opcode & 0x10) != 0;
        bool isThree = opcode is >= 0x40 and < 0x60;
        if ((opcode & 0x0C) != 0x0C || (!isThree && (opcode & 0xE0) is not (0x60 or 0x80)))
        {
            // Not documented.
            _states += 4;
            return;
        }

        _states += isThree ? 9 : 8;
        int source = isByte ? (sbyte)FetchByteOperand(mode) : (short)FetchWordOperand(mode);
        if (opcode < 0x80)
        {
            int first = FetchByte();
            int target = isThree ? FetchByte() : first;
            int value = isByte ? (sbyte)ReadRegister(first) : (short)ReadRegisterWord(first);
            _states += isByte ? 13 : 21;
            if (isByte) { WriteRegisterWord(target, (ushort)(value * source)); }
            else { WriteRegisterLong(target, (uint)(value * source)); }
            return;
        }

        int register = FetchByte();
        AddDivideTime(mode);
        _states += isByte ? 13 : 21;
        long dividend = isByte ? (short)ReadRegisterWord(register) : (int)ReadRegisterLong(register);
        long quotient = source == 0 ? long.MaxValue : dividend / source;
        long remainder = source == 0 ? dividend : dividend % source;
        int limit = isByte ? 0x7F : 0x7FFF;
        SetDivideOverflow(quotient > limit || quotient < -limit - 1);
        WriteQuotient(register, (uint)quotient, (uint)remainder, isByte);
    }

    private byte FetchByteOperand(int mode) => mode switch
    {
        0 => ReadRegister(FetchByte()),
        1 => FetchByte(),
        _ => ReadByte(FetchOperandAddress(mode, 1))
    };

    private ushort FetchWordOperand(int mode) => mode switch
    {
        0 => ReadRegisterWord(FetchByte()),
        1 => FetchWordImmediate(),
        _ => ReadWord(FetchOperandAddress(mode, 2))
    };

    private ushort FetchWordImmediate()
    {
        _states++;
        return FetchWord();
    }

    private ushort FetchOperandAddress(int mode, int size)
    {
        _states += 2;
        return FetchAddress(mode, size);
    }

    // Fetches what an indirect or indexed operand's second byte on names. An odd register is counted up, or has a
    // word added instead of a byte.
    private ushort FetchAddress(int mode, int size)
    {
        int register = FetchByte();
        ushort address = ReadRegisterWord(register);
        bool isOdd = (register & 1) != 0;
        if (isOdd) { _states++; }
        if (mode == 3) { return (ushort)(address + (isOdd ? FetchWord() : (sbyte)FetchByte())); }
        if (isOdd) { WriteRegisterWord(register, (ushort)(address + size)); }
        return address;
    }

    private int Add(int value, int source, int carry, int bits)
    {
        int result = value + source + carry;
        int sign = bits - 1;
        bool overflow = (((value ^ result) & (source ^ result)) >> sign & 1) != 0;
        SetArithmeticFlags(result, bits, overflow);
        return result;
    }

    private int Subtract(int value, int source, int carry, int bits) =>
        Add(value, ~source & ((1 << bits) - 1), carry, bits);

    private void SetArithmeticFlags(int result, int bits, bool overflow)
    {
        int mask = (1 << bits) - 1;
        bool negative = ((result >> (bits - 1)) & 1) != 0;
        Mcs96Status status = _status
            & ~(Mcs96Status.Zero | Mcs96Status.Negative | Mcs96Status.Overflow | Mcs96Status.Carry);

        if ((result & mask) == 0) { status |= Mcs96Status.Zero; }

        // N has the sign that the result would have had with room for it.
        if (negative != overflow) { status |= Mcs96Status.Negative; }
        if (overflow) { status |= Mcs96Status.Overflow | Mcs96Status.OverflowTrap; }
        if ((result & (1 << bits)) != 0) { status |= Mcs96Status.Carry; }
        _status = status;
    }

    private void SetLogicFlags(int result, int bits)
    {
        uint value = (uint)result << (32 - bits);
        Mcs96Status status = _status
            & ~(Mcs96Status.Zero | Mcs96Status.Negative | Mcs96Status.Overflow | Mcs96Status.Carry);

        if (value == 0) { status |= Mcs96Status.Zero; }
        if ((int)value < 0) { status |= Mcs96Status.Negative; }
        _status = status;
    }
}
