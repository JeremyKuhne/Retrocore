// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  The fixed disk half of the IBM Personal Computer AT's Fixed Disk and Diskette Drive Adapter: the eight registers of
///  its task file, with two drives.
/// </summary>
/// <remarks>
///  <para>
///   From the adapter's section of IBM's <i>Technical Reference: Options and Adapters</i>, volume 2 (August 31, 1984).
///   A command names a cylinder, a head, a sector and a count, and the processor moves each sector itself, a word at a
///   time, through a buffer. It runs on the 4.77 MHz clock of <see cref="PcTiming"/>.
///  </para>
///  <para>
///   Every drive has the times of <see cref="FixedDiskTiming"/>. The disk's interleave of 3 is a choice: the manual's
///   example of a format table is of 2, and gives no other.
///  </para>
///  <para>
///   A drive with its image's own shape also takes a sector's number in the whole disk, as the drives with a controller of
///   their own that followed IBM's came to: with bit 6 of the drive and head register on, the sector, cylinder and head
///   registers hold its 28 bits, the lowest first. Retrocore's BIOS names sectors so on a disk of more heads than the
///   register's 16. IBM's controller wants a 0 in that bit. Such a drive has
///   the same times, as if of 17 sectors a track.
///  </para>
///  <para>
///   Known limits: an image holds the sectors' data alone. So no sector is bad, a format only clears a track, and a
///   long write drops the ECC bytes it is given. A write to a locked image is a write fault.
///  </para>
/// </remarks>
public sealed class AtFixedDiskAdapter
{
    private const byte Busy = 0x80;
    private const byte Ready = 0x40;
    private const byte WriteFault = 0x20;
    private const byte SeekComplete = 0x10;
    private const byte DataRequest = 0x08;
    private const byte Index = 0x02;
    private const byte ErrorBit = 0x01;

    private const byte NoErrors = 0x01;
    private const byte Aborted = 0x04;
    private const byte IdNotFound = 0x10;

    private const byte HeadSelect3 = 0x08;
    private const byte ResetFunction = 0x04;
    private const byte InterruptDisable = 0x02;

    private const byte LinearBit = 0x40;
    private const byte LongBit = 0x02;
    private const int SectorSize = 512;

    // The controller's own work on a command that moves nothing, and its self-test.
    private const int CommandClocks = PcTiming.ClockHertz / 10_000;
    private const int DiagnoseClocks = PcTiming.ClockHertz / 1000 * 5;

    private static readonly FixedDiskTiming s_timing = new(PcTiming.ClockHertz);

    private readonly AtFixedDisk[] _drives;
    private readonly Action _connected;
    private readonly byte[] _buffer = new byte[SectorSize + FixedDiskCode.Size];
    private readonly (int Heads, int Sectors)[] _parameters = [(1, 17), (1, 17)];
    private ulong _time;
    private int _wait;
    private AtFixedDiskWork _work;
    private AtFixedDiskWork _command;
    private bool _isLong;

    // Whether the command went on past cylinder 1,023, the last that the registers can name.
    private bool _isPastEnd;
    private int _place;
    private int _length;
    private byte _control;
    private byte _error = NoErrors;
    private byte _failure;
    private bool _interrupt;
    private byte _count;
    private byte _sector;
    private byte _cylinderLow;
    private byte _cylinderHigh;
    private byte _driveHead;

    /// <summary>
    ///  Creates the adapter, with no drives.
    /// </summary>
    /// <param name="connected">What to do when a drive is connected or taken away.</param>
    /// <param name="hasOwnShapes">Whether its drives have their images' own shapes, not those of IBM's table.</param>
    internal AtFixedDiskAdapter(Action connected, bool hasOwnShapes = false)
    {
        _connected = connected;
        _drives = [new(0, () => _time, Connect, hasOwnShapes), new(1, () => _time, Connect, hasOwnShapes)];
    }

    /// <summary>
    ///  Gets the places for its two drives.
    /// </summary>
    public IReadOnlyList<AtFixedDisk> Drives => _drives;

    /// <summary>
    ///  Gets interrupt 14.
    /// </summary>
    public bool Interrupt => _interrupt && (_control & InterruptDisable) == 0;

