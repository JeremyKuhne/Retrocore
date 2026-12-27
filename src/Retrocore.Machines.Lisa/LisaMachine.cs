// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.M68000;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Lisa;

/// <summary>
///  The Lisa: the 68000 on the <see cref="LisaBus"/>, held in reset until the I/O board's COP turns the power on.
/// </summary>
/// <remarks>
///  <para>
///   As in MAME (<c>lisa.cpp</c>), the 68000 waits in reset from power-up until the COP switches the power on, takes
///   its reset exception then, and waits in reset again while the power is off. The boards run from power-up, in
///   step with the 68000: before each of its bus cycles or internal slots, they run to the clock it starts at.
///  </para>
///  <para>
///   A double bus fault, which halts the 68000, resets the system (the Lisa Boot ROM Manual V1.3, section 2.1, names
///   it with the reset button as a way the system is reset): the boards reset (see <see cref="LisaBus.Reset"/>), and
///   so does the floppy disk controller's 6504, whose GO AWAY command only a reset ends (see
///   <see cref="LisaFloppyController.Reset"/>), and the 68000 takes its reset exception. Memory, the MMU's registers
///   and parameter memory keep their contents, so the boot ROM can tell a warm start from a cold one. The Lisa
///   Office System restarts the Lisa this way: it sets the address error vector to <c>$FFFFFFFF</c> and clears the
///   long word at that odd address. The reset pulse's length is not documented; here the 68000 restarts at the next
///   memory cycle, and a 68000 that faults again in its reset exception is reset again. When the COP turns the power
///   on, the 6504 is not reset, as in MAME, where it runs from power-up. The reset switch on the back
///   (<see cref="PressReset"/>) resets the system the same way, and the 68000's <c>RESET</c> instruction everything but
///   the 68000.
///  </para>
///  <para>
///   As a machine (<see cref="IMachine"/>), its clock and its cycles are the 68000's clocks: <see cref="Run"/> and
///   <see cref="StepInstruction"/> count them, and a step (<see cref="Step"/>) takes several. Addresses are the
///   68000's logical addresses, translated by the MMU as the 68000's mode now does: supervisor mode's in context 0,
///   user mode's in the current context.
///  </para>
/// </remarks>
public sealed class LisaMachine : IMachine, IMachineClock, IMachineLifecycle, IAudioSource, IKeyboard, IMemoryInspection
{
    /// <summary>
    ///  The 68000's clocks a second: the 20.37504 MHz crystal over 4.
    /// </summary>
    public const ulong ClocksPerSecond = 5_093_760;

    /// <summary>
    ///  The 68000 clocks <see cref="StepInstruction"/> runs by default: enough for the longest instruction, a
    ///  <c>DIVS</c>, with its memory cycles' waits, and an exception's sequence.
    /// </summary>
    public const int DefaultInstructionClocks = 1024;

    private static readonly string[] s_memoryAreas = Enum.GetNames<LisaMemoryArea>();

    private ulong _clock;
    private ulong _steps;
    private IDevice[]? _devices;
    private ulong _start;

    // The clock the last step started at.
    private ulong _stepClock;
    private bool _running;
    private bool _resetSystem;

    /// <summary>
    ///  Creates the machine, at power-up.
    /// </summary>
    /// <param name="bootRom">The 16K boot ROM, high byte first, copied.</param>
    /// <param name="videoProm">The 256-byte video state PROM (see <see cref="LisaVideo"/>).</param>
    /// <param name="copRom">The COPs' 1K firmware, 341-0064A (see <see cref="LisaCops"/>).</param>
    /// <param name="floppyRom">
    ///  The floppy disk controller's 4K program ROM (see <see cref="LisaFloppyController"/>).
    /// </param>
    /// <param name="floppyStateProm">The floppy disk controller's 256-byte disk state machine PROM, 341-0172-A.</param>
    /// <param name="ramSize">The size of main memory, a multiple of 512 bytes up to 2 MB; 1 MB by default.</param>
    /// <exception cref="ArgumentException">A ROM or PROM is the wrong size (see <see cref="LisaBus"/>).</exception>
    /// <exception cref="ArgumentOutOfRangeException"><paramref name="ramSize"/> is out of range.</exception>
    public LisaMachine(
        ReadOnlySpan<byte> bootRom,
        ReadOnlySpan<byte> videoProm,
        ReadOnlySpan<byte> copRom,
        ReadOnlySpan<byte> floppyRom,
        ReadOnlySpan<byte> floppyStateProm,
        int ramSize = 0x10_0000)
    {
        Bus = new LisaBus(bootRom, videoProm, copRom, floppyRom, floppyStateProm, ramSize);
        Processor = new M68000Processor<LisaBus>(Bus) { DevicesReset = ResetBoards };
        Keyboard = new LisaKeyboard(Bus.Cops);
        Mouse = new LisaMouse(Bus.Cops);
    }

    /// <summary>
    ///  Gets the boards.
    /// </summary>
    public LisaBus Bus { get; }

    /// <summary>
    ///  Gets the 68000.
    /// </summary>
    public M68000Processor<LisaBus> Processor { get; }

