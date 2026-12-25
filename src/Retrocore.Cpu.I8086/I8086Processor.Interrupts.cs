// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I8086;

public sealed partial class I8086Processor<TBus>
{
    // The steps of taking an interrupt that calls share.
    private const int InterruptPushSegment = 6;
    private const int InterruptJump = 7;

    // The step that leads to reading the vector.
    private const int InterruptEntry = 9;

    // The type of the interrupt TF makes.
    private const int TrapType = 1;

    // The step of a halted processor that an interrupt request has woken.
    private const int HaltWake = 2;

    // Samples the input lines at the start of a clock, which acts on them.
    private void SampleSignals()
    {
        if (_state.RisingNmi)
        {
            // NMI has to stay high for a second clock.
            _state.RisingNmi = false;
            _state.PendingNmi |= (_state.Signals & I8086Signals.NonMaskableInterrupt) != 0;
        }

        if (_state.Signals == _state.SampledSignals) { return; }
        I8086Signals asserted = _state.Signals & ~_state.SampledSignals;
        _state.RisingNmi = (asserted & I8086Signals.NonMaskableInterrupt) != 0;
        _state.SampledSignals = _state.Signals;
        if ((asserted & I8086Signals.Reset) != 0) { ResetState(); }
    }

    private bool InterruptReady() =>
        _state.PendingNmi
            || ((_state.SampledSignals & I8086Signals.InterruptRequest) != 0
                && (_state.Flags & I8086Flags.InterruptEnable) != 0);

    private void SetInterruptEnable(bool value)
    {
        DelayInterrupts(value);
        SetFlag(I8086Flags.InterruptEnable, value);
    }

    // STI and POPF set IF too late for an interrupt to be taken after it.
    private void DelayInterrupts(bool enable) =>
        _state.InterruptsDelayed = enable && (_state.Flags & I8086Flags.InterruptEnable) == 0;

    // Takes a hardware interrupt or a trap in place of the next instruction.
    private bool TryTakeInterrupt()
    {
        if (_state.InhibitInterrupts) { return false; }
        if (_state.PendingNmi)
        {
            _state.PendingNmi = false;
            BeginInterrupt(2);
            _state.PendingTrap = (_state.Flags & I8086Flags.Trap) != 0;
            return true;
        }

        if (!_state.InterruptsDelayed
            && (_state.SampledSignals & I8086Signals.InterruptRequest) != 0
            && (_state.Flags & I8086Flags.InterruptEnable) != 0)
        {
            AcceptInterruptRequest(0);
            return true;
        }

        if (!_state.PendingTrap) { return false; }
        BeginInterrupt(TrapType);
        _state.PendingTrap = false;
        return true;
    }

    private void AcceptInterruptRequest(int step)
    {
        Enter(I8086Phase.Acknowledge, step, 1);
        _state.PendingTrap = (_state.Flags & I8086Flags.Trap) != 0;
        BeginTaking();
    }

    private void BeginInterrupt(int type)
    {
        _state.TemporaryA = (ushort)type;
        Enter(I8086Phase.Interrupt, InterruptEntry, 4);
        BeginTaking();
    }

    private void BeginTaking()
    {
        _state.InstructionStart = _state.InstructionPointer;
        _state.HardwareInterrupt = true;
        _state.IsStarting = false;
        _state.AtBoundary = true;
        ClearPrefixes();
    }

    // Interrupts from within an instruction.
    private void StartInterrupt(int type)
    {
        _state.TemporaryA = (ushort)type;
        Enter(I8086Phase.Interrupt, InterruptEntry, 1);
        Interrupt();
    }

    // Reads the vector, pushes the flags, CS and IP, and jumps. Calls join it to push CS and IP. TemporaryB and
    // TemporaryC are the new IP and CS.
    private void Interrupt()
    {
        switch (_state.Step)
        {
            case InterruptEntry:
                // The 8086 that was captured stops prefetching and waits for the bus before it reads the vector. The 8088
                // does neither.
                if (!_wide)
                {
                    GoTo(0, 2);
                }
                else if (TrySuspend())
                {
                    GoTo(0, 3);
                }

                return;
            case 0:
                ReadVector(_state.TemporaryA * 4);
                return;
            case 1:
                _state.TemporaryB = _state.Operand;
                Next(1);
                return;
            case 2:
                ReadVector((_state.TemporaryA * 4) + 2);
                return;
            case 3:
                _state.TemporaryC = _state.Operand;
                TrySuspend();
                Next(2);
                return;
            case 4:
                Push((ushort)_state.Flags | FixedFlags);
                _state.Flags &= ~(I8086Flags.InterruptEnable | I8086Flags.Trap);
                return;
            case 5:
                Next(5);
                return;
            case InterruptPushSegment:
                Push(_state.Segments[CS], CallsWithWords);
                _state.Delay = 4;
                return;
            case InterruptJump:
                _state.TemporaryA = _state.InstructionPointer;
                _state.Segments[CS] = _state.TemporaryC;
                FlushQueue(_state.TemporaryB);
                Next(3);
                return;
            default:
                Push(_state.TemporaryA, CallsWithWords);
                _state.Phase = I8086Phase.FirstByte;
                return;
        }
    }

