// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using static Retrocore.Cpu.M68000.M68000StatusBits;

namespace Retrocore.Cpu.M68000;

public sealed partial class M68000Processor<TBus>
{
    private const byte BusErrorVector = 2;
    private const byte TraceVector = 9;
    private const byte SpuriousInterruptVector = 24;
    private const byte AutovectorBase = 24;

    private int _interruptLevel;

    // Changes of the level that no boundary has found sampled yet, oldest first, and the level before them.
    private readonly List<(ulong Clock, int Level)> _levelChanges = [];
    private int _sampledLevel;

    // When the interrupt lines were last sampled.
    private ulong _sampleClock;
    private bool _nonMaskablePending;
    private bool _resetPending;
    private bool _tracePending;

    // The vector an interrupt acknowledge returned.
    private int _vector;

    /// <summary>
    ///  Gets or sets the interrupt priority level the IPL lines present, 0 for none to 7.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The 68000 compares the level with the status register's mask between instructions and takes an interrupt
    ///   when it is higher; <see cref="SetInterruptLevel"/> says when the level changed. Level 7 is also taken once
    ///   when it rises to 7, even with the mask at 7: the rise is latched until then, unless a lower level is sampled
    ///   first, and setting <see cref="Registers"/> clears it.
    ///  </para>
    ///  <para>
    ///   The acknowledge is a CPU-space read (<see cref="M68000BusAccess.IsInterruptAcknowledge"/>) of the level's
    ///   address, answered with a vector number in the low byte, with <see cref="BusEnding.Peripheral"/> for the
    ///   level's autovector, or with <see cref="BusEnding.BusError"/> for the spurious interrupt. An interrupt also
    ///   ends a <c>STOP</c>.
    ///  </para>
    /// </remarks>
    /// <exception cref="ArgumentOutOfRangeException">The level is outside 0 to 7.</exception>
    public int InterruptLevel
    {
        get => _interruptLevel;
        set
        {
            if (value == _interruptLevel && value == _sampledLevel && _levelChanges.Count == 0) { return; }

            ArgumentOutOfRangeException.ThrowIfNegative(value);
            ArgumentOutOfRangeException.ThrowIfGreaterThan(value, 7);
            SampleEveryChange();
            Sample(value);
            _interruptLevel = value;
        }
    }

    /// <summary>
    ///  Sets <see cref="InterruptLevel"/> as from a clock, for a machine that knows when its devices changed the IPL
    ///  lines.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The 68000 samples the lines in an instruction's last bus cycle, at the end of S4 (M68000 User's Manual, figure
    ///   5-11). So a level from later than two clocks before the end of that cycle waits for another instruction, while
    ///   <see cref="InterruptLevel"/>'s own setter counts as in time for the next boundary.
    ///  </para>
    /// </remarks>
    /// <param name="level">The level, 0 for none to 7. One already set keeps the clock it is from.</param>
    /// <param name="clock">When the lines took it, on <see cref="Clocks"/>' count. Give changes in their order.</param>
    /// <exception cref="ArgumentOutOfRangeException">The level is outside 0 to 7.</exception>
    public void SetInterruptLevel(int level, ulong clock)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(level);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(level, 7);
        if (level == _interruptLevel) { return; }

