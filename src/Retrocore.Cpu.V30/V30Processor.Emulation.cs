// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.V30;

public sealed partial class V30Processor<TBus>
{
    // The 8080's instructions. A is AL, B to L are CH, CL, DH, DL, BH and BL, the stack pointer is BP, and all memory is
    // in the data segment.

    private const int MemoryOperand = 6;

    private int EmulationSource => _state.Opcode & 7;

    private int EmulationDestination => (_state.Opcode >> 3) & 7;

    // BRKEM: an interrupt whose routine is 8080 code.
    private void EnterEmulation()
    {
        if (!TryTakeByte(out byte type)) { return; }
        _state.B = type;
        Continue(V30Routine.EmulationInterrupt);
    }

    private void EnterEmulationMode()
    {
        _state.ModeWritable = true;
        _state.Flags &= ~V30Flags.Native;
    }

    // RETEM
    private void LeaveEmulation()
    {
        switch (_state.Step)
        {
            case 0:
                _ = TryBeginReturn();
                break;
            case 1:
                _state.ModeWritable = false;
                _state.Flags |= V30Flags.Native;
                break;
            case 2:
                Continue(V30Routine.EndReturnFromInterrupt);
                break;
        }
    }

    // Reads the byte at HL first when the instruction uses it before it can write it.
    private void BeginEmulationRoutine()
    {
        _state.OperandSegment = I8086Segment.Data;
        int opcode = _state.Opcode;
        bool reads = opcode < 0x40
            ? _state.Routine == V30Routine.EmulationCount && EmulationDestination == MemoryOperand
            : opcode < 0xC0 && EmulationSource == MemoryOperand;

        if (!reads) { return; }
        SetOffset(_state.Registers[BX]);
        RequestMemory(isWrite: false);
        _state.Phase = V30Phase.OperandRead;
    }

    // The chip numbers its byte registers AL, CL, DL, BL, AH, CH, DH, BH.
    private static int EmulationRegister(int index) =>
        index switch
        {
            0 => 5,
            1 => 1,
            2 => 6,
            3 => 2,
            4 => 7,
            5 => 3,
            _ => 0
        };

    private byte GetEmulationOperand(int index) =>
        index == MemoryOperand ? (byte)TakeOperand() : GetByteRegister(EmulationRegister(index));

    // Stores a byte as a routine's last step but one. HL's offset has been given a step before.
    private void StoreEmulationOperand(int index, byte value)
    {
        if (!TryRequest()) { return; }
        if (index == MemoryOperand)
        {
            SetOperand(value);
            RequestMemory(isWrite: true);
        }
        else
        {
            SetByteRegister(EmulationRegister(index), value);
        }

        End();
    }

    // BC, DE, HL and SP
    private ref ushort EmulationPair => ref _state.Registers[((_state.Opcode >> 4) & 3) switch
    {
        0 => CX,
        1 => DX,
        2 => BX,
        _ => BP
    }];

    private bool IsEmulationConditionTrue
    {
        get
        {
            I8086Flags flag = (EmulationDestination >> 1) switch
            {
                0 => I8086Flags.Zero,
                1 => I8086Flags.Carry,
                2 => I8086Flags.Parity,
                _ => I8086Flags.Sign
            };

            return HasFlag(flag) == ((EmulationDestination & 1) != 0);
        }
    }

    // MOV and MVI
    private void EmulationMove()
    {
        switch (_state.Step)
        {
            case 0:
                if (_state.Routine == V30Routine.EmulationMove)
                {
                    _state.A = GetEmulationOperand(EmulationSource);
                }
                else
                {
                    _ = TryTakeLowA();
                }

                break;
            case 1:
                SetOffset(_state.Registers[BX]);
                break;
            case 2:
                StoreEmulationOperand(EmulationDestination, (byte)_state.A);
                break;
        }
    }

    private void TakeEmulationAddress(int step)
    {
        if (step == 0)
        {
            _ = TryTakeLowA();
        }
        else if (step == 1)
        {
            _ = TryTakeHighA();
        }
    }

    // LXI
    private void EmulationLoadPair()
    {
        TakeEmulationAddress(_state.Step);
        if (_state.Step != 2) { return; }
        EmulationPair = _state.A;
        End();
    }

    // LDA and LHLD
    private void EmulationLoadDirect()
    {
        TakeEmulationAddress(_state.Step);
        switch (_state.Step)
        {
            case 2:
                if (!TryRequest()) { return; }
                SetOffset(_state.A);
                RequestMemory(isWrite: false);
                break;
            case 3:
                if (!TryTakeOperand(out ushort value)) { return; }
                SetRegister(_state.IsWord ? BX : AX, value);
                End();
                break;
        }
    }

    // STA and SHLD
    private void EmulationStoreDirect()
    {
        TakeEmulationAddress(_state.Step);
        if (_state.Step != 2 || !TryRequest()) { return; }
        SetOperand(GetRegister(_state.IsWord ? BX : AX));
        SetOffset(_state.A);
        RequestMemory(isWrite: true);
        End();
    }

