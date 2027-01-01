// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Machines.Pc;

/// <summary>
///  A fixed disk adapter for an IBM PC XT or a compatible, IBM's own or Western Digital's WD1002S-WX2, as its BIOS says:
///  four ports from <c>320h</c>, DMA channel 3, a BIOS at <c>C8000h</c>, and two drives.
/// </summary>
/// <remarks>
///  <para>
///   From "IBM Fixed Disk Adapter" in the <i>IBM Options and Adapters Technical Reference</i>, volume 2 (April 1984), and
///   the <i>WD1002S-WX2 Winchester Disk Controller OEM Manual</i> (July 1985), which takes its commands. The computer
///   selects the adapter, gives it a command of six bytes, moves the data through a sector's buffer, and reads a
///   completion byte, which says whether to ask for the error. The status register says whose turn it is.
///  </para>
///  <para>
///   A BIOS knows four drives by a table, and two switches or jumpers of each drive choose one; here they follow the
///   image's size. IBM's takes drive 0's from bits 2 and 3 of port <c>322h</c>. Western Digital's is the "Superbios" of
///   June 1989, which takes them from bits 0 and 1; the manual, which is of an earlier BIOS, has them as IBM does. It
///   also reads bits that neither has: 4 and 5 set for drives of 17 sectors, 6 clear for IRQ 2 and set for IRQ 5, and 7
///   clear for a computer with the AT's two DMA controllers.
///  </para>
///  <para>
///   Every drive has the times of <see cref="FixedDiskTiming"/>, and a seek takes no less than its step pulses do. The
///   manuals give no times for the controller's own work, so those are guesses.
///  </para>
///  <para>
///   Known limits: an image holds the sectors' data alone. So no sector or track is bad, also after Format Bad Track; a
///   format doesn't change the interleave; and a long write drops the ECC bytes it is given. A write to a locked image
///   is a write fault.
///  </para>
/// </remarks>
public sealed class XtFixedDiskAdapter
{
    /// <summary>
    ///  The size of the BIOS.
    /// </summary>
    public const int RomSize = 0x2000;

    private const byte InterruptBit = 0x20;
    private const byte DataRequestBit = 0x10;
    private const byte BusyBit = 0x08;
    private const byte CommandBit = 0x04;
    private const byte InputBit = 0x02;
    private const byte RequestBit = 0x01;

    private const byte InterruptEnable = 0x02;
    private const byte DataRequestEnable = 0x01;

    private const byte NoError = 0x00;
    private const byte WriteFault = 0x03;
    private const byte NotReady = 0x04;
    private const byte StillSeeking = 0x08;
    private const byte SeekError = 0x15;
    private const byte InvalidCommand = 0x20;
    private const byte IllegalAddress = 0x21;

    private const byte TestReady = 0x00;
    private const byte Recalibrate = 0x01;
    private const byte ReadStatus = 0x03;
    private const byte FormatDrive = 0x04;
    private const byte Verify = 0x05;
    private const byte FormatTrack = 0x06;
    private const byte FormatBadTrack = 0x07;
    private const byte Read = 0x08;
    private const byte Write = 0x0A;
    private const byte Seek = 0x0B;
    private const byte Initialize = 0x0C;
    private const byte ReadBurstLength = 0x0D;
    private const byte ReadBuffer = 0x0E;
    private const byte WriteBuffer = 0x0F;
    private const byte DiagnoseBuffer = 0xE0;
    private const byte DiagnoseDrive = 0xE3;
    private const byte DiagnoseController = 0xE4;
    private const byte ReadLong = 0xE5;
    private const byte WriteLong = 0xE6;

    private const int CommandSize = 6;
    private const int ParameterSize = 8;
    private const int SectorSize = 512;

    // The turns that a try to find a sector takes. Western Digital's tries ten turns, recalibrates and tries ten more.
    private const int TryTurns = 2;

    private readonly ReadOnlyMemory<byte> _rom;
    private readonly XtFixedDiskBios _bios;
    private readonly byte _interruptJumper;
    private readonly FixedDiskTiming _timing;
    private readonly int _commandTime;
    private readonly int _diagnoseTime;
    private readonly XtFixedDisk[] _drives;
    private readonly ulong[] _arrivals = new ulong[2];
    private readonly (int Cylinders, int Heads)[] _parameters = new (int, int)[2];
    private readonly byte[] _command = new byte[CommandSize];
    private readonly byte[] _buffer = new byte[SectorSize + FixedDiskCode.Size];
    private readonly byte[] _parameterBytes = new byte[ParameterSize];

