// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M6800;

/// <content>Sleeping while the firmware waits in a loop.</content>
public sealed partial class M6801Microcomputer<TBus, TPins>
{
    // DEX; BNE to it: a delay, 6 cycles a turn.
    private const int CountdownCycles = 6;
    private M6801IdleLoop? _idle;

    /// <summary>
    ///  Lets the processor sleep, from an instruction boundary, while its firmware waits in a loop: one whose turns leave
    ///  the registers and the internal RAM as they were, and only look at the pins, or a delay in the internal ROM
    ///  that counts the index register down. It wakes before the timer's or the SCI's next event, when a pin the loop looks at has changed, and
    ///  when something looks at the chip or changes it, and has then done what it would have done awake.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The external bus must call <see cref="ForgetLoop"/> for a write that changes something, and for a read that
    ///   changes something or can give another value the next time. It takes serial input that tells of its changes
    ///   (<see cref="IM6801Pins.TrySubscribeSerialInput"/>), and otherwise this does nothing. It does nothing on an HD6301
    ///   either, whose delays take other cycles.
    ///  </para>
    /// </remarks>
    public void AllowSleep()
    {
        if (_events is not null && !_isHd6301) { _idle ??= new(); }
    }

    /// <summary>
    ///  Starts looking for a loop again, as the firmware did something that a turn of one need not repeat.
    /// </summary>
    public void ForgetLoop() => _idle?.IsMarked = false;

    // Runs what was slept through, for a look at the chip.
    private void Wake()
    {
        if (_idle is { IsAsleep: true } idle) { CatchUp(idle); }
    }

    // Runs what was slept through, before a change to the chip.
    private void WakeForChange()
    {
        Wake();
        ForgetLoop();
    }

    // The processor, once what it slept through has run.
    private M6800Processor<M6801InternalBus<TBus, TPins>> Awake
    {
        get
        {
            Wake();
            return _cpu;
        }
    }

    // Callers can keep a part of the chip and use it later without going through the chip.
    private void StayAwake()
    {
        Wake();
        _idle = null;
    }

    /// <summary>
    ///  Runs one E cycle, as <see cref="StepCycle"/> does, or sleeps through it if <see cref="AllowSleep"/> lets it.
    /// </summary>
    public void StepOrSleep()
    {
        if (_idle is not { } idle || _events is not { } events)
        {
            StepCycle();
            return;
        }

        if (idle.IsAsleep)
        {
            if (idle.Remaining != 0 && events.Quiet != 0 && Stepped is null && PinsAreSame(idle))
            {
                idle.Remaining--;
                idle.Slept++;
                return;
            }

            CatchUp(idle);
        }
        else if (_cpu.IsInstructionBoundary && events.Quiet > 1 && Stepped is null && TrySleep(idle, events))
        {
            idle.IsAsleep = true;
            idle.IsMarked = false;
            idle.Quiet = events.Quiet;
            idle.Slept = 1;
            idle.Remaining--;
            return;
        }

        // An event can change what the firmware has already looked at in this turn.
        if (events.Quiet <= 1) { idle.IsMarked = false; }
        StepEventCycle(events);
    }