    private bool CallsWithWords => _state.HardwareInterrupt || _state.Opcode != 0xFE;

    private void ReadVector(int address)
    {
        Read(CS, address, word: true);
        _state.RequestBase = 0;
    }

    private void Acknowledge()
    {
        const int First = 1;
        const int Between = 2;
        const int Second = 3;
        const int Acknowledged = 4;

        switch (_state.Step)
        {
            case First:
                _state.Suspended = true;

                // The 8088's two acknowledge cycles follow each other as a word's halves do; the 8086's stand apart.
                RequestAbsolute(I8086BusCycle.InterruptAcknowledge, 0, word: !_wide);
                if (!_wide) { _state.Step = Acknowledged; }
                return;
            case Second:
                RequestAbsolute(I8086BusCycle.InterruptAcknowledge, 0, word: false);
                return;
            case 0 or Between:
                Next(1);
                return;
            default:
                // The type comes with the second.
                _state.TemporaryA = _wide ? (byte)_state.Operand : (ushort)(_state.Operand >> 8);
                Enter(I8086Phase.Interrupt, 0, _wide ? 3 : 5);
                return;
        }
    }

    private void SoftwareInterrupt(byte opcode)
    {
        switch (opcode)
        {
            case 0xCC:
                if (_state.Step == 0)
                {
                    Next(5);
                    return;
                }

                StartInterrupt(3);
                return;
            case 0xCE:
                if (_state.Step == 0)
                {
                    if ((_state.Flags & I8086Flags.Overflow) == 0)
                    {
                        Finish(3);
                        return;
                    }

                    Next(6);
                    return;
                }

                StartInterrupt(4);
                return;
            default:
                if (_state.Step == 2)
                {
                    StartInterrupt(_state.TemporaryB);
                    return;
                }

                if (!TryTakeImmediate(word: false, out int type)) { return; }
                _state.TemporaryB = (ushort)type;
                GoTo(2, _wide ? 3 : 2);
                return;
        }
    }

    private void Halt()
    {
        AnnounceHalt(halted: false);
        _state.Phase = I8086Phase.Halted;
    }

    // Whether a halted processor goes on by itself.
    private bool IsWaking =>
        _state.Step == HaltWake || _state.RisingNmi || _state.PendingTrap || InterruptReady();

    private void Halted()
    {
        if (_state.Step == HaltWake)
        {
            _state.Resuming = 2;
            AcceptInterruptRequest(1);
            return;
        }

        if (_state.Step == 0) { AnnounceHalt(halted: true); }
        if (_state.PendingNmi || (_state.PendingTrap && !InterruptReady()))
        {
            _state.Resuming = 2;
            TryTakeInterrupt();
        }
        else if (InterruptReady())
        {
            _state.Step = HaltWake;
        }
    }

    // Stops prefetching and says so on the bus once it is free. An interrupt that comes before that keeps it from being
    // said. In its first clock HLT does not yet stop a prefetch that would begin two clocks later.
    private void AnnounceHalt(bool halted)
    {
        const int Announced = 1;

        bool fetches = _state.NextCycle == I8086BusCycle.Fetch && _state.NextDelay <= (halted ? 1 : 2);
        if (halted)
        {
            _state.Suspended = true;
            if (!fetches) { _state.NextCycle = I8086BusCycle.None; }
        }

        bool held = _state.Held || _state.HoldDelay != 0;
        if (fetches || held || _state.BusState is not (I8086BusState.Idle or I8086BusState.T4)) { return; }
        _state.Suspended = true;
        _state.NextCycle = I8086BusCycle.Halt;
        _state.NextDelay = 2;
        _state.Step = Announced;
    }

    // Looks at TEST every five clocks, and for an interrupt between those. An interrupt returns to the instruction, but
    // not to its prefixes.
    private void WaitForTest()
    {
        const int Test = 1;
        const int Look = 2;
        const int Suspend = 3;

        switch (_state.Step)
        {
            case 0:
                Next(1);
                return;
            case Test:
                if ((_state.SampledSignals & I8086Signals.Busy) == 0)
                {
                    Finish(2);
                    return;
                }

                Next(2);
                return;
            case Look:
                if (InterruptReady() || _state.PendingTrap)
                {
                    Next(2);
                    return;
                }

                GoTo(Test, 3);
                return;
            case Suspend:
                if (TrySuspend()) { Next(4); }
                return;
            default:
                FlushQueue(_state.InstructionPointer - 1);
                Finish(0);
                return;
        }
    }
}
