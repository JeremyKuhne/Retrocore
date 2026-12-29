// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.V30;

public sealed partial class V30Processor<TBus>
{
    // What the steps of the routines are made of. A step whose Try method returns false returns at once, and is run again
    // in the next clock.

    private const int AX = 0;
    private const int CX = 1;
    private const int DX = 2;
    private const int BX = 3;
    private const int SP = 4;
    private const int BP = 5;
    private const int SI = 6;
    private const int DI = 7;
    private const int ES = 0;
    private const int CS = 1;
    private const int SS = 2;
    private const int DS = 3;

    private ushort Mask => _state.IsWord ? (ushort)0xFFFF : (ushort)0xFF;

    private ushort SignBit => _state.IsWord ? (ushort)0x8000 : (ushort)0x80;

    // The next step is the routine's last, and what follows it is decided in this clock.
    private void End() => _state.Ending = true;

    // Goes on at another step, which costs a clock.
    private void Jump(int step)
    {
        _state.NextStep = (byte)step;
        _state.Delay = 1;
    }

    // Goes on in a routine that several share. The clock that costs overlaps with a wait for a write.
    private void Continue(V30Routine routine)
    {
        _state.Routine = routine;
        _state.NextStep = 0;
        _state.Delay = _state.AfterWriteWait ? (ushort)0 : (ushort)1;
    }

    // Stays in this step until it has been done a number of times, and for a clock more.
    private void Repeat(int count) => _state.Delay = (ushort)count;

    // Takes an instruction byte, which the queue's lines report in the next clock.
    private bool TryTakeByte(out byte value)
    {
        value = 0;
        if (VisibleBytes == 0)
        {
            _state.Stalled = true;
            return false;
        }

        if (_state.QueueCount == 0) { EndArrival(); }
        value = TakeByte(isEarly: true);
        _state.NextQueueOperation = I8086QueueOperation.SubsequentByte;
        _state.NextQueueByte = value;
        return true;
    }

    // Takes the low byte of B, extending its sign.
    private bool TryTakeLowB()
    {
        if (!TryTakeByte(out byte value)) { return false; }
        _state.B = (ushort)(sbyte)value;
        return true;
    }

    // Takes the high byte of B.
    private void TakeHighB()
    {
        if (TryTakeByte(out byte value)) { _state.B = (ushort)((byte)_state.B | (value << 8)); }
    }

    // Takes the low byte of A, extending its sign.
    private bool TryTakeLowA()
    {
        if (!TryTakeByte(out byte value)) { return false; }
        _state.A = (ushort)(sbyte)value;
        return true;
    }

    // Takes the high byte of A.
    private bool TryTakeHighA()
    {
        if (!TryTakeByte(out byte value)) { return false; }
        _state.A = (ushort)((byte)_state.A | (value << 8));
        return true;
    }

    // Waits for the bus unit to have room for another request behind the one it works on.
    private bool TryRequest()
    {
        _state.Stalled = _state.HasQueuedRequest;
        return !_state.Stalled;
    }

    private void SetOffset(int offset)
    {
        _state.Offset = (ushort)offset;
        _state.OffsetClock = _state.ClockCount;
        _state.HasOffset = true;
    }

    // Gives the data of a write, before it is asked for or after.
    private void SetOperand(ushort value)
    {
        _state.Operand = value;
        _state.OperandClock = _state.ClockCount;
        _state.HasOperand = true;
        if (_state.HasRequest && _state.Request.IsWrite && !_state.HasWriteData) { SupplyWriteData(); }
    }

    private void RequestStack(bool isWrite) =>
        RequestSegment(I8086Segment.Stack, isWrite);

    private void RequestExtra(bool isWrite) =>
        RequestSegment(I8086Segment.Extra, isWrite);

    // Uses the segment that the prefix or, without one, the address names.
    private void RequestMemory(bool isWrite, int delay = 2) =>
        RequestSegment(_state.HasOverride ? _state.Override : _state.OperandSegment, isWrite, delay);

    private void RequestSegment(I8086Segment segment, bool isWrite, int delay = 2)
    {
        // A write takes over what a read has just brought.
        if (isWrite && _state.ReadCount != 0) { LatchRead(); }
        Request(
            isWrite ? I8086BusCycle.MemoryWrite : I8086BusCycle.MemoryRead,
            segment,
            _state.Segments[(int)segment],
            delay);
    }

