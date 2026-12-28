// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80286;

// The execution unit: how an operation runs step by step, and the steps it is made of. See I80286ExecutionState's remarks.
public sealed partial class I80286Processor<TBus>
{
    // The stages an operation commits.
    private const byte Repeating = 1;

    // The new task, after JMP, after CALL or an interrupt, and after IRET; and any of them with its registers loaded.
    private const byte InNewTask = 2;
    private const byte InNestedTask = 3;
    private const byte InResumedTask = 4;
    private const byte WithTaskState = 5;

    // What the code that runs an operation keeps only while it runs: every clock starts it afresh.
    private int _step;
    private bool _ended;
    private bool _suspended;
    private bool _faulted;
    private bool _locked;
    private bool _halts;
    private int _finishClocks;
    private bool _inhibitsAll;
    private bool _inhibitsMaskable;
    private byte _faultVector;
    private int _faultError;
    private int _faultClocks;

    private const int NoError = -1;

    // The clocks from an exception to the request for its handler's first push, as the captures show them.
    private const int FaultClocks = 17;
    private const int InvalidOpcodeClocks = 4;

    private void RunExecution()
    {
        _state.Wait = I80286Wait.None;
        if (_state.Operation is I80286Operation.Instruction or I80286Operation.Interrupt)
        {
            _state.Registers = _state.Checkpoint;
            _step = 0;
        }
        else
        {
            if (_state.Source == I80286InterruptSource.None && !InstructionReady(_state.ClockCount)) { return; }
            BeginOperation();
        }

        _suspended = false;
        _faulted = false;
        _locked = false;
        _halts = false;
        _inhibitsAll = false;
        _inhibitsMaskable = false;
        _finishClocks = 1;

        // The single step, the interrupts from outside, the 80287's and those for its absence are external events.
        // Possible follow-up: EXT is set only while an external event is served, as the 80286 Programmer's Reference Manual
        // says (section 9.6). SPK286 (section 7) measured an Intel N80286-12 setting it for a fault during the delivery of
        // an internal exception too, and leaving it clear only for INT n, INT3, INTO and BOUND.
        _external = _state.Operation == I80286Operation.Interrupt
            && (_state.Source > I80286InterruptSource.Exception || _state.Vector is 7 or 9 or 16) ? 1 : 0;

        if (_state.Stage >= InNewTask)
        {
            ContinueTask();
        }
        else if (_state.Operation == I80286Operation.Interrupt)
        {
            EnterInterrupt();
        }
        else
        {
            _state.Registers.IP = (ushort)(_state.Instruction.Start + _state.Instruction.Length);
            Execute();
        }

        if (_faulted)
        {
            BeginFault();
        }
        else if (!_suspended)
        {
            EndOperation();
        }
    }

    private bool InstructionReady(ulong clock) =>
        _state.Operation == I80286Operation.None
            && _state.DecodedCount != 0
            && _state.Decoded[_state.DecodedHead].ReadyClock <= clock;

    // Starts the chosen interrupt or takes the ready instruction.
    private void BeginOperation()
    {
        if (_state.Source != I80286InterruptSource.None)
        {
            _state.LeavesShutdown = _state.Operation == I80286Operation.ShutDown;
            _state.ShutdownRequested = false;
            _state.Operation = I80286Operation.Interrupt;
            _state.HasErrorCode = false;
            switch (_state.Source)
            {
                case I80286InterruptSource.Trap:
                    _state.Vector = 1;
                    break;
                case I80286InterruptSource.NonMaskable:
                    _state.Vector = 2;
                    _state.PendingNmi = false;
                    _state.NmiMasked = true;
                    break;
            }

            _state.PendingTrap = false;
            _state.Trapping = false;
        }
        else
        {
            _state.Instruction = _state.Decoded[_state.DecodedHead];
            _state.DecodedHead = (byte)((_state.DecodedHead + 1) & I80286InstructionQueue.Mask);
            _state.DecodedCount--;
            _state.Operation = I80286Operation.Instruction;
            _state.Trapping = (_state.Registers.Flags & I80286Flags.Trap) != 0;
        }

        _state.Interrupted = false;
        _state.InhibitAll = false;
        _state.InhibitMaskable = false;
        Commit(0);
    }

