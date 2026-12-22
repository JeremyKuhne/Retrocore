// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Cpu.M6502;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Atari;

/// <summary>
///  The Atari 1050 disk drive at the hardware level: its 6507 running the drive's 4 KB ROM, a 6532 RIOT, 128 bytes of
///  6810 RAM, a WD2793 and the mechanism. It reads and writes single density (FM, 18 sectors a track) and enhanced
///  density (MFM, 26 sectors of 128 bytes).
/// </summary>
/// <remarks>
///  <para>
///   The wiring follows the schematics of the 1050 Disk Drive Field Service Manual (pages 5-3 and 5-4). The 6507 and the
///   WD2793 run at 1 MHz, and the 6507 has no interrupts. The RIOT's port A reads the drive code switches (PA0 and PA1:
///   both set for <c>D1:</c>, PA0 for <c>D2:</c>, neither for <c>D3:</c>, PA1 for <c>D4:</c>), the RIOT's own interrupt
///   output (PA6) and the WD2793's DRQ (PA7), and drives, low, the spindle motor (PA3), with write precompensation (PA4)
///   and, low, double density (PA5). Its port B reads the computer's serial data, inverted (PB6), the command line (PB7)
///   and, low, the computer's power (PB1), drives, low, the stepper's four phases (PB5 to PB2, phases 1 to 4) and sends
///   the drive's serial data (PB0), which the firmware shifts out bit by bit.
///  </para>
///  <para>
///   As in the 810, the RIOT's interrupt output is the controller's index pulse, as nothing sees the disk's index hole,
///   and the firmware turns the stepper's phases itself: one at a time, two a track. The controller's READY is the
///   diskette enable switch, which closes with the drive's door on a disk; the firmware waits for it, then reads track 0
///   to tell the disk's density. The disk turns at 288 rpm while PA3 is low.
///  </para>
///  <para>
///   The controller's track 0 line is a light sensor, low (asserted) while the head is off track 0: the firmware steps
///   out as long as the status shows it. The manual's schematic names the line N TRACK 00, and its waveforms (page 4-11)
///   show it low on track 0, but a drive wired so could never find the track with this firmware.
///  </para>
///  <para>
///   The drive is powered on when it's built, and has run its self-test and found track 0 by the time the computer
///   starts, as when it's switched on first.
///  </para>
/// </remarks>
public sealed class Atari1050 : AtariDiskDrive, IAtariDriveProcessor
{
    /// <summary>
    ///  The 6507's clock.
    /// </summary>
    public const int ClockHertz = 1_000_000;

    /// <summary>
    ///  The size of the firmware.
    /// </summary>
    public const int RomSize = 0x1000;

    private const int RotationsPerMinute = 288;

    // The head moves half a track a phase; the stop is at track 0, and the last track is some way past the 39th.
    private const int LastHalfTrack = 41 * 2;

    // Long enough for the firmware's start-up, 1.03 seconds: its self-test, the motor's half second, and the head ten tracks
    // in and out.
    private const int WarmUpCycles = 2 * ClockHertz;

    // How long the diskette enable switch is open, at least, between one disk and the next, so the firmware sees it.
    private const int DoorOpenCycles = ClockHertz / 2;

    // The inputs' bits.
    private const int DataInput = 1;
    private const int CommandInput = 2;

    private readonly byte[] _rom;
    private readonly byte[] _ram = new byte[128];
    private readonly char _revision;
    private readonly AtariBus? _bus;
    private readonly Atari1050Bus _memory;
    private readonly Processor<Atari1050Bus> _processor;
    private readonly Riot6532 _riot = new();
    private readonly WesternDigitalFloppyDiskController _fdc;
    private readonly AtariDriveIdleLoop _idle;
    private Atari1050Disk? _disk;
    private int _doorOpen;
    private int _emptyFor;
    private bool _motor;
    private bool _doubleDensity;
    private int _phases;
    private int _halfTrack;
    private bool _busy;
    private ulong _boundaries;
    private Action? _stepped;
    private Action? _instructionStarting;

    // The levels on the drive's inputs, taken once a cycle.
    private int _inputs = DataInput;

