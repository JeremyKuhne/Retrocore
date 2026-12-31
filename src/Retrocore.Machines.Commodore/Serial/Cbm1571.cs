// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6502;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Media.Floppy;

namespace Retrocore.Machines.Commodore.Serial;

/// <summary>
///  A Commodore 1571 disk drive on the serial bus: a 6502 running DOS 3.0 from 32K of ROM, 2K of RAM, two VIAs, a
///  CIA for the fast serial bus, a WD1770 for MFM disks, the 1541B's two gate arrays and one double-sided mechanism.
/// </summary>
/// <remarks>
///  <para>
///   The board is the 1571 service manual's (314002-04, PCB 310420), with the lines the DOS uses from <em>1571
///   Internals</em> (5.2.1-5.2.5); the map is <see cref="Cbm1571Bus"/>'s. The drive starts in the 1541 mode, at 1
///   MHz, where it works as a 1541 does for the 64 and the VIC-20; VIA 1's PA5 selects the 1571 mode, which runs the
///   processor, the VIAs and the CIA at 2 MHz (the 40-pin gate array's ACCL input). The gate array's byte timing comes
///   from the 16 MHz oscillator in either mode.
///  </para>
///  <para>
///   VIA 1 (<c>$1800</c>) is the bus as on the 1541 (<see cref="Cbm1541"/>): PB0 reads DATA, PB1 pulls it, PB2
///   reads CLK, PB3 pulls it, PB4 is ATNA, PB5 and PB6 read the device number's switches, and PB7 and CA1 read ATN.
///   Its port A has the 1571's new lines: PA0 reads the track 0 sensor (low with the head on the outermost track),
///   PA1 sets the fast bus's direction, PA2 selects the head's side, PA5 the mode and clock, and PA7 reads BYTE
///   READY, which the 1571 mode's DOS polls rather than SO. CB1 reads the write protect sensor, whose falling edge
///   (the light blocked, as a disk passes it) flags a disk change.
///  </para>
///  <para>
///   VIA 2 (<c>$1C00</c>) is the disk, as on the 1541: port A is the gate array's byte, PB0 and PB1 the stepper's
///   phases, PB2 the spindle motor, PB3 the activity light, PB4 reads write protect (low when protected), PB5 and
///   PB6 the density, and PB7 reads SYNC; CA1 is BYTE READY, CA2 SOE and CB2 the read/write mode. BYTE READY also
///   reaches the processor's SO, as on the 1541. The VIAs' and the CIA's interrupts are the IRQ.
///  </para>
///  <para>
///   The CIA (<c>$4000</c>) is the fast bus: with PA1 high its SP drives DATA and its CNT drives SRQ, uninverted; with
///   PA1 low the bus's DATA and SRQ reach SP and CNT (<em>1571 Internals</em>, 5.2.6). Once the 128 has sent its fast
///   byte the DOS here turns to the 1571 mode (seen in the tests; <em>1571 Internals</em>, 5.2.5, says only
///   <c>U0&gt;M1</c> selects it and that the 128 sends that at reset, which is not checked). In that mode the gate
///   array's TED input clears BYTE READY at 2 MHz, which is modelled as PA7 held low from BYTE's fall until the
///   processor next reaches VIA 2, the access the DOS makes after each byte (inferred from DOS 3.0's loops at
///   <c>$9B73</c> and <c>$9D76</c>).
///  </para>
///  <para>
///   The drive works in both modes on both sides of a GCR disk, PA2 selecting the head; a disk from a single-sided
///   image has a blank second side, which the 1571 mode's formatting writes (see <see
///   cref="Retrocore.Media.Commodore.CommodoreDisk.Back"/>). In the 1571 mode both of a microsecond's processor
///   cycles meet the serial bus at the microsecond's time, as the computer steps it a microsecond at a time.
///  </para>
///  <para>
///   An MFM disk (<see cref="InsertFloppy"/>), in an empty drive, is the WD1770's (<c>$2000</c>), whose
///   stepper lines are not wired: it reads the head where VIA 2's stepper put it, on the side PA2 picks, while VIA 2's
///   motor runs, with the index sensor's pulse; its DDEN pin is grounded, so it is always in MFM (<em>1571
///   Internals</em>, 5.2.3). Not modelled, as DOS 3.0 has not been seen to need them: the chip's status bit 7 (motor
///   on), its spin-up sequence, bit 5 as spin-up done (it shows the WD179x's head loaded) and its track 0 input. The
///   drive's reset stops any command with Force Interrupt, which keeps what a write track had written (inferred: the
///   board's reset reaching the chip's MR, whose Restore, with no stepper wired, is left out).
///  </para>
///  <para>
///   With the motor off, a repeated firmware loop can be elided up to the next device event, as on the
///   <see cref="Cbm1541"/>. Asking for a mutable processor, chip, bus or RAM view catches the drive up and keeps it
///   stepping, as callers can retain that view.
///  </para>
/// </remarks>
public sealed partial class Cbm1571 : ISerialDrive
{
    private readonly byte[] _rom = new byte[0x8000];
    private readonly byte[] _ram = new byte[0x800];
    private readonly SerialBus _bus;
    private readonly Cbm1541GateArray _gateArray;
    private readonly WesternDigitalFloppyDiskController _controller;
    private readonly Cbm1571Bus _memory;
    private readonly Processor<Cbm1571Bus> _processor;
    private readonly Via6522 _via1;
    private readonly Via6522 _via2;
    private readonly Cia6526 _cia;
    private bool _irq;
    private bool _overflow;

