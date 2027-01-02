// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.M6502;

using Retrocore.Machines.Devices;
using Retrocore.Machines.States;
using Retrocore.Media;

namespace Retrocore.Machines.Apple2;

/// <summary>
///  A caller-clocked original or enhanced 128 KiB IIe, independent of UI and debugger protocols.
/// </summary>
[Stateful]
public sealed partial class Apple2Machine
    : IMachine, IMachineClock, IMachineLifecycle, IMachineState, IAudioSource, IKeyboard, IMemoryInspection
{

    private static readonly string[] s_memoryAreas = Enum.GetNames<Apple2MemoryArea>();
    private bool _deviceIrq;

    [NotStateYet]
    private readonly Apple2cAccelerator? _accelerator;

    // The IIc Plus always takes the special path; on other models only an unfinished SoftCard cycle does.
    private bool _specialCycle;
    private bool _softCardSteps;

    // Whether the SoftCard held the 6502 in the last cycle.
    private bool _held;

    // A card owns its drive wrappers; the cache must not keep a removed card alive.
    [NotState("What shows the drives")]
    private readonly ConditionalWeakTable<DiskIIController, Apple2FloppyDrive[]> _slotDrives = [];
    [NotState("What shows the drives")]
    private IDevice[]? _devices;
    private (int Changes, bool Slot6, int PortDevices) _devicesKey;

    /// <summary>
    ///  Constructs a machine.
    /// </summary>
    /// <param name="model">The processor and ROM configuration.</param>
    /// <param name="roms">Caller-supplied firmware.</param>
    /// <param name="disk">An optional disk for the Retrocore Block Controller, which installs it in slot 7.</param>
    /// <param name="blockController">
    ///  Whether slot 7 holds the Retrocore Block Controller when <paramref name="disk"/> is null, with its slot empty.
    /// </param>
    public Apple2Machine(Apple2Model model, Apple2Roms roms, IBlockDevice? disk = null, bool blockController = false)
    {
        if (!Enum.IsDefined(model))
        {
            throw new ArgumentOutOfRangeException(nameof(model));
        }

        Model = model;
        Bus = new Apple2Bus(model, roms, disk, blockController);
        _accelerator = Bus.Ports?.Accelerator;
        _specialCycle = _accelerator is not null;
        Processor = new(Bus, model.Processor());
        Processor.Reset();
        Drives = [new(Bus.DiskII, drive: 1), new(Bus.DiskII, drive: 2)];
        _slotDrives.Add(Bus.DiskII, [.. Drives]);
    }

    /// <summary>
    ///  Gets the drives on a slot's Disk II card.
    /// </summary>
    /// <param name="slot">The slot, 1 to 7.</param>
    /// <returns>Drives 1 and 2, or none when the slot has no Disk II card.</returns>
    public IReadOnlyList<Apple2FloppyDrive> DrivesIn(int slot)
    {
        if (Bus.DiskIIIn(slot) is not { } card) { return []; }
        if (!_slotDrives.TryGetValue(card, out Apple2FloppyDrive[]? drives))
        {
            drives = [new(card, drive: 1, slot), new(card, drive: 2, slot)];
            _slotDrives.Add(card, drives);
        }

        return drives;
    }

    /// <summary>
    ///  Presses CONTROL-RESET: the soft switches and devices reset and the processor takes its reset vector; RAM,
    ///  media and the keyboard are kept, so the firmware can tell a warm reset from a cold one. A cycle
    ///  <see cref="StepTState"/> stopped in the middle of finishes first, as a reset comes between cycles.
    /// </summary>
    public void Reset()
    {
        if (MidCycle) { FinishSoftCardCycle(); }

        Bus.HoldButtonsThroughReset();
        Bus.ResetDevices();
        Bus.ResetSwitches();
        Processor.Reset();
    }

    /// <summary>
    ///  Gets the Disk II card's drives, which are installed once the card's firmware is.
    /// </summary>
    [NotState("What shows the drives")]
    public IReadOnlyList<Apple2FloppyDrive> Drives { get; }

    /// <summary>
    ///  Gets the Retrocore Block Controller in slot 7, or null when the machine was made without it.
    /// </summary>
    public RetrocoreBlockController? BlockController => Bus.BlockController;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The drives of each slot's Disk II card or the 3.5 controller, the ProFile on each slot's ProFile card, the hard
    ///   disks of its SCSI card, and the port or printer of its Super Serial Card or Grappler+, in slot order, then slot
    ///   seven's Retrocore Block Controller. On a IIc, the disk port's drives and what is on its serial ports. The
    ///   list is made again only when a card goes in or comes out, or something else goes on a port.
    ///  </para>
    /// </remarks>
    public IReadOnlyList<IDevice> Devices
    {
        get
        {
            (int, bool, int) key = (Bus.CardChanges, Bus.DiskII.IsInstalled, Bus.Ports?.Disks.Devices.Count ?? 0);
            if (_devices is null || key != _devicesKey)
            {
                List<IDevice> devices = [];
                for (int slot = 1; slot <= 7; slot++)
                {
                    devices.AddRange(DrivesIn(slot));
                    if (slot == Bus.Disk35ControllerSlot) { devices.AddRange(Bus.Disk35Drives); }
                    if (Bus.ProFileIn(slot) is { } proFile) { devices.Add(proFile.Drive); }
                    if (Bus.ScsiIn(slot) is { } scsi) { devices.AddRange(scsi.Disks); }
                    if (Bus.SuperSerialIn(slot) is { } serial) { devices.Add(serial.Device); }
                    if (Bus.GrapplerIn(slot) is { } grappler) { devices.Add(grappler.Port.Device); }
                }

                if (Bus.Ports is { } ports) { devices.AddRange(ports.Devices); }
                if (BlockController is not null) { devices.Add(BlockController); }
                _devices = [.. devices];
                _devicesKey = key;
            }

            return _devices;
        }
    }

    /// <summary>
    ///  Gets the selected machine configuration.
    /// </summary>
    public Apple2Model Model { get; }

    /// <summary>
    ///  Gets the IIe memory and devices.
    /// </summary>
    public Apple2Bus Bus { get; }

    /// <summary>
    ///  Gets the machine-independent CPU.
    /// </summary>
    public Processor<Apple2Bus> Processor { get; }

    /// <summary>
    ///  Gets or sets an external IRQ source ORed with the cards' interrupt outputs.
    ///  Use this input rather than changing the CPU IRQ bit while a device owns that bit.
    /// </summary>
    [NotState("The host's")]
    public bool ExternalIrq { get; set; }

    /// <summary>
    ///  Advances the CPU and machine devices by one cycle, or finishes the cycle <see cref="StepTState"/> started.
    /// </summary>
    public void StepCycle()
    {
        if (_specialCycle)
        {
            StepSpecialCycle();
            return;
        }

        BeginCycle();
        if (Bus.SoftCard is { Running: true } card)
        {
            StartSoftCardCycle(card);
            FinishSoftCardCycle();
            return;
        }

        Processor.StepCycle();
        Bus.Tick();
    }

    /// <summary>
    ///  Advances by one of the SoftCard's Z80 T-states while it runs, half a cycle, so a debugger can stop at a Z80
    ///  instruction that starts mid-cycle; otherwise by a whole cycle, as <see cref="StepCycle"/> does.
    /// </summary>
    public void StepTState()
    {
        if (_specialCycle)
        {
            StepSpecialCycle();
            return;
        }

        BeginCycle();
        if (Bus.SoftCard is { Running: true } card)
        {
            StartSoftCardCycle(card);
            _specialCycle = true;
            return;
        }

        Processor.StepCycle();
        Bus.Tick();
    }

    /// <summary>
    ///  Gets whether <see cref="StepTState"/> has run the first half of a cycle.
    /// </summary>
    public bool MidCycle => _specialCycle && _accelerator is null;

    [MethodImpl(MethodImplOptions.NoInlining)]
    private void StepSpecialCycle()
    {
        if (_accelerator is { } accelerator)
        {
            BeginCycle();
            Processor.StepCycle();
            ProcessorCycle cycle = Processor.LastCycle;
            Bus.Pass(accelerator, (ushort)cycle.Address, cycle.Operation == BusOperation.Write);
        }
        else
        {
            FinishSoftCardCycle();
        }
    }

    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    private void BeginCycle()
    {
        bool irq = ExternalIrq || Bus.InterruptRequested;
        if (irq || _deviceIrq)
        {
            Processor.Signals = (Processor.Signals & ~ProcessorSignals.InterruptRequest)
                | (irq ? ProcessorSignals.InterruptRequest : ProcessorSignals.None);
        }

        _deviceIrq = irq;
        _held = false;
        Bus.Video.ScanCycle();
    }

    // The SoftCard's Z80 has the bus, or is finishing its last instruction after giving it back. The card holds the
    // 6502 at its next read, which is its next opcode fetch; until the 6502 gets there, the Z80 waits. After the
    // Z80 gives the bus back, both run until the Z80's next access, which WAIT holds. The Z80 runs a T-state in each
    // half of the cycle.
    private void StartSoftCardCycle(SoftCard card)
    {
        bool held = card.OwnsBus && Processor.IsInstructionBoundary;
        if (!held) { Processor.StepCycle(); }
        _held = held;
        _softCardSteps = held || !card.OwnsBus;
        if (_softCardSteps) { card.StepTState(Processor.Registers.ProgramCounter); }
    }

    private void FinishSoftCardCycle()
    {
        _specialCycle = false;
        if (_softCardSteps && Bus.SoftCard is { } card) { card.StepTState(Processor.Registers.ProgramCounter); }
        Bus.Tick();
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   While a SoftCard holds the 6502, its last access is marked stalled: the cycle went by without it.
    ///  </para>
    /// </remarks>
    public ProcessorCycle LastCycle => _held ? Processor.LastCycle with { IsStalled = true } : Processor.LastCycle;

    /// <summary>
    ///  Executes an exact cycle budget.
    /// </summary>
    /// <param name="cycles">
    ///  The cycle budget, in the machine's cycles. An Apple IIc Plus's processor can have four in one, and may run one
    ///  cycle past it.
    /// </param>
    public void Run(ulong cycles)
    {
        if (_accelerator is not null)
        {
            RunAccelerated(cycles);
            return;
        }

        for (ulong i = 0; i < cycles; i++) { StepCycle(); }
    }

    [MethodImpl(MethodImplOptions.NoInlining)]
    private void RunAccelerated(ulong cycles)
    {
        ulong end = Bus.CycleCount + cycles;
        while (Bus.CycleCount < end) { StepSpecialCycle(); }
    }

    /// <summary>
    ///  Completes an instruction within an explicit cycle budget.
    /// </summary>
    /// <param name="maximumCycles">The maximum number of cycles.</param>
    /// <returns>The execution result.</returns>
    public ProcessorExecutionResult StepInstruction(int maximumCycles = 32)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(maximumCycles);
        // Counts steps, not the machine's cycles, of which an Apple IIc Plus's can take none or two. They go on while a
        // SoftCard holds the 6502.
        ulong cycles = 0;
        bool instruction = Processor.CurrentOpCode is not null;
        for (int i = 0; i < maximumCycles; i++)
        {
            StepCycle();
            cycles++;
            instruction |= Processor.FetchedOpcode;
            if (Processor.Status != ProcessorExecutionStatus.Running)
            {
                return new()
                {
                    Stop = ProcessorExecutionResult.StopFor(Processor.Status, StepStop.InstructionRetired),
                    Cycles = cycles
                };
            }

            if (instruction && Processor.IsInstructionBoundary)
            {
                return new() { Stop = StepStop.InstructionRetired, Cycles = cycles };
            }
        }

        return new() { Stop = StepStop.BudgetExhausted, Cycles = cycles };
    }

    /// <inheritdoc/>
    string IMachine.Id => "apple2";

    /// <inheritdoc/>
    ICpuDebugView IMachine.Cpu => Processor;

    /// <inheritdoc/>
    IVideoSource IMachine.Video => Bus.Video;

    /// <inheritdoc/>
    IReadOnlyList<string> IMachine.MemoryAreas => s_memoryAreas;

    /// <inheritdoc/>
    byte IMachine.Peek(uint address) => Bus.Peek((ushort)address);

    /// <inheritdoc/>
    int IMachine.MemoryArea(uint address) => (int)Bus.ReadArea((ushort)address);

    /// <inheritdoc/>
    MemoryKind IMachine.AreaKind(int area) => Kind((Apple2MemoryArea)area);

    /// <inheritdoc/>
    void IMachine.QueueKey(byte code) => Bus.QueueKey(code);

    /// <inheritdoc/>
    ulong IMachineClock.Ticks => Bus.CycleCount;

    /// <inheritdoc/>
    ClockRate IMachineClock.TicksPerSecond => ClockRate.FromHertz(ReferenceHertz);

    /// <inheritdoc/>
    int IMachineClock.ReferenceHertz => ReferenceHertz;

    /// <inheritdoc/>
    int IMachineClock.CyclesWithin(ulong ticks, int maximum) => IMachineClock.OneCycleATick(ticks, maximum);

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
        IMachineLifecycle.AtEntry(Processor, Bus.Peek(0xFFFC) | (Bus.Peek(0xFFFD) << 8));

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Two while the Mockingboard is in and mixed, as its two sound chips are left and right; the speaker alone is one.
    ///  </para>
    /// </remarks>
    int IAudioSource.Channels => Bus.MockingboardInstalled && Bus.Audio.MixMockingboard ? 2 : 1;

    /// <inheritdoc/>
    int IAudioSource.SampleRate => Bus.Audio.SampleRate;

    /// <inheritdoc/>
    void IAudioSource.Attach(IAudioSink? sink) => Bus.Audio.Sink = sink;

    /// <inheritdoc/>
    void IAudioSource.Flush() => Bus.Audio.Flush();

    /// <inheritdoc/>
    int IKeyboard.MaximumCode => 0x7F;

    /// <inheritdoc/>
    bool IKeyboard.Type(int code) => code is >= 0 and <= 0x7F && Typed(code);

    /// <inheritdoc/>
    int? IKeyboard.Pending => Bus.KeysWaiting;

    /// <inheritdoc/>
    Enum IMemoryInspection.ReadArea(uint address) => Bus.ReadArea((ushort)address);

    /// <inheritdoc/>
    Enum IMemoryInspection.WriteArea(uint address) => Bus.WriteArea((ushort)address);

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindAt(uint address) => Kind(Bus.ReadArea((ushort)address));

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindOf(Enum area) => area is Apple2MemoryArea typed ? Kind(typed) : MemoryKind.None;

    /// <inheritdoc/>
    bool IMemoryInspection.IsVideo(Enum area) => false;

    /// <inheritdoc/>
    bool IMemoryInspection.CanPoke(uint address) => Bus.HoldsRam(Bus.ReadArea((ushort)address), (ushort)address);

    /// <inheritdoc/>
    void IMemoryInspection.Poke(uint address, byte value)
    {
        if (!Bus.PokeArea(Bus.ReadArea((ushort)address), (ushort)address, value))
        {
            throw new ArgumentException($"${address:X4} is not RAM.");
        }
    }

    /// <summary>
    ///  The machine's cycles a second, which are the CPU's but on an Apple IIc Plus: 14.31818 MHz / 14, with one cycle in 65 two 14 MHz ticks longer.
    /// </summary>
    internal const int ReferenceHertz = 1_020_484;

    // Types a key, which the keyboard holds until the program takes it.
    private bool Typed(int code)
    {
        Bus.QueueKey((byte)code);
        return true;
    }

    private MemoryKind Kind(Apple2MemoryArea area) => area switch
    {
        Apple2MemoryArea.None => MemoryKind.None,
        Apple2MemoryArea.Io => MemoryKind.Io,
        Apple2MemoryArea.Slot4Rom when Bus.MockingboardInstalled => MemoryKind.Io,
        Apple2MemoryArea.SystemRom
            or (>= Apple2MemoryArea.Slot1Rom and <= Apple2MemoryArea.Slot7Rom)
            or Apple2MemoryArea.CardRom => MemoryKind.Rom,
        _ => MemoryKind.Ram
    };
}
