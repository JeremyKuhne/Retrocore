// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80286;

public sealed partial class I80286Processor<TBus>
{
    private const int QueueCapacity = 6;
    private const uint AddressMask = 0xFF_FFFF;

    // The bytes that the fetch ending in this clock brings. The instruction unit sees them in the clock after.
    private int _fetched;

    /// <summary>
    ///  Gets a byte that an instruction has written to memory and the bus hasn't moved yet. The processor can end an
    ///  instruction before its last write, and starts the next one meanwhile.
    /// </summary>
    /// <param name="address">The physical address.</param>
    /// <param name="value">The byte.</param>
    /// <returns>
    ///  Whether there is such a write to the address whose data the processor has. One that waits for a read's data, as
    ///  one of a <c>REP MOVS</c> or <c>REP INS</c> can, doesn't count.
    /// </returns>
    public bool TryGetPendingWrite(uint address, out byte value) =>
        // The newest is the one that stays.
        TryGetByte(_state.Request, address, out value)
            || TryGetByte(_state.Next, address, out value)
            || (_state.BusState == I80286BusState.SendStatus && TryGetByte(_state.Current, address, out value, isStarting: true));

    /// <summary>
    ///  Changes the data of the writes that <see cref="TryGetPendingWrite"/> finds, for a debugger that writes the
    ///  memory they go to.
    /// </summary>
    /// <param name="address">The physical address.</param>
    /// <param name="value">The byte.</param>
    public void ReplacePendingWrite(uint address, byte value)
    {
        ReplaceByte(ref _state.Request, address, value);
        ReplaceByte(ref _state.Next, address, value);
        if (_state.BusState == I80286BusState.SendStatus)
        {
            ReplaceByte(ref _state.Current, address, value, isStarting: true);
        }
    }

    private bool TryGetByte(
        in I80286BusOperation operation,
        uint address,
        out byte value,
        bool isStarting = false)
    {
        int shift = ShiftOf(operation, address, isStarting);
        value = shift < 0 ? (byte)0 : (byte)((operation.WritesLatch ? _state.Latch : operation.Value) >> shift);
        return shift >= 0;
    }

    private void ReplaceByte(ref I80286BusOperation operation, uint address, byte value, bool isStarting = false)
    {
        int shift = ShiftOf(operation, address, isStarting);
        if (shift < 0) { return; }
        int data = operation.WritesLatch ? _state.Latch : operation.Value;
        operation.Value = (ushort)((data & ~(0xFF << shift)) | (value << shift));
        operation.WritesLatch = false;
    }

    // Where in a write's data the byte for an address is, or -1. The bus unit's request has both halves of a word at an
    // odd address, until it takes the first. The read for a write that is starting has ended.
    private int ShiftOf(in I80286BusOperation operation, uint address, bool isStarting)
    {
        if (operation.Cycle != I80286BusCycle.MemoryWrite) { return -1; }
        if (operation.WritesLatch && !isStarting && IsReading) { return -1; }
        if (operation.Address == address) { return operation.IsHighHalf ? 8 : 0; }
        return (operation.IsWord || operation.IsLowHalf) && (operation.Address + 1 & AddressMask) == address ? 8 : -1;
    }

    // Whether the read before a write that takes its data from it hasn't ended.
    private bool IsReading =>
        IsRead(_state.Next)
            || (_state.BusState is I80286BusState.SendStatus or I80286BusState.PerformCommand && IsRead(_state.Current));

    private static bool IsRead(in I80286BusOperation operation) =>
        operation.Cycle is I80286BusCycle.MemoryRead or I80286BusCycle.IoRead;

    // Moves the bus to its next state.
    private void AdvanceBus()
    {
        _fetched = 0;
        switch (_state.BusState)
        {
            case I80286BusState.SendStatus:
                _state.BusState = I80286BusState.PerformCommand;
                Transfer();
                EndCommandClock();
                return;
            case I80286BusState.PerformCommand:
                if (!_state.IsLastCommand)
                {
                    if (_state.WaitClocks != 0) { _state.WaitClocks--; }
                    EndCommandClock();
                    return;
                }

                EndCycle();
                break;
            case I80286BusState.Hold when (_state.HoldHistory & 3) != 0:
                return;
        }

        if (_state.Next.Cycle != I80286BusCycle.None && _state.ClockCount >= _state.NextClock)
        {
            _state.BusState = I80286BusState.SendStatus;
            _state.Current = _state.Next;
            _state.Next.Cycle = I80286BusCycle.None;
            _state.IsBusLocked = _state.Current.IsLocked;
            return;
        }

        // HOLD is honored between cycles, but not between those that LOCK or a word at an odd address ties together. The
        // bus passes through a Ti first (80286 Hardware Reference Manual, "80286 Bus States"). HLDA answers the third clock
        // that sees HOLD at the earliest, and goes away in the second that doesn't (figures 3-63 and 3-64).
        bool wasIdle = _state.BusState == I80286BusState.Idle;
        _state.BusState = wasIdle
            && (_state.HoldHistory & 7) == 7
            && _state.Next.Cycle == I80286BusCycle.None
            && !_state.IsBusLocked
            && !_state.Current.IsLowHalf
                ? I80286BusState.Hold
                : I80286BusState.Idle;
    }