    /// <summary>
    ///  Gets the status register, with no side effect.
    /// </summary>
    public byte Status
    {
        get
        {
            if (_work != AtFixedDiskWork.None || (_control & ResetFunction) != 0) { return Busy; }
            int status = _failure;
            if (Drive.Type != 0) { status |= Ready | SeekComplete; }
            if (_length != 0) { status |= DataRequest; }
            if (Drive.Type != 0 && _time % (uint)s_timing.Turn < (uint)s_timing.Sector / 10) { status |= Index; }
            return (byte)status;
        }
    }

    /// <summary>
    ///  Gets or sets whether everything that the controller does takes as long as a command that moves nothing: the
    ///  disks' turns, the heads' moves and its own test.
    /// </summary>
    internal bool IsQuick { get; set; }

    /// <summary>
    ///  Gets whether a command is running or has data to move.
    /// </summary>
    public bool IsBusy => _work != AtFixedDiskWork.None || _length != 0;

    private AtFixedDisk Drive => _drives[(_driveHead >> 4) & 1];

    // Heads 8 to 15 take a bit of the fixed disk register too.
    private int Head => _driveHead & ((_control & HeadSelect3) != 0 ? 0x0F : 0x07);

    private int Cylinder => IsLinear
        ? Math.Min(Linear / (Drive.Heads * Drive.Sectors), Drive.Cylinders)
        : ((_cylinderHigh & 3) << 8) | _cylinderLow;

    // Whether the registers hold a sector's number in the whole disk, and that number.
    private bool IsLinear => (_driveHead & LinearBit) != 0 && Drive is { HasOwnShape: true, IsConnected: true };

    private int Linear
    {
        get => ((_driveHead & 0x0F) << 24) | (_cylinderHigh << 16) | (_cylinderLow << 8) | _sector;
        set
        {
            _sector = (byte)value;
            _cylinderLow = (byte)(value >> 8);
            _cylinderHigh = (byte)(value >> 16);
            _driveHead = (byte)((_driveHead & 0xF0) | ((value >> 24) & 0x0F));
        }
    }

    /// <summary>
    ///  Runs the adapter.
    /// </summary>
    /// <param name="clocks">The clocks.</param>
    internal void Advance(int clocks)
    {
        _time += (uint)clocks;
        if (_work == AtFixedDiskWork.None) { return; }
        _wait -= clocks;
        if (_wait <= 0) { Continue(); }
    }

    /// <summary>
    ///  Reads one of the ports <c>1F0h</c> to <c>1F7h</c>.
    /// </summary>
    /// <param name="port">The port; its low three bits count.</param>
    /// <returns>The value.</returns>
    internal byte ReadPort(int port)
    {
        // Reading the status takes the interrupt away, also when the controller is busy with the next sector: the BIOS
        // reads it right after a sector's last word. While the controller is busy, every register reads as the status,
        // but for a word of the data register, which has none then.
        if ((port & 7) == 7) { _interrupt = false; }
        if ((Status & Busy) != 0) { return Busy; }
        switch (port & 7)
        {
            case 0:
                return (byte)ReadData(isWord: false);
            case 1:
                return _error;
            case 2:
                return _count;
            case 3:
                return _sector;
            case 4:
                return _cylinderLow;
            case 5:
                return _cylinderHigh;
            case 6:
                return _driveHead;
            default:
                return Status;
        }
    }

    /// <summary>
    ///  Writes one of the ports <c>1F0h</c> to <c>1F7h</c>.
    /// </summary>
    /// <param name="port">The port; its low three bits count.</param>
    /// <param name="value">The value.</param>
    internal void WritePort(int port, byte value)
    {
        if ((Status & Busy) != 0) { return; }
        switch (port & 7)
        {
            case 0:
                WriteData(value, isWord: false);
                break;
            case 1:
                // The write precompensation's cylinder changes nothing that an image holds.
                break;
            case 2:
                _count = value;
                break;
            case 3:
                _sector = value;
                break;
            case 4:
                _cylinderLow = value;
                break;
            case 5:
                _cylinderHigh = value;
                break;
            case 6:
                _driveHead = value;
                break;
            case 7:
                Command(value);
                break;
        }
    }

    /// <summary>
    ///  Reads the data register: a word of the sector, or one of its ECC bytes.
    /// </summary>
    /// <param name="isWord">Whether the processor reads a word. A byte is a sector's word's low one.</param>
    /// <returns>The value; all ones when the controller has no data.</returns>
    internal ushort ReadData(bool isWord)
    {
        if (_length == 0 || _command != AtFixedDiskWork.Read) { return 0xFFFF; }
        ushort value = _buffer[_place];
        if (_place >= SectorSize)
        {
            _place++;
            value |= 0xFF00;
        }
        else
        {
            if (isWord) { value |= (ushort)(_buffer[_place + 1] << 8); }
            _place += 2;
        }

        if (_place < _length) { return value; }
        _length = 0;
        if (Next()) { StartSector(AtFixedDiskWork.Read); }
        return value;
    }

