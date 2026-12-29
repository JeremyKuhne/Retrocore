// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.V30;

public sealed partial class V30Processor<TBus>
{
    // Each routine below runs one case a clock, in order unless it jumps. The case that calls End is the last but one. A
    // case that isn't there only takes its clock.

    // op r/m, r
    private void Arithmetic()
    {
        switch (_state.Step)
        {
            case 0:
                _state.B = GetOperand();
                _state.A = GetRegister(RegisterField);
                break;
            case 1:
                StoreResult(_state.B, _state.A);
                break;
        }
    }

    // Does the operation and stores its result in the r/m operand, as a routine's last step but one.
    private void StoreResult(ushort left, ushort right)
    {
        if (!TryRequest()) { return; }
        ushort result = Operate(_state.Operation, left, right);
        if (_state.Operation != V30Operation.Compare)
        {
            SetOperandValue(result);
            WriteBack();
        }

        End();
    }

    // op r, r/m
    private void ArithmeticToRegister()
    {
        switch (_state.Step)
        {
            case 0:
                _state.B = GetRegister(RegisterField);
                _state.A = GetOperand();
                break;
            case 1:
                ushort result = Operate(_state.Operation, _state.B, _state.A);
                if (_state.Operation != V30Operation.Compare) { SetRegister(RegisterField, result); }
                End();
                break;
        }
    }

    // op AL, imm8; op AX, imm16
    private void ArithmeticAccumulator()
    {
        switch (_state.Step)
        {
            case 0:
                if (TryTakeLowA() && !_state.IsWord) { Jump(2); }
                break;
            case 1:
                _ = TryTakeHighA();
                break;
            case 2:
                End();
                break;
            case 3:
                ushort result = Operate(_state.Operation, GetRegister(AX), _state.A);
                if (_state.Operation != V30Operation.Compare) { SetRegister(AX, result); }
                break;
        }
    }

    // op r/m, imm
    private void ArithmeticImmediate()
    {
        switch (_state.Step)
        {
            case 0:
                // 83 takes a byte and extends its sign.
                if (TryTakeLowB() && (!_state.IsWord || _state.Opcode == 0x83)) { Jump(2); }
                break;
            case 1:
                TakeHighB();
                break;
            case 3:
                _state.A = GetOperand();
                break;
            case 4:
                StoreResult(_state.A, _state.B);
                break;
        }
    }

    private void Test()
    {
        switch (_state.Step)
        {
            case 0:
                _state.A = GetOperand();
                End();
                break;
            case 1:
                Logic(_state.A & GetRegister(RegisterField));
                break;
        }
    }

    // TEST AL, imm8; TEST AX, imm16; TEST r/m, imm
    private void TestImmediate()
    {
        switch (_state.Step)
        {
            case 0:
                if (TryTakeLowB() && !_state.IsWord) { Jump(2); }
                break;
            case 1:
                TakeHighB();
                break;
            case 2:
                _state.A = _state.Routine == V30Routine.TestAccumulator ? GetRegister(AX) : GetOperand();
                End();
                break;
            case 3:
                Logic(_state.A & _state.B);
                break;
        }
    }

    private void DecimalAdjust()
    {
        switch (_state.Step)
        {
            case 1:
                End();
                break;
            case 2:
                SetByteRegister(AX, AdjustDecimal(GetByteRegister(AX), _state.Opcode == 0x27));
                break;
        }
    }

    // AAA and AAS. SF, ZF and PF, which NEC calls undefined, are those of the sum before its high digit goes.
    private void AsciiAdjust()
    {
        bool isAddition = _state.Opcode == 0x37;
        switch (_state.Step)
        {
            case 2:
                byte value = GetByteRegister(AX);
                bool adjusts = HasFlag(I8086Flags.Auxiliary) || (value & 0xF) > 9;
                ushort correction = adjusts ? (ushort)6 : (ushort)0;
                int result = isAddition
                    ? Add(value, correction, hasCarry: false)
                    : Subtract(value, correction, hasBorrow: false);

                const I8086Flags Carries = I8086Flags.Carry | I8086Flags.Auxiliary;
                SetFlags(adjusts ? Carries : I8086Flags.None, Carries);
                SetByteRegister(AX, result & 0xF);
                break;
            case 3:
                if (!HasFlag(I8086Flags.Carry)) { Jump(5); }
                break;
            case 4:
                const int AH = 4;
                SetByteRegister(AH, GetByteRegister(AH) + (isAddition ? 1 : -1));
                break;
            case 5:
                End();
                break;
        }
    }

    // INC and DEC of a word register.
    private void CountRegister()
    {
        if (_state.Step == 0)
        {
            End();
            return;
        }

        ref ushort register = ref _state.Registers[_state.Opcode & 7];
        register = Count(register, isUp: (_state.Opcode & 8) == 0);
    }