    /// <summary>
    ///  Gets the keyboard.
    /// </summary>
    public LisaKeyboard Keyboard { get; }

    /// <summary>
    ///  Gets the mouse.
    /// </summary>
    public LisaMouse Mouse { get; }

    /// <summary>
    ///  Gets the clock, in 68000 clocks since power-up, the next step starts at. The boards run to it at the start of
    ///  that step, or at the end of <see cref="RunTo"/>; during a step in which the floppy disk controller holds the
    ///  68000's cycle (DIS), or a cycle of a VIA's waits for the E clock, they run on past the step's start, to no further
    ///  than the clock the step ends at.
    /// </summary>
    public ulong Clock => _clock;

    /// <summary>
    ///  Gets whether the 68000 is running: the power is on, and it has left reset. A double bus fault puts it back in
    ///  reset until the next step.
    /// </summary>
    public bool IsRunning => _running;

    /// <summary>
    ///  Runs the boards to <see cref="Clock"/>, then the 68000 one bus cycle or internal slot, or, while the power is
    ///  off, moves the clock on to the end of the COPs' next cycle. After a double bus fault the next step resets the
    ///  system first.
    /// </summary>
    public void Step()
    {
        _steps++;
        Bus.ClearLastAccess();
        if (_clock >= Keyboard.NextEvent) { Keyboard.Advance(_clock); }
        if (_clock >= Mouse.NextEvent) { Mouse.Advance(_clock); }
        Bus.RunTo(_clock);
        if (!Bus.Cops.PowerOn)
        {
            // The boards have run to the clock, so the COP's next cycle ends after it.
            _running = false;
            _resetSystem = false;
            _clock = Bus.Cops.NextCycleClock;
            return;
        }

        if (!_running)
        {
            // The 68000 leaves reset in step with the memory cycles (see LisaBus).
            _clock += (LisaBus.MemoryCycleClocks - (_clock % LisaBus.MemoryCycleClocks)) % LisaBus.MemoryCycleClocks;
            Bus.RunTo(_clock);
            if (_resetSystem)
            {
                ResetBoards();
                _resetSystem = false;
            }
            else
            {
                Bus.Reset();
            }

            Processor.Reset();
            _start = _clock - Processor.Clocks;
            _running = true;
        }

        int interrupt = Bus.InterruptLevel;
        if (interrupt != Processor.InterruptLevel)
        {
            Processor.SetInterruptLevel(interrupt, Math.Max(Bus.InterruptClock(_stepClock), _start) - _start);
        }

        _stepClock = _clock;
        Processor.Step();
        _clock = _start + Processor.Clocks;
        if (Processor.IsHalted)
        {
            // The halted 68000 resets the system, so the next step restarts it.
            _running = false;
            _resetSystem = true;
        }
    }

    // What RESET/ reaches on the boards, which the 68000's RESET instruction pulls too: "all peripheral devices return to
    // their power-on state" (the manual's section 3).
    private void ResetBoards()
    {
        Bus.Reset();
        Bus.Floppy.Reset();
    }

    /// <summary>
    ///  Runs the machine until its clock reaches <paramref name="clocks"/>, and the boards to its clock.
    /// </summary>
    /// <param name="clocks">The 68000 clocks since power-up to run to.</param>
    public void RunTo(ulong clocks)
    {
        while (_clock < clocks)
        {
            Step();
        }

        Bus.RunTo(_clock);
    }

    /// <summary>
    ///  Presses the reset switch: while the power is on, the next step resets the system, as a double bus fault does.
    /// </summary>
    public void PressReset()
    {
        if (_running)
        {
            _running = false;
            _resetSystem = true;
        }
    }

    /// <summary>
    ///  Runs a number of 68000 clocks: steps until the clock has moved on by at least that many.
    /// </summary>
    /// <param name="cycles">The clocks.</param>
    public void Run(ulong cycles)
    {
        ulong end = _clock + cycles;
        while (_clock < end)
        {
            Step();
        }
    }

    /// <summary>
    ///  Runs to the 68000's next boundary: the end of an instruction, or of a reset's, interrupt's, trace's or address
    ///  or bus error's sequence, within a budget of 68000 clocks.
    /// </summary>
    /// <param name="maximumCycles">The most clocks to run; it can run over by the last step's.</param>
    /// <returns>
    ///  Why it returned and the clocks run: <see cref="StepStop.InstructionRetired"/>,
    ///  <see cref="StepStop.InterruptEntered"/> for an interrupt's, trace's or error's sequence,
    ///  <see cref="StepStop.ResetCompleted"/> for a reset's, <see cref="StepStop.Waiting"/> once a <c>STOP</c> has
    ///  stopped the 68000 and a step has not ended it, or <see cref="StepStop.BudgetExhausted"/>, as it is while the
    ///  power is off. A refill of the prefetch after new registers runs on into the instruction, and a double bus
    ///  fault on into the reset it causes.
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
            if (!_running)
            {
                continue;
            }

            if (Processor.IsStopped)
            {
                return new() { Stop = StepStop.Waiting, Cycles = _clock - start };
            }

