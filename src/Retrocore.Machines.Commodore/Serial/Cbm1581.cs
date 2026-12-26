// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6502;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Media.Commodore;

namespace Retrocore.Machines.Commodore.Serial;

/// <summary>
///  A Commodore 1581 disk drive on the serial bus: a 6502 at 2 MHz running DOS 10 from 32K of ROM, 8K of RAM, an 8520A
///  CIA for the bus and the drive's lines, a WD1772 and a 3.5-inch double-sided mechanism.
/// </summary>
/// <remarks>
///  <para>
///   The board is the 1581 service manual's (314982-01, schematic 252380); the map is <see cref="Cbm1581Bus"/>'s.
///  </para>
///  <para>
///   The CIA's port B is the serial bus. PB0 reads DATA, PB1 pulls it, PB2 reads CLK, PB3 pulls it and PB7 reads ATN,
///   each inverted, so a 1 is a line held low. PB4 is ATNA: its gate pulls DATA while ATN is held and PB4 is high
///   (<see cref="AtnGate.Both"/>). PB6 reads write protect, low when protected. ATN also reaches FLAG, which falls, and
///   can interrupt, as ATN is held. PB5 sets the fast bus's direction, as the 1571's PA1 does: high puts SP on DATA
///   and CNT on SRQ, low brings them in.
///  </para>
///  <para>
///   Port A is the mechanism and the front. PA0 picks the side: the buffer to the mechanism's pin 32 does not invert it,
///   so low, the DOS's side 0, is the head that other computers call side 1 (see <see cref="D81Format"/>). PA1 reads
///   the mechanism's READY, low when ready, PA2 low runs the motor, PA3 and PA4 read the device number's switches,
///   PA5 lights the red power light and PA6 the green activity light, and PA7 reads DISK CHANGE, low once a disk has
///   gone.
///  </para>
///  <para>
///   The WD1772 has its step, direction, track 0, index and write protect lines wired, its DDEN pin grounded, so it is
///   always in MFM, and its interrupt, data request and motor outputs not connected: the DOS polls its status. Every
///   command of the DOS's has the h bit set, which leaves out the chip's spin-up sequence, so the controller's model
///   runs as a WD1770's, whose status bits 7 and 5 (motor on, spin-up done), which the DOS does not use, are not
///   modelled, and whose settling delay is 30 ms, where the summary of the WD177X-00 data sheet's flags
///   gives a WD1772 15 ms. The step rates are a WD1772's.
///  </para>
///  <para>
///   Jumper J1 joins φ2 to the CIA's TOD pin on a board with a WD1770 and is open on one with a WD1772 (the schematic's
///   note), as here, so the clock does not count. The DOS looks: with the clock still it asks for the second step rate,
///   12 ms, not the first (its code at <c>$C36A</c>). An 8520's clock is a binary counter, not a 6526's time of day,
///   and writing the high byte of a one-shot timer starts it; neither is modelled, as nothing counts the one and the
///   DOS does not use the other.
///  </para>
///  <para>
///   Inferred, as the manual has no schematic of the mechanism: READY is true at once while a disk is in and the motor
///   runs, and DISK CHANGE is held from a disk's removal until the head steps with a disk in, which is what the DOS
///   does to clear it (<c>$CD8A</c>).
///  </para>
/// </remarks>
public sealed class Cbm1581 : ISerialDrive
{
    private readonly byte[] _rom = new byte[0x8000];
    private readonly byte[] _ram = new byte[0x2000];
    private readonly SerialBus _bus;

    // The CIA keeps time against the processor's clock, and the drive keeps its interrupt and outputs from one look to
    // the next, looking again only once the clock says that they may have changed.
    private readonly CycleClock _clock = new();
    private bool _irq;
    private bool _chipInterrupt;
    private byte _portA;
    private byte _portB;
    private bool _fastData;
    private bool _fastClock;
    private uint _version;

    // The CIA's output version last carried to the bus and the mechanism, if it has been.
    private uint _carried;
    private bool _carriedKnown;

    // The mount the drive last saw, whether its disk has gone since the head last stepped with one in, and where the
    // head was.
    private int _mount = -1;
    private bool _changed = true;
    private int _cylinder;