    /// <summary>
    ///  Builds a drive, powered on, on a machine's serial bus.
    /// </summary>
    /// <param name="bus">The machine's bus, for the serial lines; null for a drive on its own.</param>
    /// <param name="number">The drive number its switches set, 1-4: <c>D1:</c> to <c>D4:</c>.</param>
    /// <param name="rom">The 4 KB firmware.</param>
    /// <exception cref="ArgumentException">The firmware isn't 4 KB.</exception>
    internal Atari1050(AtariBus? bus, int number, ReadOnlySpan<byte> rom) : base(number, "Atari 1050: 6507, 6532 and WD2793")
    {
        if (rom.Length != RomSize) { throw new ArgumentException("The 1050's firmware is 4 KB.", nameof(rom)); }
        _bus = bus;
        _rom = rom.ToArray();
        _revision = Atari1050Firmware.Revision(rom);
        _fdc = new(ClockHertz, wd179x: true, rotationsPerMinute: RotationsPerMinute, sensorsWired: false, statusWired: true);
        _memory = new(this);
        _idle = new(_riot, _fdc, _ram);
        _processor = new(_memory, ProcessorVariant.Mos6502);
        PowerOn();
        for (int cycle = 0; cycle < WarmUpCycles; cycle++) { StepCycle(); }
    }

    /// <summary>
    ///  Gets the firmware's revision: <c>'H'</c>, <c>'J'</c>, <c>'K'</c>, <c>'L'</c> or <c>'?'</c>.
    /// </summary>
    public char Revision => _revision;

    /// <summary>
    ///  Gets the 6507's memory map.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Asking for it brings a sleeping drive up to date, so ask again after running the drive.
    ///  </para>
    /// </remarks>
    public Atari1050Bus Bus => Woken(_memory);

    /// <summary>
    ///  Gets the 6507.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Asking for it brings a sleeping drive up to date, so ask again after running the drive.
    ///  </para>
    /// </remarks>
    public Processor<Atari1050Bus> Processor => Woken(_processor);

    /// <summary>
    ///  Gets the 6532.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Asking for it brings a sleeping drive up to date, so ask again after running the drive.
    ///  </para>
    /// </remarks>
    public Riot6532 Riot => Woken(_riot);

    /// <summary>
    ///  Gets the WD2793.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Asking for it brings a sleeping drive up to date, so ask again after running the drive.
    ///  </para>
    /// </remarks>
    public WesternDigitalFloppyDiskController Fdc => Woken(_fdc);

    /// <summary>
    ///  Gets the 6810's 128 bytes.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Asking for it brings a sleeping drive up to date, so ask again after running the drive.
    ///  </para>
    /// </remarks>
    public Span<byte> Ram => Woken(_ram);

    /// <summary>
    ///  Gets the track the head is on, or the one before it when it's halfway to the next.
    /// </summary>
    public int Track => _halfTrack / 2;

    /// <summary>
    ///  Gets whether the spindle motor turns.
    /// </summary>
    public bool Motor => _motor;

    /// <summary>
    ///  Gets the level the drive puts on the serial bus's data-in line: high is idle.
    /// </summary>
    public bool SerialOutput { get; private set; } = true;

    /// <summary>
    ///  Gets or sets the level of the computer's serial data-out line, for a drive with no machine.
    /// </summary>
    public bool SerialInput { get; set; } = true;

    /// <summary>
    ///  Gets or sets whether the command line is asserted, for a drive with no machine.
    /// </summary>
    public bool CommandLine { get; set; }

    /// <inheritdoc/>
    public override DeviceActivity Activity => _fdc.Activity(0);

    /// <inheritdoc/>
    public override DiskHead Head => new(_motor, _fdc.IsBusy, Track, 0, _fdc.IsBusy ? _fdc.Sector : null);

    /// <summary>
    ///  Gets the firmware.
    /// </summary>
    internal ReadOnlySpan<byte> Rom => _rom;

    /// <summary>
    ///  Gets the 6810's RAM as the 6507 reaches it.
    /// </summary>
    internal Span<byte> BusRam => _ram;

    /// <summary>
    ///  Gets the 6532 as the 6507 reaches it.
    /// </summary>
    internal Riot6532 BusRiot => _riot;

    /// <summary>
    ///  Gets the disk controller as the 6507 reaches it.
    /// </summary>
    internal WesternDigitalFloppyDiskController BusFdc => _fdc;

    /// <summary>
    ///  Gets or sets what's called before each instruction the 6507 starts, for tracing.
    /// </summary>
    internal Action? InstructionStarting
    {
        get => _instructionStarting;
        set
        {
            Wake();
            _instructionStarting = value;
        }
    }

    /// <inheritdoc/>
    ReadOnlySpan<byte> IAtariDriveProcessor.Firmware => _rom;

    /// <inheritdoc/>
    ProcessorRegisters IAtariDriveProcessor.Registers
    {
        get => CaughtUp.Registers;
        set
        {
            Wake();
            _processor.Registers = value;
        }
    }

    /// <inheritdoc/>
    ulong IAtariDriveProcessor.CycleCount => CaughtUp.CycleCount;

    /// <inheritdoc/>
    ulong IAtariDriveProcessor.Boundaries
    {
        get
        {
            CatchUp();
            return _boundaries;
        }
    }

