// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.Z80;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Trs80;

/// <summary>
///  A caller-clocked TRS-80 Model II, 12 or 16 (its Z80 side), independent of UI and debugger protocols.
/// </summary>
/// <remarks>
///  <para>
///   The Z80 runs at 4 MHz. Its peripherals interrupt in mode 2 through the daisy chain: the device that requests
///   puts its vector on the bus when the Z80 acknowledges, and holds off the devices after it until the routine
///   returns with <c>RETI</c>, which the machine sees in the opcodes the Z80 fetches.
///  </para>
///  <para>
///   As the CPU board's wait logic does, WAIT adds one T-state to every M1 opcode fetch, and to every memory read
///   and write while the boot ROM is enabled (Radio Shack's Model II Technical Reference Manual, 1980, Wait State
///   Generation Logic, page 20). An interrupt acknowledge, M1 without MREQ, gets only the Z80's own two.
///  </para>
///  <para>
///   The DMA takes the bus with BUSREQ at the end of a machine cycle, and the Z80 stands still until it gives it back
///   (see <see cref="Z80Dma"/> and <see cref="Z80Processor{TBus}.IsBusReleased"/>).
///  </para>
/// </remarks>
public sealed class Trs80Model2Machine
    : IMachine, IMachineClock, IMachineLifecycle, IKeyboard, IKeyMatrix, IMemoryInspection
{
    /// <summary>
    ///  The first <see cref="IKeyMatrix"/> code: a key's code is this plus its position on the keyboard's matrix
    ///  (<see cref="Trs80Model2Keyboard.Position"/>).
    /// </summary>
    public const int FirstMatrixKey = 0x100;
    private static readonly string[] s_memoryAreas = Enum.GetNames<Trs80Model2MemoryArea>();

    /// <summary>
    ///  Constructs a machine and resets it.
    /// </summary>
    /// <param name="configuration">The machine and its options.</param>
    /// <param name="roms">The caller-supplied boot ROM and character generator.</param>
    /// <exception cref="ArgumentException">The configuration is invalid.</exception>
    public Trs80Model2Machine(Trs80Model2Configuration configuration, Trs80Model2Roms roms)
    {
        ArgumentNullException.ThrowIfNull(configuration);
        ArgumentNullException.ThrowIfNull(roms);
        configuration.Validate();
        Configuration = configuration;
        Bus = new(configuration, roms);
        Processor = new(Bus);
        List<FloppyDrive> drives = [];
        for (int drive = 0; drive < WesternDigitalFloppyDiskController.DriveCount; drive++)
        {
            drives.Add(new(Bus.Disks, drive, DriveInfo(drive, configuration.Variant)));
        }

        Drives = drives;
    }

    private static DeviceInfo DriveInfo(int drive, Trs80Model2Variant variant) => new()
    {
        Name = $"Drive {drive}",
        ShortName = $":{drive}",
        Description = variant == Trs80Model2Variant.Model2 && drive == 0
            ? "8-inch floppy drive, built in"
            : "8-inch floppy drive",
        FloppySize = FloppySize.Inch8,
        Controller = "FD1791 with the Z80 DMA, selected at port $EF",
        Formats = ["imd", "dmk", "jv3", "dsk", "td0", "hfe", "a2r", "scp", "raw"],
        SaveFormats = ["imd", "dmk", "jv3", "hfe"],
        Operations = MediaOperations.Insert | MediaOperations.Eject | MediaOperations.WriteProtect | MediaOperations.Save,
        Tracks = 77,
        Sides = 2
    };

    /// <summary>
    ///  Gets the floppy drives.
    /// </summary>
    public IReadOnlyList<FloppyDrive> Drives { get; }

    /// <inheritdoc/>
    public IReadOnlyList<IDevice> Devices => [.. Drives, Bus.Printer, Bus.SerialA, Bus.SerialB];

    /// <summary>
    ///  Gets the configuration.
    /// </summary>
    public Trs80Model2Configuration Configuration { get; }

    /// <summary>
    ///  Gets the memory and devices.
    /// </summary>
    public Trs80Model2Bus Bus { get; }

    /// <summary>
    ///  Gets the Z80.
    /// </summary>
    public Z80Processor<Trs80Model2Bus> Processor { get; }

    /// <summary>
    ///  Gets whether a device on the daisy chain requests an interrupt.
    /// </summary>
    public bool InterruptRequested => Bus.DaisyChain.PendingVector is not null;

    /// <summary>
    ///  Advances the machine one T-state; <see cref="LastCycle"/> then describes the CPU's bus activity.
    /// </summary>
    public void StepCycle()
    {
        UpdateSignals();
        bool boardWait = BoardWaits();
        if (boardWait) { Processor.Signals |= Z80Signals.Wait; }
        Processor.StepCycle();

        // The board's wait lasts the one T-state, so WAIT another caller sets is never taken for it.
        if (boardWait) { Processor.Signals &= ~Z80Signals.Wait; }
        CompleteCycle();
    }

    private void UpdateSignals()
    {
        Z80Signals current = Processor.Signals;
        Z80Signals signals = current & ~(Z80Signals.InterruptRequest | Z80Signals.NonMaskableInterrupt);
        if (Bus.DaisyChain.Request() is { } vector)
        {
            signals |= Z80Signals.InterruptRequest;
            Processor.InterruptData = vector;
        }

        if (Bus.NmiRequested) { signals |= Z80Signals.NonMaskableInterrupt; }
        if (signals != current) { Processor.Signals = signals; }
    }

    // The CPU board's wait logic adds one wait state to every M1 opcode fetch, for its 200 ns RAM, and to every memory
    // access while the boot ROM, a 300 ns part, is enabled. WAIT another caller holds stands for it.
    private bool BoardWaits()
    {
        Z80MemoryAccess access = Processor.AccessSamplingWait;
        return access != Z80MemoryAccess.None
            && (Processor.Signals & Z80Signals.Wait) == 0
            && (access == Z80MemoryAccess.OpcodeFetch || Bus.BootRomEnabled)
            && !Processor.IsHeld;
    }

    private void CompleteCycle()
    {
        if (Processor.FetchedOpcode)
        {
            Bus.DaisyChain.ObserveFetch(Processor.AcknowledgedInterrupt, Processor.LastBusValue);
        }

        if (Bus.Dma.IsActive) { TickDma(); }
        Bus.TickDevices();
    }

    [MethodImpl(MethodImplOptions.NoInlining)]
    private void TickDma()
    {
        Bus.Dma.Tick(Processor.IsBusReleased);
        Z80Signals signals = Processor.Signals & ~Z80Signals.BusRequest;
        Processor.Signals = Bus.Dma.BusRequest ? signals | Z80Signals.BusRequest : signals;
    }

    /// <inheritdoc/>
    public ProcessorCycle LastCycle => Processor.LastCycle;

    /// <summary>
    ///  Presses the reset switch, which resets the Z80 and switches the boot ROM in. The DMA goes on: only
    ///  Zilog's later CMOS part in a PLCC package has a reset input (UM008101-0601), and this is the NMOS one.
    /// </summary>
    public void Reset()
    {
        Processor.Reset();
        Bus.Reset();
        Bus.DaisyChain.Reset();
    }

    /// <summary>
    ///  Runs an exact number of T-states.
    /// </summary>
    /// <param name="cycles">The T-states.</param>
    public void Run(ulong cycles)
    {
        for (ulong index = 0; index < cycles; index++) { StepCycle(); }
    }

    /// <summary>
    ///  Finishes the current instruction, or runs one, within a T-state limit. HALT waits unless the input pins or a
    ///  latched NMI can wake it; interrupt entry starts only at an instruction boundary.
    /// </summary>
    /// <param name="maximumCycles">The most T-states to run.</param>
    /// <returns>Why it stopped and the T-states it ran.</returns>
    public ProcessorExecutionResult StepInstruction(int maximumCycles = 64)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(maximumCycles);
        ulong start = Processor.CycleCount;
        bool tookInterrupt = Processor.IsTakingInterrupt;
        for (int index = 0; index < maximumCycles; index++)
        {
            // A T-state without the bus, the one that takes it back included, doesn't reach a boundary.
            bool released = Processor.IsBusReleased;
            if (Processor.IsWaiting && Processor.IsInstructionBoundary && !released)
            {
                // A clock NMI can remain latched after its acknowledgement clears the line.
                UpdateSignals();
                if (Processor.StepInstruction(1).Stop == StepStop.Waiting)
                {
                    return new() { Stop = StepStop.Waiting, Cycles = Processor.CycleCount - start };
                }

                CompleteCycle();
            }
            else
            {
                StepCycle();
            }

            if (Processor.IsInstructionBoundary && !released)
            {
                return new()
                {
                    Stop = ProcessorExecutionResult.SequenceStop(tookInterrupt, reset: false),
                    Cycles = Processor.CycleCount - start
                };
            }

            tookInterrupt |= Processor.IsTakingInterrupt;
        }

        return new() { Stop = StepStop.BudgetExhausted, Cycles = Processor.CycleCount - start };
    }

    /// <inheritdoc/>
    string IMachine.Id => "trs80-model2";

    /// <inheritdoc/>
    ICpuDebugView IMachine.Cpu => Processor;

    /// <inheritdoc/>
    IVideoSource IMachine.Video => Bus.Video;

    /// <inheritdoc/>
    IReadOnlyList<string> IMachine.MemoryAreas => s_memoryAreas;

    /// <inheritdoc/>
    byte IMachine.Peek(uint address) => Bus.Peek((ushort)address);

    /// <inheritdoc/>
    int IMachine.MemoryArea(uint address) => (int)Bus.Area((ushort)address);

    /// <inheritdoc/>
    MemoryKind IMachine.AreaKind(int area) => Kind((Trs80Model2MemoryArea)area);

    /// <inheritdoc/>
    void IMachine.QueueKey(byte code) => Bus.Keyboard.Type(code);

    /// <inheritdoc/>
    ulong IMachineClock.Ticks => Processor.CycleCount;

    /// <inheritdoc/>
    ClockRate IMachineClock.TicksPerSecond => ClockRate.FromHertz(Trs80Model2Timing.ClockHertz);

    /// <inheritdoc/>
    int IMachineClock.ReferenceHertz => Trs80Model2Timing.ClockHertz;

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
    /// <remarks>
    ///  <para>
    ///   The reset switch resets the Z80, which starts the boot ROM at <c>$0000</c>.
    ///  </para>
    /// </remarks>
    bool IMachineLifecycle.AtResetEntry => IMachineLifecycle.AtEntry(Processor, 0);

    /// <inheritdoc/>
    int IKeyboard.MaximumCode => 0xFF;

    /// <inheritdoc/>
    bool IKeyboard.Type(int code) => code is >= 0 and <= 0xFF && Bus.Keyboard.Type((byte)code);

    /// <inheritdoc/>
    int? IKeyboard.Pending => null;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Any key of the keyboard's matrix, REPEAT and the other modifiers among them, held until
    ///   <see cref="IKeyMatrix.Release"/>: <see cref="FirstMatrixKey"/> plus its position.
    ///  </para>
    /// </remarks>
    bool IKeyMatrix.Press(int key) => key >= FirstMatrixKey && Bus.Keyboard.Press(key - FirstMatrixKey);

    /// <inheritdoc/>
    void IKeyMatrix.Release(int key)
    {
        if (key >= FirstMatrixKey) { Bus.Keyboard.Release(key - FirstMatrixKey); }
    }

    /// <inheritdoc/>
    Enum IMemoryInspection.ReadArea(uint address) => Bus.Area((ushort)address);

    /// <inheritdoc/>
    Enum IMemoryInspection.WriteArea(uint address) => Bus.Area((ushort)address);

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindAt(uint address) => Kind(Bus.Area((ushort)address));

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindOf(Enum area) =>
        area is Trs80Model2MemoryArea typed ? Kind(typed) : MemoryKind.None;

    /// <inheritdoc/>
    bool IMemoryInspection.IsVideo(Enum area) => area is Trs80Model2MemoryArea.Video;

    /// <inheritdoc/>
    bool IMemoryInspection.CanPoke(uint address) =>
        Bus.Area((ushort)address) is Trs80Model2MemoryArea.Ram or Trs80Model2MemoryArea.Video;

    /// <inheritdoc/>
    void IMemoryInspection.Poke(uint address, byte value)
    {
        if (!((IMemoryInspection)this).CanPoke(address))
        {
            throw new ArgumentException($"${address:X4} is not RAM or video RAM.");
        }

        Bus.Write((ushort)address, value);
    }

    private static MemoryKind Kind(Trs80Model2MemoryArea area) => area switch
    {
        Trs80Model2MemoryArea.Rom => MemoryKind.Rom,
        Trs80Model2MemoryArea.None => MemoryKind.None,
        _ => MemoryKind.Ram
    };
}
