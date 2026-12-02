// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.M6502;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Commodore.Serial;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Commodore.C64;

/// <summary>
///  A caller-clocked Commodore 64, independent of UI and debugger protocols.
/// </summary>
/// <remarks>
///  <para>
///   A 6510 at 1.02 MHz (NTSC) or 0.99 MHz (PAL), the VIC-II, two 6526 CIAs and the PLA. The 6510 is an NMOS 6502
///   whose port <see cref="C64Bus"/> keeps. CIA 1's and the VIC-II's interrupts are the IRQ, CIA 2's and RESTORE's
///   the NMI; the VIC-II's BA is the processor's RDY, which holds it at its next read on a bad line.
///  </para>
///  <para>
///   Each cycle the VIC-II runs first, then the processor, then the CIAs, and the processor sees IRQ and NMI as the
///   devices drove them a cycle before, as Lorenz's IMR and CIA timer programs and VICE's IRQDELAY programs measure:
///   a 6526's interrupt two cycles after its flag (its pin falling a cycle after it), an 8521's one, and the VIC-II's
///   a cycle after the chip raises it, which no program pins to the cycle yet.
///  </para>
///  <para>
///   1541s join the serial bus as devices 8-11 (<see cref="AddDisk"/>), each running at its own 1 MHz against the
///   64's clock, after the 64's cycle.
///  </para>
///  <para>
///   The 64 is unfinished: the debugger and Desktop do not offer it, so it stays internal, seen only by its friends
///   (the tests, the debugger and the benchmarks), until it is offered.
///  </para>
/// </remarks>
internal sealed class C64Machine
    : IMachine, IMachineClock, IMachineLifecycle, IAudioSource, IKeyboard, IMemoryInspection
{
    private static readonly string[] s_memoryAreas = Enum.GetNames<C64MemoryArea>();

    // The lines the machine drives: IRQ, NMI and RDY.
    private const ProcessorSignals DrivenSignals = ProcessorSignals.InterruptRequest
        | ProcessorSignals.NonMaskableInterrupt
        | ProcessorSignals.ReadStall;

    private bool _irqBefore;
    private bool _nmiBefore;
    private bool _irq;
    private bool _nmi;
    private bool _stall;

    // The drives' 1 MHz against the 64's clock, 14.318 MHz / 14 or 17.734 MHz / 18: each of the 64's cycles adds the
    // first to the count, and each drive cycle takes the second off.
    private readonly long _driveStep;
    private readonly long _cpuStep;
    private long _driveTime;
    private Cbm1541[] _disks = [];

    /// <summary>
    ///  Constructs a machine at power-on.
    /// </summary>
    /// <param name="roms">The ROMs.</param>
    /// <param name="model">The VIC-II, which sets the video standard and the clock.</param>
    /// <param name="sid">The SID: the 6581 the 64 shipped with, or the 64C's 8580.</param>
    /// <param name="cia">The CIAs: the first 64s' 6526, or the later 6526A and 8521.</param>
    public C64Machine(
        C64Roms roms,
        VicIIModel model = VicIIModel.Mos6567R8,
        SidModel sid = SidModel.Mos6581,
        Cia6526Revision cia = Cia6526Revision.Mos6526)
    {
        ArgumentNullException.ThrowIfNull(roms);
        Model = model;
        Bus = new(roms, model, sid, cia);
        Processor = new(Bus, ProcessorVariant.Mos6502);
        Processor.Reset();
        (_driveStep, _cpuStep) = Bus.Vic.CpuHertz == VicII.PalCpuHertz
            ? (18_000_000L, 17_734_472L)
            : (14_000_000L, 14_318_181L);
    }

    /// <summary>
    ///  Gets the disk drives on the serial bus, by device number.
    /// </summary>
    public IReadOnlyList<Cbm1541> Disks => _disks;

    /// <summary>
    ///  Connects a 1541 to the serial bus, at power-on, as plugging one in and switching it on does.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A 1540's ROMs make a 1540, which the 64 can talk to only unreliably, as on the real machine: its DOS answers
    ///   at the VIC-20's pace, which the 64's kernal, slowed by bad lines, cannot always keep.
    ///  </para>
    /// </remarks>
    /// <param name="roms">The drive's ROMs.</param>
    /// <param name="address">Its device number, 8-11.</param>
    /// <returns>The drive.</returns>
    /// <exception cref="ArgumentException">A drive already has the number.</exception>
    public Cbm1541 AddDisk(Cbm1541Roms roms, int address = 8)
    {
        if (_disks.Any(unit => unit.Address == address))
        {
            throw new ArgumentException($"Device {address} is already on the bus.", nameof(address));
        }

        Cbm1541 added = new(roms, Bus.Serial, address);
        _disks = [.. _disks.Append(added).OrderBy(unit => unit.Address)];
        Devices = [.. _disks.Select(unit => unit.Drive)];
        return added;
    }

    /// <summary>
    ///  Takes a drive off the serial bus, with any disk in it.
    /// </summary>
    /// <param name="address">Its device number.</param>
    /// <returns>Whether there was one.</returns>
    public bool RemoveDisk(int address)
    {
        if (_disks.FirstOrDefault(unit => unit.Address == address) is not { } unit)
        {
            return false;
        }

        Bus.Serial.Detach(unit.Port);
        _disks = [.. _disks.Where(other => other != unit)];
        Devices = [.. _disks.Select(unit => unit.Drive)];
        return true;
    }

    /// <summary>
    ///  Gets the VIC-II's model.
    /// </summary>
    public VicIIModel Model { get; }

    /// <summary>
    ///  Gets the bus clock in hertz.
    /// </summary>
    public double CpuHertz => Bus.Vic.CpuHertz;

    /// <summary>
    ///  Gets the memory and devices.
    /// </summary>
    public C64Bus Bus { get; }

    /// <summary>
    ///  Gets the 6510.
    /// </summary>
    public Processor<C64Bus> Processor { get; }

    /// <summary>
    ///  Gets the VIC-II.
    /// </summary>
    public VicII Vic => Bus.Vic;

    /// <summary>
    ///  Gets CIA 1.
    /// </summary>
    public Cia6526 Cia1 => Bus.Cia1;

    /// <summary>
    ///  Gets CIA 2.
    /// </summary>
    public Cia6526 Cia2 => Bus.Cia2;

    /// <summary>
    ///  Gets the keyboard.
    /// </summary>
    public CommodoreKeyboard Keyboard => Bus.Keyboard;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Each disk drive, by device number.
    ///  </para>
    /// </remarks>
    public IReadOnlyList<IDevice> Devices { get; private set; } = [];

    /// <inheritdoc/>
    public ProcessorCycle LastCycle => Processor.LastCycle;

    /// <summary>
    ///  Gets the SID.
    /// </summary>
    public Sid Sid => Bus.Sid;

    /// <summary>
    ///  Resets the 6510, the CIAs, the SID and the drives on the serial bus, keeping RAM, as the reset line does.
    /// </summary>
    public void Reset()
    {
        Bus.ResetDevices();
        Processor.Reset();

        // The reset line is on the serial bus too, and resets the drives.
        foreach (Cbm1541 unit in _disks)
        {
            unit.Reset();
        }

        // The lines as the devices now drive them, so a reset makes no edge on a line still held.
        _irqBefore = Bus.InterruptRequested;
        _nmiBefore = Bus.NonMaskableInterruptRequested;
    }

    /// <summary>
    ///  Advances the processor and the devices one cycle; <see cref="LastCycle"/> then describes the processor's bus
    ///  activity.
    /// </summary>
    public void StepCycle()
    {
        Bus.TickVideo();
        // The processor sees IRQ and NMI as the devices drove them a cycle before, as Lorenz's IMR and the CIA timer
        // programs measure on a 64.
        bool irq = _irqBefore;
        bool nmi = _nmiBefore;
        _irqBefore = Bus.InterruptRequested;
        _nmiBefore = Bus.NonMaskableInterruptRequested;
        bool stall = Bus.Vic.BusUnavailable;
        if (irq != _irq || nmi != _nmi || stall != _stall)
        {
            ProcessorSignals signals = Processor.Signals & ~DrivenSignals;
            if (irq)
            {
                signals |= ProcessorSignals.InterruptRequest;
            }

            if (nmi)
            {
                signals |= ProcessorSignals.NonMaskableInterrupt;
            }

            if (stall)
            {
                signals |= ProcessorSignals.ReadStall;
            }

            Processor.Signals = signals;
            _irq = irq;
            _nmi = nmi;
            _stall = stall;
        }

        Processor.StepCycle();
        Bus.Tick();
        if (_disks.Length != 0)
        {
            StepDisks();
        }
    }

    // Runs the drives' cycles due by this one of the 64's. CIA 2 reads the bus's levels as each read of it finds them,
    // so it needs nothing from them here.
    private void StepDisks()
    {
        _driveTime += _driveStep;
        while (_driveTime >= _cpuStep)
        {
            _driveTime -= _cpuStep;
            foreach (Cbm1541 unit in _disks)
            {
                unit.StepCycle();
            }
        }
    }

    /// <summary>
    ///  Runs an exact number of cycles.
    /// </summary>
    /// <param name="cycles">The cycles.</param>
    public void Run(ulong cycles)
    {
        for (ulong index = 0; index < cycles; index++)
        {
            StepCycle();
        }
    }

    /// <summary>
    ///  Finishes the current instruction, or runs one, within a cycle limit.
    /// </summary>
    /// <param name="maximumCycles">The most cycles to run, which a bad line's stall can take up.</param>
    /// <returns>Why it stopped and the cycles it ran.</returns>
    public ProcessorExecutionResult StepInstruction(int maximumCycles = 96)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(maximumCycles);
        ulong start = Processor.CycleCount;
        bool instruction = Processor.CurrentOpCode is not null;
        for (int index = 0; index < maximumCycles; index++)
        {
            StepCycle();
            instruction |= Processor.FetchedOpcode;
            if (Processor.Status != ProcessorExecutionStatus.Running)
            {
                return new()
                {
                    Stop = ProcessorExecutionResult.StopFor(Processor.Status, StepStop.InstructionRetired),
                    Cycles = Processor.CycleCount - start
                };
            }

            if (instruction && Processor.IsInstructionBoundary)
            {
                return new()
                {
                    Stop = StepStop.InstructionRetired,
                    Cycles = Processor.CycleCount - start
                };
            }
        }

        return new() { Stop = StepStop.BudgetExhausted, Cycles = Processor.CycleCount - start };
    }

    /// <summary>
    ///  Reads the screen as text, in the upper-case set: screen codes <c>$00-$1F</c> as <c>@A-Z[£]↑←</c> (£ as
    ///  <c>\</c> and the arrows as <c>^</c> and <c>_</c>), <c>$20-$3F</c> as themselves, reversed characters as normal
    ///  ones, and graphics as spaces.
    /// </summary>
    /// <returns>The 25 rows of 40 columns from the video matrix.</returns>
    public string[] ReadTextScreen()
    {
        string[] lines = new string[25];
        char[] line = new char[40];
        IVicIIMemory memory = Bus;
        for (int row = 0; row < 25; row++)
        {
            for (int column = 0; column < 40; column++)
            {
                int code = memory.Fetch(Vic.ScreenAddress + (row * 40) + column) & 0x7F;
                line[column] = code switch
                {
                    < 0x20 => (char)(code + 0x40),
                    < 0x40 => (char)code,
                    _ => ' '
                };
            }

            lines[row] = new string(line);
        }

        return lines;
    }

    /// <inheritdoc/>
    string IMachine.Id => "c64";

    /// <inheritdoc/>
    ICpuDebugView IMachine.Cpu => Processor;

    /// <inheritdoc/>
    IVideoSource IMachine.Video => Vic;

    /// <inheritdoc/>
    IReadOnlyList<string> IMachine.MemoryAreas => s_memoryAreas;

    /// <inheritdoc/>
    byte IMachine.Peek(ushort address) => Bus.Peek(address);

    /// <inheritdoc/>
    int IMachine.MemoryArea(ushort address) => (int)Bus.Area(address);

    /// <inheritdoc/>
    MemoryKind IMachine.AreaKind(int area) => Kind((C64MemoryArea)area);

    /// <inheritdoc/>
    void IMachine.QueueKey(byte code) => Bus.Keyboard.Type(code);

    /// <inheritdoc/>
    ulong IMachineClock.Ticks => Processor.CycleCount;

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
    int IKeyboard.MaximumCode => 0xFF;

    /// <inheritdoc/>
    bool IKeyboard.Type(int code) => code is >= 0 and <= 0xFF && Keyboard.Type((byte)code);

    /// <inheritdoc/>
    int? IKeyboard.Pending => null;

    /// <inheritdoc/>
    Enum IMemoryInspection.ReadArea(ushort address) => Bus.Area(address);

    /// <inheritdoc/>
    Enum IMemoryInspection.WriteArea(ushort address) => Bus.Area(address);

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindAt(ushort address) => Kind(Bus.Area(address));

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindOf(Enum area) => area is C64MemoryArea c64 ? Kind(c64) : MemoryKind.None;

    /// <inheritdoc/>
    bool IMemoryInspection.IsVideo(Enum area) => area is C64MemoryArea.ColourRam;

    /// <inheritdoc/>
    bool IMemoryInspection.CanPoke(ushort address) => Bus.Area(address) is C64MemoryArea.Ram or C64MemoryArea.ColourRam;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Colour RAM is written directly, keeping its four bits, rather than through the I/O space.
    ///  </para>
    /// </remarks>
    void IMemoryInspection.Poke(ushort address, byte value)
    {
        switch (Bus.Area(address))
        {
            case C64MemoryArea.Ram:
                Bus.Write(address, value);
                break;
            case C64MemoryArea.ColourRam:
                Bus.ColourRam[address & 0x3FF] = (byte)(value & 0x0F);
                break;
            default:
                throw new ArgumentException($"${address:X4} is not RAM.");
        }
    }

    // The CPU's cycles a second, to the nearest, as budgets count them.
    private int ReferenceHertz => (int)Math.Round(CpuHertz);

    private static MemoryKind Kind(C64MemoryArea area) => area switch
    {
        C64MemoryArea.None => MemoryKind.None,
        C64MemoryArea.Ram => MemoryKind.Ram,

        C64MemoryArea.Basic or C64MemoryArea.Kernal => MemoryKind.Rom,
        C64MemoryArea.CharacterRom or C64MemoryArea.Cartridge => MemoryKind.Rom,

        // Colour RAM keeps four bits, so a byte stored does not read back.
        _ => MemoryKind.Io
    };

    /// <inheritdoc/>
    int IAudioSource.Channels => 1;

    /// <inheritdoc/>
    int IAudioSource.SampleRate => Sid.SampleRate;

    /// <inheritdoc/>
    void IAudioSource.Attach(IAudioSink? sink) => Sid.AudioSink = sink;

    /// <inheritdoc/>
    void IAudioSource.Flush() => Sid.FlushAudio();
}