    /// <inheritdoc/>
    ProcessorCycle IAtariDriveProcessor.LastCycle => CaughtUp.LastCycle;

    /// <inheritdoc/>
    bool IAtariDriveProcessor.FetchedOpcode => CaughtUp.FetchedOpcode;

    /// <inheritdoc/>
    bool IAtariDriveProcessor.IsInstructionBoundary => CaughtUp.IsInstructionBoundary;

    /// <inheritdoc/>
    bool IAtariDriveProcessor.IsResetting => CaughtUp.IsResetting;

    /// <inheritdoc/>
    Action? IAtariDriveProcessor.Stepped
    {
        get => _stepped;
        set
        {
            Wake();
            _stepped = value;
        }
    }

    /// <inheritdoc/>
    byte IAtariDriveProcessor.Peek(ushort address)
    {
        CatchUp();
        return _memory.Peek(address);
    }

    /// <inheritdoc/>
    bool IAtariDriveProcessor.Poke(ushort address, byte value)
    {
        if (Atari1050Bus.KindAt(address) != "ram") { return false; }
        Wake();
        _memory.Write(address, value);
        return true;
    }

    /// <inheritdoc/>
    string IAtariDriveProcessor.KindAt(ushort address) => Atari1050Bus.KindAt(address);

    /// <summary>
    ///  Switches the drive off and on: the 6507, the RIOT and the WD2793 reset and the RAM clears; the head stays where it
    ///  is.
    /// </summary>
    public void PowerOn()
    {
        Wake();

        // RAM powers on in no fixed state; MAME's is clear.
        _riot.Ram.Clear();
        _ram.AsSpan().Clear();
        _riot.PortAInput = 0xFF;
        _riot.Reset();
        _fdc.Reset();
        _phases = 0;
        _motor = false;
        _doubleDensity = false;
        _fdc.Control(drive: 0, side: 0, motor: false, doubleDensity: false);
        _inputs = Inputs();
        SerialOutput = true;
        UpdateInputs();
        _processor.Reset();
    }

    /// <summary>
    ///  Runs the drive one 6507 cycle, 1 µs.
    /// </summary>
    public void StepCycle()
    {
        int inputs = Inputs();
        if (_idle.Sleeps(inputs)) { return; }
        CatchUp();
        if (inputs != _inputs) { _idle.Forget(); }
        _inputs = inputs;
        RunCycle();

        // Only an idle drive can sleep: the motor off, no command from the computer and nothing following each instruction.
        if (_motor || (inputs & CommandInput) != 0 || _instructionStarting is not null || !IsDoorStill)
        {
            _idle.Forget();
        }
        else if (_processor.IsInstructionBoundary)
        {
            _idle.Watch(_processor.Registers, _processor.CycleCount, _boundaries, inputs);
        }
    }

    // Runs a cycle with the inputs taken.
    private void RunCycle()
    {
        if (_disk is null)
        {
            if (_emptyFor < DoorOpenCycles) { _emptyFor++; }
        }
        else if (!_busy && !Formatting && (_inputs & CommandInput) != 0)
        {
            // A real disk's notch doesn't change in the drive. The sensor sees the host's change as the computer starts
            // the next command, and not between a format's tracks: the status the firmware tests there is the last
            // Write Track's, and it would wait for good for a controller that refused the next one.
            _disk.FollowProtection();
        }

        if (_doorOpen != 0 && --_doorOpen == 0) { _fdc.Insert(0, _disk?.Floppy); }
        UpdateInputs();
        if (_instructionStarting is { } trace && _processor.IsInstructionBoundary) { trace(); }
        _processor.StepCycle();
        if (_processor.IsInstructionBoundary) { _boundaries++; }
        _riot.Tick();
        _fdc.IndexPulse = _riot.InterruptRequested;
        _fdc.Tick();
        UpdateOutputs();
        if (_fdc.IsBusy != _busy)
        {
            _busy = _fdc.IsBusy;
            _disk?.Sync();
        }

        _stepped?.Invoke();
    }

    /// <summary>
    ///  Gets whether the drive only counts its cycles, its firmware having nothing to do.
    /// </summary>
    internal bool IsAsleep => _idle.IsAsleep;

    /// <summary>
    ///  Notes that the firmware wrote to a chip, which its idle loop doesn't do.
    /// </summary>
    internal void ChipWritten() => _idle.Forget();

    // The levels on the inputs now: the serial bus's two lines.
    private int Inputs() =>
        ((_bus?.Pokey.SerialOutputLevel ?? SerialInput) ? DataInput : 0)
            | ((_bus?.Sio.CommandLine ?? CommandLine) ? CommandInput : 0);

