// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.V30;

public sealed partial class V30Processor<TBus>
{
    // The instructions after 0F that are the V30's own.

    // TEST1, CLR1, SET1 and NOT1, whose bit number is in CL or in an immediate byte.
    private void Bit()
    {
        const int TestBit = 0;
        const int ClearBit = 1;
        const int SetBit = 2;
        int operation = (_state.Opcode >> 1) & 3;
        int last = operation == ClearBit ? 3 : 2;
        if (_state.Step == 0)
        {
            byte number = GetByteRegister(CX);
            if ((_state.Opcode & 8) != 0 && !TryTakeByte(out number)) { return; }
            _state.B = GetOperand();
            _state.A = (ushort)(1 << (number & (_state.IsWord ? 15 : 7)));
            return;
        }

        if (_state.Step != last) { return; }
        if (operation == TestBit)
        {
            Logic(_state.B & _state.A);
            End();
            return;
        }

        if (!TryRequest()) { return; }
        SetOperandValue((ushort)(operation switch
        {
            ClearBit => _state.B & ~_state.A,
            SetBit => _state.B | _state.A,
            _ => _state.B ^ _state.A
        }));

        WriteBack();
        End();
    }

    // ADD4S, SUB4S and CMP4S: packed decimal strings at SI and DI with the number of digits in CL, a byte at a time. ZF
    // says that the whole result is zero and that nothing was carried out of it.
    private void DecimalString()
    {
        bool isAddition = _state.Opcode == 0x20;
        bool isComparison = _state.Opcode == 0x26;
        switch (_state.Step)
        {
            case 2:
                // With 255 digits the count is zero, as it is with none, and the loop runs 65536 times.
                _state.Count = (byte)(((GetByteRegister(CX) + 1) & 0xFF) >> 1);
                SetFlags(I8086Flags.None, I8086Flags.Carry);
                break;
            case 3:
                RequestString(SI, isWrite: false);
                break;
            case 5:
                _state.Registers[SI]++;
                break;
            case 6:
                if (TryTakeOperand(out ushort source)) { _state.C = (byte)source; }
                break;
            case 7:
                RequestString(DI, isWrite: false);
                break;
            case 8:
                if (TryTakeOperand(out ushort destination)) { _state.B = (byte)destination; }
                break;
            case 9:
                bool carry = HasFlag(I8086Flags.Carry);
                _state.B = isAddition ? Add(_state.B, _state.C, carry) : Subtract(_state.B, _state.C, carry);
                break;
            case 11:
                if (!isComparison && !TryRequest()) { return; }
                _state.A = AdjustDecimal((byte)_state.B, isAddition);
                if (isComparison) { return; }
                SetOffset(_state.Registers[DI]);
                RequestExtra(isWrite: true);
                break;
            case 12:
                _state.Nonzero |= !HasFlag(I8086Flags.Zero);
                break;
            case 13:
                SetOperand(_state.A);
                break;
            case 14:
                _state.Registers[DI]++;
                if (--_state.Count != 0) { Jump(3); }
                break;
            case 16:
                if (HasFlag(I8086Flags.Carry)) { Jump(19); }
                break;
            case 17:
                if (_state.Nonzero) { Jump(19); }
                break;
            case 19:
                EndDecimalFlags();
                break;
            case 22:
                ushort bytes = (ushort)(byte)(((GetByteRegister(CX) + 1) & 0xFF) >> 1);
                _state.Registers[DI] -= bytes;
                End();
                break;
            case 23:
                _state.Registers[SI] -= (ushort)(byte)(((GetByteRegister(CX) + 1) & 0xFF) >> 1);
                break;
        }
    }

    // CF is the result's, and ZF is clear when CF is set. The others, which NEC calls undefined, follow from those two.
    private void EndDecimalFlags()
    {
        bool carry = HasFlag(I8086Flags.Carry);
        SetFlags(
            carry
                ? I8086Flags.Carry | I8086Flags.Auxiliary | I8086Flags.Sign
                : _state.Nonzero ? I8086Flags.None : I8086Flags.Zero | I8086Flags.Parity,
            ArithmeticFlags);
    }

    // ROL4 and ROR4 turn the operand's two digits and AL's low one, in the direction the opcode names. The digits go
    // round to the left either way. AL's high digit, which NEC calls undefined, gets the digit that passes through it
    // last.
    private void RotateDigit()
    {
        const int Digits = 12;
        int count = _state.Opcode == 0x28 ? 4 : 8;
        switch (_state.Step)
        {
            case 3:
                int value = (GetByteRegister(AX) << 8) | GetOperand();
                for (int index = 0; index < count; index++) { value = (value << 1) | ((value >> (Digits - 1)) & 1); }
                _state.B = (ushort)value;
                Repeat(count);
                break;
            case 5:
                if (!TryRequest()) { return; }
                SetOperandValue((byte)_state.B);
                WriteBack();
                break;
            case 8:
                End();
                break;
            case 9:
                SetByteRegister(AX, _state.B >> 8);
                break;
        }
    }

    // Shifts B and A, as one 32-bit number, to the right.
    private void ShiftPairRight(int count)
    {
        uint pair = ((uint)_state.B << 16) | _state.A;
        pair = count < 32 ? pair >> count : 0;
        _state.B = (ushort)(pair >> 16);
        _state.A = (ushort)pair;
        Repeat(count);
    }

