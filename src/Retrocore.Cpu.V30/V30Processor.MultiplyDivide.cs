// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.V30;

public sealed partial class V30Processor<TBus>
{
    private const int DivideType = 0;

    private int Bits => _state.IsWord ? 16 : 8;

    private int SignExtend(int value) => _state.IsWord ? (short)value : (sbyte)value;

    // CF and OF say that the product needs its high half. SF, ZF, AF and PF keep what they were.
    private void Multiply()
    {
        switch (_state.Step)
        {
            case 0:
                _state.C = GetOperand();
                break;
            case 2:
                if (!_state.IsWord) { Jump(4); }
                break;
            case 4:
                uint product = (uint)GetRegister(AX) * _state.C;
                _state.A = (ushort)(product & Mask);
                _state.B = (ushort)(product >> Bits);
                Repeat(Bits);
                break;
            case 6:
                if (_state.IsWord)
                {
                    _state.Registers[AX] = _state.A;
                }
                else
                {
                    Jump(8);
                }

                break;
            case 7:
                _state.Registers[DX] = _state.B;
                Continue(V30Routine.MultiplyFlags);
                break;
            case 8:
                _state.Registers[AX] = (ushort)(_state.A | (_state.B << 8));
                Continue(V30Routine.MultiplyFlags);
                break;
        }
    }

    // B says whether the high half matters.
    private void MultiplyFlags()
    {
        const I8086Flags Both = I8086Flags.Carry | I8086Flags.Overflow;
        switch (_state.Step)
        {
            case 0:
                SetFlags(I8086Flags.None, Both);
                break;
            case 1:
                if (_state.B == 0) { Jump(3); }
                break;
            case 2:
                SetFlags(Both, Both);
                break;
            case 3:
                End();
                break;
        }
    }

    private void MultiplySigned()
    {
        switch (_state.Step)
        {
            case 0:
                _state.A = GetOperand();
                _state.B = GetRegister(AX);
                break;
            case 1:
                Continue(V30Routine.MultiplyMagnitudes);
                break;
        }
    }

    // IMUL r, r/m, imm
    private void MultiplyImmediate()
    {
        switch (_state.Step)
        {
            case 0:
                if (TryTakeLowB() && _state.Opcode == 0x6B) { Jump(2); }
                break;
            case 1:
                TakeHighB();
                break;
            case 2:
                _state.A = GetOperand();
                break;
            case 3:
                Continue(V30Routine.MultiplyMagnitudes);
                break;
        }
    }

    // Multiplies the magnitudes of A and B and then gives the product its sign.
    private void MultiplyMagnitudes()
    {
        switch (_state.Step)
        {
            case 3:
                if (!_state.IsWord) { Jump(5); }
                break;
            case 5:
                int product = SignExtend(_state.A) * SignExtend(_state.B);
                _state.Count = (ushort)((_state.A ^ _state.B) & SignBit);
                _state.A = (ushort)(product & Mask);
                _state.C = (ushort)((product >> Bits) & Mask);
                Repeat(Bits);
                break;
            case 6:
                if (_state.Count == 0) { Jump(12); }
                break;
            case 9:
                if (_state.A == 0) { Jump(11); }
                break;
            case 12:
                if (_state.Routine == V30Routine.MultiplyMagnitudes && _state.Opcode is 0x69 or 0x6B)
                {
                    _state.Registers[RegisterField] = _state.A;
                    Continue(V30Routine.MultiplySignedFlags);
                }
                else if (!_state.IsWord)
                {
                    Jump(15);
                }

                break;
            case 13:
                _state.Registers[DX] = _state.C;
                break;
            case 14:
                _state.Registers[AX] = _state.A;
                Continue(V30Routine.MultiplySignedFlags);
                break;
            case 15:
                SetByteRegister(4, _state.C);
                break;
            case 16:
                SetByteRegister(AX, _state.A);
                Continue(V30Routine.MultiplySignedFlags);
                break;
        }
    }

    // The high half of the product, C, matters unless it only repeats the sign of the low half, A. Adding A to itself
    // finds that out, and leaves the other flags.
    private void MultiplySignedFlags()
    {
        switch (_state.Step)
        {
            case 1:
                Add(_state.A, _state.A, hasCarry: false);
                _state.B = (ushort)((_state.C + (HasFlag(I8086Flags.Carry) ? 1 : 0)) & Mask);
                break;
            case 2:
                Continue(V30Routine.MultiplyFlags);
                break;
        }
    }