    private void RequestPort(bool isWrite)
    {
        if (isWrite && _state.ReadCount != 0) { LatchRead(); }
        Request(isWrite ? I8086BusCycle.IoWrite : I8086BusCycle.IoRead, I8086Segment.Code, segmentBase: 0);
    }

    // Waits until every read the routine asked for has come and every write has been accepted, and moves the oldest word
    // read to Operand.
    private bool TrySynchronize()
    {
        bool isSupplying = _state.HasRequest && _state.Request.IsWrite && !_state.HasWriteData && !_state.HasQueuedRequest;
        if (_state.ReadCount == 0
            && (_state.HasQueuedRequest || (_state.HasRequest && !_state.WriteAccepted))
            && !isSupplying)
        {
            _state.Stalled = true;
            _state.AwaitingOperand = true;
            return false;
        }

        LatchRead();
        return true;
    }

    private bool TryTakeOperand(out ushort value)
    {
        value = 0;
        if (!TrySynchronize()) { return false; }
        value = TakeOperand();
        return true;
    }

    private ushort TakeOperand()
    {
        _state.HasOperand = false;
        return _state.Operand;
    }

    private ushort GetRegister(int index) =>
        _state.IsWord ? _state.Registers[index] : GetByteRegister(index);

    private byte GetByteRegister(int index) => (byte)(_state.Registers[index & 3] >> ((index & 4) << 1));

    private void SetRegister(int index, ushort value)
    {
        if (_state.IsWord)
        {
            _state.Registers[index] = value;
        }
        else
        {
            SetByteRegister(index, value);
        }
    }

    private void SetByteRegister(int index, int value)
    {
        int shift = (index & 4) << 1;
        ref ushort register = ref _state.Registers[index & 3];
        register = (ushort)((register & (0xFF00 >> shift)) | ((value & 0xFF) << shift));
    }

    private int RegisterField => (_state.ModRM >> 3) & 7;

    // The operand that the ModR/M byte's r/m field names.
    private ushort GetOperand()
    {
        if (!_state.HasMemory)
        {
            return _state.WholeRegister ? _state.Registers[_state.ModRM & 3] : GetRegister(_state.ModRM & 7);
        }

        ushort value = TakeOperand();
        if (_state.ReadCount != 0) { value = (ushort)_state.ReadResults; }
        return _state.WholeRegister ? value : (ushort)(value & Mask);
    }

    private void SetOperandValue(ushort value)
    {
        if (_state.HasMemory)
        {
            SetOperand(value);
        }
        else
        {
            SetRegister(_state.ModRM & 7, value);
        }
    }

    // Asks for the write of the memory operand, unless that has been done before the routine began. Its data can follow.
    private void WriteBack()
    {
        if (!_state.HasMemory) { return; }
        if (_state.WriteReserved)
        {
            _state.WriteReserved = false;
            return;
        }

        SetOffset(_state.EffectiveAddress);
        RequestMemory(isWrite: true);
    }

    private void SetSegment(int index, ushort value, bool isFromOperand = false)
    {
        if (index == CS)
        {
            _state.EarlierCodeSegment = _state.Segments[CS];
            _state.CodeSegmentClock = _state.ClockCount;
            _state.CodeSegmentFromOperand = isFromOperand;
        }

        _state.Segments[index] = value;
    }

    // Reads IP for an address to go to, which times the flush that follows.
    private ushort GetPointer()
    {
        _state.PointerClock = _state.ClockCount;
        return _state.InstructionPointer;
    }

    // What the direction flag adds to an index register.
    private int IndexStep
    {
        get
        {
            int size = _state.IsWord ? 2 : 1;
            return HasFlag(I8086Flags.Direction) ? -size : size;
        }
    }

    private void Advance(int index) => _state.Registers[index] += (ushort)IndexStep;

    // Loads the flags from a word, which the register shows in the next clock. MD changes only in a routine that 8080 code
    // called or that interrupted it.
    private void LoadFlags(ushort value)
    {
        I8086Flags mode = _state.ModeWritable ? (I8086Flags)value & V30Flags.Native : V30Flags.Native;
        _state.NewFlags = ((I8086Flags)value & AllFlags & ~V30Flags.Native) | mode;
        _state.HasNewFlags = true;
    }

    private ushort FlagsWord => (ushort)((ushort)_state.Flags | FixedFlags);
}
