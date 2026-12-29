// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80186;

public sealed partial class I80186Processor<TBus>
{
    // Moves the bus to its next state. A read's data reaches the execution unit in T4.
    private void AdvanceBus()
    {
        switch (_state.BusState)
        {
            case I8086BusState.T1 when _state.Cycle != I8086BusCycle.Halt:
                _state.BusState = I8086BusState.T2;
                if (_state.Cycle is I8086BusCycle.MemoryWrite or I8086BusCycle.IoWrite)
                {
                    _state.BusData = _state.Access.IsWord
                        ? _state.Operand
                        : (byte)(_state.CycleSecondByte ? _state.Operand >> 8 : _state.Operand);
                }

                return;
            case I8086BusState.T2:
                _state.BusState = I8086BusState.T3;
                _state.HasTransferred = false;
                EndDataClock();
                return;
            case I8086BusState.T3:
            case I8086BusState.Wait:
                if (_state.IsLastDataClock)
                {
                    _state.BusState = I8086BusState.T4;
                    EndCycle();
                    return;
                }

                if (_state.WaitClocks != 0) { _state.WaitClocks--; }
                _state.BusState = I8086BusState.Wait;
                EndDataClock();
                return;
            default:
                if (_state.NextCycle != I8086BusCycle.None)
                {
                    BeginCycle();
                    return;
                }

                _state.BusState = I8086BusState.Idle;
                return;
        }
    }

    // Chooses the bus cycle whose T1 is the next clock, once the execution unit has had its clock: HOLD goes first,
    // then the execution unit, and then prefetching (iAPX 86/88, 186/188 User's Manual, "Bus Exchange Mechanisms").
    private void ScheduleBus()
    {
        if (_state.BusState == I8086BusState.T4
            && _state.Cycle == I8086BusCycle.Fetch
            && _state.QueueOperation != I8086QueueOperation.Flush)
        {
            // A jump in this clock has thrown the bytes away.
            EndFetch();
        }

        if (!IsBusFree || !ScheduleHold()) { return; }
        if (_state.Request != I8086BusCycle.None)
        {
            _state.NextCycle = _state.Request;
        }
        else if (_state.HaltDue)
        {
            _state.HaltDue = false;
            _state.NextCycle = I8086BusCycle.Halt;
        }
        else if (!_state.FetchStopped && _state.QueueCount <= QueueCapacity - 2 && !IsRequestNear)
        {
            _state.NextCycle = I8086BusCycle.Fetch;
        }
    }

    // Whether a prefetch would still have the bus when the execution unit, idling now, wants it. That the bus unit
    // knows this is an assumption: without it many of Intel's clocks could never be met.
    private bool IsRequestNear =>
        _state.RequestClock > _state.ClockCount && _state.RequestClock < _state.ClockCount + BusClocks;

    // Whether another bus cycle can begin in the next clock.
    private bool IsBusFree =>
        _state.BusState is (I8086BusState.Idle or I8086BusState.T4)
            || (_state.BusState == I8086BusState.T1 && _state.Cycle == I8086BusCycle.Halt);

    // Gives the bus to HOLD, or takes it back, and reports whether the processor can use it in the next clock. The chip
    // takes a clock to synchronize HOLD, so HLDA follows it by two when the bus is idle, and a bus cycle that is to be
    // the last must see it by T2. HLDA goes low a clock after HOLD does, and the bus idles for a clock more.
    private bool ScheduleHold()
    {
        if (_state.Held)
        {
            if ((_state.HoldHistory & 3) == 0)
            {
                _state.Held = false;
                _state.LeavingHold = true;
            }

            return false;
        }

        if (_state.LeavingHold)
        {
            _state.LeavingHold = false;
            return true;
        }

        // LOCK, an interrupt's acknowledge cycles and the middle of a word keep the bus.
        if (_state.Locked || _state.RequestSecondByte) { return true; }
        if (_state.BusState == I8086BusState.T4) { return (_state.HoldHistory & 7) != 7; }
        if ((_state.HoldHistory & 3) != 3) { return true; }
        _state.Held = true;
        return false;
    }

