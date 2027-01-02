// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.M6502;
using Retrocore.Cpu.Z80;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Commodore.C64;
using Retrocore.Machines.Commodore.Printers;
using Retrocore.Machines.Commodore.Serial;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Commodore.C128;

/// <summary>
///  The Commodore 128: the 8502 and the Z80 on one bus, which the MMU gives to one at a time.
/// </summary>
/// <remarks>
///  <para>
///   The guide's chapter 16 ("Processor switching"): the 128 powers up with the Z80 as master, the 8502 held; the Z80
///   runs its start-up from the BIOS ROM and starts the 8502 by setting the MCR's bit 0, which asserts the Z80's bus
///   request, the Z80 lets go of the bus, and the 8502, enabled, takes it. Clearing the bit gives the bus back, and
///   the 8502 is held and the Z80 resumes where it stopped. The 8502 shares the system's RESET with the Z80, so the
///   first time it runs it runs its reset sequence and takes its vector at <c>$FFFC</c> in the map the Z80 left
///   (the guide's chapter 13, "$FFFC RESET": "When the 8502 finally starts after a reset, the Kernal initialization
///   routine START always receives control"). In that map <c>$FFFC</c> is RAM: the BIOS points it at the 8502
///   start-up it copied to <c>$1100</c>, which selects the system map and enters the kernal.
///  </para>
///  <para>
///   The clock: a step is one 1 MHz cycle. The Z80 is clocked at 4 MHz only while the VIC-IIe's AEC is low, half of
///   each cycle (chapter 16, "Control interface" and figure 16-6), so it runs two T-states a step, the guide's
///   "effective speed of 2 MHz". Its WAIT pin is pulled up, so the bus interface adds no wait states; it latches the
///   Z80's reads with the 1 MHz clock and gates its writes in AEC's high half ("Bus interface"), which changes no
///   timing the Z80 sees. MAME's traces (<c>C128OracleTests</c>) match the Z80's start-up cycle for cycle, but MAME
///   runs the Z80 at a flat 4 MHz, so they can't check the clock.
///  </para>
///  <para>
///   The 8502 runs one cycle a step at 1 MHz and two at 2 MHz, when CLKRATE's bit 0 asks for it (the guide's chapter
///   16, "2 MHz operation", "System clock control" and "Clock stretching"): the VIC-IIe then leaves the bus (<see
///   cref="VicII.ReleasesBus"/>) but for its DRAM refresh, which forces the clock to 1 MHz, so a step in cycles 11-15
///   of the line runs one cycle; and a cycle in the first half that reaches an I/O chip the 1 MHz clock drives (<see
///   cref="C128Bus.ClockedIoAccessed"/>) is stretched to the end of the second half, so that step runs one cycle too,
///   while one in the second half needs no stretching ("half the I/O access given will occur at an effective speed of
///   1MHz"). A write to CLKRATE changes the speed after one more cycle at the old one, as the photographs of real 128s
///   that come with VICE's 2mhztest program show. Both of a step's cycles see IRQ, NMI and RDY as they stood at its start.
///  </para>
///  <para>
///   Each cycle the VIC-IIe runs first, then the processor that has the bus, then the CIAs and the SID, and the 8502
///   sees IRQ and NMI as the devices drove them a cycle before, as <see cref="C64.C64Machine"/> does. The VIC-IIe's
///   BA is the 8502's RDY, and holds the Z80 off the bus too (the guide's chapter 16, "Processor switching": the Z80
///   takes a bus request from the VIC chip's BA). The Z80's INT is the system's IRQ, as schematic 310378, sheet 1,
///   draws the IRQ line to U10's pin 16 (its NMI and WAIT pins are pulled up).
///  </para>
///  <para>
///   A RAM expansion unit (<see cref="CommodoreRamExpansion"/>) holds the 8502 with RDY while it moves bytes, one 1 MHz
///   cycle each. The 1700's guide says the machine must be at 1 MHz and the 8502 in control; what a transfer asked for
///   otherwise does is not in it, and here a transfer at 2 MHz runs at its own speed, and one the Z80 starts holds the
///   Z80 as the VIC-IIe does.
///  </para>
/// </remarks>
internal sealed class C128Machine
    : IMachine, IMachineClock, IMachineLifecycle, IAudioSource, IKeyboard, IKeyMatrix, IMemoryInspection
{
    /// <summary>
    ///  The <see cref="IKeyMatrix"/> code for RESTORE, which pulls the NMI.
    /// </summary>
    public const int RestoreKey = 256;

    /// <summary>
    ///  The <see cref="IKeyMatrix"/> code for RUN/STOP and RESTORE together, which the kernal takes as a warm start.
    /// </summary>
    public const int StopRestoreKey = 257;

    /// <summary>
    ///  The <see cref="IKeyMatrix"/> code for the Commodore key and SHIFT together, which switch the character set.
    /// </summary>
    public const int CommodoreShiftKey = 258;

    /// <summary>
    ///  The <see cref="IKeyMatrix"/> code of the first of the 128's own keys, <see cref="C128Key.Help"/>: each
    ///  <see cref="C128Key"/> is this plus its value.
    /// </summary>
    public const int ExtraKeyBase = 260;

    /// <summary>
    ///  The <see cref="IKeyMatrix"/> code for CAPS LOCK, a key that stays down until pressed again.
    /// </summary>
    public const int CapsLockKey = ExtraKeyBase + 24;

    /// <summary>
    ///  The <see cref="IKeyMatrix"/> code for 40/80 DISPLAY, a key that stays down until pressed again.
    /// </summary>
    public const int Key4080 = CapsLockKey + 1;

    private static readonly string[] s_memoryAreas = Enum.GetNames<C128MemoryArea>();

    // The lines the machine drives: IRQ, NMI and RDY.
    private const ProcessorSignals DrivenSignals = ProcessorSignals.InterruptRequest
        | ProcessorSignals.NonMaskableInterrupt
        | ProcessorSignals.ReadStall;

    private bool _irqBefore;
    private bool _nmiBefore;
    private bool _irq;
    private bool _nmi;
    private bool _stall;

    // The drives' 1 MHz against the 128's 1 MHz cycle, 14.318 MHz / 14 or 17.734 MHz / 18, as on the 64: each cycle
    // adds the first to the count, and each drive cycle takes the second off.
    private readonly long _driveStep;
    private readonly long _cpuStep;
    private long _driveTime;

    // The 128's access time this cycle on the clock the serial bus shares with the drives, in units of which a 128
    // cycle takes _driveStep and a drive cycle _cpuStep.
    private long _time;
    private ISerialDrive[] _disks = [];

    // Whether the second half of a 1 MHz cycle is next, which StepCycle runs on its own: the 8502's second cycle at
    // 2 MHz, or the Z80's second T-state (_z80Half).
    private bool _secondHalf;
    private bool _z80Half;

    // Whether this cycle runs at 2 MHz, and whether CLKRATE asked for it as the cycle began, for the next one.
    private bool _fast;
    private bool _fastBefore;

    /// <summary>
    ///  Creates the machine at power-on.
    /// </summary>
    /// <param name="roms">The ROMs.</param>
    /// <param name="model">The VIC-IIe's twin among the 64's VIC-IIs, whose lines and clock it has.</param>
    public C128Machine(C128Roms roms, VicIIModel model = VicIIModel.Mos6567R8)
    {
        Bus = new(roms, model);
        // Tape loaders sold for the 64 need ANE to let bit 0 through, by the notes of VICE's CPU/ane.
        Processor = new(Bus, ProcessorVariant.Mos6502) { AneBits = 0xEF };
        Z80 = new(Bus.Z80);
        Devices = [Bus.Cassette];
        Bus.ProgramCounter = () => Processor.Registers.ProgramCounter;
        (_driveStep, _cpuStep) = Bus.Vic.CpuHertz == VicII.PalCpuHertz
            ? (18_000_000L, 17_734_472L)
            : (14_000_000L, 14_318_181L);

        Reset();
    }

    /// <summary>
    ///  Gets the drives on the serial bus, 1541s, 1571s and 1581s, by device number.
    /// </summary>
    public IReadOnlyList<ISerialDrive> Disks => _disks;

    /// <summary>
    ///  Connects a 1541 to the serial bus, as plugging one in and switching it on does. The 128 talks to it over the
    ///  slow serial bus in either mode, as to any serial drive (the guide's chapter 16: in C64 mode the serial bus "is
    ///  actually driven by the software routines contained in the C64").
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
    ///  Connects a 1571 to the serial bus, as plugging one in and switching it on does. It starts in the 1541 mode;
    ///  in C128 mode the 128 sends it a fast byte on the fast bus (the guide's chapter 16, "Fast protocol"), after
    ///  which it turns to its 1571 mode and answers there, while in C64 mode the 64's kernal sends no fast byte and it
    ///  stays a 1541.
    /// </summary>
    /// <param name="roms">The drive's ROM.</param>
    /// <param name="address">Its device number, 8-11.</param>
    /// <returns>The drive.</returns>
    /// <exception cref="ArgumentException">A drive already has the number.</exception>
    public Cbm1571 AddDisk(Cbm1571Roms roms, int address = 8)
    {
        TakeAddress(address);
        Cbm1571 added = new(roms, Bus.Serial, address);
        Connect(added);
        return added;
    }

    /// <summary>
    ///  Connects a 1581 to the serial bus, as plugging one in and switching it on does. In C128 mode it answers on the
    ///  fast bus, as a 1571 does; in C64 mode on the slow one.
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

    private void Connect(ISerialDrive added)
    {
        _disks = [.. _disks.Append(added).OrderBy(unit => unit.Address)];
        UpdateDevices();
    }

    // Checks that no drive has the number, and starts the cycles afresh for the first device on the bus.
    private void TakeAddress(int address)
    {
        if (_disks.Any(unit => unit.Address == address))
        {
            throw new ArgumentException($"Device {address} is already on the bus.", nameof(address));
        }

        // The first device starts its cycles afresh, so its first sample comes after every change the bus has kept.
        if (!HasSerialDevice)
        {
            _driveTime = 0;
        }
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

        // With nothing left on it the 128 runs alone, and reads the bus as it is.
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
    ///  Gets the bus.
    /// </summary>
    public C128Bus Bus { get; }

    /// <summary>
    ///  Gets the MMU.
    /// </summary>
    public C128Mmu Mmu => Bus.Mmu;

    /// <summary>
    ///  Gets the 8502.
    /// </summary>
    public Processor<C128Bus> Processor { get; }

    /// <summary>
    ///  Gets the Z80.
    /// </summary>
    public Z80Processor<C128Z80Bus> Z80 { get; }

    /// <summary>
    ///  Gets whether the 8502 has run since the last reset.
    /// </summary>
    public bool ProcessorStarted { get; private set; }

    /// <summary>
    ///  Gets the 1 MHz cycles run since power-on.
    /// </summary>
    public ulong Cycles { get; private set; }

    /// <summary>
    ///  Gets the steps of <see cref="StepCycle"/> run since power-on: each of the 8502's cycles, each of the Z80's
    ///  T-states, each 1 MHz cycle in which the VIC-IIe holds the Z80 off the bus, and each half cycle in which neither
    ///  runs because the other has just been given the bus.
    /// </summary>
    public ulong ProcessorCycles { get; private set; }

    /// <summary>
    ///  Gets the 1 MHz clock's rate, the VIC-IIe's dot clock divided by 8.
    /// </summary>
    public double CpuHertz => Vic.CpuHertz;

    /// <summary>
    ///  Gets the SID.
    /// </summary>
    public Sid Sid => Bus.Sid;

    /// <summary>
    ///  Gets the VDC.
    /// </summary>
    public C128Vdc Vdc => Bus.Vdc;

    /// <summary>
    ///  Gets CIA 1.
    /// </summary>
    public Cia6526 Cia1 => Bus.Cia1;

    /// <summary>
    ///  Gets CIA 2.
    /// </summary>
    public Cia6526 Cia2 => Bus.Cia2;

    /// <summary>
    ///  Gets the Datasette.
    /// </summary>
    public CommodoreDatasette Cassette => Bus.Cassette;

    /// <summary>
    ///  Gets the devices: the Datasette, then each serial drive's disk drive, the printer and the RS-232 interface.
    /// </summary>
    public IReadOnlyList<IDevice> Devices { get; private set; }

    /// <summary>
    ///  Gets the bus activity of the 8502's last cycle.
    /// </summary>
    public ProcessorCycle LastCycle => Processor.LastCycle;

    /// <summary>
    ///  Gets whether the last <see cref="StepCycle"/> ran one of the 8502's cycles, rather than the Z80's.
    /// </summary>
    public bool ProcessorStepped { get; private set; }

    /// <summary>
    ///  Gets whether the last <see cref="StepCycle"/> ran one of the Z80's T-states.
    /// </summary>
    public bool Z80Stepped { get; private set; }

    /// <summary>
    ///  Gets how many times the machine has been reset, the Z80 starting again from zero each time.
    /// </summary>
    public int Resets { get; private set; }

    /// <summary>
    ///  Gets or sets what is called after each of the Z80's T-states, whichever view steps the machine, for the
    ///  debugger to follow what it runs.
    /// </summary>
    internal Action? Z80TStateStepped { get; set; }

    /// <summary>
    ///  Resets the machine, as the reset button does: both processors, the MMU, the port and what is on the serial
    ///  bus. The Z80 has the bus.
    /// </summary>
    public void Reset()
    {
        Bus.Reset();
        Processor.Reset();
        Z80.Reset();
        ProcessorStarted = false;
        _secondHalf = false;
        _z80Half = false;
        _fast = Bus.FastClock;
        _fastBefore = _fast;
        Resets++;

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
    ///  Gets or sets what is called after each cycle of the processor that has the bus, for tracing.
    /// </summary>
    internal Action? ProcessorCycled { get; set; }

    /// <summary>
    ///  Gets the VIC-IIe.
    /// </summary>
    public VicII Vic => Bus.Vic;

    /// <summary>
    ///  Runs one 1 MHz cycle: the VIC-IIe's, then two of the Z80's T-states while it has the bus (one when the first
    ///  hands the 8502 the bus) or one or two of the 8502's cycles, then the other devices'.
    /// </summary>
    public void Step()
    {
        StepCycle();
        if (_secondHalf)
        {
            StepCycle();
        }
    }

    /// <summary>
    ///  Runs one of the 8502's cycles, or one of the Z80's T-states while it has the bus (a whole 1 MHz cycle while the
    ///  VIC-IIe holds it off): the debugger's step. A 1 MHz cycle in which the Z80 runs takes two of these, as does
    ///  one in which the 8502 runs two cycles at 2 MHz, the second running the second half and the other devices'; a
    ///  second half after the bus changes hands runs neither processor. <see cref="Step"/> runs a whole 1 MHz cycle.
    /// </summary>
    public void StepCycle()
    {
        ProcessorCycles++;
        if (_secondHalf)
        {
            _secondHalf = false;
            if (_z80Half)
            {
                // The Z80's second T-state, unless its first gave the 8502 the bus: it stops in the T-state that
                // writes the MCR (inferred, as below) and runs nothing until it has the bus again.
                _z80Half = false;
                ProcessorStepped = false;
                if (Mmu.Z80Enabled)
                {
                    StepZ80();
                }
                else
                {
                    Z80Stepped = false;
                }
            }
            else if (Mmu.Z80Enabled)
            {
                // The 8502's first cycle wrote the MCR and gave the Z80 the bus: the 8502 is held from its second
                // (inferred: the Z80 waits for the next 1 MHz cycle, and the 8502 starts nothing in between).
                ProcessorStepped = false;
                Z80Stepped = false;
            }
            else
            {
                Processor.StepCycle();
                Bus.Vic.TakeSecondHalf((byte)Processor.LastCycle.Value);
                ProcessorCycled?.Invoke();
                ProcessorStepped = true;
                Z80Stepped = false;
            }

            EndCycle();
            return;
        }

        _fast = _fastBefore;
        _fastBefore = Bus.FastClock;
        if (Bus.Vic.ReleasesBus != _fast)
        {
            Bus.Vic.ReleasesBus = _fast;
        }

        Bus.TickVideo();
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

            // The Z80's INT is the same IRQ line; its NMI and WAIT are pulled up.
            Z80.Signals = irq ? Z80.Signals | Z80Signals.InterruptRequest : Z80.Signals & ~Z80Signals.InterruptRequest;
            _irq = irq;
            _nmi = nmi;
            _stall = stall;
        }

        // A drive's cycle whose bus access falls at or before the 128's in this cycle runs first, as on the 64. At
        // 2 MHz the 8502 reaches the slow serial lines through CIA 2, a 1 MHz chip, whose access lands at the cycle's
        // end either way (stretched in the first half, or in the second), which is the time StepSerialDevices gives the bus.
        if (HasSerialDevice)
        {
            StepSerialDevices();
        }

        // A RAM expansion unit has the bus in the processor's place, whenever the VIC-IIe leaves it.
        Bus.ProcessorHeld = unit is not null;
        if (!Bus.Vic.ProcessorOffBus)
        {
            unit?.StepCycle(Bus, Bus.Vic.BusRequestCycles);
        }

        if (Mmu.Z80Enabled)
        {
            ProcessorStepped = false;
            Z80Stepped = false;

            // The Z80 stops in the cycle BA falls (inferred: a Z80 takes a bus request at the end of its machine
            // cycle, which the T-state stepping doesn't model yet). Its second T-state comes in the cycle's second
            // half, unless its first gives the 8502 the bus.
            if (!stall)
            {
                StepZ80();
                _secondHalf = true;
                _z80Half = true;
                return;
            }
        }
        else
        {
            ProcessorStarted = true;
            ProcessorStepped = true;
            Z80Stepped = false;
            Bus.ClockedIoAccessed = false;
            Processor.StepCycle();
            ProcessorCycled?.Invoke();

            // At 2 MHz the 8502 has both halves of the cycle, but for the VIC-IIe's refresh cycles, and an access to a
            // 1 MHz chip in the first half is stretched to the end of the second. Only the first half's access counts.
            // The VIC-IIe reads the 8502's bytes in both halves, and a cycle's only one twice.
            if (_fast && unit is null)
            {
                byte value = (byte)Processor.LastCycle.Value;
                Bus.Vic.TakeFirstHalf(value);
                if ((Vic.Cycle is < 11 or > 15) && !Bus.ClockedIoAccessed)
                {
                    _secondHalf = true;
                    return;
                }

                Bus.Vic.TakeSecondHalf(value);
            }
        }

        EndCycle();
    }

    // Runs one of the Z80's T-states.
    private void StepZ80()
    {
        Z80.StepCycle();
        ProcessorCycled?.Invoke();
        Z80Stepped = true;
        Z80TStateStepped?.Invoke();
    }

    // Ends a 1 MHz cycle: the other devices' part of it.
    private void EndCycle()
    {
        Bus.Tick();
        Cycles++;
    }

    /// <summary>
    ///  Runs a number of <see cref="StepCycle"/>'s steps.
    /// </summary>
    /// <param name="cycles">The steps.</param>
    public void Run(ulong cycles)
    {
        for (ulong index = 0; index < cycles; index++)
        {
            StepCycle();
        }
    }

    /// <summary>
    ///  Runs the 8502 to the end of its next instruction, or a budget of steps.
    /// </summary>
    /// <param name="maximumCycles">The most steps to run.</param>
    /// <returns>Why it stopped and the 8502's cycles it ran.</returns>
    public ProcessorExecutionResult StepInstruction(int maximumCycles = 96)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(maximumCycles);
        ulong start = Processor.CycleCount;
        bool instruction = Processor.CurrentOpCode is not null;
        for (int index = 0; index < maximumCycles; index++)
        {
            StepCycle();
            instruction |= ProcessorStepped && Processor.FetchedOpcode;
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
                return new() { Stop = StepStop.InstructionRetired, Cycles = Processor.CycleCount - start };
            }
        }

        return new() { Stop = StepStop.BudgetExhausted, Cycles = Processor.CycleCount - start };
    }

    // Runs the drives' cycles due by this one of the 128's, telling the bus when each drive's access lands and when its
    // port samples the lines, then sets the bus to the 128's own cycle, as C64Machine does.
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
    ///  Reads the 40-column screen as text: in the lower-case set when the VIC-IIe's character base (<c>$D018</c>
    ///  bits 1-3) is the character ROM's lower-case half (<c>$1800</c>, as BASIC after Commodore+Shift and CP/M
    ///  choose), else in the upper-case set, also for a font in RAM or a cartridge. In the upper-case set screen codes
    ///  <c>$00-$1F</c> read as <c>@A-Z[£]↑←</c> (£ as <c>\</c> and the arrows as <c>^</c> and <c>_</c>), <c>$20-$3F</c>
    ///  as themselves, reversed characters as normal ones, and graphics as spaces; in the lower-case set <c>$01-$1A</c>
    ///  read as <c>a-z</c> and <c>$41-$5A</c> as <c>A-Z</c>.
    /// </summary>
    /// <returns>The 25 rows of 40 columns from the video matrix.</returns>
    public string[] ReadTextScreen()
    {
        IVicIIMemory memory = Bus;
        bool lowerCase = memory.IsCharacterRom(Vic.CharacterAddress) && (Vic.CharacterAddress & 0x0800) != 0;
        string[] lines = new string[25];
        char[] line = new char[40];
        for (int row = 0; row < 25; row++)
        {
            for (int column = 0; column < 40; column++)
            {
                int code = memory.Fetch(Vic.ScreenAddress + (row * 40) + column) & 0x7F;
                line[column] = C128Vdc.Character(code, lowerCase);
            }

            lines[row] = new string(line);
        }

        return lines;
    }

    /// <summary>
    ///  Runs until a condition holds or a number of cycles has run.
    /// </summary>
    /// <param name="condition">The condition, checked after each cycle.</param>
    /// <param name="maximumCycles">The most cycles to run.</param>
    /// <returns>Whether the condition came to hold.</returns>
    public bool RunUntil(Func<C128Machine, bool> condition, ulong maximumCycles)
    {
        for (ulong cycle = 0; cycle < maximumCycles; cycle++)
        {
            Step();
            if (condition(this))
            {
                return true;
            }
        }

        return false;
    }

    string IMachine.Id => "c128";

    ICpuDebugView IMachine.Cpu => Processor;

    IVideoSource IMachine.Video => Vic;

    IReadOnlyList<string> IMachine.MemoryAreas => s_memoryAreas;

    byte IMachine.Peek(uint address) => Bus.Peek((ushort)address);

    int IMachine.MemoryArea(uint address) => (int)Bus.Area((ushort)address);

    MemoryKind IMachine.AreaKind(int area) => Kind((C128MemoryArea)area);

    void IMachine.QueueKey(byte code) => Bus.Keyboard.Main.Type(code);

    // The 1 MHz cycles: the clock the 128 keeps time by, whichever processor runs and at which speed.
    ulong IMachineClock.Ticks => Cycles;

    ClockRate IMachineClock.TicksPerSecond => ClockRate.FromHertz(ReferenceHertz);

    int IMachineClock.ReferenceHertz => ReferenceHertz;

    // At 2 MHz the 8502 runs two steps a cycle, but for the refresh cycles and stretched I/O; the Z80 runs two. Both
    // are upper bounds: a cycle the VIC-IIe holds the Z80 off the bus is one step.
    int IMachineClock.CyclesWithin(ulong ticks, int maximum) =>
        IMachineClock.OneCycleATick(
            _fast || _fastBefore || Bus.FastClock || Mmu.Z80Enabled ? ticks * 2 : ticks,
            maximum);

    ResetKind IMachineLifecycle.Supported => ResetKind.Warm;

    void IMachineLifecycle.Reset(ResetKind kind)
    {
        IMachineLifecycle.Check(ResetKind.Warm, kind);
        Reset();
    }

    // The 8502's first instruction after a reset is where $FFFC points in the map the Z80 left it.
    bool IMachineLifecycle.AtResetEntry =>
        ProcessorStarted && IMachineLifecycle.AtEntry(Processor, Bus.Peek(0xFFFC) | (Bus.Peek(0xFFFD) << 8));

    int IKeyboard.MaximumCode => 0xFF;

    bool IKeyboard.Type(int code) => code is >= 0 and <= 0xFF && Bus.Keyboard.Main.Type((byte)code);

    int? IKeyboard.Pending => null;

    bool IKeyMatrix.Press(int key) => Hold(key, pressed: true);

    void IKeyMatrix.Release(int key) => Hold(key, pressed: false);

    Enum IMemoryInspection.ReadArea(uint address) => Bus.Area((ushort)address);

    Enum IMemoryInspection.WriteArea(uint address) => Bus.WriteArea((ushort)address);

    MemoryKind IMemoryInspection.KindAt(uint address) => Kind(Bus.Area((ushort)address));

    MemoryKind IMemoryInspection.KindOf(Enum area) => area is C128MemoryArea c128 ? Kind(c128) : MemoryKind.None;

    bool IMemoryInspection.IsVideo(Enum area) => area is C128MemoryArea.ColourRam;

    bool IMemoryInspection.CanPoke(uint address) =>
        Bus.Area((ushort)address) is C128MemoryArea.Ram0 or C128MemoryArea.Ram1 or C128MemoryArea.ColourRam;

    void IMemoryInspection.Poke(uint address, byte value)
    {
        ushort at = (ushort)address;
        switch (Bus.Area(at))
        {
            case C128MemoryArea.Ram0 or C128MemoryArea.Ram1:
                Bus.Ram[Bus.RamAddress(at)] = value;
                break;
            case C128MemoryArea.ColourRam:
                Bus.ColourRam[(Bus.ProcessorColourBank << 10) | (at & 0x3FF)] = (byte)(value & 0x0F);
                break;
            default:
                throw new ArgumentException($"${address:X4} is not RAM.");
        }
    }

    // The 1 MHz clock's cycles a second, to the nearest, as budgets count them.
    private int ReferenceHertz => (int)Math.Round(CpuHertz);

    // Holds or lets go of a key that types no character; CAPS LOCK and 40/80 DISPLAY lock, so a press turns them over
    // and a release does nothing.
    private bool Hold(int key, bool pressed)
    {
        C128Keyboard keyboard = Bus.Keyboard;
        switch (key)
        {
            case RestoreKey:
                keyboard.Main.Restore = pressed;
                return true;
            case StopRestoreKey:
                keyboard.Main.Set(CommodoreKey.Stop, pressed);
                keyboard.Main.Restore = pressed;
                return true;
            case CommodoreShiftKey:
                keyboard.Main.Set(CommodoreKey.LeftShift, pressed);
                keyboard.Main.Set(CommodoreKey.Commodore, pressed);
                return true;
            case >= ExtraKeyBase and < CapsLockKey:
                keyboard.Set((C128Key)(key - ExtraKeyBase), pressed);
                return true;
            case CapsLockKey:
                keyboard.CapsLock ^= pressed;
                return true;
            case Key4080:
                Mmu.Key4080Down ^= pressed;
                return true;
            default:
                return false;
        }
    }

    private static MemoryKind Kind(C128MemoryArea area) => area switch
    {
        C128MemoryArea.None => MemoryKind.None,
        C128MemoryArea.Ram0 or C128MemoryArea.Ram1 or C128MemoryArea.ExpansionRam => MemoryKind.Ram,
        C128MemoryArea.Basic or C128MemoryArea.Kernal or C128MemoryArea.CharacterRom => MemoryKind.Rom,
        C128MemoryArea.InternalFunctionRom or C128MemoryArea.ExternalFunctionRom => MemoryKind.Rom,
        C128MemoryArea.C64Basic or C128MemoryArea.C64Kernal or C128MemoryArea.Cartridge => MemoryKind.Rom,

        // The port, the chips and the colour RAM, which keeps four bits, so a byte stored does not read back.
        _ => MemoryKind.Io
    };

    int IAudioSource.Channels => 1;

    int IAudioSource.SampleRate => Sid.SampleRate;

    void IAudioSource.Attach(IAudioSink? sink) => Sid.AudioSink = sink;

    void IAudioSource.Flush() => Sid.FlushAudio();
}
