// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.V30;

public sealed partial class V30Processor<TBus>
{
    // PUSH of a word register. SP itself is pushed as it is afterwards.
    private void PushRegister()
    {
        switch (_state.Step)
        {
            case 1:
                if (!TryRequest()) { return; }
                PushSlot();
                End();
                break;
            case 2:
                SetOperand(_state.Registers[_state.Opcode & 7]);
                break;
        }
    }

    // Moves SP down and asks for the write there.
    private void PushSlot()
    {
        _state.Registers[SP] -= 2;
        SetOffset(_state.Registers[SP]);
        RequestStack(isWrite: true);
    }

    private void PushOperand()
    {
        switch (_state.Step)
        {
            case 1:
                _state.Registers[SP] -= 2;
                break;
            case 2:
                if (!TryRequest()) { return; }
                SetOperand(GetOperand());
                SetOffset(_state.Registers[SP]);
                RequestStack(isWrite: true);
                End();
                break;
        }
    }

    private void PushSegment()
    {
        switch (_state.Step)
        {
            case 1:
                if (!TryRequest()) { return; }
                SetOperand(_state.Segments[(_state.Opcode >> 3) & 3]);
                SetOffset(_state.Registers[SP] - 2);
                RequestStack(isWrite: true);
                break;
            case 2:
                _state.Registers[SP] -= 2;
                End();
                break;
        }
    }

    // PUSH imm16
    private void PushWord()
    {
        switch (_state.Step)
        {
            case 0:
                _ = TryTakeLowA();
                break;
            case 1:
                _ = TryTakeHighA();
                break;
            case 2:
                if (!TryRequest()) { return; }
                SetOperand(_state.A);
                SetOffset(_state.Registers[SP] - 2);
                RequestStack(isWrite: true);
                break;
            case 3:
                _state.Registers[SP] -= 2;
                End();
                break;
        }
    }

    // PUSH imm8
    private void PushByte()
    {
        switch (_state.Step)
        {
            case 0:
                _ = TryTakeLowA();
                break;
            case 1:
                if (TryRequest()) { PushSlot(); }
                break;
            case 2:
                End();
                break;
            case 3:
                SetOperand(_state.A);
                break;
        }
    }

    private void PushFlags()
    {
        switch (_state.Step)
        {
            case 1:
                if (!TryRequest()) { return; }
                SetOperand(FlagsWord);
                SetOffset(_state.Registers[SP] - 2);
                RequestStack(isWrite: true);
                End();
                break;
            case 2:
                _state.Registers[SP] -= 2;
                break;
        }
    }

    private void ReadStack()
    {
        if (!TryRequest()) { return; }
        SetOffset(_state.Registers[SP]);
        RequestStack(isWrite: false);
    }

    private void PopRegister()
    {
        switch (_state.Step)
        {
            case 0:
                ReadStack();
                break;
            case 2:
                _state.Registers[SP] += 2;
                break;
            case 3:
                if (!TryTakeOperand(out ushort value)) { return; }
                _state.Registers[_state.Opcode & 7] = value;
                End();
                break;
        }
    }

    private void PopSegment()
    {
        switch (_state.Step)
        {
            case 0:
                ReadStack();
                break;
            case 2:
                _state.Registers[SP] += 2;
                break;
            case 3:
                if (!TryTakeOperand(out ushort value)) { return; }
                SetSegment((_state.Opcode >> 3) & 3, value);
                End();
                break;
        }
    }

    // POP r/m. The write waits behind the read and passes on what it brings. The form with a register operand is
    // undefined, and reads the word but stores it nowhere.
    private void PopOperand()
    {
        switch (_state.Step)
        {
            case 1:
                ReadStack();
                break;
            case 2:
                if (_state.ReadCount != 0)
                {
                    LatchRead();
                }
                else
                {
                    _state.LatchRead = _state.HasRequest;
                }

                _state.Registers[SP] += 2;
                break;
            case 3:
                if (!TryRequest()) { return; }
                WriteBack();
                End();
                break;
        }
    }

    private void PopFlags()
    {
        switch (_state.Step)
        {
            case 0:
                ReadStack();
                break;
            case 2:
                if (!TryTakeOperand(out ushort value)) { return; }
                LoadFlags(value);
                End();
                break;
            case 3:
                _state.Registers[SP] += 2;
                break;
        }
    }

    // PUSHA: a register is given in one step and its write asked for in the next.
    private void PushAll()
    {
        if (_state.Step != 0) { PushAll(_state.Step); }
        if (_state.Step == 3 && !_state.Stalled) { Continue(V30Routine.PushAllRest); }
    }