    private byte[] _data = [];
    private ulong _time;
    private int _wait;
    private XtFixedDiskPhase _phase;
    private byte _mask;
    private int _place;
    private int _length;
    private int _drive;
    private int _cylinder;
    private int _head;
    private int _sector;
    private int _count;
    private byte _error;
    private bool _hasAddress;
    private bool _hasFailed;
    private bool _isTesting;
    private bool _isStarting;

    /// <summary>
    ///  Creates the adapter, with no drives.
    /// </summary>
    /// <param name="rom">Its BIOS.</param>
    /// <param name="hertz">The rate of the clock that <see cref="Advance"/> counts.</param>
    /// <param name="interruptLine">The jumper for its interrupt, IRQ 5 or 2.</param>
    /// <exception cref="ArgumentException">The BIOS is another, or the line is.</exception>
    public XtFixedDiskAdapter(ReadOnlyMemory<byte> rom, int hertz, int interruptLine = 5)
    {
        _bios = XtFixedDiskBios.Of(rom.Span);
        if (interruptLine is not (2 or 5))
        {
            throw new ArgumentOutOfRangeException(nameof(interruptLine), "The adapter interrupts on IRQ 2 or 5.");
        }

        _rom = rom;
        _interruptJumper = (byte)(interruptLine == 5 ? 0x40 : 0);
        _timing = new(hertz);
        _commandTime = hertz / 10_000;
        _diagnoseTime = _timing.Millisecond * 5;
        _drives = [new(0, _bios, (ulong)hertz, () => _time), new(1, _bios, (ulong)hertz, () => _time)];
        Reset();
    }

    /// <summary>
    ///  Gets the places for its two drives.
    /// </summary>
    public IReadOnlyList<XtFixedDisk> Drives => _drives;

    /// <summary>
    ///  Gets its BIOS.
    /// </summary>
    public ReadOnlySpan<byte> Rom => _rom.Span;

    /// <summary>
    ///  Gets the status register, port <c>321h</c>.
    /// </summary>
    public byte Status
    {
        get
        {
            int status = _phase switch
            {
                XtFixedDiskPhase.Idle => 0,

                // IBM's BIOS of 1985 takes a busy adapter right after a reset for a broken one.
                XtFixedDiskPhase.Work when _isTesting => 0,
                XtFixedDiskPhase.Command => BusyBit | CommandBit | RequestBit,
                XtFixedDiskPhase.DataIn => BusyBit | InputBit | RequestBit,
                XtFixedDiskPhase.DataOut => BusyBit | RequestBit,
                XtFixedDiskPhase.Completion => BusyBit | CommandBit | InputBit | RequestBit,
                _ => BusyBit
            };

            if (DataRequest) { status |= DataRequestBit; }
            if (Interrupt) { status |= InterruptBit; }
            return (byte)status;
        }
    }

    /// <summary>
    ///  Gets the interrupt, which waits with the completion byte.
    /// </summary>
    public bool Interrupt => _phase == XtFixedDiskPhase.Completion && (_mask & InterruptEnable) != 0;

    /// <summary>
    ///  Gets the request on DMA channel 3, which the DMA controller's acknowledge hides until the byte has moved.
    /// </summary>
    public bool DataRequest =>
        _phase is XtFixedDiskPhase.DataIn or XtFixedDiskPhase.DataOut && (_mask & DataRequestEnable) != 0;

    /// <summary>
    ///  Gets whether a command is running or has data to move.
    /// </summary>
    public bool IsBusy => _phase is XtFixedDiskPhase.Work or XtFixedDiskPhase.DataIn or XtFixedDiskPhase.DataOut;

    private XtFixedDisk Drive => _drives[_drive];

    // The switches, port 322h.
    private byte Configuration
    {
        get
        {
            int high = _drives[_bios.IsFirstDriveHigh ? 0 : 1].Switches;
            int low = _drives[_bios.IsFirstDriveHigh ? 1 : 0].Switches;
            return (byte)(0xB0 | _interruptJumper | (high << 2) | low);
        }
    }

    /// <summary>
    ///  Runs the adapter.
    /// </summary>
    /// <param name="ticks">The clocks.</param>
    public void Advance(int ticks)
    {
        _time += (uint)ticks;
        if (_phase != XtFixedDiskPhase.Work) { return; }
        _wait -= ticks;
        if (_wait <= 0) { Continue(); }
    }

