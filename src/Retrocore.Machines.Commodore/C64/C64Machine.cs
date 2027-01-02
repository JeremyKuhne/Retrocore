// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.M6502;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Commodore.Printers;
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
///   1541s and 1581s join the serial bus as devices 8-11 (<see cref="AddDisk(Cbm1541Roms, int)"/>), each running a
///   microsecond at a time against the 64's clock: a drive's cycle runs before the 64's when its access lands at or before the 64's, and each side's
///   port reads the bus as it was half its cycle before its access.
///  </para>
///  <para>
///   The 64 stays internal, seen only by its friends (the tests, the debugger, which offers it, and the benchmarks);
///   whether to make it public is open (docs/backlog/Commodore.md).
///  </para>
/// </remarks>
internal sealed class C64Machine
    : IMachine, IMachineClock, IMachineLifecycle, IAudioSource, IKeyboard, IKeyMatrix, IMemoryInspection
{
    /// <summary>
    ///  The <see cref="IKeyMatrix"/> code for RESTORE, whose 556 timer pulses the NMI.
    /// </summary>
    public const int RestoreKey = 256;

    /// <summary>
    ///  The <see cref="IKeyMatrix"/> code for RUN/STOP and RESTORE together, the kernal's warm start: back to BASIC's
    ///  READY with the program kept.
    /// </summary>
    public const int StopRestoreKey = 257;

    /// <summary>
    ///  The <see cref="IKeyMatrix"/> code for SHIFT and the Commodore key together, which switch the characters between
    ///  the upper-case and graphics set and the lower-case set.
    /// </summary>
    public const int CommodoreShiftKey = 258;

    /// <summary>
    ///  The address a BASIC program file names: BASIC's program starts at <c>$0801</c> on every 64.
    /// </summary>
    public const int BasicStart = 0x0801;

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

    // The 64's access time this cycle on the clock the serial bus shares with the drives, in units of which a 64
    // cycle takes _driveStep and a drive cycle _cpuStep.
    private long _time;
    private ISerialDrive[] _disks = [];

    /// <summary>
    ///  Constructs a machine at power-on.
    /// </summary>
    /// <param name="roms">The ROMs.</param>
    /// <param name="model">The VIC-II, which sets the video standard and the clock.</param>
    /// <param name="sid">The SID: the 6581 the 64 shipped with, or the 64C's 8580.</param>
    /// <param name="cia">The CIAs: the first 64s' 6526, or the later 6526A and 8521.</param>
    /// <param name="cartridge">
    ///  A cartridge in the expansion port, or null. Its EXROM and GAME lines map its ROM in, and the kernal starts it
    ///  when its ROML holds <c>CBM80</c>.
    /// </param>
    /// <param name="ramExpansion">A RAM expansion unit in the expansion port instead, or null.</param>
    /// <exception cref="ArgumentException">Both a cartridge and a RAM expansion unit are given.</exception>
    public C64Machine(
        C64Roms roms,
        VicIIModel model = VicIIModel.Mos6567R8,
        SidModel sid = SidModel.Mos6581,
        Cia6526Revision cia = Cia6526Revision.Mos6526,
        C64Cartridge? cartridge = null,
        CommodoreRamExpansion? ramExpansion = null)
    {
        ArgumentNullException.ThrowIfNull(roms);
        Model = model;
        Bus = new(roms, model, sid, cia, cartridge, ramExpansion);
        // Tape loaders sold for the 64 need ANE to let bit 0 through, by the notes of VICE's CPU/ane.
        Processor = new(Bus, ProcessorVariant.Mos6502) { AneBits = 0xEF };
        Bus.ProgramCounter = () => Processor.Registers.ProgramCounter;
        Processor.Reset();
        Devices = [Bus.Cassette];
        (_driveStep, _cpuStep) = Bus.Vic.CpuHertz == VicII.PalCpuHertz
            ? (18_000_000L, 17_734_472L)
            : (14_000_000L, 14_318_181L);
    }

    /// <summary>
    ///  Gets the disk drives on the serial bus, by device number.
    /// </summary>
    public IReadOnlyList<ISerialDrive> Disks => _disks;

    /// <summary>
    ///  Connects a 1541 to the serial bus, at power-on, as plugging one in and switching it on does.
    /// </summary>
    /// <param name="roms">The drive's ROMs.</param>
    /// <param name="address">Its device number, 8-11.</param>
    /// <returns>The drive.</returns>
    /// <exception cref="ArgumentException">A drive already has the number.</exception>
    public Cbm1541 AddDisk(Cbm1541Roms roms, int address = 8)
    {
        TakeAddress(address);
        Cbm1541 added = new(roms, Bus.Serial, address);
        Connect(added);
        return added;
    }

    /// <summary>
    ///  Connects a 1581 to the serial bus, at power-on, as <see cref="AddDisk(Cbm1541Roms, int)"/> does a 1541. The
    ///  64's kernal sends no fast byte, so it answers on the slow serial bus.
    /// </summary>
    /// <param name="roms">The drive's ROM.</param>
    /// <param name="address">Its device number, 8-11.</param>
    /// <returns>The drive.</returns>
    /// <exception cref="ArgumentException">A drive already has the number.</exception>
    public Cbm1581 AddDisk(Cbm1581Roms roms, int address = 8)
    {
        TakeAddress(address);
        Cbm1581 added = new(roms, Bus.Serial, address);
        Connect(added);
        return added;
    }

    // Checks that no drive has the number, and starts the cycles afresh for the first device on the bus.
    private void TakeAddress(int address)
    {
        if (_disks.Any(unit => unit.Address == address))
        {
            throw new ArgumentException($"Device {address} is already on the bus.", nameof(address));
        }

        // The first device starts its cycles afresh, so its first sample comes after every change the bus has kept,
        // all stamped no later than the shared clock, which stands still while nothing else is on the bus.
        if (!HasSerialDevice)
        {
            _driveTime = 0;
        }
    }

    private void Connect(ISerialDrive added)
    {
        _disks = [.. _disks.Append(added).OrderBy(unit => unit.Address)];
        UpdateDevices();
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
        UpdateDevices();

        // With nothing left on it the 64 runs alone, and reads the bus as it is.
        if (!HasSerialDevice)
        {
            Bus.Serial.ReadTime = long.MaxValue;
        }

        return true;
    }

    /// <summary>
    ///  Gets the printer on the serial bus, or null.
    /// </summary>
    public CommodorePrinterPort? Printer { get; private set; }

    /// <summary>
    ///  Connects a printer to the serial bus.
    /// </summary>
    /// <param name="printer">The printer.</param>
    /// <param name="address">Its device number, 4 or 5.</param>
    /// <exception cref="InvalidOperationException">There is one already.</exception>
    public void AddPrinter(CommodorePrinter printer, int address = 4)
    {
        if (Printer is not null) { throw new InvalidOperationException("A printer is already on the bus."); }
        // The first device starts its cycles afresh, as in AddDisk.
        if (!HasSerialDevice) { _driveTime = 0; }

        Printer = new(printer, Bus.Serial, address);
        UpdateDevices();
    }

    // Whether anything on the serial bus runs beside the computer.
    private bool HasSerialDevice => _disks.Length != 0 || Printer is not null;

    private void UpdateDevices() => Devices =
    [
        Bus.Cassette,
        .. _disks.Select(unit => unit.Drive),
        .. Printer is { } port ? (IDevice[])[port.Printer.Device] : [],
        .. Rs232 is { } rs232 ? (IDevice[])[rs232.Device] : []
    ];

    /// <summary>
    ///  Gets the RS-232 interface on the user port, or null.
    /// </summary>
    public UserPortRs232? Rs232 => Bus.Rs232;

    /// <summary>
    ///  Connects an RS-232 interface to the user port.
    /// </summary>
    /// <param name="baudRate">The baud rate of what is at the other end of its cable.</param>
    /// <exception cref="InvalidOperationException">There is one already.</exception>
    public void AddRs232(int baudRate = UserPortRs232.DefaultBaudRate)
    {
        if (Rs232 is not null) { throw new InvalidOperationException("The user port has an RS-232 interface."); }
        Bus.Rs232 = new(CpuHertz) { BaudRate = baudRate };
        UpdateDevices();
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
    ///   The Datasette, then each disk drive and the printer, by device number, and the RS-232 interface.
    ///  </para>
    /// </remarks>
    public IReadOnlyList<IDevice> Devices { get; private set; }

    /// <summary>
    ///  Gets the cartridge in the expansion port, or null.
    /// </summary>
    public C64Cartridge? Cartridge => Bus.Cartridge;

    /// <summary>
    ///  Gets the RAM expansion unit in the expansion port, or null.
    /// </summary>
    public CommodoreRamExpansion? RamExpansion => Bus.RamExpansion;

    /// <summary>
    ///  Presses the cartridge's freeze button, as an Action Replay's or a Final Cartridge's: it pulls NMI and maps
    ///  itself in Ultimax, and its code takes over.
    /// </summary>
    /// <returns>Whether the cartridge has the button.</returns>
    public bool FreezeCartridge() => Bus.FreezeCartridge();

    /// <summary>
    ///  Gets the Datasette.
    /// </summary>
    public CommodoreDatasette Cassette => Bus.Cassette;

    /// <inheritdoc/>
    public ProcessorCycle LastCycle => Processor.LastCycle;

    /// <summary>
    ///  Gets the SID.
    /// </summary>
    public Sid Sid => Bus.Sid;

    /// <summary>
    ///  Resets the 6510, the CIAs, the SID and what is on the serial bus, keeping RAM, as the reset line does.
    /// </summary>
    public void Reset()
    {
        Bus.ResetDevices();
        Processor.Reset();

        // The reset line is on the serial bus too, and resets the drives and the printer.
        foreach (ISerialDrive unit in _disks)
        {
            unit.Reset();
        }

        Printer?.Reset();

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
        CommodoreRamExpansion? unit = Bus.RamExpansion is { HasBus: true } ? Bus.RamExpansion : null;
        bool stall = Bus.Vic.BusUnavailable || unit is not null;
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

        // A drive's cycle whose bus access falls at or before the 64's in this cycle runs first, so neither sees the
        // other's access before it happens: each drive access lands at the end of its microsecond, the 64's at the end
        // of its cycle, and the drive cycles due by this cycle's end are those whose access comes first.
        if (HasSerialDevice)
        {
            StepSerialDevices();
        }

        // A RAM expansion unit has the bus in the processor's place, whenever the VIC-II leaves it.
        Bus.ProcessorHeld = unit is not null;
        if (!Bus.Vic.ProcessorOffBus)
        {
            unit?.StepCycle(Bus, Bus.Vic.BusRequestCycles);
        }

        Processor.StepCycle();
        Bus.Tick();
    }

    // Runs the drives' cycles due by this one of the 64's, telling the bus when each drive's access lands and when its
    // port samples the lines, then sets the bus to the 64's own cycle, whose CIA 2 reads the lines as it reads them.
    private void StepSerialDevices()
    {
        SerialBus serial = Bus.Serial;
        if (_time > 1L << 60)
        {
            serial.Rebase(_time);
            _time = 0;
        }

        _time += _driveStep;
        _driveTime += _driveStep;
        while (_driveTime >= _cpuStep)
        {
            _driveTime -= _cpuStep;

            // This drive cycle's access lands at its end, and its port samples the bus half a cycle before.
            long access = _time - _driveTime;
            serial.Time = access;
            serial.ReadTime = access - (_cpuStep / 2);
            foreach (ISerialDrive unit in _disks)
            {
                unit.StepCycle();
            }

            Printer?.StepCycle();
        }

        serial.Time = _time;
        serial.ReadTime = _time - (_driveStep / 2);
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

    /// <summary>
    ///  Loads a <c>.prg</c> file as the kernal's LOAD does into RAM, under whatever the PLA maps over it.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A BASIC program, one whose address is <see cref="BasicStart"/>, goes to where <c>TXTTAB</c> (<c>$2B</c>) says
    ///   BASIC's program starts, its lines are linked again for where they now are, and <c>VARTAB</c>, <c>ARYTAB</c>
    ///   and <c>STREND</c> are set past it, so <c>RUN</c> runs it. Anything else is machine code and goes where its
    ///   address says.
    ///  </para>
    /// </remarks>
    /// <param name="prg">The file's bytes: the address, low byte first, then the program.</param>
    /// <returns>Where it went, and the address past its last byte.</returns>
    /// <exception cref="ArgumentException">The file is too short, or does not fit in RAM.</exception>
    public (ushort Start, ushort End) LoadProgram(ReadOnlySpan<byte> prg)
    {
        if (prg.Length < 3)
        {
            throw new ArgumentException("A .prg file is its address and at least a byte.", nameof(prg));
        }

        int address = prg[0] | (prg[1] << 8);
        bool basic = address == BasicStart;
        int start = basic ? Bus.Peek(0x2B) | (Bus.Peek(0x2C) << 8) : address;
        int end = start + prg.Length - 2;
        if (start < 2 || end > 0x10000)
        {
            throw new ArgumentException("The program must fit in RAM from $0002 to $FFFF.", nameof(prg));
        }

        Bus.Load((ushort)start, prg[2..]);
        if (!basic)
        {
            return ((ushort)start, (ushort)end);
        }

        // Each line is its link, its number, its text and a zero; a zero link ends the program. The links are written
        // into RAM, as the program is, whatever is mapped over it.
        Span<byte> link = stackalloc byte[2];
        int line = start;
        while (line + 4 < end && (Bus.PeekRam((ushort)line) | Bus.PeekRam((ushort)(line + 1))) != 0)
        {
            int next = line + 4;
            while (next < end && Bus.PeekRam((ushort)next) != 0)
            {
                next++;
            }

            next++;
            link[0] = (byte)next;
            link[1] = (byte)(next >> 8);
            Bus.Load((ushort)line, link);
            line = next;
        }

        link[0] = (byte)end;
        link[1] = (byte)(end >> 8);
        foreach (ushort pointer in (ReadOnlySpan<ushort>)[0x2D, 0x2F, 0x31])
        {
            Bus.Load(pointer, link);
        }

        return ((ushort)start, (ushort)end);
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
    byte IMachine.Peek(uint address) => Bus.Peek((ushort)address);

    /// <inheritdoc/>
    int IMachine.MemoryArea(uint address) => (int)Bus.Area((ushort)address);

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
    bool IKeyMatrix.Press(int key) => Hold(key, pressed: true);

    /// <inheritdoc/>
    void IKeyMatrix.Release(int key) => Hold(key, pressed: false);

    /// <inheritdoc/>
    Enum IMemoryInspection.ReadArea(uint address) => Bus.Area((ushort)address);

    /// <inheritdoc/>
    Enum IMemoryInspection.WriteArea(uint address) => Bus.WriteArea((ushort)address);

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindAt(uint address) => Kind(Bus.Area((ushort)address));

    /// <inheritdoc/>
    MemoryKind IMemoryInspection.KindOf(Enum area) => area is C64MemoryArea c64 ? Kind(c64) : MemoryKind.None;

    /// <inheritdoc/>
    bool IMemoryInspection.IsVideo(Enum area) => area is C64MemoryArea.ColourRam;

    /// <inheritdoc/>
    bool IMemoryInspection.CanPoke(uint address) => Bus.Area((ushort)address) is C64MemoryArea.Ram or C64MemoryArea.ColourRam;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Colour RAM is written directly, keeping its four bits, rather than through the I/O space.
    ///  </para>
    /// </remarks>
    void IMemoryInspection.Poke(uint address, byte value)
    {
        switch (Bus.Area((ushort)address))
        {
            case C64MemoryArea.Ram:
                Bus.Load((ushort)address, [value]);
                break;
            case C64MemoryArea.ColourRam:
                Bus.ColourRam[(int)(address & 0x3FF)] = (byte)(value & 0x0F);
                break;
            default:
                throw new ArgumentException($"${address:X4} is not RAM.");
        }
    }

    // The CPU's cycles a second, to the nearest, as budgets count them.
    private int ReferenceHertz => (int)Math.Round(CpuHertz);

    // Holds or lets go of a key that types no character.
    private bool Hold(int key, bool pressed)
    {
        switch (key)
        {
            case RestoreKey:
                Keyboard.Restore = pressed;
                return true;
            case StopRestoreKey:
                Keyboard.Set(CommodoreKey.Stop, pressed);
                Keyboard.Restore = pressed;
                return true;
            case CommodoreShiftKey:
                Keyboard.Set(CommodoreKey.LeftShift, pressed);
                Keyboard.Set(CommodoreKey.Commodore, pressed);
                return true;
            default:
                return false;
        }
    }

    private static MemoryKind Kind(C64MemoryArea area) => area switch
    {
        C64MemoryArea.None => MemoryKind.None,
        C64MemoryArea.Ram or C64MemoryArea.ExpansionRam => MemoryKind.Ram,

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
