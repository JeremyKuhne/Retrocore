// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.M6809;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Coco;

/// <summary>
///  A TRS-80 Color Computer or a compatible, such as the Dragon 32: an MC6809E, or an HD6309E in its place, stepped one bus cycle at a time with its bus, video and keyboard.
/// </summary>
/// <remarks>
///  <para>
///   Each CPU cycle takes one or two time units, as the SAM's rate and the address decide, and the video and
///   keyboard advance by them. PIA 0's interrupt outputs drive IRQ and PIA 1's drive FIRQ; a disk controller
///   drives NMI and HALT.
///  </para>
/// </remarks>
public sealed class CocoMachine : IMachine, IMachineClock, IMachineLifecycle, IAudioSource, IKeyboard, IMemoryInspection
{
    private static readonly string[] s_memoryAreas = Enum.GetNames<CocoMemoryArea>();

    // The rate of the machine's time units, and the slow rate of the CPU, for budgets and typing.
    private readonly ClockRate _timeRate;
    private readonly int _referenceHertz;
    private CocoDiskPak? _devicesController;
    private CocoRs232Pak? _devicesPak;
    private OutputDevice? _devicesPrinter;
    private IReadOnlyList<IDevice>? _devicesCartridges;
    private IDevice[]? _devices;

    /// <summary>
    ///  Builds the machine and starts its reset sequence.
    /// </summary>
    /// <param name="configuration">The model, RAM, CPU and video chip.</param>
    /// <param name="roms">The ROMs, which must suit the model.</param>
    /// <param name="diskController">The disk controller cartridge, or null for none.</param>
    /// <exception cref="ArgumentException">
    ///  The configuration does not fit the model, or the ROMs do not suit it.
    /// </exception>
    public CocoMachine(CocoConfiguration configuration, CocoRoms roms, CocoDiskPak? diskController = null)
    {
        ArgumentNullException.ThrowIfNull(configuration);
        ArgumentNullException.ThrowIfNull(roms);
        configuration.Validate();
        CocoBoard board = configuration.Board;
        if (roms.IsCoco3 != board.HasGime
            || roms.IsDragon != board.IsDragon
            || roms.Basic64.IsEmpty == board.IsDragon64
            || roms.HighRom.IsEmpty == board.HighRom
            || roms.CharacterRom.IsEmpty == board.IsSpanishDragon)
        {
            throw new ArgumentException("The ROMs are not this model's.", nameof(roms));
        }

        Configuration = configuration;
        _timeRate = board.TimeRate;
        _referenceHertz = (int)Math.Round(board.ClockHertz);
        Bus = new(configuration, roms) { DiskController = diskController };
        CartridgeSlots = new(Bus);
        Processor = new(Bus, configuration.Cpu);
        Bus.Pia0.CycleCount = Bus.Pia1.CycleCount = () => Processor.CycleCount;
        Processor.Reset();
        Cassette = new(Bus);
    }

    /// <summary>
    ///  Gets the configuration.
    /// </summary>
    public CocoConfiguration Configuration { get; }

    /// <summary>
    ///  Gets the model.
    /// </summary>
    public CocoModel Model => Configuration.Model;

    /// <summary>
    ///  Gets the bus.
    /// </summary>
    public CocoBus Bus { get; }

    /// <summary>
    ///  Gets the CPU.
    /// </summary>
    public M6809Processor<CocoBus> Processor { get; }

    /// <summary>
    ///  Gets the cassette recorder.
    /// </summary>
    public CocoCassetteDrive Cassette { get; }

    /// <summary>
    ///  Gets the direct cartridge slot or the Multi-Pak's slots, by physical id.
    /// </summary>
    internal CocoCartridgeSlots CartridgeSlots { get; }

