// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media.Floppy;

namespace Retrocore.Machines.Chips;

/// <summary>
///  A Western Digital floppy disk controller, the FD1771, one of the FD179x and WD179x family or a WD177x, with up to
///  four drives:
///  four registers (command and status, track, sector, data), and the drive, side, density and motor selects that the
///  board around it decodes.
/// </summary>
/// <remarks>
///  <para>
///   The TRS-80 Model I's Expansion Interface has an FD1771, which a doubler's WD1791 joins for double density; the
///   Model III, 4 and II, the Color Computer's disk controller cartridge and the Kaypro II have an FD179x or WD179x.
///  </para>
///  <para>
///   5¼-inch disks turn at 300 rpm. A sector passes the head at its place among the track's sectors after the
///   index hole, so a read waits for its sector, and data moves one byte per byte time (64 µs in single
///   density, 32 in double) through DRQ: a byte the program has not taken when the next arrives is lost data.
///   Steps take the chip's step rate. A board either runs the motors while its control register says
///   so (<see cref="Control"/>) or starts them for 3 seconds at each select (<see cref="SelectTimed"/>).
///  </para>
///  <para>
///   A WD1772 runs the motors itself (WD1770/1772 data sheet). A command that finds them stopped starts them and,
///   unless its h bit says not to, waits six index pulses before it goes on; ten pulses after the last command they
///   stop. No pulse comes from an empty drive or with none selected, so until one does the command waits and the
///   motors run. The chip has no READY line: commands wait for the disk to turn.
///  </para>
///  <para>
///   While no command runs, a T-state only counts the motor down, turns the disk and counts the index pulses, so
///   <see cref="Tick"/> only counts it; anything that reads what those change, or changes what they read, first
///   runs the T-states counted, at once.
///  </para>
/// </remarks>
public sealed partial class WesternDigitalFloppyDiskController : IFloppyController
{
    /// <summary>
    ///  The drives.
    /// </summary>
    public const int DriveCount = 4;

    // Status bits.
    private const byte Busy = 0x01;
    private const byte IndexOrRequest = 0x02;
    private const byte TrackZeroOrLost = 0x04;
    private const byte CrcError = 0x08;
    private const byte SeekError = 0x10;
    private const byte HeadLoaded = 0x20;
    private const byte WriteProtect = 0x40;
    private const byte NotReady = 0x80;

    private readonly FloppyDisk?[] _disks = new FloppyDisk?[DriveCount];
    private readonly int[] _cylinders = new int[DriveCount];
    private readonly int _clockHertz;
    private readonly bool _wd179x;
    private readonly bool _eightInch;
    private readonly int _cyclesPerMillisecond;
    private readonly int _rotationCycles;
    private readonly int _indexPulseCycles;
    private readonly bool _sensorsWired;
    private readonly bool _fd1771At1Megahertz;
    private readonly bool _wd1770;
    private readonly bool _wd1772;
    private readonly bool _readyTied;
    private readonly bool _statusWired;
    private readonly bool _sideSelectOutput;
    private bool _externalIndex;
    private bool _motorHeld;
    private int _selected = -1;

    // A bit for each drive whose door has opened since it was last selected (see DiskChanged).
    private int _doorsOpened;
    private int _motorCycles;
    private long _rotation;

    // A WD1772's own: the index pulses until it stops the motors, counted here only while none come; whether the
    // spin-up sequence has completed since it started them; and whether an immediate interrupt holds INTRQ.
    private int _motorPulses;
    private bool _spunUp;
    private bool _interruptLatched;

    // T-states ticked while no command ran, not yet run.
    private long _idleTicks;

    private byte _status;
    private byte _command;
    private bool _typeOne = true;
    private bool _doubleDensity;
    private bool _request;

    // The command in progress.
    private Phase _phase;
    private int _wait;
    private int _indexPulses;
    private bool _wasIndex;
    private FloppySector? _sector;