        _interruptLevel = level;
        _levelChanges.Add((clock, level));
    }

    // Takes a level as sampled. The rise to 7 is latched until it is taken, unless the level drops first.
    private void Sample(int level)
    {
        _nonMaskablePending = level == 7 && (_nonMaskablePending || _sampledLevel != 7);
        _sampledLevel = level;
    }

    // Takes the changes up to the last sample.
    private void SampleChanges()
    {
        int count = 0;
        while (count < _levelChanges.Count && _levelChanges[count].Clock <= _sampleClock)
        {
            Sample(_levelChanges[count++].Level);
        }

        _levelChanges.RemoveRange(0, count);
    }

    // Takes every change, whatever its clock.
    private void SampleEveryChange()
    {
        foreach ((_, int level) in _levelChanges) { Sample(level); }
        _levelChanges.Clear();
    }

    // Drops a rise to level 7 that has not been taken, and takes the level as it is now, whatever its clock.
    private void DropNonMaskable()
    {
        SampleEveryChange();
        _nonMaskablePending = false;
    }

    /// <summary>
    ///  Resets the 68000, as the RESET and HALT lines held together do: the next <see cref="Step"/>s abandon what is
    ///  in progress and take the reset exception, which sets supervisor mode with interrupts masked, then reads the
    ///  supervisor stack pointer from address 0 and the program counter from address 4 and fills the prefetch from
    ///  there, in 40 clocks, or a 68008's 64. Setting <see cref="Registers"/> before then cancels it. An address or
    ///  bus error during the reset halts the 68000.
    /// </summary>
    public void Reset()
    {
        _resetPending = true;
        _ready = true;
        _halted = false;
        _stopped = false;
        _refill = false;
        _tracePending = false;
        DropNonMaskable();
        _exceptionInProgress = false;
        _count = 0;
        _index = 0;
    }

    // Starts a reset, trace or interrupt that is due at this boundary; false when the next instruction starts instead.
    private bool StartPendingException()
    {
        if (_resetPending)
        {
            _resetPending = false;
            ResetSequence();
            return true;
        }

        if (_tracePending)
        {
            _tracePending = false;
            _sequence = M68000Sequence.Trace;
            Idle(4);
            Act(M68000Action.BeginTrap, 2);
            FrameWord(4, 0);
            FrameWord(0, 2);
            FrameWord(2, 1);
            TakeVector(TraceVector);
            return true;
        }

        if (InterruptSampled())
        {
            // An interrupt straight after a group 0 frame starts new exception processing: a fault in it is taken,
            // not a double fault.
            _exceptionInProgress = false;
            _nonMaskablePending = false;
            _sequence = M68000Sequence.Interrupt;
            Interrupt(_sampledLevel);
            return true;
        }

        return false;
    }

    // Whether a STOP has something to end it.
    private bool InterruptDue() => _resetPending || _tracePending || InterruptSampled();

    // Whether the last bus cycle sampled an interrupt that the mask lets through, or a rise to level 7.
    private bool InterruptSampled()
    {
        if (_levelChanges.Count != 0) { SampleChanges(); }
        return _nonMaskablePending || _sampledLevel > (_status & InterruptMask) >> 8;
    }

    // The reset exception: supervisor mode with interrupts masked and trace off, then the supervisor stack pointer
    // and program counter from the first two vectors, then the prefetch from there.
    private void ResetSequence()
    {
        // The user stack pointer keeps its value; a fault before the handler's first instruction halts.
        if ((_status & Supervisor) == 0)
        {
            (_registers[15], _otherStackPointer) = (_otherStackPointer, _registers[15]);
        }

        _exceptionInProgress = true;
        _sequence = M68000Sequence.Reset;
        _status = (ushort)((_status & ~M68000StatusBits.Trace) | Supervisor | InterruptMask);
        Idle(16);
        // Unlike every other vector, reset's are read from supervisor program space.
        Act(M68000Action.Vector, 0);
        Emit(M68000MicroKind.Read, access: M68000Access.Program | M68000Access.High);
        Emit(M68000MicroKind.Read, access: M68000Access.Program | M68000Access.Next);
        Act(M68000Action.StoreAddress, 15, Long);
        Act(M68000Action.Vector, 1);
        Emit(M68000MicroKind.Read, access: M68000Access.Program | M68000Access.High);
        Emit(M68000MicroKind.Read, access: M68000Access.Program | M68000Access.Next);
        Act(M68000Action.DataToAddress);
        Act(M68000Action.Jump);
        Emit(M68000MicroKind.Prefetch);
        Emit(M68000MicroKind.PrefetchLast);
    }

    // An interrupt: the program counter's low word goes on the stack, then the acknowledge reads the vector, then
    // the status register and the program counter's high word, then the handler's address and its first words; 44
    // clocks with no wait, or a 68008's 72.
    private void Interrupt(int level)
    {
        Act(M68000Action.BeginInterrupt, level);
        Idle(6);
        FrameWord(4, 0);
        Emit(M68000MicroKind.Read, access: M68000Access.Acknowledge);
        Idle(4);
        FrameWord(0, 2);
        FrameWord(2, 1);
        Act(M68000Action.AcknowledgedVector);
        Emit(M68000MicroKind.Read, access: M68000Access.High);
        Emit(M68000MicroKind.Read, access: M68000Access.Next);
        Act(M68000Action.DataToAddress);
        Act(M68000Action.Jump);
        Emit(M68000MicroKind.Prefetch);
        Idle(2);
        Emit(M68000MicroKind.PrefetchLast);
    }

    // The interrupt acknowledge cycle: a CPU-space byte read at the level's address, which answers with a vector
    // number, the autovector, or a bus error for the spurious interrupt.
    private void Acknowledge(int level)
    {
        uint address = 0xFF_FFF1u | ((uint)level << 1);
        M68000BusAccess cycle = M68000BusAccess.ForByte(M68000FunctionCode.CpuSpace, address);
        BusResponse response = _bus.Read(address & 0xFF_FFFE, cycle, out ushort value);
        EndCycle(response);
        _vector = response.Ending switch
        {
            BusEnding.Peripheral => AutovectorBase + level,
            BusEnding.BusError => SpuriousInterruptVector,
            _ => cycle.ByteOf(value)
        };
    }
}