    /// <summary>
    ///  Reads one of the four ports.
    /// </summary>
    /// <param name="port">The port; its low two bits count.</param>
    /// <returns>The value.</returns>
    public byte ReadPort(int port) => (port & 3) switch
    {
        0 => ReadData(),
        1 => Status,
        2 => Configuration,
        _ => 0xFF
    };

    /// <summary>
    ///  Writes one of the four ports.
    /// </summary>
    /// <param name="port">The port; its low two bits count.</param>
    /// <param name="value">The value.</param>
    public void WritePort(int port, byte value)
    {
        switch (port & 3)
        {
            case 0:
                WriteData(value);
                break;
            case 1:
                Reset();
                break;
            case 2:
                // The self-test ends when the computer selects the adapter, and a command that has begun doesn't.
                if (_phase is XtFixedDiskPhase.Idle or XtFixedDiskPhase.Command || _isTesting)
                {
                    _isTesting = false;
                    _phase = XtFixedDiskPhase.Command;
                    _place = 0;
                }

                break;
            default:
                _mask = value;
                break;
        }
    }

    /// <summary>
    ///  Reads the data register, for the processor or the DMA controller.
    /// </summary>
    /// <returns>The byte; all ones when the adapter has none.</returns>
    public byte ReadData()
    {
        switch (_phase)
        {
            case XtFixedDiskPhase.DataIn:
                byte value = _data[_place++];
                if (_place == _length) { DataMoved(); }
                return value;
            case XtFixedDiskPhase.Completion:
                _phase = XtFixedDiskPhase.Idle;
                return (byte)((_drive << 5) | (_hasFailed ? 0x02 : 0));
            default:
                return 0xFF;
        }
    }

    /// <summary>
    ///  Writes the data register, for the processor or the DMA controller.
    /// </summary>
    /// <param name="value">The byte.</param>
    public void WriteData(byte value)
    {
        switch (_phase)
        {
            case XtFixedDiskPhase.Command:
                _command[_place++] = value;
                if (_place == CommandSize)
                {
                    _isStarting = true;
                    Work(_commandTime);
                }

                break;
            case XtFixedDiskPhase.DataOut:
                _data[_place++] = value;
                if (_place == _length) { DataMoved(); }
                break;
        }
    }

    /// <summary>
    ///  Takes the channel's RESET DRV line, or a write to port <c>321h</c>.
    /// </summary>
    public void Reset()
    {
        _mask = 0;
        _error = NoError;
        _hasAddress = false;

        // The manual's example of a drive, until the BIOS gives its own.
        _parameters.AsSpan().Fill((306, 4));
        _isTesting = true;
        _isStarting = false;
        Work(_diagnoseTime);
    }

    private void Work(int time)
    {
        _phase = XtFixedDiskPhase.Work;
        _wait = time;
    }

    private void Move(XtFixedDiskPhase phase, byte[] data, int length)
    {
        _phase = phase;
        _data = data;
        _place = 0;
        _length = length;
    }

    private void Finish()
    {
        _hasFailed = false;
        _phase = XtFixedDiskPhase.Completion;
    }

    private void Fail(byte error)
    {
        _error = error;
        _hasFailed = true;
        _phase = XtFixedDiskPhase.Completion;
    }