    private void Divide()
    {
        switch (_state.Step)
        {
            case 0:
                _state.C = GetOperand();
                break;
            case 1:
                if (!_state.IsWord) { Jump(4); }
                break;
            case 3:
                Subtract(_state.Registers[DX], _state.C, hasBorrow: false);
                Jump(7);
                break;
            case 6:
                Subtract(GetByteRegister(4), _state.C, hasBorrow: false);
                break;
            case 7:
                if (!HasFlag(I8086Flags.Carry)) { Jump(13); }
                break;
            case 8:
                uint dividend = _state.IsWord
                    ? ((uint)_state.Registers[DX] << 16) | _state.Registers[AX]
                    : _state.Registers[AX];

                (uint quotient, uint remainder) = Math.DivRem(dividend, _state.C);
                _state.A = (ushort)quotient;
                _state.B = (ushort)remainder;
                Repeat(Bits);
                break;
            case 10:
                SetRegister(AX, _state.A);
                if (!_state.IsWord) { Jump(14); }
                break;
            case 11:
                _state.Registers[DX] = _state.B;
                End();
                break;
            case 13:
                BeginInterruptRoutine(DivideType);
                break;
            case 14:
                SetByteRegister(4, _state.B);
                End();
                break;
        }
    }

    private void DivideSigned()
    {
        switch (_state.Step)
        {
            case 0:
                _state.C = GetOperand();
                break;
            case 3:
                if (!_state.IsWord) { Jump(5); }
                break;
            case 4:
                Jump(6);
                break;
            case 7:
                Continue(V30Routine.DivideMagnitudes);
                break;
        }
    }

    private int SignedDividend =>
        _state.IsWord ? (_state.Registers[DX] << 16) | _state.Registers[AX] : (short)_state.Registers[AX];

    private uint DivisorMagnitude => (uint)Math.Abs(SignExtend(_state.C));

    // Divides the magnitudes. Both ways to find that the quotient doesn't fit raise the interrupt, and both take -128, or
    // -32768, as one that doesn't.
    private void DivideMagnitudes()
    {
        int dividend = SignedDividend;
        uint magnitude = (uint)Math.Abs((long)dividend) & (_state.IsWord ? uint.MaxValue : 0xFFFF);
        switch (_state.Step)
        {
            case 1:
                if (dividend >= 0) { Jump(6); }
                break;
            case 3:
                if ((magnitude & Mask) == 0) { Jump(5); }
                break;
            case 7:
                Subtract((ushort)(magnitude >> Bits), (ushort)DivisorMagnitude, hasBorrow: false);
                Continue(V30Routine.DivideAndSign);
                break;
        }
    }

    private void DivideAndSign()
    {
        switch (_state.Step)
        {
            case 0:
                if (HasFlag(I8086Flags.Carry)) { Jump(2); }
                break;
            case 1:
                BeginInterruptRoutine(DivideType);
                break;
            case 2:
                int dividend = SignedDividend;
                (long quotient, long remainder) = Math.DivRem(Math.Abs((long)dividend), DivisorMagnitude);
                _state.A = (ushort)quotient;
                _state.B = (ushort)(dividend < 0 ? -remainder : remainder);
                _state.Count = (ushort)(((dividend < 0) ^ (SignExtend(_state.C) < 0)) ? 1 : 0);
                Repeat(Bits);
                break;
            case 5:
                Logic(_state.A);
                break;
            case 6:
                if (HasFlag(I8086Flags.Sign)) { Jump(1); }
                break;
            case 7:
                if (_state.Count == 0) { Jump(9); }
                break;
            case 8:
                _state.A = (ushort)-_state.A;
                break;
            case 10:
                if (SignedDividend >= 0) { Jump(12); }
                break;
            case 12:
                SetRegister(AX, _state.A);
                if (!_state.IsWord) { Jump(15); }
                break;
            case 13:
                _state.Registers[DX] = _state.B;
                End();
                break;
            case 15:
                SetByteRegister(4, _state.B);
                End();
                break;
        }
    }

    // AAM. Dividing by zero gives a quotient of all ones and leaves the remainder as it was, and raises no interrupt.
    private void AsciiAdjustMultiply()
    {
        switch (_state.Step)
        {
            case 0:
                if (TryTakeByte(out byte divisor)) { _state.C = divisor; }
                break;
            case 3:
                byte value = GetByteRegister(AX);
                (int quotient, int remainder) = _state.C == 0 ? (0xFF, value) : Math.DivRem(value, _state.C);
                _state.A = (ushort)quotient;
                _state.B = (ushort)remainder;
                Repeat(8);
                break;
            case 5:
                SetByteRegister(4, _state.A);
                End();
                break;
            case 6:
                SetByteRegister(AX, Logic(_state.B));
                break;
        }
    }

    // AAD. It takes its immediate byte and multiplies by ten whatever that says.
    private void AsciiAdjustDivide()
    {
        switch (_state.Step)
        {
            case 0:
                _ = TryTakeByte(out _);
                break;
            case 6:
                _state.B = (byte)(GetByteRegister(4) * 10);
                SetByteRegister(4, 0);
                End();
                break;
            case 7:
                SetByteRegister(AX, Add(_state.B, GetByteRegister(AX), hasCarry: false));
                break;
        }
    }
}