    // The disk the sector was found on, which a write goes to only while that disk is still under the head.
    private FloppyDisk? _sectorDisk;
    private byte[] _buffer = [];
    private int _position;
    private int _steps;
    private List<byte>? _trackBytes;

    /// <summary>
    ///  Creates the controller.
    /// </summary>
    /// <param name="clockHertz">The rate <see cref="Tick"/> is called at.</param>
    /// <param name="wd179x">
    ///  Whether the controller is an FD179x or WD179x in both densities rather than an FD1771, which behaves as a
    ///  doubler's WD1791 while double density is selected.
    /// </param>
    /// <param name="eightInch">
    ///  Whether the drives are 8-inch, as the TRS-80 Model II's are: 360 rpm, twice the data rate, and the controller
    ///  clocked at 2 MHz, which halves its step rates.
    /// </param>
    /// <param name="rotationsPerMinute">The disks' speed, or 0 for the drives' usual 300 (360 for 8-inch).</param>
    /// <param name="sensorsWired">
    ///  Whether the chip's drive lines are wired as the data sheet has them. The Atari 810 wires none: its index pulse
    ///  comes from <see cref="IndexPulse"/>, its stepper is driven from outside (<see cref="SetCylinder"/>), READY is
    ///  always true, and there is no track 0 sensor.
    /// </param>
    /// <param name="wd1770">
    ///  Whether the controller is a WD1770, which takes a command only after its internal sync cycles: the data sheet
    ///  has a program wait 24 µs in MFM (48 µs in FM) after writing a command before it reads the busy bit (WD177X-00,
    ///  programmed I/O delays). The busy bit is set at once, and the command starts after that delay. Its settling
    ///  delay (the E flag, and before a verify) is 30 ms. Its status bits 7 and 5 (motor on, spin-up done) and its
    ///  spin-up sequence are not modelled.
    /// </param>
    /// <param name="fd1771At1Megahertz">
    ///  Whether an FD1771's step rates and head-load delay are its data sheet's 1 MHz figures (12-40 ms and 20 ms), as
    ///  the Atari 810's are, rather than the 2 MHz step rates (6-20 ms) and the 15 ms delay the controller otherwise
    ///  uses.
    /// </param>
    /// <param name="readyTied">
    ///  Whether the board ties READY true with the other drive lines wired, as the Color Computer's does. The
    ///  controller then takes a command with no drive selected, no disk in it or its motor stopped, and searches: with
    ///  no index pulse to count it goes on until the disk turns or a force interrupt ends it.
    /// </param>
    /// <param name="statusWired">
    ///  With <paramref name="sensorsWired"/> false, whether the board still wires the chip's READY and track 0 lines, as
    ///  the Atari 1050 does: READY is its diskette enable switch, true while a disk is in the drive whether or not the
    ///  motor runs, and the track 0 line is <see cref="TrackZeroLine"/>. The index pulse and the stepper stay outside.
    /// </param>
    /// <param name="wd1772">
    ///  Whether the controller is a WD1772, as the Atari ST's is: a WD179x with a WD1770's sync cycles and settling
    ///  delay, that runs the motors itself and has the faster step rates.
    /// </param>
    /// <param name="sideSelectOutput">
    ///  Whether the controller is a WD2795 or WD2797, which selects the side itself: bit 1 of a Type II or III command
    ///  sets its side select output, which a sector command compares with the ID field's side, and a sector command's
    ///  bit 3, the L flag, picks the table that gives an ID field's sector length: the usual 128, 256, 512 and 1024
    ///  bytes for the length codes 0 to 3 while it is set, and 256, 512, 1024 and 128 while it is clear (WD279X-02 data
    ///  sheet, commands for models WD2795 and WD2797). A master reset clears the output; a Type I command leaves it.
    /// </param>
    public WesternDigitalFloppyDiskController(
        int clockHertz,
        bool wd179x = false,
        bool eightInch = false,
        int rotationsPerMinute = 0,
        bool sensorsWired = true,
        bool fd1771At1Megahertz = false,
        bool wd1770 = false,
        bool readyTied = false,
        bool statusWired = false,
        bool wd1772 = false,
        bool sideSelectOutput = false)
    {
        _clockHertz = clockHertz;
        _wd179x = wd179x || wd1772;
        _eightInch = eightInch;
        _sensorsWired = sensorsWired;
        _fd1771At1Megahertz = fd1771At1Megahertz;
        _wd1770 = wd1770 || wd1772;
        _wd1772 = wd1772;
        _readyTied = readyTied || wd1772;
        _statusWired = statusWired;
        _sideSelectOutput = sideSelectOutput;
        _cyclesPerMillisecond = clockHertz / 1000;
        int usual = eightInch ? clockHertz / 6 : 200 * _cyclesPerMillisecond;
        _rotationCycles = rotationsPerMinute == 0 ? usual : (int)((long)clockHertz * 60 / rotationsPerMinute);
        _indexPulseCycles = 4 * _cyclesPerMillisecond;
    }

