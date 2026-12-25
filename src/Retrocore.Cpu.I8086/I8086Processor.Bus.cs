// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I8086;

public sealed partial class I8086Processor<TBus>
{
    // Moves the bus to its next state. A read's data reaches the execution unit in T4; a write is done with in its last
    // T3 or Tw.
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
                _state.FetchSegment = _state.Segments[CS];
                _state.HasTransferred = false;
                EndDataClock();
                return;
            case I8086BusState.T3:
            case I8086BusState.Wait:
                if (!_state.IsLastDataClock)
                {
                    if (_state.WaitClocks != 0) { _state.WaitClocks--; }
                    _state.BusState = I8086BusState.Wait;
                    _state.FetchSegment = _state.Segments[CS];
                    EndDataClock();
                    return;
                }

                _state.BusState = I8086BusState.T4;
                _state.IdleClocks = 0;
                EndRead();
                return;
            default:
                // What a new address or RESET makes due while HOLD has the bus waits.
                if (_state.NextCycle != I8086BusCycle.None && !_state.Held && --_state.NextDelay == 0)
                {
                    BeginCycle();
                    return;
                }

                if (_state.NextDelay == 2) { _state.FetchSegment = _state.Segments[CS]; }
                if (_state.Cycle == I8086BusCycle.Halt) { _state.IdleClocks = 2; }
                _state.BusState = I8086BusState.Idle;
                if (_state.IdleClocks < 2) { _state.IdleClocks++; }
                return;
        }
    }

    // Chooses the next bus cycle, once the execution unit has had its clock. The execution unit goes first, and a
    // prefetch it overtakes can cost it a clock.
    private void ScheduleBus()
    {
        // Prefetching goes on a clock after the processor stops halting, but a last T3 or Tw has decided by then.
        bool resuming = _state.Resuming == 1 && _state.BusState is not (I8086BusState.T3 or I8086BusState.Wait);
        if (_state.Resuming == 2)
        {
            _state.Resuming = 1;
        }
        else if (resuming)
        {
            _state.Resuming = 0;
            if (_state.Request == I8086BusCycle.None) { _state.Suspended = false; }
        }

        switch (_state.BusState)
        {
            case I8086BusState.T1 when _state.Cycle != I8086BusCycle.Halt:
            case I8086BusState.T2:
                return;
            case I8086BusState.T3:
                // What follows T4 is chosen here, however many wait states come between.
                if (IsHoldDue) { return; }
                if (_state.Request != I8086BusCycle.None)
                {
                    _state.NextCycle = _state.Request;
                    _state.NextDelay = (byte)(_state.RequestIsNew ? 3 : 1);
                }
                else
                {
                    // A byte taken in this clock comes too late to make room.
                    int arriving = _state.Cycle == I8086BusCycle.Fetch ? (_state.Access.IsWord ? 2 : 1) : 0;
                    int taken = TookByte ? 1 : 0;
                    if (HasFetchRoom(arriving + taken))
                    {
                        _state.NextCycle = I8086BusCycle.Fetch;
                        _state.NextDelay = 1;
                    }
                }

                return;
            case I8086BusState.Wait:
                if (_state.RequestIsNew && !IsHoldDue)
                {
                    _state.NextCycle = _state.Request;
                    _state.NextDelay = 3;
                }

                return;
        }

        if (_state.BusState == I8086BusState.T4 && _state.Cycle == I8086BusCycle.Fetch) { EndFetch(); }
        if (TryHold()) { return; }
        if (_state.Request != I8086BusCycle.None)
        {
            if (_state.NextCycle != _state.Request)
            {
                // Overtaking a prefetch two clocks before its T1 costs a clock more, and so does overtaking the one that
                // leaving HLT begins.
                bool overtakes = _state.NextCycle == I8086BusCycle.Fetch && _state.NextDelay == 2;
                bool overtakesResuming = resuming
                    && _state.BusState == I8086BusState.Idle
                    && HasQueueRoom(0)
                    && !(_state.IdleClocks == 1 && _state.QueueCount >= 3);

                _state.NextCycle = _state.Request;
                _state.NextDelay = (byte)(overtakes || overtakesResuming ? 4 : 3);
            }

            return;
        }

        if (_state.NextCycle == I8086BusCycle.None && HasFetchRoom(0))
        {
            // After a prefetch that leaves three bytes or more in the queue, the next waits a clock more.
            bool nearlyFull = _state.BusState == I8086BusState.T4
                && _state.Cycle == I8086BusCycle.Fetch
                && _state.QueueCount >= 3;

            _state.NextCycle = I8086BusCycle.Fetch;
            _state.NextDelay = (byte)(nearlyFull ? 4 : 3);
        }
    }

    // Whether HOLD keeps another bus cycle from being scheduled: not in a locked instruction (a locked HLT lasts until
    // an interrupt), an interrupt acknowledge or the middle of a word.
    private bool IsHoldDue =>
        (_state.SampledSignals & I8086Signals.Hold) != 0
            && _state.NextCycle == I8086BusCycle.None
            && !_state.Locked
            && !_state.RequestSecondByte;

    // Gives the bus to HOLD, or takes it back, and reports whether HOLD has it. HLDA follows either by two clocks.
    private bool TryHold()
    {
        if (_state.Held)
        {
            if ((_state.SampledSignals & I8086Signals.Hold) == 0 && _state.HoldDelay == 0)
            {
                _state.Held = false;
                _state.HoldDelay = 2;
                _state.HoldRecovery = 4;
                if (_state.NextCycle != I8086BusCycle.None) { _state.NextDelay = _state.HoldRecovery; }
            }

            return true;
        }

        if (!IsHoldDue) { return false; }
        if (_state.HoldDelay == 0)
        {
            _state.Held = true;
            _state.HoldDelay = 2;
        }

        return true;
    }

    private bool TookByte =>
        _state.QueueOperation is I8086QueueOperation.FirstByte or I8086QueueOperation.SubsequentByte;

    private bool HasFetchRoom(int arriving) =>
        !_state.Suspended && HasQueueRoom(arriving);

    private bool HasQueueRoom(int arriving) => _state.QueueCount + arriving + _fetchRoom <= _queueCapacity;

    // Stops prefetching, dropping a prefetch that has not begun, and reports whether the bus is free. FlushQueue starts it
    // again, and nothing may change CS or IP before the bus is free.
    private bool TrySuspend()
    {
        _state.Suspended = true;
        if (_state.NextCycle == I8086BusCycle.Fetch) { _state.NextCycle = I8086BusCycle.None; }
        return _state.BusState is I8086BusState.Idle or I8086BusState.T4;
    }

    // T1: drives the address.
    private void BeginCycle()
    {
        _state.BusState = I8086BusState.T1;
        _state.Cycle = _state.NextCycle;
        _state.NextCycle = I8086BusCycle.None;
        if (_state.Cycle == I8086BusCycle.Fetch)
        {
            _state.Address = Physical(_state.FetchSegment, _state.FetchPointer);
            _state.Access = new(
                I8086BusCycle.Fetch,
                _wide && (_state.Address & 1) == 0,
                I8086Segment.Code,
                IsLocked: false);

            return;
        }

        if (_state.Cycle == I8086BusCycle.Halt)
        {
            _state.Request = I8086BusCycle.None;
            return;
        }

        bool acknowledge = _state.Cycle == I8086BusCycle.InterruptAcknowledge;
        _state.Address = Physical(_state.RequestBase, _state.RequestOffset);
        _state.Access = new(
            _state.Cycle,
            _wide && !acknowledge && _state.RequestWord && !_state.RequestSecondByte && (_state.Address & 1) == 0,
            _state.RequestSegment,
            IsLocked: false);

        // LOCK holds the bus from the first acknowledge cycle's T2 to the second's.
        if (acknowledge) { _state.Locked = !_state.Locked; }

        _state.CycleSecondByte = _state.RequestSecondByte;
        if (_state.RequestWord && !_state.Access.IsWord && !_state.RequestSecondByte)
        {
            // The other half of the word is the next bus cycle.
            _state.RequestSecondByte = true;
            if (!acknowledge) { _state.RequestOffset++; }
            _state.CycleEndsRequest = false;
            return;
        }

        _state.Request = I8086BusCycle.None;
        _state.RequestSecondByte = false;
        _state.CycleEndsRequest = true;
    }

    // The first T3 or Tw with READY high: asks the bus.
    private void Transfer()
    {
        _state.Access = _state.Access with { IsLocked = _state.LockLine };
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

    // T3 or Tw: T4 follows when the bus wants no more wait states and READY is high. That ends a write for the execution
    // unit.
    private void EndDataClock()
    {
        _state.IsLastDataClock = false;
        if ((_state.SampledSignals & I8086Signals.NotReady) != 0) { return; }
        if (!_state.HasTransferred) { Transfer(); }
        _state.IsLastDataClock = _state.WaitClocks == 0;
        if (_state.IsLastDataClock
            && _state.Cycle is (I8086BusCycle.MemoryWrite or I8086BusCycle.IoWrite)
            && _state.CycleEndsRequest)
        {
            _state.WaitingForBus = false;
        }
    }

    private void EndRead()
    {
        if (_state.Cycle is not (I8086BusCycle.MemoryRead or I8086BusCycle.IoRead or I8086BusCycle.InterruptAcknowledge))
        {
            return;
        }

        // A byte leaves ones in the other half, as the captures of the 8088's undocumented opcode FE show.
        _state.Operand = _state.CycleSecondByte
            ? (ushort)((_state.BusData << 8) | (byte)_state.Operand)
            : _state.Access.IsWord ? _state.BusData : (ushort)(0xFF00 | _state.BusData);

        if (_state.CycleEndsRequest) { _state.WaitingForBus = false; }
    }

    private void EndFetch()
    {
        _state.Queue |= (ulong)_state.BusData << (8 * _state.QueueCount);
        int length = _state.Access.IsWord ? 2 : 1;
        _state.QueueCount += (byte)length;
        _state.FetchPointer += (ushort)length;
    }

    private static uint Physical(ushort segment, ushort offset) => (((uint)segment << 4) + offset) & 0xFFFFF;
}