    private void PushAllRest() => PushAll(_state.Step + 4);

    private void PushAll(int step)
    {
        const int LastWrite = 16;
        if (step > LastWrite) { return; }
        if ((step & 1) != 0)
        {
            if (!TrySynchronize()) { return; }
            SetOperand(_state.Registers[step >> 1]);
            if (step == 1) { SetOffset(_state.Registers[SP] - 2); }
            return;
        }

        if (!TryRequest()) { return; }
        if (step != 2) { SetOffset(_state.Registers[SP] - step); }
        RequestStack(isWrite: true);
        if (step != LastWrite) { return; }
        _state.Registers[SP] -= LastWrite;
        End();
    }

    // POPA. The word that PUSHA wrote for SP is not read.
    private void PopAll()
    {
        switch (_state.Step)
        {
            case 0:
                ReadStack();
                break;
            case 2:
                ReadPopped(2);
                break;
            case 3:
                if (!TryPopTo(DI)) { return; }
                _state.Delay = _state.AfterWriteWait ? (ushort)0 : (ushort)1;
                break;
            case 4:
                ReadPopped(4);
                break;
            case 6:
                _ = TryPopTo(SI);
                break;
            case 7:
                ReadPopped(8);
                break;
            case 8:
                _ = TryPopTo(BP);
                break;
            case 9:
                ReadPopped(10);
                break;
            case 10:
                _ = TryPopTo(BX);
                break;
            case 11:
                ReadPopped(12);
                break;
            case 12:
                _ = TryPopTo(DX);
                break;
            case 13:
                ReadPopped(14);
                break;
            case 14:
                _ = TryPopTo(CX);
                break;
            case 15:
                _state.Registers[SP] += 16;
                break;
            case 16:
                if (TryPopTo(AX)) { End(); }
                break;
        }
    }

    private void ReadPopped(int offset)
    {
        if (!TryRequest()) { return; }
        SetOffset(_state.Registers[SP] + offset);
        RequestStack(isWrite: false);
    }

    private bool TryPopTo(int register)
    {
        if (!TryTakeOperand(out ushort value)) { return false; }
        _state.Registers[register] = value;
        return true;
    }

    private void Enter()
    {
        switch (_state.Step)
        {
            case 0:
                _ = TryTakeLowA();
                break;
            case 1:
                if (TryTakeHighA()) { SetOffset(_state.Registers[SP] - 2); }
                break;
            case 2:
                if (TryRequest()) { RequestStack(isWrite: true); }
                break;
            case 3:
                if (!TrySynchronize()) { return; }
                SetOperand(_state.Registers[BP]);
                Continue(V30Routine.EnterFrame);
                break;
        }
    }

    // Copies the frame pointers of the outer levels, one for each level after the first, and then makes the frame. The
    // whole byte counts as the level, where the 80286 uses five bits of it.
    private void EnterFrame()
    {
        switch (_state.Step)
        {
            case 0:
                if (!TryTakeByte(out byte level)) { return; }
                _state.Registers[SP] -= 2;
                _state.Count = level;
                break;
            case 3:
                _state.C = _state.Registers[SP];
                if (_state.Count == 0) { Jump(14); }
                break;
            case 5:
                if (--_state.Count == 0) { Jump(11); }
                break;
            case 7:
                if (!TryRequest()) { return; }
                _state.Registers[BP] -= 2;
                SetOffset(_state.Registers[BP]);
                RequestStack(isWrite: false);
                break;
            case 9:
                if (TryRequest()) { PushSlot(); }
                break;
            case 10:
                if (--_state.Count != 0) { Jump(6); }
                break;
            case 12:
                if (TryRequest()) { PushSlot(); }
                break;
            case 13:
                if (TrySynchronize()) { SetOperand(_state.C); }
                break;
            case 14:
                _state.Registers[BP] = _state.C;
                End();
                break;
            case 15:
                _state.Registers[SP] -= _state.A;
                break;
        }
    }

    private void Leave()
    {
        switch (_state.Step)
        {
            case 0:
                if (!TryRequest()) { return; }
                SetOffset(_state.Registers[BP]);
                RequestStack(isWrite: false);
                break;
            case 2:
                _state.Registers[SP] = (ushort)(_state.Registers[BP] + 2);
                break;
            case 3:
                if (TryPopTo(BP)) { End(); }
                break;
        }
    }
}
