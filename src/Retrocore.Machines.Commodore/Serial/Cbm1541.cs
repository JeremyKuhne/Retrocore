// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6502;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Commodore.Serial;

/// <summary>
///  A Commodore 1541 or 1540 disk drive on the serial bus: a 6502 running DOS 2.6, 2K of RAM, two VIAs, the gate
///  array and one mechanism.
/// </summary>
/// <remarks>
///  <para>
///   The 1540 works as the 1541's board does, with its own second ROM (<see cref="Cbm1541Roms.Model"/>), for the VIC-20's faster
///   serial timing. The processor and VIAs run at 1 MHz, from the 16 MHz clock that also runs the gate array.
///  </para>
///  <para>
///   VIA 1 (<c>$1800</c>) is the bus: PB0 reads DATA, PB1 pulls it, PB2 reads CLK, PB3 pulls it, PB4 is ATNA, PB5
///   and PB6 read the device number's jumpers, and PB7 and CA1 read ATN, whose rise (the line falling) interrupts.
///   The bus's inputs are inverted, so a 1 is a line held low. While ATNA differs from whether ATN is held, set with
///   ATN let go or clear with it held, an XOR gate pulls DATA, so every device answers ATN in hardware; the bus works
///   the gate out from ATN and ATNA as either changes (<see cref="SerialPort.Gate"/>).
///  </para>
///  <para>
///   VIA 2 (<c>$1C00</c>) is the disk: port A is the gate array's byte, PB0 and PB1 the stepper's phases, PB2 the
///   spindle motor, PB3 the activity light, PB4 reads write protect (low when protected), PB5 and PB6 the density,
///   and PB7 reads SYNC. CA1 is BYTE READY, CA2 SOE, CB2 the read/write mode. Both VIAs' interrupts are the IRQ.
///   Until the DOS sets VIA 1's port B's direction, its pins float high into the TTL inverters they drive, which hold
///   CLK and DATA low; that is why the 1541's 901229-05 ROM sets that port first. VIA 2's undriven pins read low, as
///   MAME has them: the DOS reads the port at power-on and writes it back when it sets its direction, so a pin read
///   high would turn the motor on and step the head against its stop.
///  </para>
///  <para>
///   A disk going in or out blocks the write protect sensor's light for a moment with its edge, which is how the DOS
///   knows the disk changed and reads its BAM again; so the sensor reads protected for 0.1 second after each.
///  </para>
///  <para>
///   With the motor off, a repeated firmware loop can be elided up to the next device event. Asking for a mutable
///   processor, chip, bus or RAM view catches the drive up and keeps it stepping, as callers can retain that view.
///  </para>
/// </remarks>
public sealed partial class Cbm1541 : ISerialDrive
{
    private readonly byte[] _rom = new byte[0x4000];
    private readonly byte[] _ram = new byte[0x800];
    private readonly SerialBus _bus;
    private readonly Cbm1541GateArray _gateArray;
    private readonly Cbm1541Bus _memory;
    private readonly Processor<Cbm1541Bus> _processor;
    private readonly Via6522 _via1;
    private readonly Via6522 _via2;
    private bool _irq;
    private bool _overflow;

    // The mount the drive last saw, and the microseconds left of the sensor's light being blocked by a disk's edge.
    private int _mount = -1;
    private int _blocked;

    // Whether SO was pulsed within a microsecond and is let go after the processor's next cycle has seen it.
    private bool _releaseOverflow;

    // The VIAs keep time against the drive's clock, which each microsecond advances, and the drive keeps their
    // interrupt, VIA 1's port B and their output versions from one look to the next, looking again only once the
    // clock says one of them may have changed them.
    private readonly CycleClock _viaClock = new();
    private bool _viaInterrupt;
    private byte _busDrive;
    private uint _via1Version;
    private uint _via2Version;

    // The VIAs' output versions last carried to the bus and to the mechanism and gate array.
    private uint _busOutputs;
    private uint _diskOutputs;
    private bool _diskOutputsKnown;