            if (Processor.IsInstructionBoundary && Processor.Sequence != M68000Sequence.Refill)
            {
                return new() { Stop = SequenceStop(Processor.Sequence), Cycles = _clock - start };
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
    ///  Reads the byte the 68000 would read at an address in its mode now, without side effects (see
    ///  <see cref="LisaBus.Peek"/>).
    /// </summary>
    /// <param name="address">The logical address; the low 24 bits are used.</param>
    /// <returns>The byte.</returns>
    public byte Peek(uint address) => Bus.Peek(address, Supervisor);

    /// <summary>
    ///  Gets what backs an address for the 68000's reads in its mode now.
    /// </summary>
    /// <param name="address">The logical address; the low 24 bits are used.</param>
    /// <returns>The area.</returns>
    public LisaMemoryArea Area(uint address) => Bus.Area(address, Supervisor, write: false);

    // Whether the 68000 is in supervisor mode, whose accesses the MMU translates in context 0.
    private bool Supervisor => Processor.IsSupervisor;

    /// <inheritdoc/>
    string IMachine.Id => "lisa";

    /// <inheritdoc/>
    ICpuDebugView IMachine.Cpu => Processor;

    /// <inheritdoc/>
    IVideoSource IMachine.Video => Bus.Video;

    /// <inheritdoc/>
    IReadOnlyList<string> IMachine.MemoryAreas => s_memoryAreas;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The floppy drive, the ProFile on the parallel port, and the two serial ports.
    ///  </para>
    /// </remarks>
    IReadOnlyList<IDevice> IMachine.Devices =>
        _devices ??= [Bus.Floppy.Drive, Bus.ProFile.Drive, Bus.SerialA.Device, Bus.SerialB.Device];

    /// <inheritdoc/>
    void IMachine.StepCycle() => Step();

    /// <inheritdoc/>
    int IMachine.MemoryArea(uint address) => (int)Area(address);

    /// <inheritdoc/>
    MemoryKind IMachine.AreaKind(int area) => Kind((LisaMemoryArea)area);

    /// <inheritdoc/>
    void IMachine.QueueKey(byte code) => Keyboard.Type(code);

    /// <inheritdoc/>
    ulong IMachineClock.Ticks => _clock;

    /// <inheritdoc/>
    int IAudioSource.Channels => 1;

    /// <inheritdoc/>
    int IAudioSource.SampleRate => Bus.Audio.SampleRate;

    /// <inheritdoc/>
    void IAudioSource.Attach(IAudioSink? sink) => Bus.Audio.Sink = sink;

    /// <inheritdoc/>
    void IAudioSource.Flush() => Bus.Audio.Flush();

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
        Keyboard.ReleaseAll();
        Mouse.Stop();
        PressReset();
    }

    /// <inheritdoc/>
    bool IMachineLifecycle.AtResetEntry =>
        _running && IMachineLifecycle.AtEntry(Processor, (int)Bus.ResetProgramCounter);

    /// <inheritdoc/>
    int IKeyboard.MaximumCode => 0x7F;

    /// <inheritdoc/>
    bool IKeyboard.Type(int code) => Keyboard.Type(code);

    /// <inheritdoc/>
    int? IKeyboard.Pending => Keyboard.Pending;

    /// <inheritdoc/>
    Enum IMemoryInspection.ReadArea(uint address) => Area(address);

    /// <inheritdoc/>
    Enum IMemoryInspection.WriteArea(uint address) => Bus.Area(address, Supervisor, write: true);

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindAt(uint address) => Kind(Area(address));

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindOf(Enum area) => area is LisaMemoryArea typed ? Kind(typed) : MemoryKind.None;

    /// <inheritdoc/>
    bool IMemoryInspection.IsVideo(Enum area) => false;

    /// <inheritdoc/>
    bool IMemoryInspection.CanPoke(uint address) => Area(address) is LisaMemoryArea.Ram or LisaMemoryArea.FloppyRam;

    /// <inheritdoc/>
    void IMemoryInspection.Poke(uint address, byte value)
    {
        if (!Bus.TryPoke(address, Supervisor, value))
        {
            throw new ArgumentException($"${address & 0xFF_FFFF:X6} is not RAM the 68000 reads now.", nameof(address));
        }
    }

    // The stop a sequence reaching a boundary reports: an exception's own sequence is reported as an interrupt's.
    private static StepStop SequenceStop(M68000Sequence sequence) => sequence switch
    {
        M68000Sequence.Reset => StepStop.ResetCompleted,
        M68000Sequence.Interrupt or M68000Sequence.Trace or M68000Sequence.Fault => StepStop.InterruptEntered,
        _ => StepStop.InstructionRetired
    };

    private static MemoryKind Kind(LisaMemoryArea area) => area switch
    {
        LisaMemoryArea.Ram or LisaMemoryArea.FloppyRam => MemoryKind.Ram,
        LisaMemoryArea.Rom => MemoryKind.Rom,
        LisaMemoryArea.None => MemoryKind.None,
        _ => MemoryKind.Io
    };
}
