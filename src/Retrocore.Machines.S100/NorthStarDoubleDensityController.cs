// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media.NorthStar;

namespace Retrocore.Machines.S100;

/// <summary>
///  North Star's double density disk controller, the MDS-A-D card, with up to four Shugart SA-400 5.25-inch drives.
/// </summary>
/// <remarks>
///  <para>
///   Designed from the <i>MICRO-DISK System MDS-A-D Double Density</i> manual, Revision 2 (North Star, 1978): its
///   check-out instructions (pp. 15 to 18), its theory of operation (pp. 27 to 34), and its schematic <c>MDS-AD3</c>
///   (pp. 36 to 39, "sheet" 1 to 4 here); and the SA400 OEM manual (Shugart 54102-2, 1978) for the drives. The card has
///   no ports. Its board-select PROM (<c>DSEL-E8-1</c>, 11C on sheet 1) divides 1 KB at $E800 into four 256-byte pages:
///  </para>
///  <list type="bullet">
///   <item>
///    $E800-$E8FF: the 256-byte boot PROM (<c>DPGM</c>, 9D).
///   </item>
///   <item>
///    $E900-$E9FF: write the address's low byte to the disk, holding READY low until the write shift register (6D)
///    loads it.
///   </item>
///   <item>
///    $EA00-$EAFF: load the 8-bit order register (8D: write density, side select, step direction / precompensation,
///    step pulse, and one-hot drive select 1 to 4), held clear while the motors are off.
///   </item>
///   <item>
///    $EB00-$EBFF: run a command in <c>A2..A0</c> (10A) while multiplexing A-, B- or C-status or the read shift
///    register (15D) onto the data bus by <c>A6..A4</c> (12D, 13D, 14D).
///   </item>
///  </list>
///  <para>
///   Everything runs from the card's 2 MHz clock (<c>LCLK</c>, 4 MHz crystal divided by 2 at 14B): 16 ticks (8 us) to a
///   single density bit and 8 ticks (4 us) to a double density bit. A sector pulse loads the 16-bit counter chain
///   (6A-9A) with 64 ticks, giving a 96 us write window (192 ticks), read enable at 480 us (960 ticks), the double
///   density indicator at 512 us (1,024 ticks) and hunt enable at 736 us (1,472 ticks). When <c>BODY</c> asserts, the
///   sync blank one-shot (1B, 38-50 us, sheet 3) suppresses <c>READ PROCEED</c> across the 32 us second $FB sync byte
///   in double density while expiring before the 64 us first data byte in single density, so the first byte read from
///   $EB4x is always the sector's first data byte.
///  </para>
///  <para>
///   <b>Not modeled:</b> motor spin-up time, inter-drive rotational phase, write precompensation timing shifts, and the
///   optional sector-interrupt jumper J3 (p. 18), which ships open.
///  </para>
/// </remarks>
public sealed class NorthStarDoubleDensityController : IS100Card, INorthStarController
{
    /// <summary>
    ///  Where the standard card answers.
    /// </summary>
    public const ushort Address = 0xE800;

    /// <summary>
    ///  Where the boot PROM is, and starts.
    /// </summary>
    public const ushort BootAddress = Address;

    /// <summary>
    ///  The page whose reads write their low address byte to the disk.
    /// </summary>
    public const ushort WritePage = Address + 0x100;

    /// <summary>
    ///  The page whose reads load the 8-bit order register from their low address byte.
    /// </summary>
    public const ushort OrderPage = Address + 0x200;

    /// <summary>
    ///  The page whose reads decode a command and multiplex status or read data onto the bus.
    /// </summary>
    public const ushort CommandPage = Address + 0x300;

    /// <summary>
    ///  The boot PROM's size.
    /// </summary>
    public const int PromSize = 256;

    /// <summary>
    ///  The most drives: the order register has four select lines (<c>DS1..DS4</c>).
    /// </summary>
    public const int MaximumDrives = 4;

    /// <summary>
    ///  The card's 2 MHz logic clock (<c>LCLK</c>).
    /// </summary>
    public const int ClockHertz = 2_000_000;

    /// <summary>
    ///  The clock's ticks in a single density bit, 8 microseconds.
    /// </summary>
    public const int SingleDensityBitTicks = 16;