    /// <summary>
    ///  Gets the devices: the cassette recorder, the current disk controller's drives, the serial I/O port's output
    ///  and its printer, or a Dragon's printer and its serial port, the RS-232 Pak's, and the cartridge slots.
    /// </summary>
    public IReadOnlyList<IDevice> Devices
    {
        get
        {
            CocoDiskPak? controller = Bus.DiskController;
            CocoRs232Pak? pak = Bus.Rs232Pak;
            OutputDevice? printer = Bus.Printer?.Device ?? Bus.SerialPort.Printer?.Port.Device;
            IReadOnlyList<IDevice> cartridges = CartridgeSlots.Devices;
            if (_devices is null
                || printer != _devicesPrinter
                || controller != _devicesController
                || pak != _devicesPak
                || !ReferenceEquals(cartridges, _devicesCartridges))
            {
                List<IDevice> devices = [Cassette];
                if (controller is not null) { devices.AddRange(controller.Drives); }
                if (Bus.Printer is null) { devices.Add(Bus.SerialPort.Device); }
                if (printer is not null) { devices.Add(printer); }
                if (Bus.DragonSerial is { } serial) { devices.Add(serial.Device); }
                if (pak is not null) { devices.Add(pak.Device); }
                devices.AddRange(cartridges);
                _devices = [.. devices];
                _devicesController = controller;
                _devicesPak = pak;
                _devicesPrinter = printer;
                _devicesCartridges = cartridges;
            }

            return _devices;
        }
    }

    /// <summary>
    ///  Gets the CPU's bus activity in the last cycle.
    /// </summary>
    public ProcessorCycle LastCycle => Processor.LastCycle;

    /// <summary>
    ///  Advances one CPU cycle, then the video and keyboard by its time.
    /// </summary>
    public void StepCycle()
    {
        UpdateSignals();
        Bus.BeginCycle();
        Processor.StepCycle();
        Bus.Tick(Bus.CycleUnits());
        Bus.AfterCycle();

        // The lines as the cycle left them, so that the processor's halted state is current between cycles.
        UpdateSignals();
    }

    /// <summary>
    ///  Presses RESET: the SAM, PIAs and CPU restart; RAM is kept, so Color BASIC warm starts.
    /// </summary>
    public void Reset()
    {
        Bus.Reset();
        Processor.Reset();
        CartridgeSlots.AcknowledgeReset();
    }

    /// <summary>
    ///  Runs a number of CPU cycles.
    /// </summary>
    /// <param name="cycles">The cycles.</param>
    public void Run(ulong cycles)
    {
        for (ulong index = 0; index < cycles; index++) { StepCycle(); }
    }

    /// <summary>
    ///  Runs until the current or next instruction, or interrupt's or reset's sequence, reaches a boundary.
    /// </summary>
    /// <param name="maximumCycles">The most cycles to run.</param>
    /// <returns>
    ///  What reached the boundary, <see cref="StepStop.Waiting"/> once the 6809 waits in <c>SYNC</c> or <c>CWAI</c>,
    ///  or <see cref="StepStop.BudgetExhausted"/>, which a wait that nothing ends runs to; and the cycles run.
    /// </returns>
    public ProcessorExecutionResult StepInstruction(int maximumCycles = 64)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(maximumCycles);
        ulong start = Processor.CycleCount;
        bool started = !Processor.IsInstructionBoundary;
        bool tookInterrupt = Processor.IsTakingInterrupt;
        bool reset = Processor.IsResetting;
        for (int index = 0; index < maximumCycles; index++)
        {
            StepCycle();
            started |= Processor.FetchedOpcode || !Processor.IsInstructionBoundary;
            if (started && Processor.IsInstructionBoundary)
            {
                return new()
                {
                    Stop = Processor.IsWaiting
                        ? StepStop.Waiting
                        : ProcessorExecutionResult.SequenceStop(tookInterrupt, reset),
                    Cycles = Processor.CycleCount - start
                };
            }

            tookInterrupt |= Processor.IsTakingInterrupt;
            reset |= Processor.IsResetting;
        }

