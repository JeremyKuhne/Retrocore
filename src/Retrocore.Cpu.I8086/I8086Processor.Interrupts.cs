// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I8086;

public sealed partial class I8086Processor<TBus>
{
    // The steps of taking an interrupt that calls share.
    private const int InterruptPushSegment = 6;
    private const int InterruptJump = 7;

    // Samples the input lines at the end of a clock, so the next one acts on them.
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

    // An instruction that sets IF does so too late for an interrupt to be taken after it.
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
        BeginInterrupt(1);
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
        Enter(I8086Phase.Interrupt, 0, 6);
        BeginTaking();
    }

    private void BeginTaking()
    {
        _state.InstructionStart = _state.InstructionPointer;
        _state.HardwareInterrupt = true;
        _state.AtBoundary = true;
        ClearPrefixes();
    }

    // Reads the vector in this clock.
    private void StartInterrupt(int type)
    {
        _state.TemporaryA = (ushort)type;
        Enter(I8086Phase.Interrupt, 0, 1);
        Interrupt();
    }

    // Reads the vector, pushes the flags, CS and IP, and jumps. Calls join it to push CS and IP. TemporaryB and
    // TemporaryC are the new IP and CS.
    private void Interrupt()
    {
        switch (_state.Step)
        {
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
        switch (_state.Step)
        {
            case 0:
                Next(1);
                return;
            case 1:
                // The two acknowledge cycles follow each other as a word's halves do. The type comes with the second.
                _state.Locked = true;
                TrySuspend();
                Request(I8086BusCycle.InterruptAcknowledge, CS, 0, word: true, 0);
                return;
            default:
                _state.Locked = false;
                _state.TemporaryA = (ushort)(_state.Operand >> 8);
                Enter(I8086Phase.Interrupt, 0, 5);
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
                    Next(7);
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

                    Next(8);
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
                GoTo(2, 4);
                return;
        }
    }

    private void Halt()
    {
        const int Commit = 1;
        const int Wake = 2;

        if (_state.Phase == I8086Phase.Halted && _state.Step == Wake)
        {
            _state.Resuming = 2;
            AcceptInterruptRequest(1);
            return;
        }

        // Says so on the bus once it is free. An interrupt that comes before that keeps it from being said.
        bool halting = _state.Phase == I8086Phase.Halted;
        if (_state.Step == 0)
        {
            if (halting)
            {
                _state.Suspended = true;
                if (_state.NextCycle == I8086BusCycle.Fetch && _state.NextDelay > 1)
                {
                    _state.NextCycle = I8086BusCycle.None;
                }
            }

            if (_state.BusState is I8086BusState.Idle or I8086BusState.T4
                && !(_state.NextCycle == I8086BusCycle.Fetch && _state.NextDelay <= (halting ? 1 : 2)))
            {
                _state.Suspended = true;
                _state.NextCycle = I8086BusCycle.Halt;
                _state.NextDelay = 2;
                _state.Step = Commit;
            }
        }

        _state.Phase = I8086Phase.Halted;
        if (!halting) { return; }
        if (_state.PendingNmi || (_state.PendingTrap && !InterruptReady()))
        {
            _state.Resuming = 2;
            TryTakeInterrupt();
        }
        else if (InterruptReady())
        {
            _state.Step = Wake;
        }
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
