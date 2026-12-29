// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.V30;

public sealed partial class V30Processor<TBus>
{
    private const int QueueCapacity = 6;

    // The clocks from a prefetch's T4 to the first in which the decoder can take what it brought.
    private const int ArrivalClocks = 2;

    private bool IsFetching => _state.Cycle == I8086BusCycle.Fetch && IsCycleRunning;

    // Whether a bus cycle goes on in the next clock.
    private bool IsCycleRunning => _state.BusState is not (I8086BusState.Idle or I8086BusState.T4);

    // Moves the bus to its next state. The delays are looked at first and count down after, so one that is set to 1 in a
    // clock costs the next clock.
    private void AdvanceBus()
    {
        if (_state.SuspendDelay != 0 && --_state.SuspendDelay <= 1) { _state.Suspended = true; }
        bool canFetch = _state.FetchDelay == 0;
        if (!canFetch) { _state.FetchDelay--; }
        if (_state.QueuedDelay != 0) { _state.QueuedDelay--; }
        int requestDelay = _state.RequestDelay;
        if (requestDelay != 0) { _state.RequestDelay--; }
        switch (_state.BusState)
        {
            case I8086BusState.T1:
                _state.BusState = I8086BusState.T2;
                if (_state.Cycle == I8086BusCycle.InterruptAcknowledge)
                {
                    // LOCK holds the bus from the first acknowledge cycle's T2 to the second's.
                    _state.InterruptLocked = !_state.InterruptLocked;
                }
                else if (_state.Request.IsWrite && _state.Cycle != I8086BusCycle.Fetch)
                {
                    DriveWriteData();
                }

                return;
            case I8086BusState.T2:
                _state.BusState = I8086BusState.T3;
                _state.HasTransferred = false;
                EndDataClock();
                return;
            case I8086BusState.T3:
            case I8086BusState.Wait:
                if (!_state.IsLastDataClock)
                {
                    if (_state.WaitClocks != 0) { _state.WaitClocks--; }
                    _state.BusState = I8086BusState.Wait;
                    EndDataClock();
                    return;
                }

                _state.BusState = I8086BusState.T4;
                EndCycle();

                // T4 is the first clock that can give the bus away, as on the 8086.
                TryHold();
                return;
            default:
                bool held = TryHold();
                if (!held && TryBeginCycle(canFetch, requestDelay))
                {
                    _state.HoldYields = false;
                    _state.BusState = I8086BusState.T1;
                    _state.HaltState = I8086BusState.Idle;
                    _state.IdleClocks = 0;
                    return;
                }

                _state.BusState = I8086BusState.Idle;
                if (held)
                {
                    _state.HaltState = I8086BusState.Idle;
                }
                else
                {
                    ShowHalt();
                }

                if (_state.IdleClocks < 2) { _state.IdleClocks++; }
                return;
        }
    }

    // Gives the bus to HLDRQ, or takes it back, and reports whether HLDRQ has it. HLDAK follows either by two clocks.
    private bool TryHold()
    {
        bool requested = (_state.SampledSignals & I8086Signals.Hold) != 0;
        if (_state.Held)
        {
            if (!requested && _state.HoldDelay == 0)
            {
                _state.Held = false;
                _state.HoldDelay = 2;
                _state.HoldRecovery = 4;
                _state.HoldYields = true;
            }

            return true;
        }

        if (_state.HoldRecovery != 0) { return true; }
        if (!requested || _state.LockLine || _state.SecondByte || _state.HoldDelay != 0) { return false; }

        // What HLT shows runs to its end.
        if (_state.HaltState is not (I8086BusState.Idle or I8086BusState.T4)) { return false; }
        if (_state.HoldYields)
        {
            // After it has given the bus back, a bus cycle that waits or is about to come goes first.
            _state.HoldYields = _state.HasRequest || (HasFetchRoom && !_state.Suspended);
            if (_state.HoldYields) { return false; }
        }

        _state.Held = true;
        _state.HoldDelay = 2;
        return true;
    }