    /// <summary>
    ///  Builds a drive and connects it to the bus.
    /// </summary>
    /// <param name="roms">The ROMs.</param>
    /// <param name="bus">The bus.</param>
    /// <param name="address">The device number, 8-11, as the jumpers set it.</param>
    public Cbm1541(Cbm1541Roms roms, SerialBus bus, int address = 8)
    {
        ArgumentNullException.ThrowIfNull(roms);
        ArgumentNullException.ThrowIfNull(bus);
        ArgumentOutOfRangeException.ThrowIfLessThan(address, 8);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(address, 11);
        _via1 = new(_viaClock);
        _via2 = new(_viaClock);
        roms.Low.CopyTo(_rom);
        roms.High.CopyTo(_rom.AsSpan(0x2000));
        _bus = bus;
        Address = address;
        Model = roms.Model;
        Port = bus.Attach(AtnGate.Differs);
        Drive = new(
            $"disk{address}",
            $"Drive {address}",
            $"{address}",
            $"Commodore {Model} disk drive, 5¼-inch single-sided, 35 tracks",
            $"The {Model}'s 6502, VIAs and gate array, on the serial bus as device {address}",
            ["g64", "d64"],
            drive: 0);

        _gateArray = new(Drive);
        _memory = new(this);
        _processor = new(_memory, ProcessorVariant.Mos6502);
        Reset();
    }

    /// <summary>
    ///  Gets the device number.
    /// </summary>
    public int Address { get; }

    /// <summary>
    ///  Gets which drive this is: <c>1541</c> or <c>1540</c>.
    /// </summary>
    public string Model { get; }

    /// <summary>
    ///  Gets the drive's connection to the bus.
    /// </summary>
    public SerialPort Port { get; }

    /// <summary>
    ///  Gets the mechanism.
    /// </summary>
    public CommodoreFloppyDrive Drive { get; }

    /// <inheritdoc/>
    IDiskDrive ISerialDrive.Drive => Drive;

    /// <summary>
    ///  Gets the gate array.
    /// </summary>
    public Cbm1541GateArray GateArray => Expose(_gateArray);

    /// <summary>
    ///  Gets the processor's memory map.
    /// </summary>
    public Cbm1541Bus Bus => Expose(_memory);

    /// <summary>
    ///  Gets the 6502.
    /// </summary>
    public Processor<Cbm1541Bus> Processor => Expose(_processor);

    /// <summary>
    ///  Gets VIA 1, at <c>$1800</c>: the serial bus.
    /// </summary>
    public Via6522 Via1 => Expose(_via1);

    /// <summary>
    ///  Gets VIA 2, at <c>$1C00</c>: the disk.
    /// </summary>
    public Via6522 Via2 => Expose(_via2);

    /// <summary>
    ///  Gets whether the activity light is lit.
    /// </summary>
    public bool ActivityLight => (_via2.PortB & 0x08) != 0;

    /// <summary>
    ///  Gets the 2K of RAM.
    /// </summary>
    public Span<byte> Ram => Expose(_ram);

    /// <summary>
    ///  Gets RAM for the processor bus.
    /// </summary>
    internal Span<byte> BusRam => _ram;

    /// <summary>
    ///  Gets the serial VIA for the processor bus.
    /// </summary>
    internal Via6522 BusVia1 => _via1;

    /// <summary>
    ///  Gets the disk VIA for the processor bus.
    /// </summary>
    internal Via6522 BusVia2 => _via2;

    /// <summary>
    ///  Gets the DOS, 16K from <c>$C000</c>.
    /// </summary>
    internal ReadOnlySpan<byte> Rom => _rom;

    /// <summary>
    ///  Resets the processor and the VIAs, as power coming on or the bus's RESET line does; the disk stays.
    /// </summary>
    public void Reset()
    {
        CatchUp();
        ForgetIdle();
        _via1.Reset();
        _via2.Reset();
        _gateArray.Reset();

        // The gate array's BYTE READY is high again, and CA1 follows it, without an edge the VIA counts.
        _via2.CA1 = true;
        _processor.Reset();
        _processor.Signals &= ~(ProcessorSignals.InterruptRequest | ProcessorSignals.SetOverflow);
        _irq = false;
        _overflow = false;
        _releaseOverflow = false;
        _diskOutputsKnown = false;
        UpdateInputs();
        UpdateOutputs();
    }

    /// <summary>
    ///  Runs the processor, the VIAs and the gate array one microsecond.
    /// </summary>
    public void StepCycle()
    {
        if (_idleState != IdleOff && TryIdleCycle()) { return; }

        // A disk put in or taken out while the drive runs passes the write protect sensor.
        if (_mount != Drive.MountGeneration)
        {
            if (_mount >= 0) { _blocked = 100_000; }
            _mount = Drive.MountGeneration;
        }
        else if (_blocked > 0)
        {
            _blocked--;
        }

        RunCycle();
    }

    private void RunCycle()
    {
        UpdateInputs();
        bool irq = _viaInterrupt;
        if (irq != _irq)
        {
            _processor.Signals = irq
                ? _processor.Signals | ProcessorSignals.InterruptRequest
                : _processor.Signals & ~ProcessorSignals.InterruptRequest;

            _irq = irq;
        }

        _processor.StepCycle();
        if (_releaseOverflow)
        {
            _releaseOverflow = false;
            SetOverflow(asserted: false);
        }

        _viaClock.Advance();
        UpdateOutputs();

        _gateArray.Advance(ticks: 16);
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
            ForgetIdle();
            _lines = low;
        }