    // LDAX
    private void EmulationLoadIndirect()
    {
        switch (_state.Step)
        {
            case 0:
                if (!TryRequest()) { return; }
                SetOffset(EmulationPair);
                RequestMemory(isWrite: false);
                break;
            case 1:
                TakeIntoAccumulator();
                break;
        }
    }

    // STAX
    private void EmulationStoreIndirect()
    {
        switch (_state.Step)
        {
            case 0:
                SetOffset(EmulationPair);
                break;
            case 1:
                if (!TryRequest()) { return; }
                SetOperand(GetByteRegister(AX));
                RequestMemory(isWrite: true);
                End();
                break;
        }
    }

    // XTHL
    private void EmulationExchangeStack()
    {
        switch (_state.Step)
        {
            case 0:
                _state.A = _state.Registers[BX];
                ReadEmulationStack();
                break;
            case 1:
                _ = TryPopTo(BX);
                break;
            case 2:
                if (!TryRequest()) { return; }
                SetOperand(_state.A);
                SetOffset(_state.Registers[BP]);
                RequestMemory(isWrite: true);
                End();
                break;
        }
    }

    // XCHG
    private void EmulationExchange()
    {
        switch (_state.Step)
        {
            case 0:
                _state.A = _state.Registers[BX];
                break;
            case 1:
                _state.Registers[BX] = _state.Registers[DX];
                End();
                break;
            case 2:
                _state.Registers[DX] = _state.A;
                break;
        }
    }

    // PCHL
    private void EmulationJumpIndirect()
    {
        if (_state.Step == 0) { JumpTo(_state.Registers[BX]); }
    }

    // SPHL
    private void EmulationSetStack()
    {
        if (_state.Step != 0) { return; }
        _state.Registers[BP] = _state.Registers[BX];
        End();
    }

    // INR and DCR
    private void EmulationCount()
    {
        switch (_state.Step)
        {
            case 0:
                _state.B = GetEmulationOperand(EmulationDestination);
                break;
            case 1:
                SetOffset(_state.Registers[BX]);
                break;
            case 2:
                if (!TryRequest()) { return; }
                StoreEmulationOperand(EmulationDestination, (byte)Count(_state.B, isUp: (_state.Opcode & 1) == 0));
                break;
        }
    }

    // INX and DCX
    private void EmulationCountPair()
    {
        if (_state.Step == 0)
        {
            End();
        }
        else if ((_state.Opcode & 8) == 0)
        {
            EmulationPair++;
        }
        else
        {
            EmulationPair--;
        }
    }

    // The 8080 numbers its operations its own way.
    private V30Operation EmulationOperation =>
        EmulationDestination switch
        {
            0 => V30Operation.Add,
            1 => V30Operation.AddWithCarry,
            2 => V30Operation.Subtract,
            3 => V30Operation.SubtractWithBorrow,
            4 => V30Operation.And,
            5 => V30Operation.Xor,
            6 => V30Operation.Or,
            _ => V30Operation.Compare
        };

    private void OperateOnAccumulator(ushort operand)
    {
        byte result = (byte)Operate(EmulationOperation, GetByteRegister(AX), operand);
        if (EmulationOperation != V30Operation.Compare) { SetByteRegister(AX, result); }
    }

    private void EmulationArithmetic()
    {
        switch (_state.Step)
        {
            case 0:
                _state.A = GetEmulationOperand(EmulationSource);
                break;
            case 1:
                End();
                break;
            case 2:
                OperateOnAccumulator(_state.A);
                break;
        }
    }

    private void EmulationArithmeticImmediate()
    {
        switch (_state.Step)
        {
            case 0:
                _ = TryTakeLowA();
                break;
            case 1:
                OperateOnAccumulator((byte)_state.A);
                End();
                break;
        }
    }

    // DAD, which changes only CF
    private void EmulationAddPair()
    {
        if (_state.Step != 1) { return; }
        _state.Registers[BX] = Add(_state.Registers[BX], EmulationPair, hasCarry: false, I8086Flags.Carry);
        End();
    }

    private void EmulationDecimalAdjust()
    {
        switch (_state.Step)
        {
            case 1:
                End();
                break;
            case 2:
                SetByteRegister(AX, AdjustDecimal(GetByteRegister(AX), isAddition: true));
                break;
        }
    }

    // CMA
    private void EmulationComplement()
    {
        if (_state.Step == 0)
        {
            End();
        }
        else
        {
            SetByteRegister(AX, ~GetByteRegister(AX));
        }
    }

    // RLC, RRC, RAL and RAR
    private void EmulationRotate()
    {
        switch (_state.Step)
        {
            case 2:
                V30Operation operation = (V30Operation)((int)V30Operation.RotateLeft + EmulationDestination);
                SetByteRegister(AX, Shift(operation, GetByteRegister(AX), count: 1));
                Repeat(1);
                break;
            case 3:
                End();
                break;
        }
    }