    private void EndOperation()
    {
        _ended = true;
        ReleaseBus();
        _state.LeavesShutdown = false;
        if (_state.Operation == I80286Operation.Interrupt) { _state.Source = I80286InterruptSource.None; }
        _state.Operation = _halts ? I80286Operation.Halted : I80286Operation.None;
        _state.ResumeClock = _state.ClockCount + (ulong)_finishClocks;
        _state.PendingTrap = _state.Trapping && !_inhibitsAll;
        _state.InhibitAll = _inhibitsAll;
        _state.InhibitMaskable = _inhibitsMaskable;
        _state.StepCount = 0;
    }

    // Puts the registers back and starts entering the exception's handler. An exception while entering another's is a
    // double fault, and one while entering the double fault's, or the NMI's that would end a shutdown, shuts the processor
    // down (80286 Programmer's Reference Manual, section 9.6.2). TF still traps, at the handler's first instruction (appendix C, item 12).
    // Possible follow-up: SPK286 (section 10) says that on an Intel N80286-12 a faulting instruction doesn't trap as well.
    private void BeginFault()
    {
        // The data of a read that is still on its way is no longer for anyone.
        _state.Request.Step = I80286BusOperation.NoStep;
        _state.Next.Step = I80286BusOperation.NoStep;
        _state.Current.Step = I80286BusOperation.NoStep;
        ReleaseBus();
        _state.Registers = _state.Checkpoint;
        _state.StepCount = 0;
        _state.DecodeStopped = true;
        _state.FetchStopped = true;
        bool nested = _state.Operation == I80286Operation.Interrupt && _state.Source == I80286InterruptSource.Exception;
        if (_state.LeavesShutdown || (nested && _state.Vector == DoubleFault))
        {
            _state.Operation = I80286Operation.ShutDown;
            _state.Source = I80286InterruptSource.None;
            _state.PendingTrap = false;
            _state.Trapping = false;
            _state.LeavesShutdown = false;
            _state.ShutdownRequested = true;
            return;
        }

        if (nested && _state.Vector is 0 or (>= 10 and <= 13))
        {
            _faultVector = DoubleFault;
            _faultError = IsProtected ? 0 : NoError;
        }

        _state.Operation = I80286Operation.Interrupt;
        _state.Source = I80286InterruptSource.Exception;
        _state.Vector = _faultVector;
        _state.HasErrorCode = IsProtected && _faultError != NoError;
        _state.ErrorCode = (ushort)_faultError;
        _state.ResumeClock = _state.ClockCount + (ulong)_faultClocks;
        Commit(0);
    }

    // Chooses the interrupt to take before the next instruction, in the order of the Programmer's Reference Manual's table
    // 9-4.
    private void ChooseInterrupt()
    {
        bool waiting = _state.Operation is I80286Operation.Halted or I80286Operation.ShutDown;
        if (!waiting && !IsInstructionBoundary) { return; }
        _state.Source = PendingInterrupt();

        // An instruction that repeats stops because of INTR a few clocks before this, and that decides it: a board that
        // takes INTR away in between answers the acknowledge cycles as it can.
        if (_state.Source == I80286InterruptSource.None && _state.Interrupted)
        {
            _state.Source = I80286InterruptSource.Maskable;
        }
    }

    private I80286InterruptSource PendingInterrupt()
    {
        if (_state.Operation == I80286Operation.ShutDown)
        {
            return _state.PendingNmi && !_state.NmiMasked
                ? I80286InterruptSource.NonMaskable
                : I80286InterruptSource.None;
        }

        if (_state.InhibitAll) { return I80286InterruptSource.None; }
        if (_state.PendingTrap) { return I80286InterruptSource.Trap; }
        if (_state.PendingNmi && !_state.NmiMasked) { return I80286InterruptSource.NonMaskable; }
        return !_state.InhibitMaskable
            && (_state.SampledSignals & I80286Signals.InterruptRequest) != 0
            && (_state.Registers.Flags & I80286Flags.InterruptEnable) != 0
                ? I80286InterruptSource.Maskable
                : I80286InterruptSource.None;
    }