    /// <summary>
    ///  Writes the data register.
    /// </summary>
    /// <param name="value">The value.</param>
    /// <param name="isWord">Whether the processor writes a word.</param>
    internal void WriteData(ushort value, bool isWord)
    {
        if (_length == 0 || _command is not (AtFixedDiskWork.Write or AtFixedDiskWork.Format)) { return; }
        _buffer[_place] = (byte)value;
        if (_place >= SectorSize)
        {
            _place++;
        }
        else
        {
            _buffer[_place + 1] = (byte)(isWord ? value >> 8 : 0xFF);
            _place += 2;
        }

        if (_place < _length) { return; }
        _length = 0;
        StartSector(_command);
    }

    /// <summary>
    ///  Writes the fixed disk register, port <c>3F6h</c>.
    /// </summary>
    /// <param name="value">The value.</param>
    internal void WriteControl(byte value)
    {
        bool wasReset = (_control & ResetFunction) != 0;
        _control = value;
        if ((value & ResetFunction) != 0)
        {
            Stop();
        }
        else if (wasReset)
        {
            Start(AtFixedDiskWork.SelfTest, DiagnoseClocks);
        }
    }

    /// <summary>
    ///  Takes the channel's RESET DRV line.
    /// </summary>
    internal void Reset()
    {
        _control = 0;
        Stop();
        Start(AtFixedDiskWork.SelfTest, DiagnoseClocks);
    }

    // A command ends when the disk of the selected drive is changed.
    private void Connect(AtFixedDisk drive)
    {
        bool isRunning = _length != 0 || _work is not (AtFixedDiskWork.None or AtFixedDiskWork.SelfTest);
        if (isRunning && drive == Drive)
        {
            Stop();
            Fail(Aborted);
        }

        _connected();
    }

    private void Stop()
    {
        _work = _command = AtFixedDiskWork.None;
        _length = 0;
        _failure = 0;
        _interrupt = false;
    }

    private void Start(AtFixedDiskWork work, int clocks)
    {
        _work = work;
        _wait = IsQuick ? Math.Min(clocks, CommandClocks) : clocks;
    }

    private void Command(byte value)
    {
        Stop();
        _error = 0;
        _isPastEnd = false;
        if (value == 0x90)
        {
            _command = AtFixedDiskWork.SelfTest;
            Start(AtFixedDiskWork.SelfTest, DiagnoseClocks);
            return;
        }

        if (value == 0x91)
        {
            // The drive and head register has the last head's number.
            _parameters[(_driveHead >> 4) & 1] = ((_driveHead & 0x0F) + 1, _count);
            Start(AtFixedDiskWork.Finish, CommandClocks);
            return;
        }

        _command = (value >> 4) switch
        {
            1 or 7 => AtFixedDiskWork.Seek,
            2 when (value & 0x0C) == 0 => AtFixedDiskWork.Read,
            3 when (value & 0x0C) == 0 => AtFixedDiskWork.Write,
            4 when (value & 0x0E) == 0 => AtFixedDiskWork.Verify,
            5 when (value & 0x0F) == 0 => AtFixedDiskWork.Format,
            _ => AtFixedDiskWork.None
        };

        if (_command == AtFixedDiskWork.None || Drive.Type == 0)
        {
            Fail(Aborted);
            return;
        }

        _isLong = _command is AtFixedDiskWork.Read or AtFixedDiskWork.Write && (value & LongBit) != 0;
        switch (_command)
        {
            case AtFixedDiskWork.Seek:
                Start(AtFixedDiskWork.Finish, SeekTo((value >> 4) == 1 ? 0 : Cylinder));
                break;
            case AtFixedDiskWork.Read or AtFixedDiskWork.Verify:
                StartSector(_command);
                break;
            default:
                // The processor fills the buffer first, with no interrupt to ask for it.
                AskForData();
                break;
        }
    }

    private void AskForData()
    {
        _place = 0;
        _length = SectorSize + (_isLong ? FixedDiskCode.Size : 0);
    }

