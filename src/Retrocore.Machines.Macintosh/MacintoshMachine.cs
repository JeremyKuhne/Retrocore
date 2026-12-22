// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.M68000;

namespace Retrocore.Machines.Macintosh;

/// <summary>
///  The Macintosh 128K and 512K: the 68000 on the <see cref="ClassicMacBus"/>, so far with its memory, screen, timing,
///  interrupts and real-time clock but not its drives, keyboard, mouse, sound or serial ports.
/// </summary>
/// <remarks>
///  <para>
///   Built in the phases of <c>docs/backlog/Macintosh.md</c>. A step (<see cref="Step"/>) is one of the 68000's bus
///   cycles or internal slots, and time is counted in its clocks: before each step the board runs to the clock it
///   starts at. A double bus fault leaves the 68000 halted, as nothing on the board answers its HALT line, until
///   <see cref="PressReset"/>.
///  </para>
/// </remarks>
public sealed class MacintoshMachine
{
    /// <summary>
    ///  The 68000's clocks a second: half the 15.6672 MHz the pixels come at.
    /// </summary>
    public const ulong ClocksPerSecond = 7_833_600;

    /// <summary>
    ///  The 68000 clocks <see cref="StepInstruction"/> runs by default: enough for the longest instruction, with its
    ///  memory cycles' waits, and an exception's sequence.
    /// </summary>
    public const int DefaultInstructionClocks = 1024;

    private ulong _clock;
    private ulong _start;

    /// <summary>
    ///  Creates the machine at power-up, its 68000 about to take its reset.
    /// </summary>
    /// <param name="model">The model, <see cref="MacModel.Mac128K"/> or <see cref="MacModel.Mac512K"/>.</param>
    /// <param name="rom">The 64K ROM, high byte first, copied.</param>
    /// <exception cref="ArgumentException"><paramref name="rom"/> is not 64K.</exception>
    public MacintoshMachine(MacModel model, ReadOnlySpan<byte> rom)
    {
        Model = model;
        Bus = new ClassicMacBus(rom, model.RamSize);
        Processor = new M68000Processor<ClassicMacBus>(Bus);
        Processor.Reset();
    }

    /// <summary>
    ///  Gets the model.
    /// </summary>
    public MacModel Model { get; }

    /// <summary>
    ///  Gets the logic board.
    /// </summary>
    public ClassicMacBus Bus { get; }

    /// <summary>
    ///  Gets the 68000.
    /// </summary>
    public M68000Processor<ClassicMacBus> Processor { get; }

    /// <summary>
    ///  Gets the 68000 clocks since power-up, at which the next step starts.
    /// </summary>
    public ulong Clock => _clock;

    /// <summary>
    ///  Runs the board to <see cref="Clock"/>, then the 68000 one bus cycle or internal slot.
    /// </summary>
    public void Step()
    {
        Bus.ClearLastAccess();
        Bus.RunTo(_clock);
        if (Processor.IsHalted)
        {
            _clock += 4;
            _start += 4;
            return;
        }

        Processor.InterruptLevel = Bus.InterruptLevel;
        Processor.Step();
        _clock = _start + Processor.Clocks;
    }

    /// <summary>
    ///  Runs the machine until its clock reaches <paramref name="clocks"/>, and the board to its clock.
    /// </summary>
    /// <param name="clocks">The 68000 clocks since power-up to run to.</param>
    public void RunTo(ulong clocks)
    {
        while (_clock < clocks) { Step(); }
        Bus.RunTo(_clock);
    }

    /// <summary>
    ///  Presses the reset switch: the VIA and the serial and disk controllers reset, and the 68000 takes its reset
    ///  exception.
    /// </summary>
    public void PressReset()
    {
        Bus.Reset();
        Processor.Reset();
        _start = _clock - Processor.Clocks;
    }

    /// <summary>
    ///  Runs to the 68000's next boundary: the end of an instruction, or of a reset's, interrupt's, trace's or address
    ///  error's sequence, within a budget of its clocks.
    /// </summary>
    /// <param name="maximumCycles">The most clocks to run; it can run over by the last step's.</param>
    /// <returns>
    ///  Why it returned and the clocks run; <see cref="StepStop.Waiting"/> once a <c>STOP</c> has stopped the 68000.
    /// </returns>
    /// <exception cref="ArgumentOutOfRangeException"><paramref name="maximumCycles"/> is not positive.</exception>
    public ProcessorExecutionResult StepInstruction(int maximumCycles = DefaultInstructionClocks)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(maximumCycles);
        ulong start = _clock;
        ulong end = start + (ulong)maximumCycles;
        do
        {
            Step();
            if (Processor.IsHalted) { continue; }
            if (Processor.IsStopped) { return new() { Stop = StepStop.Waiting, Cycles = _clock - start }; }
            if (Processor.IsInstructionBoundary && Processor.Sequence != M68000Sequence.Refill)
            {
                StepStop stop = Processor.Sequence switch
                {
                    M68000Sequence.Reset => StepStop.ResetCompleted,
                    M68000Sequence.Interrupt
                        or M68000Sequence.Trace
                        or M68000Sequence.Fault => StepStop.InterruptEntered,
                    _ => StepStop.InstructionRetired
                };

                return new() { Stop = stop, Cycles = _clock - start };
            }
        }
        while (_clock < end);

        return new() { Stop = StepStop.BudgetExhausted, Cycles = _clock - start };
    }
}
