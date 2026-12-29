// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.V30;

public sealed partial class V30Processor<TBus>
{
    // What an instruction's end leads to is decided once, up to three clocks before the end: when the last step but one
    // finds the next opcode in the queue, or as soon as an interrupt is there to be taken.

    // Whether something is there to end HLT.
    private bool IsWaking =>
        _state.HaltWake != 0 || HasIntr || _state.PendingNmi || _state.PendingTrap;

    private bool IsInterruptChosen => _state.HasBoundary && _state.Boundary != V30Interrupt.None;

    // Whether the next clock runs the first step of an interrupt, so that the boundary before it is now.
    private bool IsInterruptNext =>
        IsInterruptChosen
            && !_state.InInstruction
            && !_state.Halted
            && !_state.InhibitInterrupts
            && _state.ClockCount != _state.BoundaryClock;

    private bool HasIntr => (_state.SampledSignals & I8086Signals.InterruptRequest) != 0;

    private bool HasFlag(I8086Flags flag) => (_state.Flags & flag) != 0;

    // NMI is latched on its rising edge.
    private void SampleSignals()
    {
        if (_state.Signals == _state.SampledSignals) { return; }
        I8086Signals asserted = _state.Signals & ~_state.SampledSignals;
        _state.SampledSignals = _state.Signals;
        if ((asserted & I8086Signals.Reset) != 0) { ResetState(); }
        if ((asserted & I8086Signals.NonMaskableInterrupt) != 0) { _state.PendingNmi = true; }
    }

    private void ChooseBoundary(bool canDecode)
    {
        if (_state.HasBoundary || _state.InhibitInterrupts) { return; }
        V30Interrupt interrupt = ChooseInterrupt(_state.SampledNmi, HasIntr, _state.InstructionTrap);
        if (interrupt != V30Interrupt.None || canDecode) { SetBoundary(interrupt); }
    }

    private void SetBoundary(V30Interrupt interrupt)
    {
        _state.HasBoundary = true;
        _state.Boundary = interrupt;
        _state.BoundaryTrap = (_state.DecodeFlags & I8086Flags.Trap) != 0;
        _state.BoundaryClock = _state.ClockCount;
    }

    private V30Interrupt ChooseInterrupt(bool hasNmi, bool hasIntr, bool hasTrap) =>
        hasNmi
            ? V30Interrupt.NonMaskable
            : hasIntr && _state.BoundaryAllowsIntr && (_state.DecodeFlags & I8086Flags.InterruptEnable) != 0
                ? V30Interrupt.Maskable
                : hasTrap ? V30Interrupt.Trap : V30Interrupt.None;

    // The interrupt to take between instructions. HLT sees the lines as they are, and the others as they were a clock
    // earlier.
    private V30Interrupt DueInterrupt(bool hasTrap) =>
        _state.Halted && !hasTrap
            ? ChooseInterrupt(_state.PendingNmi, HasIntr, hasTrap: false)
            : _state.HasBoundary
                ? _state.Boundary
                : ChooseInterrupt(_state.EarlierNmi, _state.SampledIntr, hasTrap);

    // Whether TF, as the choice of this instruction found it, traps after it. The 8080's instructions are not trapped.
    private bool StartsTrap =>
        HasFlag(V30Flags.Native)
            && (_state.HasBoundary ? _state.BoundaryTrap : (_state.DecodeFlags & I8086Flags.Trap) != 0);

    // Whether a repeated string instruction or WAIT stops for an interrupt.
    private bool IsInterruptPending =>
        !_state.InhibitInterrupts
            && (_state.InstructionTrap
                || _state.SampledNmi
                || (HasIntr && HasFlag(I8086Flags.InterruptEnable)));

    // Begins an interrupt that was not yet chosen for certain when the last clock ended, or wakes the processor, and
    // reports whether the interrupt's routine has to wait a clock because it was only just chosen.
    private bool TryBeginInterrupt()
    {
        if (_state.InInstruction || (_state.Halted && !CanLeaveHalt())) { return false; }
        bool waits = false;
        if (!_state.InhibitInterrupts)
        {
            V30Interrupt interrupt = DueInterrupt(_state.PendingTrap);
            if (interrupt != V30Interrupt.None)
            {
                waits = !_state.HasBoundary || _state.ClockCount - _state.BoundaryClock == 1;
                BeginInterrupt(interrupt);
            }
        }

        // INTR wakes the processor even when IF is clear, and it goes on after HLT.
        if (_state.Halted && _state.HaltResume != 0)
        {
            _state.Halted = false;
            _state.Suspended = false;
        }

        return waits;
    }

