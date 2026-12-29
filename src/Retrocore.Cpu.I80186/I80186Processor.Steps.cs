// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80186;

public sealed partial class I80186Processor<TBus>
{
    // The code of an instruction runs from its start each time that what it waited for has come, and a step already
    // taken gives what it gave before. So it is written as if it never waited. These hold where it has got to, and
    // nothing from one clock to the next.
    private int _step;
    private int _spent;
    private bool _suspended;
    private bool _halts;
    private bool _inhibitsAll;
    private bool _inhibitsMaskable;
    private int _finishClocks;

    private void RunExecution()
    {
        switch (_state.Operation)
        {
            case I80186Operation.None:
            case I80186Operation.Halted:
                if (_state.Source != I80186InterruptSource.None)
                {
                    BeginInterrupt();
                    break;
                }

                if (_state.Operation == I80186Operation.Halted || _state.QueueCount == 0) { return; }
                BeginInstruction();
                if (!DecodeByte()) { return; }
                break;
            case I80186Operation.Decode:
                if (_state.QueueCount == 0 || !DecodeByte()) { return; }
                break;
            default:
                _state.Registers = _state.Checkpoint;
                break;
        }

        _step = 0;
        _spent = _state.Spent;
        _suspended = false;
        _halts = false;
        _inhibitsAll = false;
        _inhibitsMaskable = false;
        _finishClocks = 1;
        if (_state.Operation == I80186Operation.Interrupt)
        {
            EnterInterrupt();
        }
        else
        {
            _state.Registers.IP = _state.Instruction.Next;
            Execute();
        }

        if (!_suspended) { EndOperation(); }
    }

    private void EndOperation()
    {
        if (_state.Operation == I80186Operation.Interrupt)
        {
            _state.Source = I80186InterruptSource.None;
        }
        else
        {
            _state.PendingTrap = _state.Trapping && !_inhibitsAll;
        }

        _state.Operation = _halts ? I80186Operation.Halted : I80186Operation.None;
        if (!_halts) { _state.Locked = false; }
        _state.ResumeClock = _state.ClockCount + (ulong)_finishClocks;
        _state.InhibitAll = _inhibitsAll;
        _state.InhibitMaskable = _inhibitsMaskable;
    }

    // Makes what the operation has done so far permanent. Its steps start again from here.
    private void Commit(byte stage)
    {
        _state.Checkpoint = _state.Registers;
        _state.Stage = stage;
        _state.StepCount = 0;
        _state.Spent = _spent;
        _step = 0;
    }

    private bool Suspend()
    {
        _suspended = true;
        return false;
    }

    private void AddStep(ushort value = 0)
    {
        _state.Log[_state.StepCount++] = value;
        _step++;
    }

    // Idles for some clocks, after which the instruction may need the bus.
    private bool Idle(int clocks, bool needsBus = false)
    {
        if (clocks <= 0) { return true; }
        _spent += clocks;
        if (_step < _state.StepCount)
        {
            _step++;
            return true;
        }

        AddStep();
        _state.ResumeClock = _state.ClockCount + (ulong)clocks;
        if (needsBus) { _state.RequestClock = _state.ResumeClock; }
        return Suspend();
    }

    // Idles until an instruction that waited for nothing would have taken some number of clocks. The clocks it has
    // waited for the queue or the bus come on top.
    private bool SpendTo(int clocks, bool needsBus = false) => Idle(clocks - _spent, needsBus);

    // Ends the instruction once it has taken a number of clocks, and those it has waited. One whose bytes and bus
    // cycles take more has taken those.
    private void Finish(int clocks) => _finishClocks = Math.Max(clocks - _spent, 0) + 1;

    // Moves a byte or word over the bus, for which the instruction waits until T4. Its last write ends in the last data
    // clock, a clock earlier.
    private bool Transfer(
        I8086BusCycle cycle,
        uint address,
        I8086Segment segment,
        bool word,
        ref ushort value,
        bool isLast = false)
    {
        _spent += isLast ? BusClocks - 1 : BusClocks;
        if (_step < _state.StepCount)
        {
            value = _state.Log[_step++];
            return true;
        }

        if (_state.RequestDone)
        {
            _state.RequestDone = false;
            value = _state.Operand;
            AddStep(value);
            return true;
        }

        _state.Request = cycle;
        _state.RequestAddress = address;
        _state.RequestSegment = segment;
        _state.RequestWord = word;
        _state.RequestEndsEarly = isLast;
        _state.Operand = value;
        _state.WaitingForBus = true;
        return Suspend();
    }

    private bool ReadMemory(int segment, ushort offset, bool word, out ushort value)
    {
        value = 0;
        return Transfer(
            I8086BusCycle.MemoryRead,
            Physical(_state.Registers.Segments[segment], offset),
            (I8086Segment)segment,
            word,
            ref value);
    }

    private bool WriteMemory(int segment, ushort offset, bool word, ushort value, bool isLast = false) =>
        Transfer(
            I8086BusCycle.MemoryWrite,
            Physical(_state.Registers.Segments[segment], offset),
            (I8086Segment)segment,
            word,
            ref value,
            isLast);

    private bool Push(ushort value, bool isLast = false)
    {
        _state.Registers.Words[SP] -= 2;
        return WriteMemory(SS, _state.Registers.Words[SP], word: true, value, isLast);
    }

    private bool Pop(out ushort value)
    {
        ushort pointer = _state.Registers.Words[SP];
        _state.Registers.Words[SP] += 2;
        return ReadMemory(SS, pointer, word: true, out value);
    }

    // Goes to another address once the bus is free, and starts fetching there. What an instruction that does it takes
    // in Intel's tables ends with that fetch.
    private bool Jump(ushort segment, ushort offset)
    {
        if (!IsBusFree)
        {
            _state.FetchStopped = true;
            _state.ResumeClock = _state.ClockCount + 1;
            return Suspend();
        }

        _state.Registers.Segments[CS] = segment;
        _state.Registers.IP = offset;
        FlushQueue(offset);
        return true;
    }

    // Ends an instruction that jumps.
    private void JumpAfter(int clocks, ushort segment, ushort offset)
    {
        _state.FetchStopped = true;
        if (SpendTo(clocks - BusClocks) && Jump(segment, offset)) { Finish(clocks); }
    }

    private void JumpAfter(int clocks, ushort offset) =>
        JumpAfter(clocks, _state.Registers.Segments[CS], offset);
}