    /// <summary>
    ///  Builds a drive and connects it to the bus.
    /// </summary>
    /// <param name="roms">The ROM.</param>
    /// <param name="bus">The bus.</param>
    /// <param name="address">The device number, 8-11, as the switches set it.</param>
    public Cbm1581(Cbm1581Roms roms, SerialBus bus, int address = 8)
    {
        ArgumentNullException.ThrowIfNull(roms);
        ArgumentNullException.ThrowIfNull(bus);
        ArgumentOutOfRangeException.ThrowIfLessThan(address, 8);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(address, 11);
        Cia = new(_clock, Cia6526Revision.Mos8521);
        roms.Rom.CopyTo(_rom);
        _bus = bus;
        Address = address;
        Port = bus.Attach(AtnGate.Both);
        Controller = new(clockHertz: 1_000_000, wd179x: true, wd1770: true, readyTied: true)
        {
            StepRates = [6, 12, 2, 3]
        };

        Drive = new(
            Controller,
            drive: 0,
            new()
            {
                Name = $"Drive {address}",
                ShortName = $"{address}",
                Description = "Commodore 1581 disk drive, 3.5-inch double-sided, 80 tracks",
                FloppySize = FloppySize.Inch35,
                Controller = $"The 1581's 6502, 8520A and WD1772, on the serial bus as device {address}",
                Formats = ["d81", "dmk", "imd", "hfe", "a2r", "scp", "raw"],
                SaveFormats = ["dmk", "d81", "imd", "hfe"],
                Operations = MediaOperations.Insert | MediaOperations.Eject | MediaOperations.WriteProtect | MediaOperations.Save,
                Tracks = 80,
                Sides = 2
            },
            $"disk{address}")
        {
            FirstTrack = 1
        };

        Bus = new(this);
        Processor = new(Bus, ProcessorVariant.Mos6502);
        Reset();
    }

    /// <inheritdoc/>
    public string Model => "1581";

    /// <inheritdoc/>
    public int Address { get; }

    /// <inheritdoc/>
    public SerialPort Port { get; }

    /// <summary>
    ///  Gets the mechanism.
    /// </summary>
    public FloppyDrive Drive { get; }

    /// <inheritdoc/>
    IDiskDrive ISerialDrive.Drive => Drive;

    /// <summary>
    ///  Gets the WD1772, at <c>$6000</c>.
    /// </summary>
    public WesternDigitalFloppyDiskController Controller { get; }

    /// <summary>
    ///  Gets the processor's memory map.
    /// </summary>
    public Cbm1581Bus Bus { get; }

    /// <summary>
    ///  Gets the 6502.
    /// </summary>
    public Processor<Cbm1581Bus> Processor { get; }

    /// <summary>
    ///  Gets the 8520A, at <c>$4000</c>.
    /// </summary>
    public Cia6526 Cia { get; }

    /// <inheritdoc/>
    public bool ActivityLight => (Cia.PortA & 0x40) != 0;

    /// <summary>
    ///  Gets the 8K of RAM.
    /// </summary>
    public Span<byte> Ram => _ram;

    /// <summary>
    ///  Gets the DOS, 32K from <c>$8000</c>.
    /// </summary>
    internal ReadOnlySpan<byte> Rom => _rom;