        bool atn = (low & SerialLines.Atn) != 0;
        int data = (low & SerialLines.Data) != 0 ? 0x01 : 0;
        int clock = (low & SerialLines.Clock) != 0 ? 0x04 : 0;
        // Port B's setter counts PB6's edges, which an unchanged level has none of, and catches the VIA up first.
        byte portB = (byte)(data | clock | (((Address - 8) & 3) << 5) | (atn ? 0x80 : 0) | 0x1A);
        if (_via1.PortBInput != portB) { _via1.PortBInput = portB; }
        if (_via1.CA1 != atn) { _via1.CA1 = atn; }
        LookAtVias();
    }

    /// <summary>
    ///  Drives the bus from VIA 1, and the mechanism and gate array from VIA 2.
    /// </summary>
    internal void UpdateOutputs()
    {
        // The bus works the XOR gate out from ATN as it changes, so the bus's outputs only need carrying again if VIA
        // 1's changed since they were last carried.
        LookAtVias();
        if (_via1Version != _busOutputs)
        {
            UpdateBusOutputs();
        }

        // The mechanism and the gate array's controls follow VIA 2's outputs alone: port B's pins that they read are
        // either driven or read the inputs' constant ones. Unchanged, they need nothing, and nor does the gate array's
        // side of VIA 2's inputs, which the update after the gate array's advance sets before anything reads them.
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
        _gateArray.Zone = (disk >> 5) & 3;
        _gateArray.WriteData = _via2.PortAOutput;
        _gateArray.ByteReadyEnabled = _via2.CA2Output;
        _gateArray.ReadSelect = _via2.CB2Output;
        UpdateDiskInputs();
    }

    // Takes the VIAs' interrupt and outputs again if the clock has reached an event of theirs, or something has read or
    // changed them, since the last look; both are looked at, so each catches up to its next event.
    private void LookAtVias()
    {
        if (!_viaClock.Due)
        {
            return;
        }

        _viaClock.Rest();
        _viaInterrupt = _via1.InterruptRequested | _via2.InterruptRequested;
        _via1Version = _via1.OutputVersion;
        _via2Version = _via2.OutputVersion;
        _busDrive = _via1.PortBOutput;
        _viaClock.Wake(_via1.NextEventCycle);
        _viaClock.Wake(_via2.NextEventCycle);
    }

    // DATA is pulled by PB1 and CLK by PB3; PB4 is ATNA, which the bus's XOR gate compares with ATN held. The VIAs
    // have been looked at.
    private void UpdateBusOutputs()
    {
        _busOutputs = _via1Version;
        byte bus = _busDrive;
        SerialLines low = (bus & 0x02) != 0 ? SerialLines.Data : SerialLines.None;
        if ((bus & 0x08) != 0) { low |= SerialLines.Clock; }
        Port.Drive(low, atnAcknowledge: (bus & 0x10) != 0);
    }

    // VIA 2 reads the gate array: its byte, SYNC and write protect.
    private void UpdateDiskInputs()
    {
        // Setting a level the pins already have does nothing, so only a change is set.
        bool writeProtect = _blocked > 0 || (_replaying ? _writeProtected : _gateArray.WriteProtect);
        if (writeProtect != _writeProtected)
        {
            ForgetIdle();
            _writeProtected = writeProtect;
        }

        // Its other pins go to the motors' and light's inputs, which let them rise: an undriven one reads high, as VICE's
        // via10-2 to via14-2 programs measured on a 1541.
        byte portB = (byte)(0x6F | (writeProtect ? 0 : 0x10) | (_gateArray.Sync ? 0x80 : 0));
        if (_via2.PortBInput != portB) { _via2.PortBInput = portB; }
        _via2.PortAInput = _gateArray.ReadData;
    }

    // BYTE READY goes to CA1, which latches the byte as it was when BYTE READY fell within the microsecond, and to the
    // processor's SO.
    private void ChangeByteReady()
    {
        int changes = _gateArray.ByteReadyChanges;
        if (changes == 0) { return; }
        bool high = _gateArray.ByteReady;
        _via2.PortAInput = _gateArray.ByteData;
        if (changes % 2 == 0)
        {
            // A pulse begun and ended within the microsecond: CA1 sees both edges, and SO stays down for the
            // processor's next cycle, so its falling edge is not lost.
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
