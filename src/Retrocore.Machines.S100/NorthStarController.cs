// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media.NorthStar;

namespace Retrocore.Machines.S100;

/// <summary>
///  North Star's single density disk controller, the card of the MICRO-DISK System MDS-A, with up to three Shugart
///  SA-400 5.25-inch drives.
/// </summary>
/// <remarks>
///  <para>
///   Designed from the <i>MICRO-DISK System MDS-A</i> manual (North Star, 1977): its theory of operation (pp. 7 to 14)
///   and its schematic (pp. 27 to 30, "sheet" 1 to 4 here), which gives the times the text leaves out; and the SA400
///   OEM manual (Shugart 54102-2, 1978) for the drives. The card has no ports. It answers memory reads in 1 KB at
///   $E800, and the address says what to do:
///  </para>
///  <list type="bullet">
///   <item>
///    $E800-$E8FF: a second PROM's place, empty, which reads $FF.
///   </item>
///   <item>
///    $E900-$E9FF: the boot PROM.
///   </item>
///   <item>
///    $EA00-$EAFF: write the address's low byte to the disk.
///   </item>
///   <item>
///    $EB00-$EBFF: a command in the low byte, and a status or data byte read back.
///   </item>
///  </list>
///  <para>
///   Everything runs from the card's 2 MHz clock, 16 ticks to a bit. A sector hole starts a sector. For 12 bits, the
///   window, software may ask to write. A bit later the card writes zeros, and takes the first byte after 20 bits. A
///   read looks for the sync character from bit 60. The CPU waits on READY for each byte, in <see cref="Holds"/>.
///  </para>
///  <para>
///   <b>Not modeled:</b> a motor's start, which here is at full speed at once, though software waits a second; the
///   phase between two drives' disks, which here turn together; and the interrupt a sector hole can cause, whose jumper
///   is the owner's to fit. A command acts as its read ends, so the front panel's EXAMINE of a command's address, which
///   the card would take as one at once, does nothing until the CPU goes on.
///  </para>
/// </remarks>
public sealed class NorthStarController : IS100Card, INorthStarController
{
    /// <summary>
    ///  Where the standard card answers.
    /// </summary>
    public const ushort Address = 0xE800;

    /// <summary>
    ///  Where the boot PROM is, and starts.
    /// </summary>
    public const ushort BootAddress = Address + 0x100;

    /// <summary>
    ///  The boot PROM's size.
    /// </summary>
    public const int PromSize = 256;

    /// <summary>
    ///  The most drives: the card has three select lines.
    /// </summary>
    public const int MaximumDrives = 3;

    /// <summary>
    ///  The card's clock.
    /// </summary>
    public const int ClockHertz = 2_000_000;

    /// <summary>
    ///  The clock's ticks in a bit, 8 microseconds.
    /// </summary>
    public const int BitTicks = 16;

    /// <summary>
    ///  The clock's ticks from one sector hole to the next: at 300 rpm, 20 ms.
    /// </summary>
    public const int SectorTicks = ClockHertz / 5 / NorthStarDisk.SectorsPerTrack;

    private const ushort WritePage = Address + 0x200;
    private const ushort CommandPage = Address + 0x300;

    // The bits of a command's address.
    private const int MotorCommand = 0x80;
    private const int ReadData = 0x40;
    private const int StatusB = 0x20;

    private const int RevolutionTicks = SectorTicks * NorthStarDisk.SectorsPerTrack;

    // The index hole is halfway between the last sector's hole and the first's (SA400 manual, figure 12).
    private const int IndexAngle = RevolutionTicks - (SectorTicks / 2);

    // Sheet 3's counters, loaded with 4 bits at each sector pulse, count 256 bits to a step of 2E. A hole before its
    // eighth step is the index hole, and at its sixteenth the card makes a sector pulse of its own.
    private const int SectorHoleTicks = ((8 * 256) - 4) * BitTicks;
    private const int NoHoleTicks = ((16 * 256) - 4) * BitTicks;

    // The bits after a sector pulse at which the window ends, writing may start, the first of the software's bytes is
    // written, and the hunt for the sync character starts.
    private const int WindowBits = 12;
    private const int TransferBits = 13;
    private const int DataBits = 20;
    private const int HuntBits = 60;

    // Counter 1F stops the motors after 16 revolutions without a command that asks for them.
    private const int MotorRevolutions = 16;

    private readonly byte[] _prom;
    private readonly int _cpuHertz;
    private readonly byte[] _recording = new byte[NorthStarDisk.RecordedBytes];

    // The clock's phase against the CPU's, in ticks times the CPU's rate.
    private int _phase;
    private ushort _address;
    private bool _reading;

    // The disks' position from sector 0's hole.
    private int _angle;
    private int _sinceSector;

    // The sector counter, 1G, and the revolutions, 1F.
    private int _counter;
    private int _revolutions;
    private bool _motor;
    private bool _sectorFlag;
    private bool _window;
    private bool _writeRequest;
    private bool _writing;
    private bool _writeProceed;
    private bool _hunt;
    private bool _body;
    private int _readBits;
    private bool _readProceed;
    private byte _shift;
    private bool _step;
    private bool _inward;
    private NorthStarDrive? _selected;