    // T1: begins the execution unit's request, or a prefetch when none has reserved the bus. After one idle clock a
    // request waits for another.
    private bool TryBeginCycle(bool canFetch, int requestDelay)
    {
        if (_state.HasRequest && requestDelay == 0 && _state.IdleClocks != 1)
        {
            ref V30Request request = ref _state.Request;
            bool acknowledge = request.Cycle == I8086BusCycle.InterruptAcknowledge;
            ushort offset = (ushort)(request.Offset + (_state.SecondByte ? 1 : 0));
            _state.Cycle = request.Cycle;
            _state.Address = Physical(request.Base, offset);
            _state.Access = new(
                request.Cycle,
                !acknowledge && request.IsWord && !_state.SecondByte && (offset & 1) == 0,
                request.Segment,
                IsLocked: false);

            return true;
        }

        if (!canFetch
            || _state.Suspended
            || (_state.HasRequest && requestDelay <= _state.ReserveDelay)
            || !HasFetchRoom
            || IsReservedForOperand)
        {
            return false;
        }

        // A prefetch in the clock after CS changed is too early for the change.
        bool isEarly = _state.ClockCount - _state.CodeSegmentClock == 1;
        _state.Cycle = I8086BusCycle.Fetch;
        _state.Address = Physical(isEarly ? _state.EarlierCodeSegment : _state.Segments[CS], _state.FetchPointer);
        _state.Access = new(
            I8086BusCycle.Fetch,
            (_state.FetchPointer & 1) == 0,
            I8086Segment.Code,
            IsLocked: false);

        return true;
    }

    private bool HasFetchRoom => _state.QueueCount + _state.ArrivingBytes <= FetchLimit(_state.FetchPointer);

    // The most the queue may hold for the next prefetch, a word or, at an odd address, a byte.
    private static int FetchLimit(int offset) => QueueCapacity - ((offset & 1) == 0 ? 2 : 1);

    // Whether the memory operand's address is so nearly there that its transfer has the bus: in the last two clocks, or
    // after a one-byte displacement that came in time in the last.
    private bool IsReservedForOperand =>
        _state.Phase == V30Phase.Address
            && _state.AddressDelay <= (_state.DisplacementBytes == 1 && !_state.DisplacementStalled ? 1 : 2);

    // The byte or word this bus cycle writes. Until the routine has given it, that is whatever the register holds.
    private void DriveWriteData()
    {
        ushort value = _state.HasWriteData ? _state.WriteData : _state.Operand;
        _state.BusData = _state.Access.IsWord ? value : (byte)(_state.SecondByte ? value >> 8 : value);
    }

    // T3 or Tw: T4 follows when the bus wants no more wait states and READY is high.
    private void EndDataClock()
    {
        _state.IsLastDataClock = false;
        if ((_state.SampledSignals & I8086Signals.NotReady) != 0) { return; }
        if (!_state.HasTransferred) { Transfer(); }
        if (_state.WaitClocks != 0) { return; }
        _state.IsLastDataClock = true;

        // The execution unit is done with a write here. A word at an odd address has two.
        if (_state.Cycle != I8086BusCycle.Fetch && _state.Request.IsWrite)
        {
            _state.WriteAccepted = IsLastCycleOfRequest;
        }
    }

    // Whether the bus cycle in progress is the last of the execution unit's request.
    private bool IsLastCycleOfRequest =>
        _state.SecondByte
            || _state.Access.IsWord
            || !_state.Request.IsWord
            || _state.Cycle == I8086BusCycle.InterruptAcknowledge;