    // INC and DEC of an operand.
    private void Count()
    {
        switch (_state.Step)
        {
            case 0:
                _state.B = GetOperand();
                break;
            case 1:
                if (!TryRequest()) { return; }
                SetOperandValue(Count(_state.B, isUp: (RegisterField & 1) == 0));
                WriteBack();
                End();
                break;
        }
    }

    private void Not()
    {
        switch (_state.Step)
        {
            case 0:
                _state.B = GetOperand();
                break;
            case 1:
                if (!TryRequest()) { return; }
                SetOperandValue((ushort)(~_state.B & Mask));
                WriteBack();
                End();
                break;
        }
    }

    private void Negate()
    {
        switch (_state.Step)
        {
            case 0:
                _state.B = GetOperand();
                break;
            case 1:
                if (!TryRequest()) { return; }
                SetOperandValue(Subtract(0, _state.B, hasBorrow: false));
                WriteBack();
                End();
                break;
        }
    }

    // MOV r/m, r
    private void Store()
    {
        if (_state.Step != 1 || !TryRequest()) { return; }
        SetOperandValue(GetRegister(RegisterField));
        WriteBack();
        End();
    }

    // MOV r, r/m
    private void Load()
    {
        if (_state.Step != 1) { return; }
        SetRegister(RegisterField, GetOperand());
        End();
    }

    // MOV r/m, sreg
    private void StoreSegment()
    {
        if (_state.Step != 0 || !TryRequest()) { return; }
        SetOperandValue(_state.Segments[RegisterField & 3]);
        WriteBack();
        End();
    }

    // MOV sreg, r/m
    private void LoadSegment()
    {
        if (_state.Step != 0) { return; }
        SetSegment(RegisterField & 3, GetOperand());
        End();
    }

    private void LoadAddress()
    {
        if (_state.Step == 0)
        {
            End();
        }
        else
        {
            // The form with a register operand is undefined.
            _state.Registers[RegisterField] = _state.EffectiveAddress;
        }
    }

    // MOV r, imm
    private void LoadImmediate()
    {
        switch (_state.Step)
        {
            case 0:
                if (TryTakeLowB() && !_state.IsWord) { Jump(2); }
                break;
            case 1:
                TakeHighB();
                break;
            case 2:
                SetRegister(_state.Opcode & 7, _state.B);
                End();
                break;
        }
    }

    // MOV r/m, imm
    private void StoreImmediate()
    {
        switch (_state.Step)
        {
            case 0:
                if (TryTakeLowB() && !_state.IsWord) { Jump(2); }
                break;
            case 1:
                TakeHighB();
                break;
            case 2:
                if (!TryRequest()) { return; }
                SetOperandValue(_state.B);
                WriteBack();
                End();
                break;
        }
    }

    // MOV AL or AX, [offset]
    private void LoadDirect()
    {
        switch (_state.Step)
        {
            case 0:
                _ = TryTakeLowB();
                break;
            case 1:
                TakeHighB();
                break;
            case 2:
                if (!TryRequest()) { return; }
                SetOffset(_state.B);
                RequestMemory(isWrite: false);
                break;
            case 3:
                TakeIntoAccumulator();
                break;
        }
    }

    // Waits for a read and puts it in AL or AX as a routine's last step but one.
    private void TakeIntoAccumulator()
    {
        if (!TryTakeOperand(out ushort value)) { return; }
        SetRegister(AX, value);
        End();
    }

    // MOV [offset], AL or AX
    private void StoreDirect()
    {
        switch (_state.Step)
        {
            case 0:
                _ = TryTakeLowB();
                break;
            case 1:
                TakeHighB();
                break;
            case 2:
                if (!TryRequest()) { return; }
                SetOffset(_state.B);
                RequestMemory(isWrite: true);
                End();
                break;
            case 3:
                SetOperand(GetRegister(AX));
                break;
        }
    }

    // XCHG r/m, r
    private void Exchange()
    {
        switch (_state.Step)
        {
            case 0:
                _state.A = GetOperand();
                _state.B = GetRegister(RegisterField);
                break;
            case 1:
                if (!TryRequest()) { return; }
                SetRegister(RegisterField, _state.A);
                WriteBack();
                End();
                break;
            case 2:
                SetOperandValue(_state.B);
                break;
        }
    }

    // XCHG AX, r, and with AX itself NOP
    private void ExchangeAccumulator()
    {
        ref ushort register = ref _state.Registers[_state.Opcode & 7];
        switch (_state.Step)
        {
            case 0:
                _state.B = register;
                break;
            case 1:
                register = _state.Registers[AX];
                End();
                break;
            case 2:
                _state.Registers[AX] = _state.B;
                break;
        }
    }

    // CBW
    private void ExtendByte()
    {
        if (_state.Step == 0)
        {
            End();
        }
        else
        {
            _state.Registers[AX] = (ushort)(sbyte)_state.Registers[AX];
        }
    }