    // The mount the drive last saw, whether it has run since, and the microseconds left of the sensor's light being
    // blocked by a disk's edge.
    private const int BlockedMicroseconds = 100_000;
    private int _mount = -1;
    private bool _ran;
    private int _blocked;

    // The 5¼-inch drive's index pulse, as the disk's hole passes its sensor: about 4 ms of a 200 ms turn, in the
    // mechanism's 16 MHz ticks (assumed, as the controller's own model takes; no 1571 document gives the width).
    private const long IndexTicks = CommodoreFloppyDrive.TicksPerTurn / 50;

    // The WD1770's side and motor, as last given it.
    private int _controllerSide = -1;
    private bool _controllerMotor;

    // Whether SO was pulsed within a cycle and is let go after the processor's next cycle has seen it.
    private bool _releaseOverflow;

    // The VIAs and the CIA keep time against the processor's clock, which each processor cycle advances, and the
    // drive keeps their interrupt, VIA 1's ports and their output versions from one look to the next, looking again
    // only once the clock says one of them may have changed them.
    private readonly CycleClock _clock = new();
    private bool _chipInterrupt;
    private byte _busDrive;
    private byte _modeDrive;
    private uint _via1Version;
    private uint _via2Version;
    private uint _ciaVersion;
    private bool _fastData;
    private bool _fastClock;

    // Whether BYTE has fallen in the 1571 mode since the processor last reached VIA 2, which holds it low till then.
    private bool _byteHeld;

    // The VIAs' output versions last carried to the bus and to the mechanism and gate array.
    private uint _busOutputs;
    private uint _fastOutputs;
    private uint _diskOutputs;
    private bool _diskOutputsKnown;

    /// <summary>
    ///  Builds a drive and connects it to the bus.
    /// </summary>
    /// <param name="roms">The ROM.</param>
    /// <param name="bus">The bus.</param>
    /// <param name="address">The device number, 8-11, as the switches set it.</param>
    public Cbm1571(Cbm1571Roms roms, SerialBus bus, int address = 8)
    {
        ArgumentNullException.ThrowIfNull(roms);
        ArgumentNullException.ThrowIfNull(bus);
        ArgumentOutOfRangeException.ThrowIfLessThan(address, 8);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(address, 11);
        _via1 = new(_clock);
        _via2 = new(_clock);
        _cia = new(_clock);
        roms.Rom.CopyTo(_rom);
        _bus = bus;
        Address = address;
        Port = bus.Attach(AtnGate.Differs);
        Drive = new(
            $"disk{address}",
            $"Drive {address}",
            $"{address}",
            $"Commodore 1571 disk drive, 5¼-inch double-sided, 35 tracks a side",
            $"The 1571's 6502, VIAs and gate arrays, on the serial bus as device {address}",
            ["g71", "d71", "g64", "d64"],
            drive: 0,
            ["d64", "d71", "g64", "g71", "nib", "nbz", "a2r", "scp", "raw"],
            sides: 2);

        _gateArray = new(Drive);

        // The WD1770's stepper lines are not wired: the DOS steps the head through VIA 2 (1571 Internals, 5.2.3). Its
        // track 0 and write protect inputs are; the controller's model reads write protect from the disk either way,
        // but wires track 0 (with READY and the index) only with its stepper, so here it goes without track 0, READY
        // is always true, and StepCycle gives it the index and the head's cylinder.
        _controller = new(clockHertz: 1_000_000, wd179x: true, sensorsWired: false, wd1770: true);
        _memory = new(this);
        _processor = new(_memory, ProcessorVariant.Mos6502);
        Reset();
    }

