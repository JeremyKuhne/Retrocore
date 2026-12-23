// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.M68000;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.AtariST;

/// <summary>
///  An Atari ST, Mega ST or STE: the 68000 on the <see cref="StBus"/>, with its memory, video, sound, keyboard and
///  floppy disk drives.
/// </summary>
/// <remarks>
///  <para>
///   Built in the phases of <c>docs/backlog/AtariST.md</c>. A step (<see cref="Step"/>) is one of the 68000's bus
///   cycles or internal slots, and time is counted in its clocks: before each step the board runs to the clock it
///   starts at. A double bus fault leaves the 68000 halted, as nothing on the board answers its HALT line, until
///   <see cref="PressReset"/>.
///  </para>
///  <para>
///   As a machine (<see cref="IMachine"/>), its clock and its cycles are the 68000's clocks: <see cref="Run"/> and
///   <see cref="StepInstruction"/> count them, and a step takes several.
///  </para>
/// </remarks>
public sealed class StMachine
    : IMachine, IMachineClock, IMachineLifecycle, IAudioSource, IKeyboard, IMemoryInspection
{
    /// <summary>
    ///  The 68000's clocks a second: a quarter of the board's 32.0424 MHz crystal (<em>520ST and 1040ST Service
    ///  Manual</em>, Atari).
    /// </summary>
    public const ulong ClocksPerSecond = 8_010_600;

    /// <summary>
    ///  The 68000 clocks <see cref="StepInstruction"/> runs by default: enough for the longest instruction, with its
    ///  memory cycles' waits, and an exception's sequence. A blitter's transfer in HOG mode can take more.
    /// </summary>
    public const int DefaultInstructionClocks = 1024;

    // The clocks the chips run at a time, no more than a cycle of the keyboard's processor.
    private const uint DeviceClocks = 8;

    private static readonly string[] s_memoryAreas = Enum.GetNames<StMemoryArea>();

    private readonly FloppyDrive[] _drives;
    private readonly IDevice[] _otherDevices;
    private ulong _clock;
    private ulong _steps;
    private ulong _start;

    /// <summary>
    ///  Creates the machine at power-up, its 68000 about to take its reset.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="rom">
    ///  Its ROM, high byte first, copied: TOS, of the model's <see cref="StModel.TosSize"/>, or the 16 KB boot ROM,
    ///  which the STE doesn't take.
    /// </param>
    /// <param name="keyboardRom">The keyboard's firmware, 4 KB, copied.</param>
    /// <param name="monitor">The monitor.</param>
    /// <param name="ramSize">The size of its memory, in bytes, or null for the model's own.</param>
    /// <exception cref="ArgumentException">A ROM is not its size.</exception>
    /// <exception cref="ArgumentOutOfRangeException">The model doesn't take <paramref name="ramSize"/>.</exception>
    public StMachine(
        StModel model,
        ReadOnlySpan<byte> rom,
        ReadOnlySpan<byte> keyboardRom,
        StMonitor monitor = StMonitor.Color,
        int? ramSize = null)
    {
        Model = model;
        Bus = new StBus(model, rom, keyboardRom, monitor, ramSize);
        Processor = new M68000Processor<StBus>(Bus) { DevicesReset = Bus.Reset };
        Processor.Reset();
        _drives = [Drive(0, "A"), Drive(1, "B")];
        _otherDevices = [Bus.CartridgePort, Bus.Ports.Printer, Bus.Ports.Serial, Bus.Ports.Midi];
    }

    /// <summary>
    ///  Gets the model.
    /// </summary>
    public StModel Model { get; }

    /// <summary>
    ///  Gets the floppy disk drives, A and B.
    /// </summary>
    public IReadOnlyList<FloppyDrive> Drives => _drives;

    /// <summary>
    ///  Gets the board.
    /// </summary>
    public StBus Bus { get; }

    /// <summary>
    ///  Gets the 68000.
    /// </summary>
    public M68000Processor<StBus> Processor { get; }

    /// <summary>
    ///  Gets the 68000 clocks since power-up, at which the next step starts.
    /// </summary>
    public ulong Clock => _clock;

    /// <summary>
    ///  Runs the board to <see cref="Clock"/>, in pieces as <see cref="RunDevices"/> does after a long step, then the
    ///  68000 one bus cycle or internal slot.
    /// </summary>
    public void Step()
    {
        _steps++;
        while (RunDevices()) { }
        Bus.ClearLastAccess();
        Bus.RunTo(_clock);
        if (Processor.IsHalted)
        {
            _clock += 4;
            _start += 4;
            return;
        }

        Processor.SetInterruptLevel(Bus.InterruptLevel, Math.Max(Bus.InterruptClock, _start) - _start);
        if (Bus.BusHeldUntil > _clock) { Processor.BusHeldUntil = Bus.BusHeldUntil - _start; }
        Processor.Step();
        _clock = _start + Processor.Clocks;
        if (Bus.LastOperation != BusOperation.None) { Bus.EndProcessorCycle(_clock); }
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
    ///  Runs the rest of the machine through the next clocks of the 68000's last step, if the step took more than the
    ///  keyboard's processor takes for a cycle: a long multiplication or division, say, or a wait while the blitter had
    ///  the bus. A step runs what is left itself.
    /// </summary>
    /// <returns>Whether it did: false, with nothing run, when only the step's last clocks are left.</returns>
    public bool RunDevices()
    {
        ulong next = Bus.DeviceClock + DeviceClocks;
        if (next >= _clock) { return false; }
        Bus.RunTo(next);
        return true;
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
    ///  Presses the reset switch: the chips the reset line reaches reset, and the 68000 takes its reset exception.
    /// </summary>
    public void PressReset()
    {
        Bus.Reset();
        Bus.CartridgePort.AcknowledgeReset();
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
    ///  Reads the byte the 68000 would read at an address, without side effects (see <see cref="StBus.Peek"/>).
    /// </summary>
    /// <param name="address">The address; the low 24 bits are used.</param>
    /// <returns>The byte.</returns>
    public byte Peek(uint address) => Bus.Peek(address);

    /// <inheritdoc/>
    string IMachine.Id => Model.Id;

    /// <inheritdoc/>
    ICpuDebugView IMachine.Cpu => Processor;

    /// <inheritdoc/>
    IVideoSource IMachine.Video => Bus.Shifter;

    /// <inheritdoc/>
    IReadOnlyList<string> IMachine.MemoryAreas => s_memoryAreas;

    /// <inheritdoc/>
    IReadOnlyList<IDevice> IMachine.Devices => [.. _drives, .. Bus.HardDisks, .. _otherDevices];

    /// <inheritdoc/>
    void IMachine.StepCycle() => Step();

    /// <inheritdoc/>
    int IMachine.MemoryArea(uint address) => (int)Bus.Area(address);

    /// <inheritdoc/>
    MemoryKind IMachine.AreaKind(int area) => Kind((StMemoryArea)area);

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
        Bus.Keyboard.ReleaseAll();
        PressReset();
    }

    /// <inheritdoc/>
    bool IMachineLifecycle.AtResetEntry => IMachineLifecycle.AtEntry(Processor, (int)Bus.ResetProgramCounter);

    /// <inheritdoc/>
    int IAudioSource.Channels => Bus.Audio.Channels;

    /// <inheritdoc/>
    int IAudioSource.SampleRate => Bus.Audio.SampleRate;

    /// <inheritdoc/>
    void IAudioSource.Attach(IAudioSink? sink) => Bus.Audio.Sink = sink;

    /// <inheritdoc/>
    void IAudioSource.Flush() => Bus.Audio.Flush();

    /// <inheritdoc/>
    int IKeyboard.MaximumCode => StKeyboard.MaximumCode;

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
    MemoryKind IMemoryInspection.KindOf(Enum area) => area is StMemoryArea typed ? Kind(typed) : MemoryKind.None;

    /// <inheritdoc/>
    bool IMemoryInspection.IsVideo(Enum area) => false;

    /// <inheritdoc/>
    bool IMemoryInspection.CanPoke(uint address) => Bus.CanPoke(address);

    /// <inheritdoc/>
    void IMemoryInspection.Poke(uint address, byte value)
    {
        if (!Bus.TryPoke(address, value))
        {
            throw new ArgumentException($"${address & 0xFF_FFFF:X6} is not RAM.", nameof(address));
        }
    }

    private static MemoryKind Kind(StMemoryArea area) => area switch
    {
        StMemoryArea.Ram => MemoryKind.Ram,
        StMemoryArea.Rom or StMemoryArea.Cartridge => MemoryKind.Rom,
        StMemoryArea.None => MemoryKind.None,
        _ => MemoryKind.Io
    };

    // A drive of the 1040ST, with both sides, which reads the 520ST's single-sided disks too.
    private FloppyDrive Drive(int number, string letter) => new(
        Bus.FloppyController,
        number,
        new DeviceInfo
        {
            Name = $"Drive {letter}",
            ShortName = $"{letter}:",
            Description = "3½-inch double-sided floppy drive",
            FloppySize = FloppySize.Inch35,
            Controller = "WD1772",
            Formats = ["st", "msa", "dmk", "imd"],
            SaveFormats = ["st", "msa", "dmk", "imd"],
            Operations = MediaOperations.Insert
                | MediaOperations.Eject
                | MediaOperations.WriteProtect
                | MediaOperations.Save,
            Tracks = 80,
            Sides = 2
        });
}