    // The sector whose hole started the one in progress, or -1, and whether the head was still when it did.
    private int _sector = -1;
    private bool _readable;
    private ulong _busyUntil;

    /// <summary>
    ///  Builds the card.
    /// </summary>
    /// <param name="prom">The boot PROM's 256 bytes.</param>
    /// <param name="cpuHertz">The rate of the CPU cycles that <see cref="Tick"/> is called for.</param>
    /// <param name="drives">The drives on its cable, 1 to 3.</param>
    public NorthStarController(ReadOnlySpan<byte> prom, int cpuHertz, int drives = MaximumDrives)
    {
        if (prom.Length != PromSize)
        {
            throw new ArgumentException($"The boot PROM is {PromSize} bytes, not {prom.Length}.", nameof(prom));
        }

        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(cpuHertz);
        ArgumentOutOfRangeException.ThrowIfLessThan(drives, 1);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(drives, MaximumDrives);
        _prom = prom.ToArray();
        _cpuHertz = cpuHertz;
        Drives = [.. Enumerable.Range(1, drives).Select(number => new NorthStarDrive(this, number))];
    }

    /// <summary>
    ///  Gets the drives, the first of which the PROM boots.
    /// </summary>
    public IReadOnlyList<NorthStarDrive> Drives { get; }

    /// <inheritdoc/>
    public IReadOnlyList<IDevice> Devices => Drives;

    /// <summary>
    ///  Gets the drive selected, whose head is against its disk, or null.
    /// </summary>
    public NorthStarDrive? Selected => _selected;

    /// <summary>
    ///  Gets whether the drives' motors run.
    /// </summary>
    public bool MotorOn => _motor;

    /// <summary>
    ///  Gets whether the card is writing to the disk.
    /// </summary>
    public bool Writing => _writing;

    /// <summary>
    ///  Gets the card's count of the sector under the head, 0 to 9.
    /// </summary>
    public int Sector => _counter;

    /// <summary>
    ///  Gets whether software used the card during the last revolution.
    /// </summary>
    public bool IsBusy => Clock < _busyUntil;

    /// <summary>
    ///  Gets the ticks of the card's clock so far.
    /// </summary>
    internal ulong Clock { get; private set; }

    /// <inheritdoc/>
    bool INorthStarController.AllowsDoubleDensity => false;

    /// <inheritdoc/>
    string INorthStarController.ControllerDescription => "the North Star controller, $E800-$EBFF";

    /// <inheritdoc/>
    /// <remarks>
    ///  Sheet 2: a write waits unless the shift register took a byte in the last bit time, and a read of data unless
    ///  the register filled in the last bit time. Both counts go on without a disk, so the CPU never waits for good.
    /// </remarks>
    public bool Holds => _reading && (_address & 0xFF00) switch
    {
        WritePage => !_writeProceed,
        CommandPage => (_address & ReadData) != 0 && !_readProceed,
        _ => false
    };

    /// <inheritdoc/>
    public MemoryKind Answers(ushort address) => (address & 0xFF00) switch
    {
        Address or BootAddress => MemoryKind.Rom,
        WritePage or CommandPage => MemoryKind.Io,
        _ => MemoryKind.None
    };

    /// <inheritdoc/>
    public byte Read(ushort address)
    {
        // The status is what was so as the read began, before its command.
        byte value = Peek(address);
        if ((address & 0xFF00) is WritePage or CommandPage) { _busyUntil = Clock + RevolutionTicks; }
        if ((address & 0xFF00) == CommandPage) { Command(address & 0xFF); }
        return value;
    }

    /// <inheritdoc/>
    public byte Peek(ushort address) => (address & 0xFF00) switch
    {
        BootAddress => _prom[address & 0xFF],

        // Sheet 1: a write's read gets the same multiplexer as a command's.
        WritePage or CommandPage => (address & ReadData) != 0 ? _shift : Status((address & StatusB) != 0),
        _ => 0xFF
    };

    /// <inheritdoc/>
    public void Tick(ushort address, bool reading)
    {
        _address = address;
        _reading = reading;
        _phase += ClockHertz;
        while (_phase >= _cpuHertz)
        {
            _phase -= _cpuHertz;
            Advance();
        }
    }

    /// <inheritdoc/>
    void INorthStarController.Removed(NorthStarDrive drive)
    {
        if (drive == _selected) { LoseSector(); }
    }

    private byte Status(bool sector)
    {
        int status = (_sectorFlag ? 0x80 : 0) | (_window ? 0x40 : 0) | (_motor ? 0x10 : 0);
        if (sector) { return (byte)(status | _counter); }
        if (_writing) { status |= 8; }
        if (_body) { status |= 4; }
        if (_selected?.Disk?.IsWriteProtected == true) { status |= 2; }
        if (_selected?.Track == 0) { status |= 1; }
        return (byte)status;
    }