    /// <summary>
    ///  The clock's ticks in a double density bit, 4 microseconds.
    /// </summary>
    public const int DoubleDensityBitTicks = 8;

    /// <summary>
    ///  The clock's ticks from one sector hole to the next: at 300 rpm, 20 ms.
    /// </summary>
    public const int SectorTicks = ClockHertz / 5 / NorthStarDisk.SectorsPerTrack;

    // Order register bits (8D, sheet 1; manual pp. 30-31).
    private const byte DoubleDensityOrder = 0x80;
    private const byte SideSelectOrder = 0x40;
    private const byte DirectionInwardOrder = 0x20;
    private const byte StepOrder = 0x10;
    private const byte DriveSelectMask = 0x0F;

    // Command page read-multiplexer bit AD06 (12D and 8C, sheet 1).
    private const int ReadDataSelect = 0x40;

    private const int RevolutionTicks = SectorTicks * NorthStarDisk.SectorsPerTrack;

    // The index hole is halfway between the last sector's hole and the first's (SA400 manual, figure 12).
    private const int IndexAngle = RevolutionTicks - (SectorTicks / 2);

    // Sheet 3's 16-bit counter chain (6A-9A), preloaded with 64 LCLK ticks (7A pin 5 = VCC) at each NEW SECTOR:
    // - 7A TC (CC7TC) ends WINDOW at 256 - 64 = 192 ticks (96 us).
    // - 8A QC (CC10) sets RE at 1,024 - 64 = 960 ticks (480 us).
    // - 15C/4B latches DDI 32 us after RE, at 1,024 ticks (512 us; checkout C3, p. 17).
    // - 8A QB & QC (CC9 with RE) sets HE at 1,536 - 64 = 1,472 ticks (736 us; checkout C3, p. 17).
    // - 9A QD (CC16) discriminates a sector hole from the index hole at 32,768 - 64 = 32,704 ticks (16.352 ms).
    // - 9A TC (HOLE NOT FOUND) generates a pseudo-sector pulse at 65,536 - 64 = 65,472 ticks (32.736 ms).
    private const int WindowTicks = 192;
    private const int ReadEnableTicks = 960;
    private const int DoubleDensityTicks = 1024;
    private const int HuntEnableTicks = 1472;
    private const int SectorHoleTicks = 32_768 - 64;
    private const int NoHoleTicks = 65_536 - 64;

    // Counter 3D with default J2 jumpers ("C to 2, D to 1", p. 18) stops the motors after 32 + 16 = 48 falls of SC03
    // (48 disk revolutions = 9.6 s with a disk, or 48 * 16 pseudo-sectors = 12.56 s on an empty selected drive).
    private const int MotorRevolutions = 48;

    private readonly byte[] _prom;
    private readonly int _cpuHertz;
    private readonly byte[] _readRecording = new byte[NorthStarDisk.DoubleDensityRecordedBytes];
    private readonly byte[] _writeRecording = new byte[NorthStarDisk.DoubleDensityRecordedBytes];

    // The clock's phase against the CPU's, in ticks times the CPU's rate.
    private int _phase;
    private ushort _address;
    private bool _reading;

    // The disks' position from sector 0's hole.
    private int _angle;
    private int _sinceSector;

    // Sector counter 15C (4-bit binary, 0..15) and revolution counter 3D.
    private int _counter;
    private int _revolutions;
    private bool _motor;
    private bool _sectorFlag;
    private bool _indexSeen;
    private bool _indexDetect;
    private bool _window;
    private bool _readEnable;
    private bool _doubleDensityIndicator;
    private bool _huntEnable;
    private bool _body;
    private bool _syncBlank;
    private bool _interruptArmed;

    // Write flip-flop 14C (sheet 4) and gated WRITE GATE (13B).
    private bool _writeLatch;
    private bool _writing;
    private bool _writeDoubleDensity;
    private bool _writeBufferCleared;
    private int _writeBits;
    private bool _writeProceed;

    private int _readBits;
    private bool _readProceed;
    private byte _shift;

    // 8-bit order latch 8D (sheet 1).
    private byte _order;
    private bool _step;
    private bool _inward;
    private NorthStarDrive? _selected;