    /// <inheritdoc/>
    public void Reset()
    {
        // A force interrupt stops any command, which keeps what a write track had written.
        Cia.Reset();
        Controller.Write(0, 0xD0);
        Processor.Reset();
        Processor.Signals &= ~ProcessorSignals.InterruptRequest;
        _irq = false;
        _carriedKnown = false;
        UpdateInputs();
        UpdateOutputs();
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The processor and the CIA run two cycles in the microsecond, and both meet the serial bus at its time, as the
    ///   computer steps the drive a microsecond at a time.
    ///  </para>
    /// </remarks>
    public void StepCycle()
    {
        StepProcessor();
        StepProcessor();
        Controller.Tick();

        if (_mount != Drive.MountGeneration)
        {
            _mount = Drive.MountGeneration;
            _changed = true;
        }

        int cylinder = Controller.Cylinder(0);
        if (cylinder != _cylinder)
        {
            _cylinder = cylinder;
            if (Drive.Disk is not null) { _changed = false; }
        }
    }

    // Runs the processor and the CIA one cycle.
    private void StepProcessor()
    {
        UpdateInputs();
        bool irq = _chipInterrupt;
        if (irq != _irq)
        {
            Processor.Signals = irq
                ? Processor.Signals | ProcessorSignals.InterruptRequest
                : Processor.Signals & ~ProcessorSignals.InterruptRequest;

            _irq = irq;
        }

        Processor.StepCycle();
        _clock.Advance();
        UpdateOutputs();
    }

    /// <summary>
    ///  Sets the levels the CIA reads from the bus and the mechanism.
    /// </summary>
    internal void UpdateInputs()
    {
        // The CIA samples its pins half a cycle before the drive's access, so it reads the lines as they were then.
        SerialLines low = _bus.SampledBy(Port);
        bool atn = (low & SerialLines.Atn) != 0;
        int data = (low & SerialLines.Data) != 0 ? 0x01 : 0;
        int clock = (low & SerialLines.Clock) != 0 ? 0x04 : 0;
        bool isProtected = Drive.Disk is { IsWriteProtected: true };
        byte portB = (byte)(0x3A | data | clock | (isProtected ? 0 : 0x40) | (atn ? 0x80 : 0));
        if (Cia.PortBInput != portB) { Cia.PortBInput = portB; }

        bool ready = Drive.Disk is not null && Controller.MotorOn;
        byte portA = (byte)(0x65 | (ready ? 0 : 0x02) | (((Address - 8) & 3) << 3) | (_changed ? 0 : 0x80));
        if (Cia.PortAInput != portA) { Cia.PortAInput = portA; }

        // FLAG is ATN's level, which falls as ATN is held.
        if (Cia.Flag == atn) { Cia.Flag = !atn; }
        LookAtChip();

        // With PB5 low the fast bus's drivers bring DATA to SP and SRQ to CNT; SP is read only as CNT rises, so it is
        // set first.
        bool input = (_portB & 0x20) == 0;
        Cia.SerialDataInput = !input || (low & SerialLines.Data) == 0;
        bool clockHigh = !input || (low & SerialLines.Srq) == 0;
        if (Cia.Cnt != clockHigh) { Cia.Cnt = clockHigh; }
    }

    /// <summary>
    ///  Drives the bus and the mechanism from the CIA.
    /// </summary>
    internal void UpdateOutputs()
    {
        LookAtChip();
        if (_carriedKnown && _version == _carried) { return; }
        _carried = _version;
        _carriedKnown = true;

        bool output = (_portB & 0x20) != 0;
        SerialLines low = (_portB & 0x02) != 0 || (output && !_fastData) ? SerialLines.Data : SerialLines.None;
        if ((_portB & 0x08) != 0) { low |= SerialLines.Clock; }
        if (output && !_fastClock) { low |= SerialLines.Srq; }
        Port.Drive(low, atnAcknowledge: (_portB & 0x10) != 0);

        int side = (_portA & 0x01) != 0 ? 0 : 1;
        bool motor = (_portA & 0x04) == 0;
        if (side != Controller.Side || motor != Controller.MotorOn || Controller.SelectedDrive != 0)
        {
            Controller.Control(drive: 0, side, motor, doubleDensity: true);
        }
    }

    // Takes the CIA's interrupt and outputs again if the clock has reached an event of its, or something has read or
    // changed it, since the last look. A pin that the DOS has not made an output is pulled high.
    private void LookAtChip()
    {
        if (!_clock.Due)
        {
            return;
        }

        _clock.Rest();
        _chipInterrupt = Cia.InterruptRequested;
        _version = Cia.OutputVersion;
        _portA = Cia.PortAOutput;
        _portB = Cia.PortBOutput;
        _fastData = Cia.SerialDataOutput;
        _fastClock = Cia.CntOutput;
        _clock.Wake(Cia.NextEventCycle);
    }
}