    private void BeginInterrupt(V30Interrupt interrupt)
    {
        _state.LockHeld = false;
        ClearInstruction();
        _state.InstructionStart = _state.InstructionPointer;
        _state.InInstruction = true;
        _state.AtBoundary = !_state.Halted;
        _state.IsStarting = false;
        _state.HardwareInterrupt = true;
        _state.BoundaryAllowsIntr = true;

        // TF as it is now, so that a trap comes before the first instruction of the interrupt's routine.
        _state.InstructionTrap = interrupt != V30Interrupt.Trap && StartsTrap;
        _state.IsNative = true;
        _state.PendingTrap = false;
        _state.HasBoundary = false;
        if (interrupt == V30Interrupt.NonMaskable)
        {
            _state.PendingNmi = false;
            _state.SampledNmi = false;
            _state.EarlierNmi = false;
        }

        _state.Halted = false;
        _state.IsWord = true;
        _state.Phase = V30Phase.Execute;
        _state.Routine = interrupt switch
        {
            V30Interrupt.Trap => V30Routine.Trap,
            V30Interrupt.NonMaskable => V30Routine.NonMaskable,
            _ => V30Routine.Maskable
        };
    }

    // HLT. Prefetches already chosen still run, and then the bus unit announces it once.
    private void Halt()
    {
        _state.Halted = true;
        if (!_state.InstructionTrap) { _state.HaltAnnouncement = _state.ClockCount + 2; }
        bool isArriving = _state.ArrivingBytes != 0 && !IsCycleRunning;
        bool isNextReady = _state.IdleClocks == 0 && _state.FetchDelay == 0;
        _state.HaltFetches = (byte)(isArriving && !isNextReady ? 1 : 3);
        _state.HaltResume = 0;
        _state.HaltWake = 0;
        EndInstruction();
        SampleWake(_state.EarlierNmi, hasNmi: _state.EarlierNmi);
    }

    // Looks for what wakes the processor: a trap, an NMI, or INTR even with IF clear. INTR starts the bus unit again, later
    // when it finds a bus cycle in its last clocks.
    private void SampleWake(bool sampledNmi, bool hasNmi)
    {
        if (HasIntr && _state.HaltResume == 0)
        {
            _state.HaltNmiWait = _state.PendingNmi
                && !sampledNmi
                && !HasFlag(I8086Flags.InterruptEnable)
                && !_state.PendingTrap;

            bool isInData = _state.BusState == I8086BusState.T2
                || (_state.BusState is (I8086BusState.T3 or I8086BusState.Wait) && !_state.IsLastDataClock);

            _state.HaltResume = (byte)(isInData
                ? 3
                : IsLastDataTime || (_state.IdleClocks == 0 && !IsCycleRunning) ? 2 : 1);
        }

        if (_state.HaltResume == 0 && !_state.PendingTrap && !_state.PendingNmi) { return; }

        // An NMI that has only just come takes a clock more.
        bool isKnown = _state.HaltResume != 0 || _state.PendingTrap || hasNmi;
        ulong wake = _state.ClockCount + (isKnown ? 2UL : 3UL);
        if (_state.HaltWake == 0 || wake < _state.HaltWake) { _state.HaltWake = wake; }
    }

    private bool CanLeaveHalt()
    {
        if (!_state.PendingTrap) { SampleWake(_state.SampledNmi, hasNmi: false); }
        if (_state.HaltWake == 0 || _state.ClockCount < _state.HaltWake) { return false; }
        if (_state.HaltResume == 0) { return true; }
        _state.HaltAnnouncement = 0;
        _state.HaltFetches = 0;
        if (_state.Suspended)
        {
            _state.Suspended = false;

            // Fetched bytes still on their way can give back a clock when they leave the queue nearly empty.
            int delay = _state.HaltResume;
            if (delay > 1 && _state.ArrivingBytes != 0 && _state.QueueCount + _state.ArrivingBytes < 3) { delay--; }
            _state.FetchDelay = (byte)Math.Max(_state.FetchDelay, delay);
        }

        // With an NMI at the same time and nothing in the queue, the NMI waits for a clock.
        if (_state.HaltNmiWait && VisibleBytes == 0)
        {
            _state.HaltNmiWait = false;
            return false;
        }

        return true;
    }

    // HLT's bus cycle: four clocks that say so and move nothing, which any other bus cycle cuts short.
    private void ShowHalt()
    {
        if (_state.HaltAnnouncement != 0 && _state.ClockCount >= _state.HaltAnnouncement && _state.IdleClocks != 0)
        {
            _state.HaltAnnouncement = 0;
            _state.HaltState = I8086BusState.T1;
            return;
        }

        _state.HaltState = _state.HaltState switch
        {
            I8086BusState.T1 => I8086BusState.T2,
            I8086BusState.T2 => I8086BusState.T3,
            I8086BusState.T3 => I8086BusState.T4,
            _ => I8086BusState.Idle
        };
    }
}