    // The sector whose hole started the one in progress, or -1, and whether the head was settled when it did.
    private int _sector = -1;
    private bool _readable;
    private bool _sectorDoubleDensity;
    private ulong _busyUntil;

    /// <summary>
    ///  Builds the card.
    /// </summary>
    /// <param name="prom">The boot PROM's 256 bytes.</param>
    /// <param name="cpuHertz">The rate of the CPU cycles that <see cref="Tick"/> is called for.</param>
    /// <param name="drives">The drives on its cable, 1 to 4.</param>
    public NorthStarDoubleDensityController(ReadOnlySpan<byte> prom, int cpuHertz, int drives = MaximumDrives)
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
    ///  Gets whether the card's write flip-flop (14C) is active.
    /// </summary>
    public bool Writing => _writeLatch;

    /// <summary>
    ///  Gets the card's 4-bit sector counter (<c>SC0..SC3</c>, 0 to 9 on a spinning disk).
    /// </summary>
    public int Sector => _counter;

    /// <summary>
    ///  Gets the latched 8-bit order register (8D), cleared whenever <see cref="MotorOn"/> is false.
    /// </summary>
    public byte Order => _order;

    /// <summary>
    ///  Gets whether the order register selects double density for writes (<c>DD</c>, bit 7).
    /// </summary>
    public bool WriteDoubleDensity => (_order & DoubleDensityOrder) != 0;

    /// <summary>
    ///  Gets the side selected by the order register (<c>SS</c>, bit 6): 0 or 1.
    /// </summary>
    public int Side => (_order & SideSelectOrder) != 0 ? 1 : 0;

    /// <summary>
    ///  Gets whether the sector-pulse interrupt flip-flop (6B) is armed.
    /// </summary>
    public bool InterruptArmed => _interruptArmed;

    /// <summary>
    ///  Gets whether software used the card during the last revolution.
    /// </summary>
    public bool IsBusy => Clock < _busyUntil;

    /// <summary>
    ///  Gets the ticks of the card's 2 MHz clock so far.
    /// </summary>
    internal ulong Clock { get; private set; }

    /// <inheritdoc/>
    bool INorthStarController.AllowsDoubleDensity => true;

    /// <inheritdoc/>
    string INorthStarController.ControllerDescription => "the North Star double-density controller, $E800-$EBFF";

    /// <inheritdoc/>
    /// <remarks>
    ///  Sheet 1 (7B, 8B, 8C, 11A): reading <see cref="WritePage"/> holds READY low unless <c>WRITE PROCEED</c> is high,
    ///  and reading <see cref="CommandPage"/> with <c>AD06</c> set holds READY low unless <c>READ PROCEED</c> is high.
    ///  Both counters run after each pseudo-sector's window and read-enable time even without a disk, so the CPU never
    ///  stalls forever.
    /// </remarks>
    public bool Holds => _reading && (_address & 0xFF00) switch
    {
        WritePage => !_writeProceed,
        CommandPage => (_address & ReadDataSelect) != 0 && !_readProceed,
        _ => false
    };

    /// <inheritdoc/>
    public MemoryKind Answers(ushort address) => (address & 0xFF00) switch
    {
        BootAddress => MemoryKind.Rom,
        WritePage or OrderPage or CommandPage => MemoryKind.Io,
        _ => MemoryKind.None
    };

    /// <inheritdoc/>
    public byte Read(ushort address)
    {
        // Status is sampled as the read begins, before the command or order on the same read acts.
        byte value = Peek(address);
        ushort page = (ushort)(address & 0xFF00);
        if (page is WritePage or OrderPage or CommandPage) { _busyUntil = Clock + RevolutionTicks; }
        if (page == OrderPage && _motor) { LoadOrder((byte)address); }
        else if (page == CommandPage) { Command(address & 7); }
        return value;
    }