    // Finds the loop at an instruction boundary: its turn, and the cycles it can sleep.
    private bool TrySleep(M6801IdleLoop idle, M6801EventState events)
    {
        ref readonly M6800Registers registers = ref _cpu.CurrentRegisters;
        int start = registers.PC - _romStart;
        if (_romMapped && start >= 0 && _rom[start] == 0x09 && start + 2 < _rom.Length)
        {
            if (_rom[start + 1] != 0x26 || _rom[start + 2] != 0xFD) { return false; }

            int turns = Math.Min(registers.X, (events.Quiet - 1) / CountdownCycles);
            if (turns < 2 || !_cpu.IsUndisturbed) { return false; }
            idle.PortsRead = 0;
            idle.CountsDown = true;
            idle.Period = CountdownCycles;
            idle.Remaining = turns * CountdownCycles;
            return true;
        }

        ulong now = _cpu.CycleCount;
        if (!idle.IsMarked || now - idle.MarkedCycle > (ulong)idle.Limit)
        {
            idle.Limit = idle.IsMarked ? Math.Min(idle.Limit * 2, M6801IdleLoop.LongestTurn) : M6801IdleLoop.ShortestLimit;
            idle.IsMarked = _cpu.IsUndisturbed;
            idle.MarkedCycle = now;
            idle.MarkedRegisters = registers;
            idle.PortsRead = 0;
            _ram.CopyTo(idle.MarkedRam, 0);
            return false;
        }

        ref readonly M6800Registers marked = ref idle.MarkedRegisters;
        if (registers.PC != marked.PC
            || registers.S != marked.S
            || registers.X != marked.X
            || registers.A != marked.A
            || registers.B != marked.B
            || registers.CC != marked.CC
            || !_ram.AsSpan().SequenceEqual(idle.MarkedRam)
            || !_cpu.IsUndisturbed
            || !PinsAreSame(idle))
        {
            return false;
        }

        idle.CountsDown = false;
        idle.Period = (int)(now - idle.MarkedCycle);
        idle.Remaining = events.Quiet - 1;
        return true;
    }

    private bool PinsAreSame(M6801IdleLoop idle)
    {
        int ports = idle.PortsRead;
        return ports == 0
            || (((ports & 2) == 0 || _pins.ReadPort(1) == idle.Pins[1])
                && ((ports & 4) == 0 || _pins.ReadPort(2) == idle.Pins[2])
                && ((ports & 16) == 0 || _pins.ReadPort(4) == idle.Pins[4]));
    }

    private void CatchUp(M6801IdleLoop idle)
    {
        // A delay's last whole turn runs too, as it can end the loop, and leaves the Z flag and the last cycle as
        // they would be.
        int tail = idle.Slept % idle.Period;
        if (idle.CountsDown && idle.Slept >= CountdownCycles) { tail += CountdownCycles; }
        int whole = idle.Slept - tail;
        idle.IsAsleep = false;
        if (_events is not { } events) { return; }
        _cpu.SkipCycles(whole, countedDown: idle.CountsDown ? whole / CountdownCycles : 0);

        // The rest of a turn runs before the next event and with the pins from before they changed. The serial input's
        // change, which makes the event due now, waits until after it.
        _counter += (ushort)whole;
        bool changed = events.Quiet == 0;
        events.Quiet = idle.Quiet - whole;
        Action? stepped = Stepped;
        Stepped = null;
        idle.IsReplaying = true;
        for (; tail != 0; tail--) { StepEventCycle(events); }
        idle.IsReplaying = false;
        if (changed) { events.Quiet = 0; }

        // What was given to call while the processor slept starts here.
        Stepped = stepped;
        if (_cpu.IsInstructionBoundary) { stepped?.Invoke(); }
    }

    // Whether reading a register again changes nothing, and gives the same until the next event or a change of the pins:
    // ports 1, 2 and 4, and the timer's and the SCI's status, whose flags the first read has armed.
    private static bool CanRepeatRead(ushort address) => address is 0x02 or 0x03 or 0x07 or 0x08 or 0x11;

    // Whether writing a register changes nothing.
    private bool CanRepeatWrite(ushort address, byte value) => address switch
    {
        0x02 => _data[0] == value,
        0x03 => _data[1] == value && !IsRamTest,
        0x07 => _data[3] == value,
        _ => false
    };

    // Reads a port's pins for the processor, which a loop can do in every turn.
    private byte ReadPins(int port)
    {
        if (_idle is not { } idle) { return _pins.ReadPort(port); }
        if (idle.IsReplaying) { return idle.Pins[port]; }
        byte pins = _pins.ReadPort(port);
        if ((idle.PortsRead & (1 << port)) != 0 && idle.Pins[port] != pins) { idle.IsMarked = false; }
        idle.PortsRead |= 1 << port;
        idle.Pins[port] = pins;
        return pins;
    }
}