    /// <inheritdoc/>
    public string Model => "1571";

    /// <inheritdoc/>
    public int Address { get; }

    /// <inheritdoc/>
    public SerialPort Port { get; }

    /// <summary>
    ///  Gets the mechanism.
    /// </summary>
    public CommodoreFloppyDrive Drive { get; }

    /// <inheritdoc/>
    IDiskDrive ISerialDrive.Drive => Drive;

    /// <summary>
    ///  Gets the 40-pin gate array's read and write logic.
    /// </summary>
    public Cbm1541GateArray GateArray => Expose(_gateArray);

    /// <summary>
    ///  Gets the WD1770, at <c>$2000</c>.
    /// </summary>
    public WesternDigitalFloppyDiskController Controller => Expose(_controller);

    /// <summary>
    ///  Gets the MFM disk in the drive, which the WD1770 reads and writes, or null.
    /// </summary>
    public FloppyDisk? Floppy => _controller.Disk(0);

    /// <summary>
    ///  Puts an MFM disk in, such as a CP/M disk of another machine's, or takes it out. Its edge passes the write
    ///  protect sensor as a GCR disk's does.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The drive holds one disk: a GCR disk must be taken out first, and a GCR disk put in takes the MFM disk out,
    ///   handing it to no one, so the caller keeps the disk it put in to have what the drive wrote on it.
    ///  </para>
    /// </remarks>
    /// <param name="disk">The disk, or null to take it out.</param>
    /// <returns>The MFM disk taken out, or null.</returns>
    /// <exception cref="InvalidOperationException">A GCR disk is in the drive.</exception>
    public FloppyDisk? InsertFloppy(FloppyDisk? disk)
    {
        FloppyDisk? old = Floppy;
        if (disk is null && old is null) { return null; }
        if (disk is not null && Drive.Disk is not null)
        {
            throw new InvalidOperationException("Take the GCR disk out before putting an MFM disk in.");
        }

        CatchUp();
        _loop.Forget();
        if (_ran) { _blocked = BlockedMicroseconds; }
        _controller.Insert(0, disk);
        _diskOutputsKnown = false;
        return old;
    }

    /// <summary>
    ///  Gets the processor's memory map.
    /// </summary>
    public Cbm1571Bus Bus => Expose(_memory);

    /// <summary>
    ///  Gets the 6502.
    /// </summary>
    public Processor<Cbm1571Bus> Processor => Expose(_processor);

    /// <summary>
    ///  Gets VIA 1, at <c>$1800</c>: the serial bus and the 1571's controls.
    /// </summary>
    public Via6522 Via1 => Expose(_via1);

    /// <summary>
    ///  Gets VIA 2, at <c>$1C00</c>: the disk.
    /// </summary>
    public Via6522 Via2 => Expose(_via2);

    /// <summary>
    ///  Gets the CIA, at <c>$4000</c>: the fast serial bus.
    /// </summary>
    public Cia6526 Cia => Expose(_cia);

    /// <inheritdoc/>
    public bool ActivityLight => (_via2.PortB & 0x08) != 0;

    /// <summary>
    ///  Gets whether the drive is in the 1571 mode, its processor at 2 MHz: VIA 1's PA5 driven high. An undriven pin,
    ///  as at power-on before the DOS sets the port's direction, is taken as the 1541 mode (inferred: the DOS sets
    ///  the direction in its first instructions).
    /// </summary>
    public bool FastMode => (_modeDrive & 0x20) != 0;

    /// <summary>
    ///  Gets the side VIA 1's PA2 selects: 0 or 1.
    /// </summary>
    public int Side => (_modeDrive & 0x04) != 0 ? 1 : 0;

    /// <summary>
    ///  Gets the 2K of RAM.
    /// </summary>
    public Span<byte> Ram => Expose(_ram);

    /// <summary>
    ///  Gets RAM for the processor bus.
    /// </summary>
    internal Span<byte> BusRam => _ram;