    // T1: drives the address.
    private void BeginCycle()
    {
        _state.BusState = I8086BusState.T1;
        _state.Cycle = _state.NextCycle;
        _state.NextCycle = I8086BusCycle.None;
        if (_state.Cycle == I8086BusCycle.Halt)
        {
            BeginLock();
            return;
        }

        if (_state.Cycle == I8086BusCycle.Fetch)
        {
            _state.Address = Physical(_state.Registers.Segments[CS], _state.FetchPointer);
            _state.Access = new(
                I8086BusCycle.Fetch,
                IsWord: (_state.Address & 1) == 0,
                I8086Segment.Code,
                _state.Locked);

            return;
        }

        bool acknowledge = _state.Cycle == I8086BusCycle.InterruptAcknowledge;
        if (acknowledge) { _state.Locked = true; }
        BeginLock();
        _state.CycleSecondByte = _state.RequestSecondByte;
        _state.Address = _state.RequestAddress;
        bool isWord = _state.RequestWord && !_state.RequestSecondByte && (_state.Address & 1) == 0;
        _state.Access = new(_state.Cycle, isWord, _state.RequestSegment, _state.Locked);
        if (_state.RequestWord && !isWord && !_state.RequestSecondByte)
        {
            // The other half of the word is the next bus cycle. A word at offset $FFFF goes on past the segment's end,
            // not at its start as on the 8086 (80186 Hardware Reference Manual, appendix A.7).
            _state.RequestSecondByte = true;
            _state.RequestAddress = _state.Cycle is I8086BusCycle.IoRead or I8086BusCycle.IoWrite
                ? (ushort)(_state.RequestAddress + 1)
                : (_state.RequestAddress + 1) & AddressMask;

            _state.CycleEndsRequest = false;
            return;
        }

        _state.Request = I8086BusCycle.None;
        _state.RequestSecondByte = false;
        _state.CycleEndsRequest = true;
    }

    // LOCK goes active with the first bus cycle the instruction asks for, not with the prefix (appendix A.7).
    private void BeginLock()
    {
        if ((_state.Operation is I80186Operation.Instruction or I80186Operation.Halted)
            && (_state.Instruction.Prefixes & I80186Prefixes.Lock) != 0)
        {
            _state.Locked = true;
        }
    }

    // T3 or Tw: the first with READY high asks the bus, and T4 follows the last.
    private void EndDataClock()
    {
        _state.IsLastDataClock = false;
        if ((_state.SampledSignals & I8086Signals.NotReady) != 0) { return; }
        if (!_state.HasTransferred)
        {
            BusResponse response;
            if (_state.Cycle is I8086BusCycle.MemoryWrite or I8086BusCycle.IoWrite)
            {
                response = _bus.Write(_state.Address, _state.Access, _state.BusData);
            }
            else
            {
                response = _bus.Read(_state.Address, _state.Access, out ushort data);
                _state.BusData = _state.Access.IsWord ? data : (byte)data;
            }

            _state.WaitClocks = response.WaitClocks;
            _state.HasTransferred = true;
        }

        _state.IsLastDataClock = _state.WaitClocks == 0;
        if (_state.IsLastDataClock
            && _state.RequestEndsEarly
            && _state.CycleEndsRequest
            && _state.Cycle != I8086BusCycle.Fetch)
        {
            EndRequest();
        }
    }

    // T4: gives a read's data to the execution unit.
    private void EndCycle()
    {
        if (_state.Cycle == I8086BusCycle.Fetch) { return; }
        if (_state.Cycle is not (I8086BusCycle.MemoryWrite or I8086BusCycle.IoWrite))
        {
            _state.Operand = _state.CycleSecondByte
                ? (ushort)(_state.BusData << 8 | (byte)_state.Operand)
                : _state.BusData;
        }

        if (_state.CycleEndsRequest && !_state.RequestEndsEarly) { EndRequest(); }
    }

    private void EndRequest()
    {
        _state.WaitingForBus = false;
        _state.RequestDone = true;
    }

    private void EndFetch()
    {
        _state.Queue |= (ulong)_state.BusData << (8 * _state.QueueCount);
        int length = _state.Access.IsWord ? 2 : 1;
        _state.QueueCount += (byte)length;
        _state.FetchPointer += (ushort)length;
    }

    // Empties the queue and starts fetching at an offset in the code segment.
    private void FlushQueue(ushort offset)
    {
        _state.Queue = 0;
        _state.QueueCount = 0;
        _state.QueueOperation = I8086QueueOperation.Flush;
        _state.FetchPointer = offset;
        _state.FetchStopped = false;
    }

    private static uint Physical(ushort segment, ushort offset) => (((uint)segment << 4) + offset) & AddressMask;
}
