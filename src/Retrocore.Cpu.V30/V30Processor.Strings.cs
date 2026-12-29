// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.V30;

public sealed partial class V30Processor<TBus>
{
    // Asks for a string's byte or word at SI, or at DI in the extra segment.
    private void RequestString(int index, bool isWrite)
    {
        if (!TryRequest()) { return; }
        SetOffset(_state.Registers[index]);
        if (index == DI)
        {
            RequestExtra(isWrite);
        }
        else
        {
            RequestMemory(isWrite);
        }
    }

    private void RequestStringPort(bool isWrite)
    {
        if (!TryRequest()) { return; }
        SetOffset(_state.Registers[DX]);
        RequestPort(isWrite);
    }

    // The first steps of a repeated string instruction: with a count of zero it goes straight to its end.
    private void BeginRepeat(int end)
    {
        switch (_state.Step)
        {
            case 0:
                _state.Count = _state.Registers[CX];
                break;
            case 2:
                if (_state.Count == 0) { Jump(end); }
                break;
        }
    }

    // Counts one down, and repeats unless that was the last, an interrupt waits or a comparison is done.
    private void RepeatFrom(int step)
    {
        if (--_state.Count != 0 && !IsInterruptPending && IsRepeatTrue) { Jump(step); }
    }

    // What the repeat prefix wants of a comparison's flags. The other string instructions repeat for any prefix.
    private bool IsRepeatTrue =>
        (_state.Opcode & 0xF6) != 0xA6
            || (_state.Repeat is RepeatCarry or RepeatNotCarry
                ? HasFlag(I8086Flags.Carry) == (_state.Repeat == RepeatCarry)
                : HasFlag(I8086Flags.Zero) == (_state.Repeat == RepeatEqual));

    private void StoreCount()
    {
        _state.Registers[CX] = _state.Count;
        Continue(V30Routine.EndRepeat);
    }

    // An interrupt goes back as many bytes as there were kinds of prefixes, wherever they were. When one kind came more
    // than once that can be too few, and the instruction goes on afterwards without its first prefixes.
    private void EndRepeat()
    {
        switch (_state.Step)
        {
            case 1:
                _state.B = GetPointer();
                break;
            case 2:
                if (_state.Registers[CX] == 0) { Jump(4); }
                break;
            case 3:
                if (IsRepeatTrue && IsInterruptPending) { Jump(5); }
                break;
            case 4:
                End();
                break;
            case 7:
                int prefixes = 1 + (_state.Locked ? 1 : 0) + (_state.HasOverride ? 1 : 0);
                JumpToSum(_state.B - prefixes - 1);
                break;
        }
    }

    private void MoveString()
    {
        switch (_state.Step)
        {
            case 1:
                RequestString(SI, isWrite: false);
                break;
            case 2:
                Advance(SI);
                break;
            case 3:
                RequestString(DI, isWrite: true);
                if (!_state.Stalled) { End(); }
                break;
            case 4:
                Advance(DI);
                break;
        }
    }

    private void RepeatMoveString()
    {
        switch (_state.Step)
        {
            case < 3:
                BeginRepeat(end: 7);
                break;
            case 3:
                RequestString(SI, isWrite: false);
                break;
            case 5:
                RequestString(DI, isWrite: true);
                break;
            case 6:
                Advance(SI);
                Advance(DI);
                RepeatFrom(3);
                break;
            case 7:
                StoreCount();
                break;
        }
    }

    private void CompareString()
    {
        switch (_state.Step)
        {
            case 1:
                RequestString(SI, isWrite: false);
                break;
            case 2:
                Advance(SI);
                break;
            case 3:
                RequestString(DI, isWrite: false);
                break;
            case 4:
                if (TryTakeOperand(out ushort source)) { _state.B = source; }
                break;
            case 5:
                Advance(DI);
                break;
            case 6:
                if (!TryTakeOperand(out ushort destination)) { return; }
                _state.A = destination;
                End();
                break;
            case 7:
                Subtract(_state.B, _state.A, hasBorrow: false);
                break;
        }
    }