    /// <inheritdoc/>
    public byte Peek(ushort address) => (address & 0xFF00) switch
    {
        BootAddress => _prom[address & 0xFF],
        CommandPage => Multiplex(address),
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

    // Sheet 1: 12D selects the high nibble by AD06, and 13D/14D select the low nibble by AD05..AD04.
    private byte Multiplex(ushort address)
    {
        int high = (address & ReadDataSelect) != 0
            ? _shift & 0xF0
            : (_sectorFlag ? 0x80 : 0)
                | (_indexDetect ? 0x40 : 0)
                | (_doubleDensityIndicator ? 0x20 : 0)
                | (_motor ? 0x10 : 0);

        int low = ((address >> 4) & 3) switch
        {
            0 => _shift & 0x0F,
            1 => (_window ? 0x08 : 0) | (_readEnable ? 0x04 : 0) | (_huntEnable ? 0x02 : 0) | (_body ? 0x01 : 0),
            2 => (_writeLatch ? 0x08 : 0)
                | (_selected?.Disk?.IsWriteProtected == true ? 0x02 : 0)
                | (_selected?.Track == 0 ? 0x01 : 0),
            _ => _counter & 0x0F
        };

        return (byte)(high | low);
    }

    // Sheet 1: 8D (74LS273) latches A0..A7 when ORDERPage is read while MOTOR-ENB is high.
    private void LoadOrder(byte order)
    {
        _order = order;
        _inward = (order & DirectionInwardOrder) != 0;
        Select(DriveNumber(order & DriveSelectMask));
        Step((order & StepOrder) != 0);
    }

    private static int DriveNumber(int selectBits) => selectBits switch
    {
        0x01 => 1,
        0x02 => 2,
        0x04 => 3,
        0x08 => 4,
        _ => 0
    };

    // Sheet 1: 10A (74LS138) decodes CC = A2..A0 on CommandPage.
    private void Command(int command)
    {
        switch (command)
        {
            case 1:
                _sectorFlag = false;
                break;
            case 2:
                _interruptArmed = false;
                break;
            case 3:
                _interruptArmed = true;
                break;
            case 4:
                if (!_body && _doubleDensityIndicator) { _syncBlank = true; }
                _body = true;
                break;
            case 5:
                _motor = true;
                _revolutions = 0;
                break;
            case 6:
                // Sheet 4: 14C has D = WINDOW and active-low clear = SECTOR FLAG*, so SF must be reset first;
                // 13B gates WRITE GATE/ combinatorially from 14C & WINDOW/, so clearing 14C stops an active write.
                if (!_sectorFlag)
                {
                    _writeLatch = _window;
                    if (!_writeLatch) { _writing = false; }
                }

                break;
            case 7:
                _interruptArmed = false;
                StopMotors();
                break;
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

    // The SA400 steps on the trailing edge of the step pulse (SA400 manual, 4.1.1.5).
    private void Step(bool set)
    {
        if (_step && !set && _selected is { } drive)
        {
            LoseSector();
            drive.Step(_inward, Clock);
        }

        _step = set;
    }

    // Sheet 1: MOTOR-ENB going low asynchronously clears order register 8D (DD, SS, DP, ST, DS1..DS4).
    private void StopMotors()
    {
        _motor = false;
        Select(0);
        _order = 0;
        _inward = false;
        _step = false;
    }

    private void LoseSector()
    {
        _sector = -1;
        _readable = false;
    }

    private void Record(int index, byte value)
    {
        int length = _writeDoubleDensity ? NorthStarDisk.DoubleDensityRecordedBytes : NorthStarDisk.RecordedBytes;
        if (index >= length) { return; }
        if (!_writeBufferCleared && _writeRecording[index] == value) { return; }
        if (_sector >= 0 && _selected is { Disk: { IsWriteProtected: false } disk } drive)
        {
            _writeBufferCleared = false;
            _writeRecording[index] = value;
            disk.WriteRecording(drive.Track, _sector, _writeRecording.AsSpan(0, length));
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

        AdvanceTimers();
        AdvanceWrite();
        AdvanceRead();

        // Only the selected drive shows its holes. Without a disk its line stays at the level of a hole (SA400 manual,
        // 4.1.2.2), which triggers a sector pulse as soon as 9A QD reaches SectorHoleTicks.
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
            _indexSeen = true;
        }
        else if (hole || _sinceSector == NoHoleTicks)
        {
            StartSector(hole);
        }
    }

    private void AdvanceTimers()
    {
        switch (_sinceSector)
        {
            case WindowTicks:
                _window = false;
                _writeBits = 0;
                _writeProceed = false;
                BeginWriteGate();
                break;
            case ReadEnableTicks:
                _readEnable = true;
                _readBits = 0;
                _readProceed = false;
                break;
            case DoubleDensityTicks:
                _doubleDensityIndicator = _readable && !_writing && _sectorDoubleDensity;
                break;
            case HuntEnableTicks:
                _huntEnable = true;
                break;
        }
    }

    private void BeginWriteGate()
    {
        _writing = _writeLatch;
        if (!_writing) { return; }
        _writeDoubleDensity = WriteDoubleDensity;
        int length = _writeDoubleDensity ? NorthStarDisk.DoubleDensityRecordedBytes : NorthStarDisk.RecordedBytes;
        if (_sector >= 0 && _writeDoubleDensity == _sectorDoubleDensity)
        {
            _readRecording.AsSpan(0, length).CopyTo(_writeRecording);
            _writeBufferCleared = false;
        }
        else
        {
            _writeRecording.AsSpan(0, length).Clear();
            _writeBufferCleared = true;
        }
    }

    private void AdvanceWrite()
    {
        if (_sinceSector <= WindowTicks)
        {
            _writeProceed = false;
            return;
        }

        int bitTicks = (_writing ? _writeDoubleDensity : WriteDoubleDensity)
            ? DoubleDensityBitTicks
            : SingleDensityBitTicks;

        if ((_sinceSector - WindowTicks) % bitTicks != 0) { return; }
        _writeBits++;
        _writeProceed = _writeBits % 8 == 0;
        if (_writing && _writeProceed)
        {
            Record((_writeBits / 8) - 1, (byte)_address);
        }
    }

    private void AdvanceRead()
    {
        if (!_readEnable)
        {
            _readProceed = false;
            return;
        }

        int bitTicks = _readable && !_writing && !_sectorDoubleDensity
            ? SingleDensityBitTicks
            : DoubleDensityBitTicks;

        int elapsed = _sinceSector - WindowTicks;
        if (elapsed % bitTicks != 0) { return; }
        int bitPlace = (elapsed / bitTicks) - 9;
        int incoming = _huntEnable ? ReadBit(bitPlace) : 0;
        _shift = (byte)((_shift << 1) | incoming);
        _readBits = (_readBits + 1) % 8;

        if (_huntEnable && !_body && _shift == NorthStarDisk.Sync)
        {
            _body = true;
            _readBits = 0;
            _readProceed = false;
            _syncBlank = _doubleDensityIndicator;
            return;
        }

        if (_readBits == 0)
        {
            if (_syncBlank)
            {
                _syncBlank = false;
                _readProceed = false;
            }
            else
            {
                _readProceed = true;
            }
        }
        else
        {
            _readProceed = false;
        }
    }

    private void StartSector(bool hole)
    {
        _sinceSector = 0;
        _sectorFlag = _window = true;
        _writeLatch = _writing = false;
        _readEnable = _doubleDensityIndicator = _huntEnable = _body = _syncBlank = false;
        _writeProceed = _readProceed = false;
        _writeBits = _readBits = 0;
        _shift = 0;

        _indexDetect = _indexSeen;
        _indexSeen = false;
        bool previousSc3 = (_counter & 8) != 0;
        _counter = _indexDetect ? 0 : (_counter + 1) & 0x0F;
        if (previousSc3 && (_counter & 8) == 0 && ++_revolutions == MotorRevolutions)
        {
            StopMotors();
        }

        LoseSector();
        if (hole && _angle % SectorTicks == 0 && _selected is { Disk: { } disk } drive)
        {
            _sector = _angle / SectorTicks;
            _readable = drive.Settled(Clock);
            _sectorDoubleDensity = disk.IsSectorDoubleDensity(drive.Track, _sector);
            int length = _sectorDoubleDensity ? NorthStarDisk.DoubleDensityRecordedBytes : NorthStarDisk.RecordedBytes;
            disk.ReadRecording(drive.Track, _sector, _readRecording.AsSpan(0, length));
        }
    }

    private int ReadBit(int place)
    {
        int length = _sectorDoubleDensity ? NorthStarDisk.DoubleDensityRecordedBytes : NorthStarDisk.RecordedBytes;
        if (!_readable || _writing || place < 0 || place / 8 >= length) { return 0; }
        return (_readRecording[place / 8] >> (7 - (place % 8))) & 1;
    }
}