    // Makes what the operation has done so far permanent. Its steps start again from here.
    private void Commit(byte stage)
    {
        _state.Checkpoint = _state.Registers;
        _state.Stage = stage;
        _state.StepCount = 0;
        _state.DataStep = 0;
        _step = 0;
    }

    // Ends an iteration of an instruction that waits or repeats, and reports whether it goes on. An interrupt comes
    // between iterations, and returns to the instruction's first byte.
    private bool Repeat(int clocks)
    {
        ushort next = _state.Registers.IP;
        _state.Registers.IP = _state.Instruction.Start;
        Commit(Repeating);
        if (_state.Trapping || PendingInterrupt() != I80286InterruptSource.None)
        {
            _state.Interrupted = true;
            Finish(clocks);
            return false;
        }

        // The next iteration starts afresh, so waiting for it isn't a step.
        _state.Registers.IP = next;
        if (clocks == 0) { return true; }
        _state.ResumeClock = _state.ClockCount + (ulong)clocks;
        return Suspend();
    }

    private bool Suspend()
    {
        _suspended = true;
        return false;
    }

    private bool Fault(byte vector, int error = NoError, int clocks = FaultClocks)
    {
        _faulted = true;
        _faultVector = vector;
        _faultError = error;
        _faultClocks = clocks;
        return false;
    }

    private bool InvalidOpcode() => Fault(6, clocks: InvalidOpcodeClocks);

    // The clocks from here to the end of the instruction.
    private void Finish(int clocks) => _finishClocks = clocks;

    private bool Pause(int clocks)
    {
        if (clocks <= 0) { return true; }
        if (_step < _state.StepCount)
        {
            _step++;
            return true;
        }

        AddStep();
        _state.ResumeClock = _state.ClockCount + (ulong)clocks;
        return Suspend();
    }

    private void AddStep()
    {
        _state.Log[_state.StepCount++] = 0;
        _step++;
    }

    // Asks for a bus cycle, or for two when it moves a word at an odd address. The bus unit holds one request, so a
    // second waits for it to take the first.
    private bool Post(
        I80286BusCycle cycle,
        uint address,
        bool word,
        ushort value = 0,
        bool latched = false,
        I80286Lock locks = I80286Lock.None,
        bool isRead = false)
    {
        if (_step < _state.StepCount)
        {
            _step++;
            return true;
        }

        if (_state.Request.Cycle != I80286BusCycle.None)
        {
            _state.Wait = I80286Wait.Request;
            return Suspend();
        }

        bool split = word && (address & 1) != 0;
        bool locked = locks == I80286Lock.Automatic || (_locked && locks == I80286Lock.Continues);
        _state.Request = new()
        {
            Cycle = cycle,
            Address = address,
            Value = value,
            IsWord = word && !split,
            IsLowHalf = split,
            IsLocked = split ? locked || (_locked && locks == I80286Lock.Ends) : locked,
            IsHighHalfLocked = locked,
            WritesLatch = latched,
            Step = isRead ? (byte)_step : I80286BusOperation.NoStep
        };

        AddStep();
        return true;
    }

    // Asks for a read, whose data Take gives.
    private bool PostRead(uint address, bool word, out int step, I80286Lock locks = I80286Lock.None)
    {
        step = _step;
        return Post(I80286BusCycle.MemoryRead, address, word, locks: locks, isRead: true);
    }

    private bool Take(int step, out ushort value)
    {
        if (_state.DataStep > step)
        {
            value = _state.Log[step];
            return true;
        }

        value = 0;
        _state.Wait = I80286Wait.Data;
        _state.WaitStep = (byte)step;
        return Suspend();
    }

    private bool ReadPhysical(uint address, bool word, out ushort value, I80286Lock locks = I80286Lock.None)
    {
        value = 0;
        return PostRead(address & AddressMask, word, out int step, locks) && Take(step, out value);
    }

