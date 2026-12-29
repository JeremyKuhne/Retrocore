// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80186;

public sealed partial class I80186Processor<TBus>
{
    // What entering a handler takes from the end of the idle clocks that begin it to its first fetch (80C186XL User's
    // Manual, figure 2-27).
    private const int EntryClocks = 37;

    // Chooses the interrupt to take before the next instruction. NMI goes before INTR, and the trap comes after either,
    // at their handler's first instruction (80C186XL User's Manual, "Interrupt and Exception Priority").
    private void ChooseInterrupt()
    {
        if (_state.Operation is not (I80186Operation.None or I80186Operation.Halted)
            || !IsResumeDue
            || _state.Source != I80186InterruptSource.None)
        {
            return;
        }

        _state.Source = PendingInterrupt(_state.Held);
    }

    // "The CPU does not recognize interrupts during HOLD" (80C186XL User's Manual, "Interrupt Latency").
    private I80186InterruptSource PendingInterrupt(bool isHeld)
    {
        if (_state.InhibitAll) { return I80186InterruptSource.None; }
        if (_state.PendingNmi && !isHeld) { return I80186InterruptSource.NonMaskable; }
        if (!_state.InhibitMaskable
            && !isHeld
            && (_state.SampledSignals & I8086Signals.InterruptRequest) != 0
            && (_state.Registers.Flags & I8086Flags.InterruptEnable) != 0)
        {
            return I80186InterruptSource.Maskable;
        }

        return _state.PendingTrap ? I80186InterruptSource.Trap : I80186InterruptSource.None;
    }

    private void BeginInterrupt()
    {
        _state.Operation = I80186Operation.Interrupt;
        _state.FetchStopped = true;
        _state.HaltDue = false;
        _state.Locked = false;
        _state.InhibitAll = false;
        _state.InhibitMaskable = false;
        switch (_state.Source)
        {
            case I80186InterruptSource.NonMaskable:
                _state.PendingNmi = false;
                break;
            case I80186InterruptSource.Trap:
                _state.PendingTrap = false;
                break;
        }

        _state.UsesInternalVector = _state.HasInternalVectors;

        // This clock is the first of the idle ones.
        _spent = 1;
        Commit(0);
    }

    private void EnterInterrupt()
    {
        if (_state.Source != I80186InterruptSource.Maskable)
        {
            EnterHandler(_state.Source == I80186InterruptSource.Trap ? (byte)1 : (byte)2, 4, 5);
            return;
        }

        ushort type = 0;
        if (_state.UsesInternalVector)
        {
            // The type comes from the interrupt controller on the chip, without a bus cycle.
            if (_step < _state.StepCount)
            {
                type = _state.Log[_step++];
            }
            else
            {
                _bus.Read(
                    0,
                    new(I8086BusCycle.InterruptAcknowledge, IsWord: false, I8086Segment.Code, IsLocked: false),
                    out type);

                AddStep(type);
            }

            EnterHandler((byte)type, 4, 5);
            return;
        }

        // Two acknowledge cycles with two idle clocks between them, locked from the first to the second. The bus gives
        // the type in the second (figure 8-21).
        if (!SpendTo(5)
            || !Transfer(I8086BusCycle.InterruptAcknowledge, 0, I8086Segment.Code, word: false, ref type)
            || !Idle(2)
            || !Transfer(I8086BusCycle.InterruptAcknowledge, 0, I8086Segment.Code, word: false, ref type))
        {
            return;
        }

        _state.Locked = false;
        EnterHandler((byte)type, 5, 3);
    }

    // Takes an exception, which is also how the manuals describe it when a program makes an error: with the timing of
    // an interrupt that knows its type.
    private void TakeException(byte type) => EnterHandler(type, 5, 5);

    // INT, INT3 and INTO, which end some clocks after they begin.
    private void TakeSoftwareInterrupt(byte type, int clocks) =>
        EnterHandler(type, clocks - BusClocks - EntryClocks - _spent, 5);

    // Reads the vector, pushes the flags and the return address, and goes to the handler, idling some clocks before the
    // vector's first word and between the two.
    private void EnterHandler(byte type, int before, int between)
    {
        _state.FetchStopped = true;
        uint vector = (uint)type * 4;
        ushort offset = 0;
        ushort segment = 0;
        ushort flags = PackedFlags;
        if (!Idle(before)
            || !Transfer(I8086BusCycle.MemoryRead, vector, I8086Segment.Code, word: true, ref offset)
            || !Idle(between)
            || !Transfer(I8086BusCycle.MemoryRead, vector + 2, I8086Segment.Code, word: true, ref segment)
            || !Idle(4)
            || !Push(flags)
            || !Idle(3)
            || !Push(_state.Registers.Segments[CS])
            || !Push(_state.Registers.IP)
            || !Idle(5)
            || !Jump(segment, offset))
        {
            return;
        }

        _state.Registers.Flags &= ~(I8086Flags.Trap | I8086Flags.InterruptEnable);
        Finish(_spent + BusClocks);
    }
}