    // The repeated form reads DI's side first.
    private void RepeatCompareString()
    {
        switch (_state.Step)
        {
            case < 3:
                BeginRepeat(end: 11);
                break;
            case 3:
                RequestString(DI, isWrite: false);
                break;
            case 4:
                Advance(DI);
                break;
            case 5:
                RequestString(SI, isWrite: false);
                break;
            case 6:
                if (TryTakeOperand(out ushort destination)) { _state.A = destination; }
                break;
            case 7:
                Advance(SI);
                break;
            case 8:
                if (TryTakeOperand(out ushort source)) { _state.B = source; }
                break;
            case 9:
                Subtract(_state.B, _state.A, hasBorrow: false);
                break;
            case 10:
                RepeatFrom(3);
                break;
            case 11:
                StoreCount();
                break;
        }
    }

    private void ScanString()
    {
        switch (_state.Step)
        {
            case 1:
                RequestString(DI, isWrite: false);
                break;
            case 2:
                Advance(DI);
                break;
            case 4:
                if (TryTakeOperand(out ushort value)) { _state.A = value; }
                break;
            case 5:
                Subtract(GetRegister(AX), _state.A, hasBorrow: false);
                End();
                break;
        }
    }

    private void RepeatScanString()
    {
        switch (_state.Step)
        {
            case < 3:
                BeginRepeat(end: 11);
                break;
            case 3:
                RequestString(DI, isWrite: false);
                break;
            case 4:
                Advance(DI);
                break;
            case 6:
                if (TryTakeOperand(out ushort value)) { _state.A = value; }
                break;
            case 7:
                Subtract(GetRegister(AX), _state.A, hasBorrow: false);
                break;
            case 8:
                RepeatFrom(3);
                break;
            case 11:
                StoreCount();
                break;
        }
    }

    private void StoreString()
    {
        switch (_state.Step)
        {
            case 1:
                RequestString(DI, isWrite: true);
                break;
            case 2:
                SetOperand(GetRegister(AX));
                End();
                break;
            case 3:
                Advance(DI);
                break;
        }
    }

    // Gives the data once: each write after the first uses what the first left.
    private void RepeatStoreString()
    {
        switch (_state.Step)
        {
            case < 3:
                if (_state.Step == 2) { SetOperand(GetRegister(AX)); }
                BeginRepeat(end: 5);
                break;
            case 3:
                RequestString(DI, isWrite: true);
                break;
            case 4:
                Advance(DI);
                RepeatFrom(3);
                break;
            case 5:
                StoreCount();
                break;
        }
    }

    private void LoadString()
    {
        switch (_state.Step)
        {
            case 1:
                RequestString(SI, isWrite: false);
                break;
            case 2:
                Advance(SI);
                break;
            case 3:
                TakeIntoAccumulator();
                break;
        }
    }

    private void RepeatLoadString()
    {
        switch (_state.Step)
        {
            case < 3:
                BeginRepeat(end: 7);
                break;
            case 3:
                RequestString(SI, isWrite: false);
                break;
            case 4:
                Advance(SI);
                break;
            case 5:
                if (TryTakeOperand(out ushort value)) { SetRegister(AX, value); }
                break;
            case 6:
                RepeatFrom(3);
                break;
            case 7:
                StoreCount();
                break;
        }
    }

    private void InputString()
    {
        switch (_state.Step)
        {
            case 0:
                RequestStringPort(isWrite: false);
                break;
            case 2:
                RequestString(DI, isWrite: true);
                if (!_state.Stalled) { End(); }
                break;
            case 3:
                Advance(DI);
                break;
        }
    }

    private void RepeatInputString()
    {
        switch (_state.Step)
        {
            case < 3:
                BeginRepeat(end: 7);
                break;
            case 3:
                RequestStringPort(isWrite: false);
                break;
            case 5:
                RequestString(DI, isWrite: true);
                break;
            case 6:
                Advance(DI);
                RepeatFrom(3);
                break;
            case 7:
                StoreCount();
                break;
        }
    }

    private void OutputString()
    {
        switch (_state.Step)
        {
            case 0:
                RequestString(SI, isWrite: false);
                break;
            case 2:
                RequestStringPort(isWrite: true);
                if (!_state.Stalled) { End(); }
                break;
            case 3:
                Advance(SI);
                break;
        }
    }

    private void RepeatOutputString()
    {
        switch (_state.Step)
        {
            case < 3:
                BeginRepeat(end: 7);
                break;
            case 3:
                RequestString(SI, isWrite: false);
                break;
            case 4:
                Advance(SI);
                break;
            case 5:
                RequestStringPort(isWrite: true);
                break;
            case 6:
                RepeatFrom(3);
                break;
            case 7:
                StoreCount();
                break;
        }
    }
}
