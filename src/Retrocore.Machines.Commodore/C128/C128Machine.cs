// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6502;
using Retrocore.Machines.Commodore.C64;
using Retrocore.Cpu.Z80;
using Retrocore.Machines.Commodore.Serial;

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
///   1MHz"). Both of a step's cycles see IRQ, NMI and RDY as they stood at its start.
///  </para>
///  <para>
///   Each cycle the VIC-IIe runs first, then the processor that has the bus, then the CIAs and the SID, and the 8502
///   sees IRQ and NMI as the devices drove them a cycle before, as <see cref="C64.C64Machine"/> does. The VIC-IIe's
///   BA is the 8502's RDY, and holds the Z80 off the bus too (the guide's chapter 16, "Processor switching": the Z80
///   takes a bus request from the VIC chip's BA). The Z80's INT is the system's IRQ, as schematic 310378, sheet 1,
///   draws the IRQ line to U10's pin 16 (its NMI and WAIT pins are pulled up).
///  </para>
/// </remarks>
internal sealed class C128Machine
{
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

    /// <summary>
    ///  Creates the machine at power-on.
    /// </summary>
    /// <param name="roms">The ROMs.</param>
    public C128Machine(C128Roms roms)
    {
        Bus = new(roms);
        Processor = new(Bus, ProcessorVariant.Mos6502);
        Z80 = new(Bus.Z80);
        Bus.ProgramCounter = () => Processor.Registers.ProgramCounter;
        (_driveStep, _cpuStep) = Bus.Vic.CpuHertz == VicII.PalCpuHertz
            ? (18_000_000L, 17_734_472L)
            : (14_000_000L, 14_318_181L);

        Reset();
    }

    /// <summary>
    ///  Gets the drives on the serial bus, 1541s and 1571s, by device number.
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
        _disks = [.. _disks.Append(added).OrderBy(unit => unit.Address)];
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
        _disks = [.. _disks.Append(added).OrderBy(unit => unit.Address)];
        return added;
    }

    // Checks that no drive has the number, and starts the drives' cycles afresh for the first.
    private void TakeAddress(int address)
    {
        if (_disks.Any(unit => unit.Address == address))
        {
            throw new ArgumentException($"Device {address} is already on the bus.", nameof(address));
        }

        // The first drive starts its cycles afresh, so its first sample comes after every change the bus has kept.
        if (_disks.Length == 0)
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

        // With no drive left the 128 runs alone, and reads the bus as it is.
        if (_disks.Length == 0)
        {
            Bus.Serial.ReadTime = long.MaxValue;
        }

        return true;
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
    ///  Resets the machine, as the reset button does: both processors, the MMU, the port and the drives on the serial
    ///  bus. The Z80 has the bus.
    /// </summary>
    public void Reset()
    {
        Bus.Reset();
        Processor.Reset();
        Z80.Reset();
        ProcessorStarted = false;

        // The reset line is on the serial bus too, and resets the drives.
        foreach (ISerialDrive unit in _disks)
        {
            unit.Reset();
        }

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
    ///  Runs one 1 MHz cycle: the VIC-IIe's, then two of the Z80's T-states while it has the bus or one or two of the
    ///  8502's cycles, then the other devices'.
    /// </summary>
    public void Step()
    {
        Bus.TickVideo();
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

            // The Z80's INT is the same IRQ line; its NMI and WAIT are pulled up.
            Z80.Signals = irq ? Z80.Signals | Z80Signals.InterruptRequest : Z80.Signals & ~Z80Signals.InterruptRequest;
            _irq = irq;
            _nmi = nmi;
            _stall = stall;
        }

        // A drive's cycle whose bus access falls at or before the 128's in this cycle runs first, as on the 64. At
        // 2 MHz the 8502 reaches the slow serial lines through CIA 2, a 1 MHz chip, whose access lands at the cycle's
        // end either way (stretched in the first half, or in the second), which is the time StepDisks gives the bus.
        if (_disks.Length != 0)
        {
            StepDisks();
        }

        if (Mmu.Z80Enabled)
        {
            // The Z80 stops in the cycle BA falls (inferred: a Z80 takes a bus request at the end of its machine
            // cycle, which the T-state stepping doesn't model yet).
            if (!stall)
            {
                Z80.StepCycle();
                ProcessorCycled?.Invoke();
                Z80.StepCycle();
                ProcessorCycled?.Invoke();
            }
        }
        else
        {
            ProcessorStarted = true;
            Bus.ClockedIoAccessed = false;
            Processor.StepCycle();
            ProcessorCycled?.Invoke();

            // At 2 MHz the 8502 has both halves of the cycle, but for the VIC-IIe's refresh cycles, and an access to a
            // 1 MHz chip in the first half is stretched to the end of the second. Only the first half's access counts.
            if (Bus.FastClock && (Vic.Cycle is < 11 or > 15) && !Bus.ClockedIoAccessed)
            {
                Processor.StepCycle();
                ProcessorCycled?.Invoke();
            }
        }

        Bus.Tick();
        Cycles++;
    }

    // Runs the drives' cycles due by this one of the 128's, telling the bus when each drive's access lands and when its
    // port samples the lines, then sets the bus to the 128's own cycle, as C64Machine does.
    private void StepDisks()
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
        }

        serial.Time = _time;
        serial.ReadTime = _time - (_driveStep / 2);
    }

    /// <summary>
    ///  Reads the 40-column screen as text, in the upper-case set: screen codes <c>$00-$1F</c> as <c>@A-Z[£]↑←</c>
    ///  (£ as <c>\</c> and the arrows as <c>^</c> and <c>_</c>), <c>$20-$3F</c> as themselves, reversed characters
    ///  as normal ones, and graphics as spaces; or in the lower-case set, as CP/M uses, <c>$01-$1A</c> as
    ///  <c>a-z</c> and <c>$41-$5A</c> as <c>A-Z</c>.
    /// </summary>
    /// <param name="lowerCase">Whether to read the lower-case set.</param>
    /// <returns>The 25 rows of 40 columns from the video matrix.</returns>
    public string[] ReadTextScreen(bool lowerCase = false)
    {
        string[] lines = new string[25];
        char[] line = new char[40];
        IVicIIMemory memory = Bus;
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
}