    // Moves the heads, and gives the time that takes. The drive has no cylinders past its last.
    private int SeekTo(int cylinder)
    {
        int distance = Math.Abs(cylinder - Drive.Cylinder);
        Drive.Cylinder = Math.Min(cylinder, Math.Max(Drive.Cylinders - 1, 0));
        return distance == 0 ? CommandClocks : s_timing.Seek(distance);
    }

    // Waits until the sector has gone by under the heads, after a seek if it is on another cylinder. A format begins at
    // the index and takes a turn.
    private void StartSector(AtFixedDiskWork work)
    {
        int seek = Cylinder == Drive.Cylinder ? 0 : SeekTo(Cylinder);
        int number = IsLinear ? (Linear % Drive.Sectors) + 1 : _sector;
        int sector = work == AtFixedDiskWork.Format ? 0 : number + AtFixedDisk.SectorsPerTrack - 1;
        int latency = s_timing.Latency(_time + (uint)seek, sector);
        Start(work, seek + latency + (work == AtFixedDiskWork.Format ? s_timing.Turn : s_timing.Sector));
    }

    private void Fail(byte error, byte status = 0)
    {
        _error = error;
        _failure = (byte)(status | ErrorBit);
        _length = 0;
        Start(AtFixedDiskWork.Finish, CommandClocks);
    }

    private void Continue()
    {
        AtFixedDiskWork work = _work;
        _work = AtFixedDiskWork.None;
        switch (work)
        {
            case AtFixedDiskWork.SelfTest:
                // A diagnose ends with an interrupt, and a reset with none.
                _error = NoErrors;
                _interrupt = _command == AtFixedDiskWork.SelfTest;
                break;
            case AtFixedDiskWork.Finish:
                _interrupt = true;
                break;
            case AtFixedDiskWork.Format:
                ContinueFormat();
                break;
            default:
                ContinueSector(work);
                break;
        }
    }

    private void ContinueSector(AtFixedDiskWork work)
    {
        if (FindSector() is not { } block)
        {
            Fail(IdNotFound);
            return;
        }

        switch (work)
        {
            case AtFixedDiskWork.Read:
                Drive.Read(block, _buffer.AsSpan(0, SectorSize));
                if (_isLong) { FixedDiskCode.Write(_buffer); }
                AskForData();
                _interrupt = true;
                break;
            case AtFixedDiskWork.Verify:
                if (Next()) { StartSector(AtFixedDiskWork.Verify); } else { _interrupt = true; }
                break;
            default:
                if (Drive.Media?.WriteProtected == true)
                {
                    Fail(Aborted, WriteFault);
                    return;
                }

                Drive.Write(block, _buffer.AsSpan(0, SectorSize));
                _interrupt = true;
                if (Next()) { AskForData(); }
                break;
        }
    }

    private void ContinueFormat()
    {
        if (Drive.Media?.WriteProtected == true)
        {
            Fail(Aborted, WriteFault);
            return;
        }

        byte[] empty = new byte[SectorSize];
        int head = IsLinear ? Linear / Drive.Sectors % Drive.Heads : Head;
        for (int sector = 1; sector <= Drive.Sectors; sector++)
        {
            if (Drive.Find(Cylinder, head, sector) is { } block) { Drive.Write(block, empty); }
        }

        _interrupt = true;
    }

    private uint? FindSector()
    {
        if (!IsLinear) { return _isPastEnd ? null : Drive.Find(Cylinder, Head, _sector); }
        long most = Math.Min(Drive.BlockCount, (long)Drive.Cylinders * Drive.Heads * Drive.Sectors);
        return Linear < most ? (uint)Linear : null;
    }

    // Counts a sector and goes on to the next, across tracks and cylinders as the drive's parameters have them. The
    // registers stay at the last one.
    private bool Next()
    {
        _count--;
        if (_count == 0) { return false; }
        if (IsLinear)
        {
            Linear++;
            return true;
        }

        (int heads, int sectors) = _parameters[(_driveHead >> 4) & 1];
        if (_sector != sectors)
        {
            _sector++;
            return true;
        }

        _sector = 1;
        int head = (_driveHead & 0x0F) + 1;
        if (head >= heads)
        {
            head = 0;
            int cylinder = Cylinder + 1;
            _cylinderLow = (byte)cylinder;
            _cylinderHigh = (byte)(cylinder >> 8);
            _isPastEnd = cylinder > 1023;
        }

        _driveHead = (byte)((_driveHead & 0xF0) | head);
        return true;
    }
}