    // CWD
    private void ExtendWord()
    {
        switch (_state.Step)
        {
            case 0:
                _state.Registers[DX] = 0;
                break;
            case 1:
                if ((_state.Registers[AX] & 0x8000) == 0) { Jump(3); }
                break;
            case 2:
                _state.Registers[DX] = 0xFFFF;
                break;
            case 3:
                End();
                break;
        }
    }

    // LES and LDS
    private void LoadPointer()
    {
        switch (_state.Step)
        {
            case 0:
                if (TryTakeOperand(out ushort offset)) { _state.Registers[RegisterField] = offset; }
                break;
            case 1:
                if (!TryRequest()) { return; }
                SetOffset(_state.EffectiveAddress + 2);
                RequestMemory(isWrite: false);
                break;
            case 2:
                if (!TryTakeOperand(out ushort segment)) { return; }
                SetSegment(_state.Opcode == 0xC4 ? ES : DS, segment);
                End();
                break;
        }
    }

    // XLAT
    private void Translate()
    {
        switch (_state.Step)
        {
            case 1:
                if (!TryRequest()) { return; }
                SetOffset(_state.Registers[BX] + GetByteRegister(AX));
                RequestMemory(isWrite: false);
                break;
            case 2:
                TakeIntoAccumulator();
                break;
        }
    }

    // IN AL or AX, imm8
    private void Input()
    {
        switch (_state.Step)
        {
            case 0:
                if (TryTakeByte(out byte port)) { _state.A = port; }
                break;
            case 1:
                if (!TryRequest()) { return; }
                SetOffset(_state.A);
                RequestPort(isWrite: false);
                break;
            case 2:
                TakeIntoAccumulator();
                break;
        }
    }

    // OUT imm8, AL or AX
    private void Output()
    {
        switch (_state.Step)
        {
            case 0:
                if (TryTakeByte(out byte port)) { _state.A = port; }
                break;
            case 1:
                if (!TryRequest()) { return; }
                SetOperand(GetRegister(AX));
                SetOffset(_state.A);
                RequestPort(isWrite: true);
                End();
                break;
        }
    }

    // IN AL or AX, DX
    private void InputVariable()
    {
        switch (_state.Step)
        {
            case 0:
                if (!TryRequest()) { return; }
                SetOffset(_state.Registers[DX]);
                RequestPort(isWrite: false);
                break;
            case 1:
                TakeIntoAccumulator();
                break;
        }
    }

    // OUT DX, AL or AX
    private void OutputVariable()
    {
        switch (_state.Step)
        {
            case 0:
                if (!TryRequest()) { return; }
                SetOffset(_state.Registers[DX]);
                RequestPort(isWrite: true);
                End();
                break;
            case 1:
                SetOperand(GetRegister(AX));
                break;
        }
    }

    // LAHF
    private void LoadFlags()
    {
        if (_state.Step != 0) { return; }
        SetByteRegister(4, FlagsWord);
        End();
    }

    // SAHF
    private void StoreFlags()
    {
        switch (_state.Step)
        {
            case 1:
                End();
                break;
            case 2:
                LoadFlags((ushort)((FlagsWord & 0xFF00) | GetByteRegister(4)));
                break;
        }
    }

    private void ShiftOnce()
    {
        switch (_state.Step)
        {
            case 1:
                _state.B = GetOperand();
                break;
            case 2:
                _state.B = Shift(ShiftOperation, _state.B, count: 1);
                Repeat(1);
                break;
            case 3:
                if (!TryRequest()) { return; }
                SetOperandValue(_state.B);
                WriteBack();
                End();
                break;
        }
    }

    private V30Operation ShiftOperation => (V30Operation)((int)V30Operation.RotateLeft + RegisterField);

    // Shifts by CL and by an immediate byte. A count of zero stores nothing.
    private void ShiftByCount()
    {
        switch (_state.Step)
        {
            case 0:
                if (_state.Routine == V30Routine.ShiftByCount)
                {
                    _state.Count = GetByteRegister(CX);
                }
                else if (TryTakeByte(out byte count))
                {
                    _state.Count = count;
                }

                break;
            case 1:
                _state.B = GetOperand();
                break;
            case 3:
                Continue(V30Routine.ShiftAndStore);
                break;
        }
    }

    private void ShiftAndStore()
    {
        switch (_state.Step)
        {
            case 0:
                if (_state.Count == 0) { Jump(3); }
                break;
            case 1:
                _state.B = Shift(ShiftOperation, _state.B, _state.Count);
                Repeat(_state.Count);
                break;
            case 2:
                if (!TryRequest()) { return; }
                SetOperandValue(_state.B);
                WriteBack();
                break;
            case 3:
                End();
                break;
        }
    }
}