    // A bit field's position is in a byte register, as the r/m field names it.
    private ushort FieldPosition
    {
        get => (ushort)(sbyte)GetByteRegister(_state.ModRM & 7);
        set => SetByteRegister(_state.ModRM & 7, value);
    }

    // Its length less one goes to A, from another byte register or an immediate byte.
    private bool TryTakeFieldLength()
    {
        if ((_state.Opcode & 8) != 0) { return TryTakeLowA(); }
        _state.A = (ushort)(sbyte)GetByteRegister(RegisterField);
        return true;
    }

    // BEXT (NEC's EXT): brings the bits at SI into AX, and moves SI and the position on. AX holds the second shift's
    // count meanwhile, so a position in AL or AH is read as it is then.
    private void ExtractBits()
    {
        switch (_state.Step)
        {
            case 1:
                _ = TryTakeFieldLength();
                break;
            case 2:
                _state.Registers[AX] = (ushort)(15 - _state.A);
                break;
            case 4:
                RequestString(SI, isWrite: false);
                break;
            case 5:
                _state.Count = (ushort)(FieldPosition + _state.A);
                break;
            case 8:
                // CF says that the field ends in the next word, and ZF that it ends with this one.
                Subtract(15, _state.Count, hasBorrow: false);
                _state.Count &= 15;
                break;
            case 9:
                if (!TryTakeOperand(out ushort first)) { return; }
                _state.C = first;
                if (HasFlag(I8086Flags.Zero)) { Jump(11); }
                break;
            case 10:
                if (!HasFlag(I8086Flags.Carry)) { Jump(14); }
                break;
            case 11:
                _state.Registers[SI] += 2;
                if (HasFlag(I8086Flags.Zero)) { Jump(14); }
                break;
            case 12:
                _state.A = _state.C;
                RequestString(SI, isWrite: false);
                break;
            case 13:
                if (TryTakeOperand(out ushort second)) { _state.C = second; }
                break;
            case 15:
                _state.Count++;
                break;
            case 17:
                FieldPosition = (ushort)(_state.Count & 15);
                _state.B = _state.C;
                break;
            case 19:
                ShiftPairRight(_state.Count);
                break;
            case 21:
                _state.Count = _state.Registers[AX];
                break;
            case 22:
                _state.B = 0;
                if (_state.Count == 0) { Jump(24); }
                break;
            case 23:
                ShiftPairRight(_state.Count);
                break;
            case 24:
                _state.Registers[AX] = _state.A;
                End();
                break;
        }
    }

    // BINS (NEC's INS): puts the low bits of AX at DI, and moves DI and the position on.
    private void InsertBits()
    {
        switch (_state.Step)
        {
            case 0:
                _state.A = FieldPosition;
                break;
            case 1:
                _state.Count = _state.A;
                break;
            case 2:
                if (_state.Count == 0) { Jump(6); }
                break;
            case 3:
                RequestString(DI, isWrite: false);
                break;
            case 4:
                if (TryTakeOperand(out ushort word)) { _state.B = word; }
                break;
            case 5:
                ShiftPairRight(_state.Count);
                break;
            case 6:
                SetOperand(_state.A);
                break;
            case 7:
                _ = TryTakeFieldLength();
                break;
            case 8:
                _state.Count = (ushort)(_state.A + 1);
                _state.A = FieldPosition;
                break;
            case 9:
                _state.C = (ushort)(_state.A + _state.Count);
                break;
            case 13:
                FieldPosition = (ushort)(_state.C & 15);
                break;
            case 14:
                // CF says that the field ends in the next word.
                Subtract(15, _state.C, hasBorrow: false);
                _state.B = _state.Registers[AX];
                Continue(V30Routine.InsertAndStore);
                break;
        }
    }

    private void InsertAndStore()
    {
        switch (_state.Step)
        {
            case 0:
                SetOffset(_state.Registers[DI]);
                if (!HasFlag(I8086Flags.Carry)) { Jump(14); }
                break;
            case 2:
                _state.Count = (ushort)(16 - _state.A);
                break;
            case 3:
                _state.A = TakeOperand();
                break;
            case 5:
                ShiftPairRight(_state.Count);
                break;
            case 7:
                RequestString(DI, isWrite: true);
                break;
            case 8:
                SetOperand(_state.A);
                break;
            case 9:
                _state.A = FieldPosition;
                break;
            case 10:
                _state.Registers[DI] += 2;
                break;
            case 11:
                _state.Count = _state.A;
                break;
            case 12:
                if (_state.Count != 0) { Jump(14); }
                break;
            case 13:
                End();
                break;
            case 15:
                RequestString(DI, isWrite: false);
                break;
            case 16:
                _state.A = TakeOperand();
                break;
            case 17:
                ShiftPairRight(_state.Count);
                break;
            case 20:
                _state.Count = FieldPosition;
                break;
            case 21:
                if (TryTakeOperand(out ushort rest)) { _state.B = rest; }
                break;
            case 22:
                _state.B = (ushort)(_state.B >> _state.Count);
                Repeat(_state.Count);
                break;
            case 26:
                _state.B = (ushort)((((uint)_state.B << 16) | _state.A) << _state.Count >> 16);
                Repeat(_state.Count);
                break;
            case 27:
                if (!TryRequest()) { return; }
                SetOperand(_state.B);
                RequestString(DI, isWrite: true);
                End();
                break;
        }
    }
}
