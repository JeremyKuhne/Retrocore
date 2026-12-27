// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.M68000;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Macintosh;

/// <summary>
///  The Macintosh 128K, 512K, 512K enhanced, Plus, SE, SE FDHD and Classic: the 68000 on the <see cref="MacBus"/>,
///  with its memory, screen, timing, interrupts, real-time clock, sound, keyboard, mouse, disk drives and serial ports,
///  and the Plus's and the later ones' SCSI port.
/// </summary>
/// <remarks>
///  <para>
///   Designed from the documents of <c>docs/MacintoshHardware.md</c>. A step (<see cref="Step"/>) is one of the
///   68000's bus cycles or internal slots, and time is counted in its clocks: before each step the board runs to the
///   clock it starts at. A double bus fault leaves the 68000 halted, as nothing on the board answers its HALT line, until
///   <see cref="PressReset"/>.
///  </para>
///  <para>
///   As a machine (<see cref="IMachine"/>), its clock and its cycles are the 68000's clocks: <see cref="Run"/> and
///   <see cref="StepInstruction"/> count them, and a step takes several.
///  </para>
/// </remarks>
public sealed class MacintoshMachine
    : IMachine, IMachineClock, IMachineLifecycle, IAudioSource, IKeyboard, IMemoryInspection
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

    private static readonly string[] s_memoryAreas = Enum.GetNames<MacMemoryArea>();

    private ulong _clock;
    private ulong _steps;
    private ulong _start;

    // The clock the last step started at.
    private ulong _stepClock;

    /// <summary>
    ///  Creates the machine at power-up, its 68000 about to take its reset.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="rom">Its ROM, high byte first, copied.</param>
    /// <param name="ramSize">The size of its memory, in bytes, or null for the model's own.</param>
    /// <param name="transceiver">
    ///  The firmware of the Macintosh SE's Apple Desktop Bus transceiver, 1K, copied; empty for the others.
    /// </param>
    /// <exception cref="ArgumentException">
    ///  <paramref name="rom"/> is not the model's size, or <paramref name="transceiver"/> is not its firmware.
    /// </exception>
    /// <exception cref="ArgumentOutOfRangeException">The model doesn't take <paramref name="ramSize"/>.</exception>
    public MacintoshMachine(
        MacModel model,
        ReadOnlySpan<byte> rom,
        int? ramSize = null,
        ReadOnlySpan<byte> transceiver = default)
    {
        Model = model;
        Bus = new MacBus(model, rom, ramSize, transceiver);
        Processor = new M68000Processor<MacBus>(Bus) { DevicesReset = Bus.Reset };
        Processor.Reset();
    }

    /// <summary>
    ///  Gets the model.
    /// </summary>
    public MacModel Model { get; }

    /// <summary>
    ///  Gets the logic board.
    /// </summary>
    public MacBus Bus { get; }

    /// <summary>
    ///  Gets the 68000.
    /// </summary>
    public M68000Processor<MacBus> Processor { get; }

    /// <summary>
    ///  Gets the 68000 clocks since power-up, at which the next step starts.
    /// </summary>
    public ulong Clock => _clock;

    /// <summary>
    ///  Runs the board to <see cref="Clock"/>, then the 68000 one bus cycle or internal slot.
    /// </summary>
    public void Step()
    {
        _steps++;
        Bus.ClearLastAccess();
        Bus.RunTo(_clock);
        if (Processor.IsHalted)
        {
            _clock += 4;
            _start += 4;
            return;
        }

        int interrupt = Bus.InterruptLevel;
        if (interrupt != Processor.InterruptLevel)
        {
            Processor.SetInterruptLevel(interrupt, Math.Max(Bus.InterruptClock(_stepClock), _start) - _start);
        }

        _stepClock = _clock;
        Processor.Step();
        _clock = _start + Processor.Clocks;
        if (Bus.HeldClocks != 0) { Hold(Bus.HeldClocks); }
    }

    // Runs the board on while the last cycle is held, line by line, so that the VIA sees the vertical syncs.
    private void Hold(ulong clocks)
    {
        _start += clocks;
        for (ulong end = _clock + clocks; _clock < end;)
        {
            _clock = Math.Min(end, _clock + MacVideo.ClocksPerLine);
            Bus.RunTo(_clock);
        }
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
    ///  Runs a number of 68000 clocks: steps until the clock has moved on by at least that many.
    /// </summary>
    /// <param name="cycles">The clocks.</param>
    public void Run(ulong cycles)
    {
        ulong end = _clock + cycles;
        while (_clock < end) { Step(); }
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
    ///  Why it returned and the clocks run; <see cref="StepStop.Waiting"/> once a <c>STOP</c> has stopped the 68000,
    ///  and <see cref="StepStop.Stopped"/> once a double bus fault has halted it.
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
            if (Processor.IsHalted) { return new() { Stop = StepStop.Stopped, Cycles = _clock - start }; }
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

    /// <summary>
    ///  Gets the 68000's bus cycle in the last step, if it had one: its logical address and what it moved, a word
    ///  (<see cref="ProcessorCycle.IsWord"/>) at the even address, or the byte its data strobe selects at that byte's
    ///  own address. <see cref="ProcessorCycle.Number"/> counts steps.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   <see cref="ProcessorCycle.IsOpcodeFetch"/> marks every read of program space. The 68000 fetches instruction
    ///   words ahead, and the bus can't tell an opcode from an extension word, so it also marks those, a PC-relative
    ///   operand's read and the reset vectors'.
    ///  </para>
    /// </remarks>
    public ProcessorCycle LastCycle
    {
        get
        {
            // LDS alone is the odd byte, on the low half of the bus; UDS alone the even byte, on the high half.
            M68000DataStrobes strobes = Bus.LastStrobes;
            bool lower = strobes == M68000DataStrobes.Lower;
            ushort value = strobes switch
            {
                M68000DataStrobes.Lower => (ushort)(Bus.LastValue & 0xFF),
                M68000DataStrobes.Upper => (ushort)(Bus.LastValue >> 8),
                _ => Bus.LastValue
            };

            return new()
            {
                Number = _steps,
                Address = (Bus.LastAddress & 0xFF_FFFE) | (lower ? 1u : 0u),
                Value = value,
                Operation = Bus.LastOperation,
                IsOpcodeFetch = Bus.LastOperation == BusOperation.Read && Bus.LastWasProgram,
                IsWord = strobes == M68000DataStrobes.Word
            };
        }
    }

    /// <summary>
    ///  Reads the byte the 68000 would read at an address, without side effects (see <see cref="MacBus.Peek"/>).
    /// </summary>
    /// <param name="address">The address; the low 24 bits are used.</param>
    /// <returns>The byte.</returns>
    public byte Peek(uint address) => Bus.Peek(address);

    /// <inheritdoc/>
    string IMachine.Id => Model.Id;

    /// <inheritdoc/>
    ICpuDebugView IMachine.Cpu => Processor;

    /// <inheritdoc/>
    IVideoSource IMachine.Video => Bus.Video;

    /// <inheritdoc/>
    IReadOnlyList<string> IMachine.MemoryAreas => s_memoryAreas;

    /// <inheritdoc/>
    IReadOnlyList<IDevice> IMachine.Devices =>
    [
        .. Bus.Drives.Present, .. Bus.Drives.HardDisks, .. Bus.HardDisks,
        Bus.ModemPort.Device, Bus.PrinterPort.Device,
        .. Bus.Printer is { } printer ? (IDevice[])[printer.Device] : []
    ];

    /// <inheritdoc/>
    void IMachine.StepCycle() => Step();

    /// <inheritdoc/>
    int IMachine.MemoryArea(uint address) => (int)Bus.Area(address);

    /// <inheritdoc/>
    MemoryKind IMachine.AreaKind(int area) => Kind((MacMemoryArea)area);

    /// <inheritdoc/>
    void IMachine.QueueKey(byte code) => Bus.Keyboard.Type(code);

    /// <inheritdoc/>
    ulong IMachineClock.Ticks => _clock;

    /// <inheritdoc/>
    ClockRate IMachineClock.TicksPerSecond => ClockRate.FromHertz((int)ClocksPerSecond);

    /// <inheritdoc/>
    int IMachineClock.ReferenceHertz => (int)ClocksPerSecond;

    /// <inheritdoc/>
    int IMachineClock.CyclesWithin(ulong ticks, int maximum) => IMachineClock.OneCycleATick(ticks, maximum);

    /// <inheritdoc/>
    ResetKind IMachineLifecycle.Supported => ResetKind.Warm;

    /// <inheritdoc/>
    void IMachineLifecycle.Reset(ResetKind kind)
    {
        IMachineLifecycle.Check(ResetKind.Warm, kind);
        // The keys that are held stay down, as Caps Lock does on the real keyboard.
        Bus.Keyboard.StopTyping();
        Bus.Mouse.Stop();
        PressReset();
    }

    /// <inheritdoc/>
    bool IMachineLifecycle.AtResetEntry => IMachineLifecycle.AtEntry(Processor, (int)Bus.ResetProgramCounter);

    /// <inheritdoc/>
    int IAudioSource.Channels => 1;

    /// <inheritdoc/>
    int IAudioSource.SampleRate => Bus.Audio.SampleRate;

    /// <inheritdoc/>
    void IAudioSource.Attach(IAudioSink? sink) => Bus.Audio.Sink = sink;

    /// <inheritdoc/>
    void IAudioSource.Flush() => Bus.Audio.Flush();

    /// <inheritdoc/>
    int IKeyboard.MaximumCode => MacKeyboard.CommandZ;

    /// <inheritdoc/>
    bool IKeyboard.Type(int code) => Bus.Keyboard.Type(code);

    /// <inheritdoc/>
    int? IKeyboard.Pending => Bus.Keyboard.Pending;

    /// <inheritdoc/>
    Enum IMemoryInspection.ReadArea(uint address) => Bus.Area(address);

    /// <inheritdoc/>
    Enum IMemoryInspection.WriteArea(uint address) => Bus.Area(address);

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindAt(uint address) => Kind(Bus.Area(address));

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindOf(Enum area) => area is MacMemoryArea typed ? Kind(typed) : MemoryKind.None;

    /// <inheritdoc/>
    bool IMemoryInspection.IsVideo(Enum area) => false;

    /// <inheritdoc/>
    bool IMemoryInspection.CanPoke(uint address) => Bus.Area(address) == MacMemoryArea.Ram;

    /// <inheritdoc/>
    void IMemoryInspection.Poke(uint address, byte value)
    {
        if (!Bus.TryPoke(address, value))
        {
            throw new ArgumentException($"${address & 0xFF_FFFF:X6} is not RAM.", nameof(address));
        }
    }

    private static MemoryKind Kind(MacMemoryArea area) => area switch
    {
        MacMemoryArea.Ram => MemoryKind.Ram,
        MacMemoryArea.Rom => MemoryKind.Rom,
        MacMemoryArea.None => MemoryKind.None,
        _ => MemoryKind.Io
    };
}