    // JMP
    private void EmulationJump()
    {
        TakeEmulationAddress(_state.Step);
        if (_state.Step == 3) { JumpTo(_state.A); }
    }

    private void EmulationJumpConditional()
    {
        TakeEmulationAddress(_state.Step);
        switch (_state.Step)
        {
            case 2:
                if (IsEmulationConditionTrue) { Jump(5); }
                break;
            case 3:
                End();
                break;
            case 5:
                JumpTo(_state.A);
                break;
        }
    }

    private void EmulationCall()
    {
        TakeEmulationAddress(_state.Step);
        CallEmulation(_state.Step - 2);
    }

    private void EmulationCallConditional()
    {
        TakeEmulationAddress(_state.Step);
        switch (_state.Step)
        {
            case 2:
                if (IsEmulationConditionTrue) { Jump(5); }
                break;
            case 3:
                End();
                break;
            default:
                CallEmulation(_state.Step - 5);
                break;
        }
    }

    // RST
    private void EmulationRestart()
    {
        if (_state.Step == 0) { _state.A = (ushort)(_state.Opcode & 0x38); }
        CallEmulation(_state.Step - 1);
    }

    // Pushes the address after the call and goes to the one in A.
    private void CallEmulation(int step)
    {
        switch (step)
        {
            case 0:
                _state.Registers[BP] -= 2;
                SetOffset(_state.Registers[BP]);
                Suspend();
                break;
            case 1:
                if (!TryRequest()) { return; }
                SetOperand(GetPointer());
                RequestMemory(isWrite: true);
                break;
            case 2:
                JumpTo(_state.A);
                break;
        }
    }

    private void ReadEmulationStack()
    {
        if (!TryRequest()) { return; }
        SetOffset(_state.Registers[BP]);
        RequestMemory(isWrite: false);
    }

    private void EmulationReturn() => ReturnFromEmulationCall(_state.Step);

    private void EmulationReturnConditional()
    {
        switch (_state.Step)
        {
            case 1:
                if (IsEmulationConditionTrue) { Jump(4); }
                break;
            case 2:
                End();
                break;
            default:
                ReturnFromEmulationCall(_state.Step - 4);
                break;
        }
    }

    private void ReturnFromEmulationCall(int step)
    {
        switch (step)
        {
            case 0:
                if (!TryRequest()) { return; }
                Suspend();
                ReadEmulationStack();
                break;
            case 2:
                _state.Registers[BP] += 2;
                break;
            case 3:
                JumpToOperand();
                break;
        }
    }

    // PUSH B, D and H
    private void EmulationPush()
    {
        switch (_state.Step)
        {
            case 1:
                _state.Registers[BP] -= 2;
                SetOffset(_state.Registers[BP]);
                break;
            case 2:
                if (!TryRequest()) { return; }
                SetOperand(EmulationPair);
                RequestMemory(isWrite: true);
                End();
                break;
        }
    }

    // PUSH PSW, with A in the high byte
    private void EmulationPushFlags()
    {
        switch (_state.Step)
        {
            case 1:
                SetOffset(_state.Registers[BP] - 2);
                break;
            case 2:
                if (!TryRequest()) { return; }
                SetOperand((ushort)((GetByteRegister(AX) << 8) | (byte)FlagsWord));
                RequestMemory(isWrite: true);
                End();
                break;
            case 3:
                _state.Registers[BP] -= 2;
                break;
        }
    }

    // POP B, D and H
    private void EmulationPop()
    {
        switch (_state.Step)
        {
            case 0:
                ReadEmulationStack();
                break;
            case 2:
                _state.Registers[BP] += 2;
                break;
            case 3:
                if (!TryTakeOperand(out ushort value)) { return; }
                EmulationPair = value;
                End();
                break;
        }
    }

    // POP PSW
    private void EmulationPopFlags()
    {
        switch (_state.Step)
        {
            case 0:
                ReadEmulationStack();
                break;
            case 1:
                if (TryTakeOperand(out ushort value)) { _state.A = value; }
                break;
            case 4:
                SetByteRegister(AX, _state.A >> 8);
                break;
            case 6:
                LoadFlags((ushort)((FlagsWord & 0xFF00) | (byte)_state.A));
                End();
                break;
            case 7:
                _state.Registers[BP] += 2;
                break;
        }
    }

    // OUT, whose accumulator byte the routine gives as a word with AH.
    private void EmulationOutput()
    {
        switch (_state.Step)
        {
            case 0:
                if (TryTakeByte(out byte port)) { _state.A = port; }
                break;
            case 1:
                if (!TryRequest()) { return; }
                SetOperand(_state.Registers[AX]);
                SetOffset(_state.A);
                RequestPort(isWrite: true);
                End();
                break;
        }
    }
}