    // Whether the switch's timers are at rest.
    private bool IsDoorStill => _doorOpen == 0 && (_disk is not null || _emptyFor == DoorOpenCycles);

    // Runs a sleeping drive up to the cycle it has reached, with the inputs it went to sleep with.
    private void CatchUp()
    {
        if (!_idle.IsAsleep) { return; }
        (ulong cycles, ulong instructions, uint part) = _idle.Wake();
        _processor.SkipCycles(cycles);
        _boundaries += instructions;
        for (; part != 0; part--) { RunCycle(); }
    }

    // Catches up, and starts looking for the idle loop afresh, for whatever may change the drive's state.
    private void Wake()
    {
        CatchUp();
        _idle.Forget();
    }

    // The 6507, caught up, for a look that changes nothing.
    private Processor<Atari1050Bus> CaughtUp
    {
        get
        {
            CatchUp();
            return _processor;
        }
    }

    // A part of the drive, for whoever asked for it to look at or change.
    private T Woken<T>(T part)
    {
        Wake();
        return part;
    }

    /// <summary>
    ///  Sets the levels the RIOT reads: the controller, the switches and the serial bus.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The levels from outside are those the last cycle took, so the debugger sees what the firmware saw.
    ///  </para>
    /// </remarks>
    internal void UpdateInputs()
    {
        int code = Number switch
        {
            1 => 0x03,
            2 => 0x01,
            3 => 0x00,
            _ => 0x02
        };

        // PA2 isn't connected; PA3 to PA5 are outputs.
        int a = 0x3C | code;
        if (_fdc.DataRequest) { a |= 0x80; }
        if (!_riot.InterruptRequested) { a |= 0x40; }
        _riot.SetPortA((byte)a);

        bool data = (_inputs & DataInput) != 0;
        bool command = (_inputs & CommandInput) != 0;

        // PB1 is low while the computer is on: the firmware takes no command while it reads high.
        _riot.PortBInput = (byte)(0x3D | (data ? 0 : 0x40) | (command ? 0x80 : 0));
    }

    /// <summary>
    ///  Follows the RIOT's outputs: the serial data, the spindle motor, the density and the stepper.
    /// </summary>
    internal void UpdateOutputs()
    {
        byte b = _riot.PortBOutput;
        SerialOutput = (b & 0x01) != 0;
        byte a = _riot.PortAOutput;
        bool motor = (a & 0x08) == 0;
        bool doubleDensity = (a & 0x20) == 0;
        if (motor != _motor || doubleDensity != _doubleDensity)
        {
            _motor = motor;
            _doubleDensity = doubleDensity;
            _fdc.Control(drive: 0, side: 0, motor, doubleDensity);
        }

        int phases = ~(b >> 2) & 0x0F;
        if (phases != _phases)
        {
            _phases = phases;
            Step(phases);
        }
    }

    /// <inheritdoc/>
    private protected override void Changed()
    {
        Wake();
        if (_disk is not null) { _emptyFor = 0; }
        _disk = Disk is { } image ? new(image) : null;

        // Changing one disk for another opens the door between them, even when the host takes no time over it; the
        // firmware looks at the new one when it closes.
        _doorOpen = _disk is null ? 0 : DoorOpenCycles - _emptyFor;
        _fdc.Insert(0, _doorOpen == 0 ? _disk?.Floppy : null);
    }

    // Whether more of a format may follow: the controller's last command was a Write Track and the motor still runs, as
    // it does for a few seconds after a format that failed.
    private bool Formatting => _motor && (_fdc.LastCommand & 0xF0) == 0xF0;

    // One phase at a time holds the head: phase 1 (PB5) on track 0, then phase 2 half a track in, phase 3 on track 1,
    // phase 4 half a track on, around again, so phase 1 holds the even tracks and phase 3 the odd ones. The phase after
    // the one that holds the head pulls it half a track in, the one before it half a track out. None, more than one, or
    // the opposite one leaves it.
    private void Step(int phases)
    {
        // PB5 to PB2 are bits 3 to 0.
        int phase = phases switch
        {
            0b1000 => 0,
            0b0100 => 1,
            0b0010 => 2,
            0b0001 => 3,
            _ => -1
        };

        if (phase < 0) { return; }
        int difference = (phase - _halfTrack) & 3;
        if (difference == 1)
        {
            _halfTrack = Math.Min(_halfTrack + 1, LastHalfTrack);
        }
        else if (difference == 3)
        {
            _halfTrack = Math.Max(_halfTrack - 1, 0);
        }

        _fdc.SetCylinder(0, Track);
        _fdc.TrackZeroLine = _halfTrack > 0;
    }
}