    private void Command(int command)
    {
        if ((command & MotorCommand) != 0)
        {
            _motor = true;
            _revolutions = 0;
        }

        bool set = (command & 1) != 0;
        switch ((command >> 2) & 7)
        {
            case 0:
                // Sheet 4 holds the select register clear while the motors are off.
                if (_motor) { Select(command & 3); }
                break;
            case 1:
                _writeRequest = _window;
                break;
            case 2:
                Step(set);
                break;
            case 5:
                _sectorFlag = false;
                break;
            case 6:
                StopMotors();
                Step(set: false);
                break;
            case 7:
                _inward = set;
                break;

                // 3 arms the interrupt, which is not connected, and 4 does nothing.
        }
    }

    private void Select(int number)
    {
        NorthStarDrive? drive = number > 0 && number <= Drives.Count ? Drives[number - 1] : null;
        if (drive == _selected) { return; }
        LoseSector();
        _selected = drive;
        drive?.LoadHead(Clock);
    }

    // The SA400 steps as the pulse ends (its manual, 4.1.1.5).
    private void Step(bool set)
    {
        if (_step && !set && _selected is { } drive)
        {
            LoseSector();
            drive.Step(_inward, Clock);
        }

        _step = set;
    }

    private void StopMotors()
    {
        _motor = false;
        Select(0);
    }

    // The head leaves the sector: what is written stays, and what follows goes nowhere.
    private void LoseSector()
    {
        _sector = -1;
        _readable = false;
    }

    // Each byte goes on the disk as it is written, so that one taken out in a write is known to have changed.
    private void Record(int index, byte value)
    {
        if (_recording[index] == value) { return; }
        if (_sector >= 0 && _selected is { Disk: { IsWriteProtected: false } disk } drive)
        {
            _recording[index] = value;
            disk.WriteRecording(drive.Track, _sector, _recording);
        }
    }

    private void Advance()
    {
        Clock++;
        _sinceSector++;
        bool hole = false;
        if (_motor)
        {
            if (++_angle == RevolutionTicks) { _angle = 0; }
            hole = _angle == IndexAngle || _angle % SectorTicks == 0;
        }

        if (_sinceSector % BitTicks == 0) { Bit(_sinceSector / BitTicks); }

        // Only the selected drive shows its holes. Without a disk its line stays at the level of a hole (the SA400
        // manual, 4.1.2.2), which the card takes for one as soon as it looks for one.
        if (_motor && _selected is { } drive)
        {
            if (drive.Disk is null) { hole = _sinceSector == SectorHoleTicks; }
        }
        else
        {
            hole = false;
        }

        if (hole && _sinceSector < SectorHoleTicks)
        {
            // The index hole sets the count so that the next sector is 0.
            _counter = NorthStarDisk.SectorsPerTrack - 1;
        }
        else if (hole || _sinceSector == NoHoleTicks)
        {
            StartSector(hole);
        }
    }

    private void StartSector(bool hole)
    {
        _sinceSector = 0;
        _sectorFlag = _window = true;
        _writeRequest = _writing = _hunt = _body = false;
        if (++_counter == NorthStarDisk.SectorsPerTrack)
        {
            _counter = 0;
            if (++_revolutions == MotorRevolutions) { StopMotors(); }
        }

        LoseSector();
        if (hole && _angle % SectorTicks == 0 && _selected is { Disk: { } disk } drive)
        {
            _sector = _angle / SectorTicks;
            _readable = drive.Settled(Clock);
            disk.ReadRecording(drive.Track, _sector, _recording);
        }
    }

    // A bit of the sector as the head reads it, by its place after the first the software writes.
    private int ReadBit(int place)
    {
        if (!_readable || _writing || place < 0 || place / 8 >= _recording.Length) { return 0; }
        return (_recording[place / 8] >> (7 - (place % 8))) & 1;
    }

    // The end of a bit; count is the bits since the sector pulse.
    private void Bit(int count)
    {
        // The write shift register takes the address bus's low byte as each byte's last bit ends, and only for the next
        // bit time does the CPU go on. A CPU that is late has whatever address it is at written.
        _writeProceed = (count + 4) % 8 == 0;
        int index = (count - DataBits) / 8;
        if (_writing && _writeProceed && count >= DataBits && index < _recording.Length)
        {
            Record(index, (byte)_address);
        }

        _shift = (byte)((_shift << 1) | ReadBit(count - DataBits - 1));
        _readBits = (_readBits + 1) % 8;
        _readProceed = _readBits == 0;
        if (_hunt && _shift == NorthStarDisk.Sync)
        {
            _hunt = false;
            _body = true;
            _readBits = 0;
            _readProceed = false;
        }

        switch (count)
        {
            case WindowBits:
                _window = false;
                break;
            case TransferBits:
                _shift = 0;
                _writing = _writeRequest;
                break;
            case HuntBits:
                _hunt = true;
                break;
        }
    }
}