    // The first T3 or Tw with READY high: asks the bus.
    private void Transfer()
    {
        _state.Access = _state.Access with { IsLocked = _state.LockHeld || _state.InterruptLocked };
        BusResponse response;
        if (_state.Cycle != I8086BusCycle.Fetch && _state.Request.IsWrite)
        {
            if (!_state.HasWriteData) { SupplyWriteData(); }
            DriveWriteData();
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

    // T4: passes on what the bus cycle read, and begins the request behind the one it ended.
    private void EndCycle()
    {
        if (_state.Cycle == I8086BusCycle.Fetch)
        {
            _state.ArrivingData = _state.BusData;
            _state.ArrivingBytes = (byte)(_state.Access.IsWord ? 2 : 1);
            _state.ArrivalDelay = ArrivalClocks;
            _state.FetchPointer += _state.ArrivingBytes;
            return;
        }

        if (!IsLastCycleOfRequest)
        {
            _state.ReadData = _state.BusData;
            _state.SecondByte = true;
            return;
        }

        if (!_state.Request.IsWrite) { EndRead(); }
        _state.HasRequest = false;
        _state.SecondByte = false;
        if (!_state.HasQueuedRequest) { return; }
        _state.HasQueuedRequest = false;
        if (_state.QueuedForwards)
        {
            LatchRead();
            _state.QueuedData = _state.Operand;
            _state.QueuedHasData = true;
        }

        BeginRequest(_state.QueuedRequest, _state.QueuedDelay);
        _state.ReserveDelay = 1;
        if (_state.Request.IsWrite && _state.QueuedHasData)
        {
            _state.WriteData = _state.QueuedData;
            _state.HasWriteData = true;
            _state.HasOperand = false;
        }
    }

    private void EndRead()
    {
        ushort value = _state.SecondByte
            ? (ushort)(_state.ReadData | (_state.BusData << 8))
            : _state.BusData;

        if (_state.Cycle == I8086BusCycle.MemoryRead && !_state.Request.IsWord)
        {
            // The half of the bus the byte doesn't use still holds the address, and comes with it. Only FE's undefined
            // encodings, which use a whole word, show it.
            int other = (_state.Address & 1) == 0 ? (int)(_state.Address >> 8) : (int)_state.Address;
            value |= (ushort)(other << 8);
        }

        _state.ReadResults |= (uint)value << (16 * _state.ReadCount++);
    }

    // Asks for a transfer at the address SetOffset gave. A write whose address and data have both been there for two
    // clocks needs a clock less.
    private void Request(I8086BusCycle cycle, I8086Segment segment, ushort segmentBase, int delay = 2)
    {
        bool isWrite = cycle is I8086BusCycle.MemoryWrite or I8086BusCycle.IoWrite;
        if (delay == 2
            && isWrite
            && _state.HasOffset
            && _state.ClockCount - _state.OffsetClock >= 2
            && _state.HasOperand
            && _state.ClockCount - _state.OperandClock >= 2)
        {
            delay = 1;
        }

        _state.HasOffset = false;
        V30Request request = new()
        {
            Cycle = cycle,
            Segment = segment,
            IsWord = _state.IsWord,
            Base = segmentBase,
            Offset = _state.Offset
        };

        if (!_state.HasRequest)
        {
            BeginRequest(request, delay);
            return;
        }

        _state.HasQueuedRequest = true;
        _state.QueuedRequest = request;
        _state.QueuedDelay = (byte)delay;
        _state.QueuedData = _state.Operand;
        _state.QueuedHasData = isWrite && _state.HasOperand;
        _state.QueuedForwards = isWrite && !_state.Request.IsWrite && !_state.HasOperand;
        if (isWrite) { _state.HasOperand = false; }
    }

    private void BeginRequest(V30Request request, int delay)
    {
        // A prefetch that is due can still begin while a request makes its way to the bus unit, unless this is a write
        // the routine asked for right after it waited for the write before.
        bool reservesAtOnce = request.IsWrite && _state.WriteAccepted && _state.AfterWriteWaitStep;
        _state.Request = request;
        _state.RequestDelay = (byte)delay;
        _state.ReserveDelay = (byte)(delay != 0 && !reservesAtOnce ? delay - 1 : delay);
        _state.WriteAccepted = false;
        _state.SecondByte = false;
        _state.HasWriteData = false;
        _state.HasRequest = true;
        if (request.IsWrite && _state.HasOperand) { SupplyWriteData(); }
    }

    private void SupplyWriteData()
    {
        _state.WriteData = _state.Operand;
        _state.HasWriteData = true;
        _state.HasOperand = false;
    }

    // Moves the oldest word read to where routines take it from.
    private void LatchRead()
    {
        if (_state.ReadCount == 0) { return; }
        _state.LatchRead = false;
        _state.Operand = (ushort)_state.ReadResults;
        _state.ReadResults >>= 16;
        _state.ReadCount--;
        _state.HasOperand = true;
        _state.OperandClock = _state.ClockCount;
    }

    // Puts fetched bytes in the queue.
    private void EndArrival()
    {
        _state.Queue |= (ulong)_state.ArrivingData << (8 * _state.QueueCount);
        _state.QueueCount += _state.ArrivingBytes;
        _state.ArrivingBytes = 0;
        _state.ArrivalDelay = 0;
    }

    // Takes a byte from the queue. Taking the one that makes room for a prefetch delays it until the bus unit has heard,
    // and until what the last one brought is in the queue.
    private byte TakeByte(bool isEarly)
    {
        byte value = (byte)_state.Queue;
        _state.Queue >>= 8;
        _state.QueueCount--;
        _state.InstructionPointer++;
        int underWay = IsFetching ? (_state.Access.IsWord ? 2 : 1) : 0;
        if (_state.QueueCount + _state.ArrivingBytes + underWay == FetchLimit(_state.FetchPointer + underWay))
        {
            // The queue's lines report what a routine takes a clock late, which in the prefetch's last T3 or Tw is in T4.
            bool isLate = isEarly && underWay != 0 && IsLastDataTime;
            int delay = Math.Max(isEarly ? 1 : 0, isLate ? 1 + ArrivalClocks : _state.ArrivalDelay) + 1;
            _state.FetchDelay = (byte)Math.Max(_state.FetchDelay, delay);
        }

        return value;
    }

    private bool IsLastDataTime =>
        _state.IsLastDataClock && _state.BusState is (I8086BusState.T3 or I8086BusState.Wait);

    // Stops prefetching. The bus unit hears it two clocks later, and can still begin a prefetch until then.
    private void Suspend()
    {
        _state.HaltAnnouncement = 0;
        if (_state.FlushWait != V30FlushWait.None && _state.FlushOverlapsInterrupt)
        {
            _state.SuspendAfterFlush = true;
            return;
        }

        _state.SuspendDelay = 3;
    }

    // Whether a step that goes to another address can do so yet: once prefetching is suspended and no prefetch is left.
    // One that doesn't end its routine and has the address leaves the flush to the bus unit.
    private bool CanFlush(bool isEnding, bool isFromOperand)
    {
        ChooseBoundaryAtFlush(isEnding);
        if (_state.FlushWait == V30FlushWait.None)
        {
            if (!isFromOperand && (!isEnding || IsInterruptChosen)) { return true; }

            // With the bus idle the queue can be emptied while the address is still being added up. Conditional jumps
            // read IP early enough for that.
            if (isEnding
                && !isFromOperand
                && _state.SuspendDelay == 1
                && _state.IdleClocks >= 2
                && _state.ClockCount - _state.PointerClock == 2)
            {
                return true;
            }

            if (_state.SuspendDelay == 0 && (!_state.Suspended || !IsFetching)) { return true; }
        }

        _state.Stalled = true;
        return false;
    }

    // A routine's last flush can wait long enough for an interrupt to be chosen, unless the routine still needs the bus or
    // is an interrupt's own.
    private void ChooseBoundaryAtFlush(bool isEnding)
    {
        if (isEnding
            && !_state.HasRequest
            && _state.Routine is not (V30Routine.Interrupt or V30Routine.EmulationInterrupt))
        {
            ChooseBoundary(canDecode: false);
        }
    }

    // Goes to an address: empties the queue and fetches from there, now or as soon as the bus unit can.
    private void Flush(ushort target, bool isEnding, bool isFromOperand = false, bool isFromSum = false)
    {
        _state.InstructionPointer = target;
        bool needsSuspension = _state.SuspendDelay == 0 && !_state.Suspended;
        bool overlaps = isEnding
            && !isFromOperand
            && IsInterruptChosen
            && (!needsSuspension || IsFetching || _state.Boundary != V30Interrupt.Maskable);

        bool waitsForSuspension = !needsSuspension && overlaps && (_state.SuspendDelay != 0 || IsFetching);
        if (!needsSuspension && !waitsForSuspension && (isEnding || isFromOperand))
        {
            EndFlush(target, isFromOperand, isFromSum);
            return;
        }

        if (needsSuspension) { Suspend(); }
        _state.FlushOverlapsInterrupt = overlaps;
        if (waitsForSuspension)
        {
            _state.FlushWait = V30FlushWait.Suspension;
            _state.FlushDelay = _state.SuspendDelay;
        }
        else
        {
            // An idle bus unit empties the queue early, and so does one with no prefetch left when the last step has just
            // added the address up.
            bool isEarly = (!isFromOperand && _state.IdleClocks != 0)
                || (isEnding && isFromSum && !IsFetching && _state.ArrivingBytes == 0);

            _state.FlushWait = isEarly ? V30FlushWait.Fetch : V30FlushWait.Delay;
            _state.FlushDelay = (byte)(isEnding ? 2 : 3);
        }

        _state.FlushTarget = target;
        _state.FlushFromOperand = isFromOperand;
        _state.FlushFromSum = isFromSum;
    }

    private void AdvanceFlush()
    {
        bool acknowledging = _state.HasRequest && _state.Request.Cycle == I8086BusCycle.InterruptAcknowledge;
        if (_state.FlushWait != V30FlushWait.None)
        {
            ChooseBoundaryAtFlush(_state.Ending);
            bool isArbitrated = _state.FlushWait != V30FlushWait.Suspension;
            bool isFetching = IsFetching;

            // An interrupt can overlap a last prefetch up to its T1, and an NMI up to its T2.
            bool canOverlap = _state.BusState == I8086BusState.T1
                || (_state.BusState == I8086BusState.T2 && _state.Boundary == V30Interrupt.NonMaskable);

            if (isArbitrated
                && _state.Ending
                && !_state.FlushFromOperand
                && isFetching
                && canOverlap
                && IsInterruptChosen)
            {
                _state.FlushOverlapsInterrupt = true;
            }

            if (_state.FlushDelay != 0) { _state.FlushDelay--; }

            // An acknowledge can follow the last prefetch at once when it is ready in T4. Otherwise it, like another
            // request after one idle clock, has the bus unit first.
            bool isAdjacent = _state.Cycle == I8086BusCycle.Fetch && _state.IdleClocks == 0 && _state.RequestDelay == 0;
            bool waitsForBus = acknowledging
                ? !isAdjacent && _state.IdleClocks < 2
                : isArbitrated && _state.HasRequest && _state.IdleClocks == 1;

            if ((_state.FlushDelay == 0 || _state.FlushWait == V30FlushWait.Fetch) && !isFetching && !waitsForBus)
            {
                _state.FlushWait = V30FlushWait.None;
                EndFlush(_state.FlushTarget, _state.FlushFromOperand, _state.FlushFromSum);
                if (isArbitrated) { _state.FetchDelay = Math.Max(_state.FetchDelay, _state.FlushDelay); }
            }
        }

        if (_state.SuspendAfterFlush && _state.FlushWait == V30FlushWait.None && !acknowledging)
        {
            Suspend();
            _state.SuspendAfterFlush = false;
        }
    }

    // Empties the queue. The first prefetch from the new address begins at once, a clock later when the address has only
    // just been added up, or two when it came from memory.
    private void EndFlush(ushort target, bool isFromOperand, bool isFromSum)
    {
        isFromOperand |= _state.CodeSegmentFromOperand && _state.ClockCount - _state.CodeSegmentClock < 3;
        _state.CodeSegmentFromOperand = false;
        _state.Queue = 0;
        _state.QueueCount = 0;
        _state.ArrivingBytes = 0;
        _state.ArrivalDelay = 0;
        _state.FetchPointer = target;
        _state.Suspended = false;
        _state.SuspendDelay = 0;
        bool isLate = isFromSum && _state.ClockCount - _state.PointerClock < 3;
        _state.FetchDelay = (byte)(isFromOperand ? 2 : isLate ? 1 : 0);
        if (isFromOperand || (isLate && _state.IdleClocks <= 1))
        {
            _state.NextQueueOperation = I8086QueueOperation.Flush;
        }
        else
        {
            _state.QueueOperation = I8086QueueOperation.Flush;
        }
    }

    private static uint Physical(ushort segment, ushort offset) => (((uint)segment << 4) + offset) & 0xF_FFFF;
}
