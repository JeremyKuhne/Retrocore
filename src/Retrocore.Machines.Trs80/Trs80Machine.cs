// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.Z80;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Trs80;

/// <summary>
///  A caller-clocked TRS-80 Model I, independent of UI and debugger protocols.
/// </summary>
public sealed partial class Trs80Machine
    : IMachine, IMachineClock, IMachineLifecycle, IKeyboard, IMemoryInspection, IMachineState
{
    private static readonly string[] s_memoryAreas = Enum.GetNames<Trs80MemoryArea>();

    // T-states the reset button holds NMI low: long enough for the Z80 to see the edge.
    private const int ResetPressCycles = 4;
    private int _resetHeld;

    /// <summary>
    ///  The Z80's non-maskable interrupt handler, where the reset button sends it.
    /// </summary>
    public const ushort ResetHandler = 0x0066;

    /// <summary>
    ///  Constructs a machine and resets it.
    /// </summary>
    /// <param name="configuration">The ROM, memory and options.</param>
    /// <param name="roms">Caller-supplied BASIC and character generator.</param>
    /// <exception cref="ArgumentException">The configuration is invalid, or BASIC does not match it.</exception>
    public Trs80Machine(Trs80Configuration configuration, Trs80Roms roms)
    {
        ArgumentNullException.ThrowIfNull(configuration);
        ArgumentNullException.ThrowIfNull(roms);
        configuration.Validate();
        int expected = configuration.Rom == Trs80Rom.Level1 ? 0x1000 : 0x3000;
        if (roms.System.Length != expected)
        {
            throw new ArgumentException("BASIC's size does not match the configured ROM.", nameof(roms));
        }

        Configuration = configuration;
        Bus = new(configuration, roms);
        Processor = new(Bus);
        bool level1 = configuration.Rom == Trs80Rom.Level1;
        Cassette = new(Bus.Cassette, level1 ? 250 : 500, "$FF", level1 ? "Level I" : "Level II", romSwitches: true);
        List<FloppyDrive> drives = [];
        for (int drive = 0; Bus.HasDiskController && drive < WesternDigitalFloppyDiskController.DriveCount; drive++)
        {
            drives.Add(new(Bus.Disks, drive, DriveInfo(drive, configuration.Doubler)));
        }

        Drives = drives;
    }

    // The Expansion Interface's drives, by the controller and doubler it has.
    private static DeviceInfo DriveInfo(int drive, Trs80Doubler doubler) => new()
    {
        Name = $"Drive {drive}",
        ShortName = $":{drive}",
        Description = "5¼-inch floppy drive",
        FloppySize = FloppySize.Inch525,
        Controller = doubler switch
        {
            Trs80Doubler.Percom => "FD1771 with a Percom doubler's WD1791, in the Expansion Interface",
            Trs80Doubler.Tandy => "FD1771 with the Radio Shack doubler's WD1791, in the Expansion Interface",
            Trs80Doubler.Both => "FD1771 with a WD1791 doubler (Percom or Radio Shack), in the Expansion Interface",
            _ => "FD1771 in the Expansion Interface"
        },
        Formats = ["dsk", "jv1", "jv3", "dmk", "imd", "td0", "hfe", "a2r", "scp", "raw"],
        SaveFormats = ["jv3", "dmk", "imd", "dsk", "jv1", "hfe"],
        Operations = MediaOperations.Insert | MediaOperations.Eject | MediaOperations.WriteProtect | MediaOperations.Save,
        Tracks = 40,

        // Drive 3's select line is the other drives' side select, so drive 3 is single-sided.
        Sides = drive == 3 ? 1 : 2
    };

    /// <summary>
    ///  Gets the cassette recorder.
    /// </summary>
    public Trs80CassetteDrive Cassette { get; }

    /// <summary>
    ///  Gets the floppy drives, or none without the disk controller.
    /// </summary>
    public IReadOnlyList<FloppyDrive> Drives { get; }

    /// <inheritdoc/>
    public IReadOnlyList<IDevice> Devices =>
        Configuration.ExpansionInterface ? [Cassette, .. Drives, Bus.Printer] : [Cassette, .. Drives];

    /// <summary>
    ///  Gets the configuration.
    /// </summary>
    public Trs80Configuration Configuration { get; }

    /// <summary>
    ///  Gets the memory and devices.
    /// </summary>
    public Trs80Bus Bus { get; }

    /// <summary>
    ///  Gets the Z80.
    /// </summary>
    public Z80Processor<Trs80Bus> Processor { get; }

    /// <summary>
    ///  Advances the machine one T-state; <see cref="LastCycle"/> then describes the CPU's bus activity.
    /// </summary>
    public void StepCycle()
    {
        UpdateSignals();
        Processor.StepCycle();
        CompleteCycle();
    }

    private void UpdateSignals()
    {
        Z80Signals signals = Processor.Signals & ~(Z80Signals.InterruptRequest | Z80Signals.NonMaskableInterrupt);
        if (Bus.InterruptRequested) { signals |= Z80Signals.InterruptRequest; }
        if (_resetHeld > 0)
        {
            signals |= Z80Signals.NonMaskableInterrupt;
        }

        if (Processor.Signals != signals) { Processor.Signals = signals; }
    }

    private void CompleteCycle()
    {
        if (_resetHeld > 0) { _resetHeld--; }
        Bus.Tick();
    }

    /// <inheritdoc/>
    public ProcessorCycle LastCycle => Processor.LastCycle;

    /// <summary>
    ///  Presses the reset button, which raises the Z80's non-maskable interrupt rather than its RESET line. The
    ///  Level II ROM's handler at <see cref="ResetHandler"/> boots a disk when the Expansion Interface's controller
    ///  answers, and otherwise restarts BASIC, keeping the program in memory.
    /// </summary>
    public void Reset() => _resetHeld = ResetPressCycles;

    /// <summary>
    ///  Runs an exact number of T-states.
    /// </summary>
    /// <param name="cycles">The T-states.</param>
    public void Run(ulong cycles)
    {
        for (ulong index = 0; index < cycles; index++) { StepCycle(); }
    }

    /// <summary>
    ///  Finishes the current instruction, or runs one, within a T-state limit. HALT waits unless the combined
    ///  input pins or a latched NMI can wake it; interrupt entry starts only at an instruction boundary.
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
            if (Processor.IsWaiting && Processor.IsInstructionBoundary)
            {
                // Let the core decide from both the next pins and its latched edges, without spending idle cycles.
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

            if (Processor.IsInstructionBoundary)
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
    string IMachine.Id => "trs80-model1";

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
    MemoryKind IMachine.AreaKind(int area) => Kind((Trs80MemoryArea)area);

    /// <inheritdoc/>
    void IMachine.QueueKey(byte code) => Bus.Keyboard.Type(code);

    /// <inheritdoc/>
    ulong IMachineClock.Ticks => Processor.CycleCount;

    /// <inheritdoc/>
    ClockRate IMachineClock.TicksPerSecond => ClockRate.FromHertz(Trs80Timing.ClockHertz);

    /// <inheritdoc/>
    int IMachineClock.ReferenceHertz => Trs80Timing.ClockHertz;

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
    ///   The reset button raises a non-maskable interrupt, which the Z80 takes at the end of the instruction it is in;
    ///   its handler is at <c>$0066</c>.
    ///  </para>
    /// </remarks>
    bool IMachineLifecycle.AtResetEntry => IMachineLifecycle.AtEntry(Processor, ResetHandler);

    /// <inheritdoc/>
    int IKeyboard.MaximumCode => 0x7F;

    /// <inheritdoc/>
    bool IKeyboard.Type(int code) => code is >= 0 and <= 0x7F && Bus.Keyboard.Type((byte)code);

    /// <inheritdoc/>
    int? IKeyboard.Pending => null;

    /// <inheritdoc/>
    Enum IMemoryInspection.ReadArea(uint address) => Bus.Area((ushort)address);

    /// <inheritdoc/>
    Enum IMemoryInspection.WriteArea(uint address) => Bus.Area((ushort)address);

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindAt(uint address) => Kind(Bus.Area((ushort)address));

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindOf(Enum area) => area is Trs80MemoryArea typed ? Kind(typed) : MemoryKind.None;

    /// <inheritdoc/>
    bool IMemoryInspection.IsVideo(Enum area) => area is Trs80MemoryArea.Video;

    /// <inheritdoc/>
    bool IMemoryInspection.CanPoke(uint address) => Bus.Area((ushort)address) is Trs80MemoryArea.Ram or Trs80MemoryArea.Video;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Video memory is written directly, so the poke makes no snow on the screen as the CPU's write would.
    ///  </para>
    /// </remarks>
    void IMemoryInspection.Poke(uint address, byte value)
    {
        switch (Bus.Area((ushort)address))
        {
            case Trs80MemoryArea.Ram:
                Bus.Write((ushort)address, value);
                break;
            case Trs80MemoryArea.Video:
                Bus.Video.Write((int)(address & 0x3FF), value);
                break;
            default:
                throw new ArgumentException($"${address:X4} is not RAM or video RAM.");
        }
    }

    private MemoryKind Kind(Trs80MemoryArea area) => area switch
    {
        Trs80MemoryArea.Rom => MemoryKind.Rom,
        Trs80MemoryArea.None => MemoryKind.None,
        Trs80MemoryArea.ExpansionInterface or Trs80MemoryArea.Keyboard => MemoryKind.Io,

        // Without the lowercase modification video memory keeps seven bits, so a byte stored does not read back.
        Trs80MemoryArea.Video when !Bus.Video.Lowercase => MemoryKind.Io,
        _ => MemoryKind.Ram
    };
}
