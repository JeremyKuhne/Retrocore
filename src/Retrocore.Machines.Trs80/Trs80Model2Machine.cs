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
/// </remarks>
public sealed class Trs80Model2Machine : IMachine, IMachineClock, IMachineLifecycle, IKeyboard, IMemoryInspection
{
    private static readonly string[] s_memoryAreas = Enum.GetNames<Trs80Model2MemoryArea>();

    private IZ80DaisyDevice? _requester;
    private bool _afterEd;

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
        Devices = [.. drives, Bus.Printer, Bus.SerialA, Bus.SerialB];
    }

    private static DeviceInfo DriveInfo(int drive, Trs80Model2Variant variant) => new()
    {
        Name = $"Drive {drive}",
        Description = variant == Trs80Model2Variant.Model2 && drive == 0
            ? "8-inch floppy drive, built in"
            : "8-inch floppy drive",
        Controller = "FD1791 with the Z80 DMA, selected at port $EF",
        Formats = ["imd", "dmk", "jv3", "dsk"],
        SaveFormats = ["imd", "dmk", "jv3"],
        Operations = MediaOperations.Insert | MediaOperations.Eject | MediaOperations.WriteProtect | MediaOperations.Save,
        Tracks = 77,
        Sides = 2
    };

    /// <summary>
    ///  Gets the floppy drives.
    /// </summary>
    public IReadOnlyList<FloppyDrive> Drives { get; }

    /// <inheritdoc/>
    public IReadOnlyList<IDevice> Devices { get; }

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
    public bool InterruptRequested => Requester() is not null;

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
        Z80Signals signals = Processor.Signals & ~(Z80Signals.InterruptRequest | Z80Signals.NonMaskableInterrupt);
        _requester = Requester();
        if (_requester?.PendingVector is { } vector)
        {
            signals |= Z80Signals.InterruptRequest;
            Processor.InterruptData = vector;
        }

        if (Bus.NmiRequested) { signals |= Z80Signals.NonMaskableInterrupt; }
        Processor.Signals = signals;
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
        ProcessorCycle cycle = Processor.LastCycle;
        if (cycle.Operation == BusOperation.InterruptAcknowledge)
        {
            _requester?.Acknowledge();
        }
        else if (cycle.IsOpcodeFetch && cycle.Operation == BusOperation.Read)
        {
            // RETI is ED 4D; the devices watch for it to end the service of the highest-priority interrupt. As the
            // chips' manuals describe, this pairs a fetch of ED with the next opcode fetch, an NMI's ignored fetch
            // among them; what the chips do with an ED and 4D that are not one RETI is unverified (see
            // docs/Trs80Model3And2.md).
            if (_afterEd && cycle.Value == 0x4D) { ReturnFromInterrupt(); }
            _afterEd = cycle.Value == 0xED;
        }

        Bus.Tick();
    }

    /// <inheritdoc/>
    public ProcessorCycle LastCycle => Processor.LastCycle;

    /// <summary>
    ///  Presses the reset switch, which resets the Z80 and switches the boot ROM in.
    /// </summary>
    public void Reset()
    {
        Processor.Reset();
        Bus.Reset();
        _afterEd = false;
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
            if (Processor.IsWaiting && Processor.IsInstructionBoundary)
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

    // The first device on the chain that requests, unless one before it is being serviced.
    private IZ80DaisyDevice? Requester()
    {
        foreach (IZ80DaisyDevice device in Bus.DaisyChain)
        {
            if (device.PendingVector is not null) { return device; }
            if (device.InService) { return null; }
        }

        return null;
    }

    private void ReturnFromInterrupt()
    {
        foreach (IZ80DaisyDevice device in Bus.DaisyChain)
        {
            if (device.InService)
            {
                device.ReturnFromInterrupt();
                return;
            }
        }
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
    byte IMachine.Peek(ushort address) => Bus.Peek(address);

    /// <inheritdoc/>
    int IMachine.MemoryArea(ushort address) => (int)Bus.Area(address);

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
    int IKeyboard.MaximumCode => 0x7F;

    /// <inheritdoc/>
    bool IKeyboard.Type(int code) => code is >= 0 and <= 0x7F && Typed(code);

    /// <inheritdoc/>
    int? IKeyboard.Pending => null;

    /// <inheritdoc/>
    Enum IMemoryInspection.ReadArea(ushort address) => Bus.Area(address);

    /// <inheritdoc/>
    Enum IMemoryInspection.WriteArea(ushort address) => Bus.Area(address);

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindAt(ushort address) => Kind(Bus.Area(address));

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindOf(Enum area) =>
        area is Trs80Model2MemoryArea typed ? Kind(typed) : MemoryKind.None;

    /// <inheritdoc/>
    bool IMemoryInspection.IsVideo(Enum area) => area is Trs80Model2MemoryArea.Video;

    /// <inheritdoc/>
    bool IMemoryInspection.CanPoke(ushort address) =>
        Bus.Area(address) is Trs80Model2MemoryArea.Ram or Trs80Model2MemoryArea.Video;

    /// <inheritdoc/>
    void IMemoryInspection.Poke(ushort address, byte value)
    {
        if (!((IMemoryInspection)this).CanPoke(address))
        {
            throw new ArgumentException($"${address:X4} is not RAM or video RAM.");
        }

        Bus.Write(address, value);
    }

    // Types a key.
    private bool Typed(int code)
    {
        Bus.Keyboard.Type((byte)code);
        return true;
    }

    private static MemoryKind Kind(Trs80Model2MemoryArea area) => area switch
    {
        Trs80Model2MemoryArea.Rom => MemoryKind.Rom,
        Trs80Model2MemoryArea.Unmapped => MemoryKind.None,
        _ => MemoryKind.Ram
    };
}