    /// <summary>
    ///  Gets whether to model the Atari ST's media-change indication in Type I status.
    /// </summary>
    /// <remarks>
    ///  TOS checks write protect for a change; no Atari document establishes the level with no disk. Model a
    ///  selected empty drive as protected, and hold the indication on an immediate host swap until deselection
    ///  (see <see cref="DiskChanged"/>), standing in for the time a physical swap takes.
    /// </remarks>
    public bool SensesRemoval { get; init; }

    /// <summary>
    ///  Gets the last cylinder the drives' heads step to, where they stop.
    /// </summary>
    public int LastCylinder { get; init; } = 79;

    /// <summary>
    ///  Gets or sets where a search finds a track's ID fields, for drives whose disks have one format: the byte of the
    ///  first ID field after the index hole and the bytes from one ID field to the next. Without it the sectors are
    ///  spread evenly over the revolution after the index pulse. Read track lays the sectors out its own way either
    ///  way.
    /// </summary>
    public (int FirstId, int Pitch)? SectorLayout { get; init; }

    /// <summary>
    ///  Gets the step rates in milliseconds, by a Type I command's two rate bits, where they aren't the ones the chip's
    ///  kind has here. A WD1772 given rates of 6, 12, 20 and 30 steps as a WD1770 does (WD177X-00 data sheet).
    /// </summary>
    public IReadOnlyList<int>? StepRates { get; init; }

    /// <summary>
    ///  Gets the track register.
    /// </summary>
    public byte Track { get; private set; }

    /// <summary>
    ///  Gets the sector register.
    /// </summary>
    public byte Sector { get; private set; }

    /// <summary>
    ///  Gets the data register.
    /// </summary>
    public byte Data { get; private set; }

    /// <summary>
    ///  Gets whether the controller requests an interrupt (INTRQ).
    /// </summary>
    public bool InterruptRequest { get; private set; }

    /// <summary>
    ///  Gets the last command written.
    /// </summary>
    public byte LastCommand => _command;

    /// <summary>
    ///  Gets the selected drive, 0-3, or -1 when none is.
    /// </summary>
    public int SelectedDrive => _selected;

    /// <summary>
    ///  Gets the side the selected drive's head reads, 0 or 1.
    /// </summary>
    public int Side { get; private set; }

    /// <summary>
    ///  Gets whether the controller reads and writes double density (MFM).
    /// </summary>
    public bool DoubleDensity => _doubleDensity;

    /// <summary>
    ///  Selects single or double density without changing the drive, as a TRS-80 Model I doubler does.
    /// </summary>
    /// <param name="doubleDensity">Whether the controller reads and writes MFM.</param>
    public void SetDensity(bool doubleDensity) => _doubleDensity = doubleDensity;