    /// <summary>
    ///  Gets VIA 1 for the processor bus.
    /// </summary>
    internal Via6522 BusVia1 => _via1;

    /// <summary>
    ///  Gets VIA 2 for the processor bus.
    /// </summary>
    internal Via6522 BusVia2 => _via2;

    /// <summary>
    ///  Gets the CIA for the processor bus.
    /// </summary>
    internal Cia6526 BusCia => _cia;

    /// <summary>
    ///  Gets the WD1770 for the processor bus.
    /// </summary>
    internal WesternDigitalFloppyDiskController BusController => _controller;

    /// <summary>
    ///  Gets the DOS, 32K from <c>$8000</c>.
    /// </summary>
    internal ReadOnlySpan<byte> Rom => _rom;

    /// <inheritdoc/>
    public void Reset()
    {
        CatchUp();
        _loop.Forget();
        _via1.Reset();
        _via2.Reset();
        _cia.Reset();
        _gateArray.Reset();

        // The gate array's BYTE READY is high again, and CA1 follows it, without an edge the VIA counts.
        _via2.CA1 = true;
        _processor.Reset();
        _processor.Signals &= ~(ProcessorSignals.InterruptRequest | ProcessorSignals.SetOverflow);
        _irq = false;
        _overflow = false;
        _releaseOverflow = false;
        _diskOutputsKnown = false;
        _modeDrive = 0;
        _controllerSide = -1;
        _controller.Write(0, 0xD0);
        _byteHeld = false;
        UpdateInputs();
        UpdateOutputs();
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   In the 1571 mode the processor, the VIAs and the CIA run two cycles in the microsecond, each with half its
    ///   ticks of the gate array's 16 MHz clock.
    ///  </para>
    /// </remarks>
    public void StepCycle()
    {
        if (_idleState != IdleOff && TryIdleCycle()) { return; }

        // A disk put in or taken out while the drive runs passes the write protect sensor.
        if (_mount != Drive.MountGeneration)
        {
            if (_ran) { _blocked = BlockedMicroseconds; }
            _mount = Drive.MountGeneration;

            // A GCR disk put in takes the MFM disk's place.
            if (Drive.Disk is not null && Floppy is not null) { _controller.Insert(0, disk: null); }
        }
        else if (_blocked > 0)
        {
            _blocked--;
        }

        RunMicrosecond();
        _ran = true;
    }

    private void RunMicrosecond()
    {
        if (FastMode)
        {
            StepProcessor(ticks: 8);
            StepProcessor(ticks: 8);
        }
        else
        {
            StepProcessor(ticks: 16);
        }

        // The index sensor sees the hole of whichever disk turns; only the WD1770 reads it. Its head follows the
        // stepper, which may also have been placed from outside (Position). The chip lays its sectors out by its own
        // turn, not in step with this hole (a difference no test sees yet).
        _controller.IndexPulse = Drive.Motor && (Floppy is not null || Drive.Disk is not null) && Drive.Angle < IndexTicks;
        _controller.SetCylinder(0, Drive.Position / 2);
        _controller.Tick();
    }

    /// <summary>
    ///  Gets or sets what runs after each of the processor's cycles, two a microsecond in the 1571 mode, as a trace
    ///  needs.
    /// </summary>
    internal Action? ProcessorCycled
    {
        get => field;
        set
        {
            // The drive catches up first, with what ran after its cycles then.
            IdleSleepEnabled = false;
            field = value;
        }
    }

    // Runs the processor, the VIAs and the CIA one cycle, and the gate array the ticks of the 16 MHz clock it takes.
    private void StepProcessor(int ticks)
    {
        UpdateInputs();
        bool irq = _chipInterrupt;
        if (irq != _irq)
        {
            _processor.Signals = irq
                ? _processor.Signals | ProcessorSignals.InterruptRequest
                : _processor.Signals & ~ProcessorSignals.InterruptRequest;

            _irq = irq;
        }

        _processor.StepCycle();
        ProcessorCycled?.Invoke();
        if (_releaseOverflow)
        {
            _releaseOverflow = false;
            SetOverflow(asserted: false);
        }

        _clock.Advance();
        UpdateOutputs();

        _gateArray.Advance(ticks);
        UpdateDiskInputs();
        ChangeByteReady();
    }

    /// <summary>
    ///  Sets the levels VIA 1 reads from the bus.
    /// </summary>
    internal void UpdateInputs()
    {
        // VIA 1 samples its pins half a cycle before the drive's access, so it reads the lines as they were then.
        SerialLines low = _replaying ? _lines : _bus.SampledBy(Port);
        if (low != _lines)
        {
            _loop.Forget();
            _lines = low;
        }

        bool atn = (low & SerialLines.Atn) != 0;
        int data = (low & SerialLines.Data) != 0 ? 0x01 : 0;
        int clock = (low & SerialLines.Clock) != 0 ? 0x04 : 0;
        // Port B's setter counts PB6's edges, which an unchanged level has none of, and catches the VIA up first.
        byte portB = (byte)(data | clock | (((Address - 8) & 3) << 5) | (atn ? 0x80 : 0) | 0x1A);
        if (_via1.PortBInput != portB) { _via1.PortBInput = portB; }
        if (_via1.CA1 != atn) { _via1.CA1 = atn; }
        LookAtChips();

        // With PA1 low the fast bus's drivers bring DATA to the CIA's SP and SRQ to its CNT; SP is read only as CNT
        // rises, so it is set first.
        bool input = (_modeDrive & 0x02) == 0;
        _cia.SerialDataInput = !input || (low & SerialLines.Data) == 0;
        bool clockHigh = !input || (low & SerialLines.Srq) == 0;
        if (_cia.Cnt != clockHigh) { _cia.Cnt = clockHigh; }
    }

    /// <summary>
    ///  Drives the bus and the 1571's controls from VIA 1, and the mechanism and gate array from VIA 2.
    /// </summary>
    internal void UpdateOutputs()
    {
        // The bus works the XOR gate out from ATN as it changes, so the bus's outputs only need carrying again if VIA
        // 1's changed since they were last carried.
        LookAtChips();
        if (_via1Version != _busOutputs || _ciaVersion != _fastOutputs)
        {
            UpdateBusOutputs();
        }

        // The mechanism and the gate array's controls follow VIA 2's outputs alone. Unchanged, they need nothing.
        if (_diskOutputsKnown && _via2Version == _diskOutputs)
        {
            return;
        }

        _diskOutputs = _via2Version;
        _diskOutputsKnown = true;

        // Port B's undriven pins read what the inputs hold, so those go first.
        UpdateDiskInputs();

        byte disk = _via2.PortB;
        bool motor = (disk & 0x04) != 0;
        if (Drive.Motor != motor)
        {
            Drive.Motor = motor;
            UpdateIdleState();
        }

        Drive.Step(disk & 3);
        Drive.Selected = true;
        UpdateController();
        _gateArray.Zone = (disk >> 5) & 3;
        _gateArray.WriteData = _via2.PortAOutput;
        _gateArray.ByteReadyEnabled = _via2.CA2Output;
        _gateArray.ReadSelect = _via2.CB2Output;
        UpdateDiskInputs();
    }

    // Takes the chips' interrupt and outputs again if the clock has reached an event of theirs, or something has read
    // or changed them, since the last look; all are looked at, so each catches up to its next event.
    private void LookAtChips()
    {
        if (!_clock.Due)
        {
            return;
        }

        _clock.Rest();
        _chipInterrupt = _via1.InterruptRequested | _via2.InterruptRequested | _cia.InterruptRequested;
        _via1Version = _via1.OutputVersion;
        _via2Version = _via2.OutputVersion;
        _busDrive = _via1.PortBOutput;
        _ciaVersion = _cia.OutputVersion;
        _fastData = _cia.SerialDataOutput;
        _fastClock = _cia.CntOutput;

        // A pin of port A the DOS has not made an output drives nothing; Peek(3) is the direction register.
        _modeDrive = (byte)(_via1.PortAOutput & _via1.Peek(3));
        _clock.Wake(_via1.NextEventCycle);
        _clock.Wake(_via2.NextEventCycle);
        _clock.Wake(_cia.NextEventCycle);
    }

    // DATA is pulled by PB1 and CLK by PB3; PB4 is ATNA, which the bus's XOR gate compares with ATN held. With PA1
    // high the fast bus's drivers put the CIA's SP on DATA and CNT on SRQ, uninverted (1571 Internals, 5.2.6). The
    // chips have been looked at. PA2, an output of VIA 1, also picks the mechanism's side here.
    private void UpdateBusOutputs()
    {
        _busOutputs = _via1Version;
        _fastOutputs = _ciaVersion;
        byte bus = _busDrive;
        bool output = (_modeDrive & 0x02) != 0;
        Drive.Side = Side;
        UpdateController();
        SerialLines low = (bus & 0x02) != 0 || (output && !_fastData) ? SerialLines.Data : SerialLines.None;
        if ((bus & 0x08) != 0) { low |= SerialLines.Clock; }
        if (output && !_fastClock) { low |= SerialLines.Srq; }
        Port.Drive(low, atnAcknowledge: (bus & 0x10) != 0);
    }

    // The WD1770 reads the side PA2 picks while the spindle turns; its DDEN pin is grounded, so it is always in MFM
    // (1571 Internals, 5.2.3). StepCycle sets its cylinder, the head's whole track counted from 0 (half-track
    // position / 2).
    private void UpdateController()
    {
        int side = Side;
        bool motor = Drive.Motor;
        if (side == _controllerSide && motor == _controllerMotor) { return; }
        _controllerSide = side;
        _controllerMotor = motor;
        _controller.Control(drive: 0, side, motor, doubleDensity: true);
    }

    // VIA 2 reads the gate array: its byte, SYNC and write protect; VIA 1 reads the track 0 sensor, BYTE READY and
    // the write protect sensor again.
    private void UpdateDiskInputs()
    {
        // Setting a level the pins already have does nothing, so only a change is set.
        bool writeProtect = _blocked > 0 || (_replaying ? _writeProtected : SensesWriteProtect);
        if (writeProtect != _writeProtected)
        {
            _loop.Forget();
            _writeProtected = writeProtect;
        }

        // The port's others are outputs, the stepper, motor, light and density, taken to read high undriven as they were
        // measured to on a 1541.
        byte portB = (byte)(0x6F | (writeProtect ? 0 : 0x10) | (_gateArray.Sync ? 0x80 : 0));
        if (_via2.PortBInput != portB) { _via2.PortBInput = portB; }
        _via2.PortAInput = _gateArray.ReadData;
        if (_via1.CB1 == writeProtect) { _via1.CB1 = !writeProtect; }
        Via1PortA();
    }

    /// <summary>
    ///  Lets BYTE go again, as an access to VIA 2 does through the 40-pin gate array's TED input in the 1571 mode.
    /// </summary>
    internal void ReleaseByte()
    {
        if (!_byteHeld) { return; }
        _byteHeld = false;
        Via1PortA();
    }

    // VIA 1's port A: PA0 the track 0 sensor, PA7 BYTE READY, held low in the 1571 mode; the other pins are outputs or
    // unused, and read high.
    private void Via1PortA()
    {
        bool byteHigh = _gateArray.ByteReady && !_byteHeld;
        byte portA = (byte)(0x7E | (Drive.Position == 0 ? 0 : 0x01) | (byteHigh ? 0x80 : 0));
        _via1.PortAInput = portA;
    }

    // BYTE READY goes to VIA 2's CA1, which latches the byte as it was when BYTE READY fell within the cycle, to the
    // processor's SO and to VIA 1's PA7.
    private void ChangeByteReady()
    {
        int changes = _gateArray.ByteReadyChanges;
        if (changes == 0) { return; }
        bool high = _gateArray.ByteReady;

        // In the 1571 mode the gate array holds BYTE low from its fall until TED clears it.
        if (FastMode && (!high || changes >= 2)) { _byteHeld = true; }
        _via2.PortAInput = _gateArray.ByteData;
        if (changes % 2 == 0)
        {
            // A pulse begun and ended within the cycle: CA1 sees both edges, and SO stays down for the processor's
            // next cycle, so its falling edge is not lost.
            _via2.CA1 = high;
            _via2.CA1 = !high;
            if (high)
            {
                SetOverflow(asserted: true);
                _releaseOverflow = true;
            }
        }

        _via2.CA1 = high;
        if (!_releaseOverflow) { SetOverflow(asserted: !high); }
        _via2.PortAInput = _gateArray.ReadData;
        Via1PortA();
    }

    // SO sets the overflow flag on its falling edge, which the processor sees as the signal being asserted.
    private void SetOverflow(bool asserted)
    {
        if (asserted == _overflow) { return; }
        _overflow = asserted;
        _processor.Signals = asserted
            ? _processor.Signals | ProcessorSignals.SetOverflow
            : _processor.Signals & ~ProcessorSignals.SetOverflow;
    }
}