    // Waits for the bus unit to take the last request, and some clocks more.
    private bool Settle(int clocks)
    {
        if (_step < _state.StepCount)
        {
            _step++;
        }
        else if (_state.Request.Cycle != I80286BusCycle.None)
        {
            _state.Wait = I80286Wait.Request;
            return Suspend();
        }
        else
        {
            AddStep();
        }

        return Pause(clocks);
    }

    // Goes to an offset in the code segment: the bus unit starts fetching there.
    private void Jump(ushort offset)
    {
        _state.Registers.IP = offset;
        if (_step < _state.StepCount)
        {
            _step++;
            return;
        }

        AddStep();
        FlushQueue(offset);
    }

    private uint Physical(int segment, ushort offset) => _state.Registers.Segments[segment].Base + offset & AddressMask;

    // Checks an access against its segment's kind and limit. Real mode's segments fail only for a word at $FFFF.
    private bool CheckAccess(int segment, ushort offset, bool word, bool writes)
    {
        return CheckAccess(_state.Registers.Segments[segment], segment == SS, offset, word, writes);
    }

    private bool CheckAccess(
        in I80286SegmentRegister register,
        bool isStack,
        ushort offset,
        bool word,
        bool writes)
    {
        int last = word ? offset + 1 : offset;
        bool inside = (register.Access & 0x0C) == 0x04
            ? offset > register.Limit && last <= 0xFFFF
            : last <= register.Limit;

        bool isCode = (register.Access & 0x08) != 0;
        bool allows = register.IsValid && (writes ? !isCode && (register.Access & 2) != 0 : !isCode || (register.Access & 2) != 0);
        if (inside && allows) { return true; }

        // The bus unit finds the fault, once it is done with the request before.
        if (_state.Request.Cycle != I80286BusCycle.None
            || _state.Next.Cycle is not (I80286BusCycle.None or I80286BusCycle.Fetch))
        {
            return Suspend();
        }

        return Fault(isStack && IsProtected ? StackFault : GeneralProtection, 0);
    }

    private bool PostSegmentRead(
        int segment,
        ushort offset,
        bool word,
        out int step,
        I80286Lock locks = I80286Lock.None)
    {
        step = 0;
        return CheckAccess(segment, offset, word, writes: false)
            && PostRead(Physical(segment, offset), word, out step, locks);
    }

    private bool ReadSegment(
        int segment,
        ushort offset,
        bool word,
        out ushort value,
        I80286Lock locks = I80286Lock.None)
    {
        value = 0;
        return PostSegmentRead(segment, offset, word, out int step, locks) && Take(step, out value);
    }

    private bool WriteSegment(
        int segment,
        ushort offset,
        bool word,
        ushort value,
        I80286Lock locks = I80286Lock.None,
        bool latched = false) =>
            CheckAccess(segment, offset, word, writes: true)
                && Post(I80286BusCycle.MemoryWrite, Physical(segment, offset), word, value, latched, locks);

    // Possible follow-up: in real mode PUSH with SP = 1 shuts the processor down, as the 80286 Programmer's Reference
    // Manual says, because SP is still 1 when interrupt 13 pushes its frame. SPK286 (section 6.1) says an Intel
    // N80286-12 leaves SP at $FFFF, which gives that frame room.
    private bool Push(ushort value, I80286Lock locks = I80286Lock.None)
    {
        ushort pointer = (ushort)(_state.Registers.Words[SP] - 2);
        if (!WriteSegment(SS, pointer, word: true, value, locks)) { return false; }
        _state.Registers.Words[SP] = pointer;
        return true;
    }

    // Asks for the word on top of the stack, and pops it.
    private bool PostPop(out int step, I80286Lock locks = I80286Lock.None)
    {
        if (!PostStackRead(0, out step, locks)) { return false; }
        _state.Registers.Words[SP] += 2;
        return true;
    }

    // Asks for a word on the stack, some bytes above SP.
    private bool PostStackRead(int offset, out int step, I80286Lock locks = I80286Lock.None) =>
        PostSegmentRead(SS, (ushort)(_state.Registers.Words[SP] + offset), word: true, out step, locks);

    private bool Pop(out ushort value, I80286Lock locks = I80286Lock.None)
    {
        value = 0;
        return PostPop(out int step, locks) && Take(step, out value);
    }
}