    // The command is there, and the controller has looked at it, which takes it a while: IBM's BIOS takes a request right
    // after the last byte for an error. A command that is about a drive's sectors has its address checked first.
    private void Execute()
    {
        byte code = _command[0];
        _drive = (_command[1] >> 5) & 1;
        if (code == ReadStatus)
        {
            _parameterBytes[0] = (byte)((_hasAddress ? 0x80 : 0) | _error);
            _parameterBytes[1] = (byte)((_drive << 5) | _head);
            _parameterBytes[2] = (byte)(((_cylinder >> 2) & 0xC0) | _sector);
            _parameterBytes[3] = (byte)_cylinder;
            Move(XtFixedDiskPhase.DataIn, _parameterBytes, length: 4);
            return;
        }

        _error = NoError;
        _head = _command[1] & 0x1F;
        _sector = _command[2] & 0x3F;
        _cylinder = ((_command[2] & 0xC0) << 2) | _command[3];
        _count = _command[4] == 0 ? 256 : _command[4];
        _hasAddress = code is >= FormatDrive and <= Read or Write or Seek or ReadLong or WriteLong;
        if (_hasAddress && !IsLegal())
        {
            Fail(IllegalAddress);
            return;
        }

        if ((_hasAddress || code is TestReady or Recalibrate or DiagnoseDrive) && !Drive.IsConnected)
        {
            Fail(NotReady);
            return;
        }

        switch (code)
        {
            case TestReady when _time < _arrivals[_drive]:
                Fail(StillSeeking);
                break;
            case Recalibrate:
                Work(SeekTo(cylinder: 0, _timing.Millisecond * 3));
                break;
            case FormatDrive or FormatTrack or FormatBadTrack when _command[4] >= PcFixedDisk.SectorsPerTrack:
                Fail(InvalidCommand);
                break;
            case FormatDrive or FormatTrack or FormatBadTrack:
                _sector = 0;
                StartSector();
                break;
            case Verify or Read or ReadLong:
                StartSector();
                break;
            case Write or WriteLong:
                Move(XtFixedDiskPhase.DataOut, _buffer, TransferSize);
                break;
            case Seek:
                // The drive goes on by itself once it has its pulses, which wait for an earlier seek's end.
                int rest = Rest;
                int distance = Math.Abs(Math.Min(_cylinder, Drive.Cylinders - 1) - Drive.Cylinder);
                SeekTo(_cylinder, StepTime);
                Work(Math.Max(rest + (distance * StepTime), _commandTime));
                break;
            case Initialize:
                Move(XtFixedDiskPhase.DataOut, _parameterBytes, ParameterSize);
                break;
            case ReadBurstLength:
                // No error has been corrected.
                _parameterBytes[0] = 0;
                Move(XtFixedDiskPhase.DataIn, _parameterBytes, length: 1);
                break;
            case ReadBuffer:
                Move(XtFixedDiskPhase.DataIn, _buffer, SectorSize);
                break;
            case WriteBuffer:
                Move(XtFixedDiskPhase.DataOut, _buffer, SectorSize);
                break;
            case DiagnoseBuffer or DiagnoseController:
                Work(_diagnoseTime);
                break;
            case DiagnoseDrive:
                // A recalibration, and then a sector of every track, a turn for each.
                int time = SeekTo(cylinder: 0, _timing.Millisecond * 3);
                time += (Drive.Cylinders - 1) * _timing.Seek(1);
                time += Drive.Cylinders * Drive.Heads * _timing.Turn;
                Drive.Cylinder = Drive.Cylinders - 1;
                Work(time);
                break;
            case TestReady:
                Work(_commandTime);
                break;
            default:
                Fail(InvalidCommand);
                break;
        }
    }

    private int TransferSize => SectorSize + (_command[0] is ReadLong or WriteLong ? FixedDiskCode.Size : 0);

    // The time of a step pulse by the low three bits of the command's last byte, on a board with the WD1015-14.
    private int StepTime => (_command[5] & 7) switch
    {
        4 => _timing.Millisecond / 5,
        5 => _timing.Millisecond * 7 / 100,
        _ => _timing.Millisecond * 3
    };

    private bool IsLegal() => _cylinder < _parameters[_drive].Cylinders
        && _head < _parameters[_drive].Heads
        && _sector < PcFixedDisk.SectorsPerTrack;

    // The time until the heads are where the last seek sent them.
    private int Rest => _arrivals[_drive] > _time ? (int)(_arrivals[_drive] - _time) : 0;

    // Moves the heads, once they have come to rest, and gives the time until they are there. The drive has no cylinders
    // past its last.
    private int SeekTo(int cylinder, int stepTime)
    {
        int rest = Rest;
        int target = Math.Min(cylinder, Math.Max(Drive.Cylinders - 1, 0));
        int distance = Math.Abs(target - Drive.Cylinder);
        Drive.Cylinder = target;
        if (distance != 0)
        {
            rest += Math.Max(_timing.Seek(distance), distance * stepTime);
            _arrivals[_drive] = _time + (uint)rest;
        }

        return Math.Max(rest, _commandTime);
    }

    // Waits until the sector has gone by under the heads, or the track that is formatted. A sector that the drive
    // doesn't have takes the tries to find it.
    private void StartSector()
    {
        int seek = SeekTo(_cylinder, StepTime);
        bool isFormat = _command[0] is FormatDrive or FormatTrack or FormatBadTrack;
        if (!isFormat && Drive.Find(_cylinder, _head, _sector + 1) is null)
        {
            // Bit 7 of the command's last byte asks for no retries.
            int tries = (_command[5] & 0x80) != 0 ? 1 : 1 + _bios.Retries;
            Work(seek + (tries * TryTurns * _timing.Turn));
            return;
        }

        int latency = _timing.Latency(_time + (uint)seek, _sector);
        Work(seek + latency + (isFormat ? _timing.Turn : _timing.Sector));
    }