    /// <summary>
    ///  Gets or sets whether a WD1772 has twice its usual clock, as the Atari Mega STE gives it for high-density disks:
    ///  its data rate and its step rates double, and it finds the sectors of only those tracks that were written so.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A track is taken as written at the higher rate if its sectors have a quarter more data than a double-density
    ///   track has room for. One whose image gives the sectors' places is always taken as double-density.
    ///  </para>
    /// </remarks>
    public bool IsHighDensity { get; set; }

    /// <summary>
    ///  Gets whether a command is running.
    /// </summary>
    public bool IsBusy => (_status & Busy) != 0;

    /// <summary>
    ///  Puts a disk in a drive, or empties it.
    /// </summary>
    /// <param name="drive">The drive, 0-3.</param>
    /// <param name="disk">The disk, or null.</param>
    public void Insert(int drive, FloppyDisk? disk)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(drive);
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual(drive, DriveCount);
        Settle();

        // Taking a disk out or putting one in opens the door; ejecting from an empty drive opens nothing.
        if (_disks[drive] is not null || disk is not null) { _doorsOpened |= 1 << drive; }
        int pulses = MotorPulsesLeft;
        _disks[drive] = disk;
        if (drive == _selected) { TimeMotor(pulses); }
    }

    /// <summary>
    ///  Gets whether the selected drive's door has opened since it was last selected, the disk change signal of the
    ///  8-inch drives the Model II reads (port <c>$E0</c> bit 2).
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Each drive latches it as its disk is taken out or put in, and shows it only while selected; the drive clears
    ///   it as it is deselected with a disk in, so the select after reports a door left shut. The Model II Technical
    ///   Reference Manual (Table 7) says the bit "indicates that the selected drive has had its door opened since it
    ///   was last selected", and Shugart's SA800/801 and SA850/851 OEM manuals (sections 7.10 and 7.8) reset the
    ///   line "on the true to false transition of Drive Select if the drive has gone Ready". Writing the select
    ///   again for the same drive is no deselect. A disk put into an empty drive, or swapped while its drive is
    ///   selected, latches it, as the manual's door opened has it; Shugart's drives latch only a drive going from
    ///   Ready to Not Ready while deselected, so would latch neither.
    ///  </para>
    /// </remarks>
    public bool DiskChanged => _selected >= 0 && (_doorsOpened & (1 << _selected)) != 0;

    /// <summary>
    ///  Gets whether the drives' motors are turning; they run together.
    /// </summary>
    public bool MotorOn => _motorHeld ? _motorCycles > 0 : _motorCycles > _idleTicks;

    /// <summary>
    ///  Gets what a drive is doing: only the selected drive does anything.
    /// </summary>
    /// <param name="drive">The drive, 0-3.</param>
    /// <returns>The activity.</returns>
    public DeviceActivity Activity(int drive)
    {
        if (drive != _selected || !IsBusy) { return DeviceActivity.Idle; }

        // Write sector ($A0-$BF) and write track ($F0) wait for their place on the disk before writing.
        bool write = (_command & 0xE0) == 0xA0 || (_command & 0xF0) == 0xF0;
        return _phase switch
        {
            Phase.Stepping or Phase.Settling or Phase.Verifying => DeviceActivity.Seeking,
            Phase.Writing or Phase.WritingTrack => DeviceActivity.Writing,
            Phase.Reading => DeviceActivity.Reading,
            Phase.Idle => DeviceActivity.Idle,
            _ => write ? DeviceActivity.Writing : DeviceActivity.Reading
        };
    }

    /// <summary>
    ///  Gets the disk in a drive.
    /// </summary>
    /// <param name="drive">The drive, 0-3.</param>
    /// <returns>The disk, or null.</returns>
    public FloppyDisk? Disk(int drive) => _disks[drive];

    /// <summary>
    ///  Gets the cylinder a drive's head is on.
    /// </summary>
    /// <param name="drive">The drive, 0-3.</param>
    /// <returns>The cylinder.</returns>
    public int Cylinder(int drive) => _cylinders[drive];

    /// <summary>
    ///  Selects a drive, its side, the motors and the density directly, for controllers with a drive control
    ///  register such as the Color Computer's, the Kaypro II's and the Model II's: the motors run while
    ///  <paramref name="motor"/> is set.
    /// </summary>
    /// <param name="drive">The drive, 0-3, or -1 for none.</param>
    /// <param name="side">The side, 0 or 1.</param>
    /// <param name="motor">Whether the motors run.</param>
    /// <param name="doubleDensity">Whether the controller reads and writes MFM.</param>
    public void Control(int drive, int side, bool motor, bool doubleDensity)
    {
        Settle();
        Select(drive);
        Side = side;
        _doubleDensity = doubleDensity;
        _motorHeld = motor;
        _motorCycles = motor ? 1 : 0;
    }

    /// <summary>
    ///  Selects a drive and its side, and leaves the motors and the density alone, for a WD1772, which runs the motors
    ///  itself.
    /// </summary>
    /// <param name="drive">The drive, 0-3, or -1 for none.</param>
    /// <param name="side">The side, 0 or 1.</param>
    public void SelectDrive(int drive, int side)
    {
        Settle();
        Side = side;
        if (drive == _selected) { return; }
        int pulses = MotorPulsesLeft;
        Select(drive);
        TimeMotor(pulses);
    }

    /// <summary>
    ///  Selects a drive, its side and the density, starting the motors for 3 seconds, as the TRS-80 Model I's drive
    ///  select latch and the Model III and 4's drive select port do.
    /// </summary>
    /// <param name="drive">The drive, 0-3, or -1 for none.</param>
    /// <param name="side">The side, 0 or 1.</param>
    /// <param name="doubleDensity">Whether the controller reads and writes MFM.</param>
    public void SelectTimed(int drive, int side, bool doubleDensity)
    {
        Settle();
        Select(drive);
        Side = side;
        _doubleDensity = doubleDensity;
        _motorHeld = false;
        if (drive >= 0) { _motorCycles = 3000 * _cyclesPerMillisecond; }
    }

    /// <summary>
    ///  Gets or sets the index pulse input, for a controller whose sensors are not wired; the chip counts its rising
    ///  edges as revolutions.
    /// </summary>
    public bool IndexPulse
    {
        get => _externalIndex;
        set
        {
            // An unchanged level changes nothing the idle T-states would see, as the 810 sets it every cycle.
            if (value == _externalIndex)
            {
                return;
            }

            Settle();
            _externalIndex = value;
        }
    }

    /// <summary>
    ///  Gets or sets whether the track 0 line is asserted (the pin low), for a controller whose board wires it to a sensor
    ///  outside: type I status shows it.
    /// </summary>
    public bool TrackZeroLine { get; set; }

    /// <summary>
    ///  Moves a drive's head, for a controller whose stepper is driven from outside it.
    /// </summary>
    /// <param name="drive">The drive, 0-3.</param>
    /// <param name="cylinder">The cylinder.</param>
    public void SetCylinder(int drive, int cylinder) => _cylinders[drive] = cylinder;

    /// <summary>
    ///  Gets whether the data register waits for the program (DRQ).
    /// </summary>
    public bool DataRequest => _request;

    /// <summary>
    ///  Reads a register.
    /// </summary>
    /// <param name="register">0 status, 1 track, 2 sector, 3 data.</param>
    /// <returns>The value.</returns>
    public byte Read(int register)
    {
        Settle();
        switch (register & 3)
        {
            case 0:
                InterruptRequest = _interruptLatched;
                return Status();
            case 1:
                return Track;
            case 2:
                return Sector;
            default:
                _request = false;
                return Data;
        }
    }

    /// <summary>
    ///  Reads a register without the side effects of a read, for the debugger.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   It runs the idle T-states counted, as every member that reads what they change does, so it belongs on the
    ///   thread that ticks the controller, as all of a machine's members do.
    ///  </para>
    /// </remarks>
    /// <param name="register">0 status, 1 track, 2 sector, 3 data.</param>
    /// <returns>The value.</returns>
    public byte Peek(int register)
    {
        Settle();
        return (register & 3) switch
        {
            0 => Status(),
            1 => Track,
            2 => Sector,
            _ => Data
        };
    }

    /// <summary>
    ///  Writes a register.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The data sheets say only that the track and sector registers should not be loaded while a command runs. On the
    ///   WD1772 they take the value all the same: FTL's <i>Oids</i> starts a Seek of its own and leaves it running, and
    ///   TOS, which doesn't look, then reads the sector it asks for.
    ///  </para>
    /// </remarks>
    /// <param name="register">0 command, 1 track, 2 sector, 3 data.</param>
    /// <param name="value">The value.</param>
    public void Write(int register, byte value)
    {
        Settle();
        switch (register & 3)
        {
            case 0:
                Command(value);
                break;
            case 1:
                if (_wd1772 || !IsBusy) { Track = value; }
                break;
            case 2:
                if (_wd1772 || !IsBusy) { Sector = value; }
                break;
            default:
                Data = value;
                _request = false;
                break;
        }
    }

    /// <summary>
    ///  Advances the disks and the command one T-state.
    /// </summary>
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    public void Tick()
    {
        if (_phase == Phase.Idle && _rotationCycles > 0)
        {
            _idleTicks++;
            return;
        }

        Step();
    }

    /// <summary>
    ///  Advances the disks and the command a number of T-states, as <see cref="Tick"/> that many times would.
    /// </summary>
    /// <param name="ticks">The T-states.</param>
    public void Advance(long ticks)
    {
        if (_wd1772)
        {
            AdvanceWd1772(ticks);
            return;
        }

        for (; ticks > 0; ticks--)
        {
            if (_phase == Phase.Idle && _rotationCycles > 0)
            {
                _idleTicks += ticks;
                return;
            }

            Step();
        }
    }

    // Runs one T-state.
    private void Step()
    {
        if (_motorCycles > 0 && !_motorHeld) { _motorCycles--; }
        if (_motorCycles > 0)
        {
            // The revolution length is fixed at construction; density changes only the byte clock.
            if (_rotationCycles > 0)
            {
                if (++_rotation == _rotationCycles) { _rotation = 0; }
            }
            else
            {
                // Preserve modulo behavior for unconstrained constructor inputs, including division by zero.
                _rotation = (_rotation + 1) % _rotationCycles;
            }
        }

        bool index = Index;
        if (index && !_wasIndex) { _indexPulses++; }
        _wasIndex = index;
        if (_phase != Phase.Idle) { Run(); }
    }

    private FloppyDisk? Current => _selected >= 0 ? _disks[_selected] : null;

    // Selects a drive: the drive deselected, if it has a disk, clears its disk change latch.
    private void Select(int drive)
    {
        if (_selected >= 0 && drive != _selected && _disks[_selected] is not null)
        {
            _doorsOpened &= ~(1 << _selected);
        }

        _selected = drive;
    }

    // Runs the idle T-states counted, as Step would one at a time with no command: the motor counts down unless held,
    // the disk turns while it runs, and the index's rising edges are counted. A wired index shows for the first
    // pulse's cycles of each turn while a disk turns, so it rises on the first T-state if it shows then and was
    // not shown before, and, if the pulse is shorter than a turn, again each time the turn wraps to 0. A turn past
    // one revolution, which only a restore could give, comes out within one.
    private void Settle()
    {
        long ticks = _idleTicks;
        if (ticks == 0)
        {
            return;
        }

        _idleTicks = 0;
        long motor = _motorCycles;
        long turning = _motorHeld ? (motor > 0 ? ticks : 0) : Math.Min(ticks, Math.Max(0, motor - 1));
        if (!_motorHeld)
        {
            _motorCycles = (int)Math.Max(0, motor - ticks);
        }

        long start = _rotation;
        long end = start + turning;
        long revolution = _rotationCycles;

        // The few T-states between a program's accesses turn the disk less than a revolution, through 0 at most once,
        // so they need no division.
        bool withinTurn = start >= 0 && start < revolution && turning < revolution;
        _rotation = withinTurn ? (end >= revolution ? end - revolution : end) : end % revolution;
        if (!_sensorsWired)
        {
            if (_externalIndex && !_wasIndex) { _indexPulses++; }
            _wasIndex = _externalIndex;
            return;
        }

        if (turning == 0 || Current is null)
        {
            // No disk turns from the first T-state, so no index shows.
            _wasIndex = false;
            return;
        }

        int pulse = _indexPulseCycles;
        long next = withinTurn ? (start + 1 == revolution ? 0 : start + 1) : (start + 1) % revolution;
        bool first = !_wasIndex && next < pulse;
        long wraps = 0;
        if (pulse > 0 && pulse < revolution)
        {
            // The turn reaches 0 on the T-state revolution - start; the first T-state's is the first edge above.
            wraps = withinTurn
                ? (end >= revolution && revolution - start >= 2 ? 1 : 0)
                : (end / revolution) - ((start + 1) / revolution);
        }

        _indexPulses += (first ? 1 : 0) + (int)wraps;

        // Once the motor stops, the disk does not turn and no index shows.
        _wasIndex = turning == ticks && _rotation < pulse;
    }

    // The 810 ties READY true, so its controller searches an empty drive until the index pulses time it out. The 1050's
    // READY is its diskette enable switch.
    private bool Ready => _statusWired ? Current is not null : !_sensorsWired || _readyTied || Turning;

    // Whether the track 0 line is asserted: at cylinder 0, or as the board sets it.
    private bool TrackZero => _statusWired ? TrackZeroLine : _sensorsWired && _selected >= 0 && _cylinders[_selected] == 0;

    // Whether the selected drive has a disk and its motor runs.
    private bool Turning => Current is not null && _motorCycles > 0;

    private bool Index => _sensorsWired ? Turning && _rotation < _indexPulseCycles : _externalIndex;

    // A WD1770's internal sync cycles before it starts a command; none for the other chips.
    private int SyncCycles => _wd1770 ? (_doubleDensity ? 24 : 48) * _cyclesPerMillisecond / 1000 / Speed : 0;

    private int ByteCycles => (_doubleDensity ? _clockHertz / 31250 : _clockHertz / 15625) / (_eightInch ? 2 : 1) / Speed;

    private int Speed => IsHighDensity ? 2 : 1;

    // Whether the chip reading now behaves as a WD179x: always for an FD179x or WD179x, and with a doubler's WD1791
    // selected beside an FD1771.
    private bool Is179x => _wd179x || _doubleDensity;

    // The head-load delay: 15 ms, a WD1770's 30 ms settling delay (WD177X-00: the E flag and verify), or for an
    // FD1771 at 1 MHz its 10 ms at 2 MHz doubled (FD1771 manual; Altirra 10.8, Table 58).
    private int SettleCycles => (_wd1770 ? 30 : _fd1771At1Megahertz && !Is179x ? 20 : 15) * _cyclesPerMillisecond / Speed;

    private byte Status()
    {
        if (_wd1772) { return Wd1772Status(); }

        if (!_typeOne)
        {
            byte value = (byte)(_status & ~(IndexOrRequest | NotReady));
            return (byte)(value | (_request ? IndexOrRequest : 0) | (Ready ? 0 : NotReady));
        }

        // Type I status shows the index hole, track 0, write protect and ready as they are now.
        byte status = (byte)(_status & (Busy | CrcError | SeekError | HeadLoaded));
        if (Index) { status |= IndexOrRequest; }
        if (TrackZero) { status |= TrackZeroOrLost; }
        if (Current?.IsWriteProtected == true) { status |= WriteProtect; }
        if (!Ready) { status |= NotReady; }
        return status;
    }
}