    // Chooses the bus cycle after the one in progress, two clocks before its Ts, the execution unit's before a
    // prefetch.
    private void ScheduleBus()
    {
        if (_state.Next.Cycle != I80286BusCycle.None || _state.BusState == I80286BusState.Hold) { return; }

        bool tied = _state.IsBusLocked || _state.Current.IsLowHalf;
        if (!tied && (_state.SampledSignals & I80286Signals.Hold) != 0) { return; }
        if (_state.ShutdownRequested && _state.Request.Cycle == I80286BusCycle.None)
        {
            _state.ShutdownRequested = false;
            _state.Request = new() { Cycle = I80286BusCycle.Shutdown, Step = I80286BusOperation.NoStep };
        }

        if (_state.Request.Cycle != I80286BusCycle.None)
        {
            _state.Next = _state.Request;
            _state.NextClock = _state.ClockCount + 2;
            if (_state.Request.IsLowHalf)
            {
                // The other half of the word is the next bus cycle.
                _state.Request.IsLowHalf = false;
                _state.Request.IsHighHalf = true;
                _state.Request.IsLocked = _state.Request.IsHighHalfLocked;
                _state.Request.Address = _state.Request.Address + 1 & AddressMask;
            }
            else
            {
                _state.Request.Cycle = I80286BusCycle.None;
            }

            return;
        }

        // The queue waits for the end of a group of locked cycles, as the bus is one's until then. That is a guess: in the
        // captures it is full by then. They do show a far CALL's first fetch come between its two locked pushes.
        if (_state.IsBusLocked || _state.FetchStopped || _state.QueueReserved + 2 > QueueCapacity) { return; }
        I80286SegmentRegister code = _state.Registers.Segments[CS];
        if (_state.FetchOffset > code.Limit) { return; }

        uint address = code.Base + _state.FetchOffset & AddressMask;
        bool word = (address & 1) == 0;
        _state.Next = new()
        {
            Cycle = I80286BusCycle.Fetch,
            Address = address,
            IsWord = word,
            Step = I80286BusOperation.NoStep
        };

        _state.NextClock = _state.ClockCount + 2;
        _state.FetchOffset += word ? 2u : 1u;
        _state.QueueReserved += word ? (byte)2 : (byte)1;
    }

    // The first Tc: asks the bus.
    private void Transfer()
    {
        ref I80286BusOperation cycle = ref _state.Current;
        _state.WaitClocks = 0;
        if (cycle.Cycle is I80286BusCycle.Halt or I80286BusCycle.Shutdown) { return; }

        I80286BusAccess access = new(cycle.Cycle, cycle.IsWord, cycle.IsLocked);
        BusResponse response;
        if (cycle.Cycle is I80286BusCycle.MemoryWrite or I80286BusCycle.IoWrite)
        {
            ushort value = cycle.WritesLatch ? _state.Latch : cycle.Value;
            _state.BusData = cycle.IsWord ? value : (byte)(cycle.IsHighHalf ? value >> 8 : value);
            response = _bus.Write(cycle.Address, access, _state.BusData);
        }
        else
        {
            response = _bus.Read(cycle.Address, access, out ushort data);
            _state.BusData = cycle.IsWord ? data : (byte)data;
        }

        _state.WaitClocks = response.WaitClocks;
    }

    // HLT's and a shutdown's cycle end without READY.
    private void EndCommandClock() =>
        _state.IsLastCommand = _state.WaitClocks == 0
            && ((_state.SampledSignals & I80286Signals.NotReady) == 0
                || _state.Current.Cycle is I80286BusCycle.Halt or I80286BusCycle.Shutdown);

    // The clock after the last Tc: a read's data is there.
    private void EndCycle()
    {
        ref I80286BusOperation cycle = ref _state.Current;
        switch (cycle.Cycle)
        {
            case I80286BusCycle.Fetch:
                if (!cycle.IsStale) { _fetched = cycle.IsWord ? 2 : 1; }
                return;
            case I80286BusCycle.MemoryRead:
            case I80286BusCycle.IoRead:
            case I80286BusCycle.InterruptAcknowledge:
                _state.Latch = cycle.IsHighHalf ? (ushort)((_state.BusData << 8) | (byte)_state.Latch) : _state.BusData;
                if (cycle.Step != I80286BusOperation.NoStep && !cycle.IsLowHalf)
                {
                    _state.Log[cycle.Step] = _state.Latch;
                    _state.DataStep = (byte)(cycle.Step + 1);
                }

                return;
        }
    }

    // Puts the bytes a fetch brought in the prefetch queue.
    private void EndFetch()
    {
        if (_fetched == 0) { return; }
        _state.Queue |= (ulong)_state.BusData << (8 * _state.QueueCount);
        _state.QueueCount += (byte)_fetched;
    }

    // Ends a group of locked cycles whose last has run.
    private void ReleaseBus()
    {
        if (_state.Request.Cycle == I80286BusCycle.None && _state.Next.Cycle is I80286BusCycle.None or I80286BusCycle.Fetch)
        {
            _state.IsBusLocked = false;
        }
    }

    // Empties the queues and starts prefetching at an offset in the code segment. Fetches already chosen still run, for
    // nothing. The first fetch comes even among locked cycles.
    private void FlushQueue(ushort offset)
    {
        _fetched = 0;
        _state.IsBusLocked = false;
        _state.Interrupted = false;
        if (_state.Current.Cycle == I80286BusCycle.Fetch) { _state.Current.IsStale = true; }
        if (_state.Next.Cycle == I80286BusCycle.Fetch) { _state.Next.IsStale = true; }
        _state.Queue = 0;
        _state.QueueCount = 0;
        _state.QueueReserved = 0;
        _state.FetchOffset = offset;
        _state.FetchStopped = false;
        _state.DecodedCount = 0;
        _state.DecodeStopped = false;
        _state.DecodeOffset = offset;
        BeginDecoding();
    }
}