    // The computer has taken or given the last byte.
    private void DataMoved()
    {
        switch (_command[0])
        {
            case Read or ReadLong:
                NextSector();
                break;
            case Write or WriteLong:
                StartSector();
                break;
            case Initialize:
                _parameters[_drive] = (BinaryPrimitives.ReadUInt16BigEndian(_parameterBytes), _parameterBytes[2]);
                Finish();
                break;
            default:
                Finish();
                break;
        }
    }

    // The time that the work takes has gone by.
    private void Continue()
    {
        if (_isTesting)
        {
            // The self-test after a reset, the controller's diagnostic, ends with nothing for the computer.
            FillBuffer();
            _isTesting = false;
            _phase = XtFixedDiskPhase.Idle;
            return;
        }

        if (_isStarting)
        {
            _isStarting = false;
            Execute();
            return;
        }

        switch (_command[0])
        {
            case FormatDrive or FormatTrack or FormatBadTrack:
                Format();
                break;
            case Read or ReadLong or Write or WriteLong or Verify:
                MoveSector();
                break;
            case DiagnoseBuffer or DiagnoseController:
                FillBuffer();
                Finish();
                break;
            default:
                Finish();
                break;
        }
    }

    private void MoveSector()
    {
        // The drive's image can have been taken away meanwhile.
        if (Drive.Find(_cylinder, _head, _sector + 1) is not { } block)
        {
            Fail(Drive.IsConnected ? SeekError : NotReady);
            return;
        }

        Span<byte> data = _buffer.AsSpan(0, SectorSize);
        switch (_command[0])
        {
            case Read or ReadLong:
                Drive.Read(block, data);
                if (_command[0] == ReadLong) { FixedDiskCode.Write(_buffer); }
                Move(XtFixedDiskPhase.DataIn, _buffer, TransferSize);
                break;
            case Write or WriteLong when Drive.Media?.WriteProtected == true:
                Fail(WriteFault);
                break;
            case Write or WriteLong:
                Drive.Write(block, data);
                NextSector();
                break;
            default:
                NextSector();
                break;
        }
    }

    // Goes on to the next sector of a command, across tracks and cylinders. The address stays at the last one, but for
    // Verify, which leaves it one past.
    private void NextSector()
    {
        _count--;
        if (_count != 0 || _command[0] == Verify)
        {
            _sector++;
            if (_sector == PcFixedDisk.SectorsPerTrack) { NextTrack(); }
        }

        if (_count == 0)
        {
            Finish();
        }
        else if (!IsLegal())
        {
            Fail(IllegalAddress);
        }
        else if (_command[0] is Write or WriteLong)
        {
            Move(XtFixedDiskPhase.DataOut, _buffer, TransferSize);
        }
        else
        {
            StartSector();
        }
    }

    private void NextTrack()
    {
        _sector = 0;
        _head++;
        if (_head >= _parameters[_drive].Heads)
        {
            _head = 0;
            _cylinder++;
        }
    }

    // Writes the sector buffer in every sector of a track, and goes on to the next when the whole drive is formatted.
    // The address ends one past the last track.
    private void Format()
    {
        if (!Drive.IsConnected)
        {
            Fail(NotReady);
            return;
        }

        if (Drive.Media?.WriteProtected == true)
        {
            Fail(WriteFault);
            return;
        }

        for (int sector = 1; sector <= PcFixedDisk.SectorsPerTrack; sector++)
        {
            if (Drive.Find(_cylinder, _head, sector) is not { } block) { continue; }
            Drive.Write(block, _buffer.AsSpan(0, SectorSize));
        }

        NextTrack();
        if (_command[0] == FormatDrive && IsLegal())
        {
            StartSector();
        }
        else
        {
            Finish();
        }
    }

    // The pattern that the diagnostics leave, which a format then writes.
    private void FillBuffer()
    {
        ReadOnlySpan<byte> pattern = [0x00, 0x01, 0x02, 0x04, 0x08, 0x10, 0x20, 0x40, 0x80];
        for (int index = 0; index < SectorSize; index++) { _buffer[index] = pattern[index % pattern.Length]; }
    }
}