        return new() { Stop = StepStop.BudgetExhausted, Cycles = Processor.CycleCount - start };
    }

    // The bus drives IRQ, FIRQ, NMI and HALT; RESET is the processor's own. The lines are written only when they
    // change, as they rarely do.
    private void UpdateSignals()
    {
        const M6809Signals Driven = M6809Signals.InterruptRequest
            | M6809Signals.FastInterruptRequest
            | M6809Signals.NonMaskableInterrupt
            | M6809Signals.Halt;

        M6809Signals current = Processor.Signals;
        M6809Signals signals = current & ~Driven;
        if (Bus.InterruptRequested) { signals |= M6809Signals.InterruptRequest; }
        if (Bus.FastInterruptRequested) { signals |= M6809Signals.FastInterruptRequest; }
        if (Bus.NonMaskableInterruptRequested) { signals |= M6809Signals.NonMaskableInterrupt; }
        if (Bus.HaltRequested) { signals |= M6809Signals.Halt; }

        if (signals != current) { Processor.Signals = signals; }
    }

    string IMachine.Id => Configuration.Board.IsDragon ? "dragon" : "coco";

    ICpuDebugView IMachine.Cpu => Processor;

    IVideoSource IMachine.Video => Bus.VideoOutput;

    IReadOnlyList<string> IMachine.MemoryAreas => s_memoryAreas;

    byte IMachine.Peek(uint address) => Bus.Peek((ushort)address);

    int IMachine.MemoryArea(uint address) => (int)Bus.Area((ushort)address);

    /// <inheritdoc/>
    MemoryKind IMachine.AreaKind(int area) => Kind((CocoMemoryArea)area);

    void IMachine.QueueKey(byte code) => Bus.Keyboard.Type(code);

    /// <inheritdoc/>
    ulong IMachineClock.Ticks => Bus.TimeUnits;

    /// <inheritdoc/>
    ClockRate IMachineClock.TicksPerSecond => _timeRate;

    /// <inheritdoc/>
    int IMachineClock.ReferenceHertz => _referenceHertz;

    /// <inheritdoc/>
    int IMachineClock.CyclesWithin(ulong ticks, int maximum) =>
        IMachineClock.Estimate(ticks, maximum, _timeRate, _referenceHertz);

    /// <inheritdoc/>
    ResetKind IMachineLifecycle.Supported => ResetKind.Warm;

    /// <inheritdoc/>
    void IMachineLifecycle.Reset(ResetKind kind)
    {
        IMachineLifecycle.Check(ResetKind.Warm, kind);
        Reset();
    }

    /// <inheritdoc/>
    bool IMachineLifecycle.AtResetEntry =>
        IMachineLifecycle.AtEntry(Processor, (Bus.Peek(0xFFFE) << 8) | Bus.Peek(0xFFFF));

    /// <inheritdoc/>
    int IAudioSource.Channels => 1;

    /// <inheritdoc/>
    int IAudioSource.SampleRate => Bus.Audio.SampleRate;

    /// <inheritdoc/>
    void IAudioSource.Attach(IAudioSink? sink) => Bus.Audio.Sink = sink;

    /// <inheritdoc/>
    void IAudioSource.Flush() => Bus.Audio.Flush();

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A Dragon takes Latin-1, for the 200-E's Spanish letters; the others have no key for them.
    ///  </para>
    /// </remarks>
    int IKeyboard.MaximumCode => Configuration.Board.IsDragon ? 0xFF : 0x7F;

    /// <inheritdoc/>
    bool IKeyboard.Type(int code) => code is >= 0 and <= 0xFF && Bus.Keyboard.Type((byte)code);

    /// <inheritdoc/>
    int? IKeyboard.Pending => null;

    /// <inheritdoc/>
    Enum IMemoryInspection.ReadArea(uint address) => Bus.Area((ushort)address);

    /// <inheritdoc/>
    Enum IMemoryInspection.WriteArea(uint address) => Bus.Area((ushort)address);

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindAt(uint address) => Kind(Bus.Area((ushort)address));

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindOf(Enum area) => area is CocoMemoryArea typed ? Kind(typed) : MemoryKind.None;

    /// <inheritdoc/>
    bool IMemoryInspection.IsVideo(Enum area) => false;

    /// <inheritdoc/>
    bool IMemoryInspection.CanPoke(uint address) => Bus.Area((ushort)address) == CocoMemoryArea.Ram;

    /// <inheritdoc/>
    void IMemoryInspection.Poke(uint address, byte value)
    {
        if (!((IMemoryInspection)this).CanPoke(address)) { throw new ArgumentException($"${address:X4} is not RAM."); }
        Bus.Write((ushort)address, value);
    }

    private static MemoryKind Kind(CocoMemoryArea area) => area switch
    {
        CocoMemoryArea.None => MemoryKind.None,
        CocoMemoryArea.Ram => MemoryKind.Ram,
        CocoMemoryArea.Io => MemoryKind.Io,
        _ => MemoryKind.Rom
    };
}
