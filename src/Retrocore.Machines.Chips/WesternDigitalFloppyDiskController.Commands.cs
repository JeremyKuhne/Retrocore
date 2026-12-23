// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Floppy;

namespace Retrocore.Machines.Chips;

public sealed partial class WesternDigitalFloppyDiskController
{
    // Step rates in milliseconds, by the command's low two bits: the FD1771's at 2 MHz (FD1771 manual, Table 1),
    // doubled for one at 1 MHz.
    private static readonly int[] s_stepRates1771 = [6, 6, 10, 20];
    private static readonly int[] s_stepRates1791 = [6, 12, 20, 30];

    private int _direction = 1;

    // The state of a 32-bit xorshift generator, never 0.
    private uint _noise = 0x1771_2793;

    // The gap between an ID field and its data, and the bytes of a data field after the data (its CRC).
    private const int IdToDataBytes = 30;
    private const int CrcBytes = 2;

    /// <summary>
    ///  Pulses the chip's master reset: the command running stops, the sector register takes 1, and the chip starts a
    ///  Restore (<c>$03</c>), whether or not a drive is ready, which a program that wants its own first command ends with a
    ///  force interrupt (FD179X-02 data sheet, pin 19). A WD1772's reset runs no command: it stops
    ///  the one running and the motors, and clears the status and the interrupt request.
    /// </summary>
    public void Reset()
    {
        Settle();
        _phase = Phase.Idle;
        _trackBytes = null;
        _status = 0;
        if (_wd1772)
        {
            _motorHeld = _spunUp = _interruptLatched = _request = InterruptRequest = false;
            _motorCycles = 0;
            _typeOne = true;
            return;
        }

        Sector = 1;
        if (_sideSelectOutput) { Side = 0; }
        Command(0x03);
    }

    private void Command(byte value)
    {
        if ((value & 0xF0) == 0xD0)
        {
            if (_wd1772)
            {
                ForceInterruptWd1772(value);
                return;
            }

            if (IsBusy)
            {
                // A write track cut short leaves what it wrote; the 810 ends each track this way after its last sector.
                if (_phase == Phase.WritingTrack) { CommitTrack(); }
                _phase = Phase.Idle;
                _status &= unchecked((byte)~Busy);
            }
            else
            {
                _typeOne = true;
            }

            _request = false;
            InterruptRequest = (value & 0x08) != 0;
            return;
        }

        if (IsBusy) { return; }
        _command = value;
        _status = Busy;
        _request = false;
        InterruptRequest = _interruptLatched;
        _typeOne = (value & 0x80) == 0;
        if (_wd1772 && StartMotor())
        {
            _indexPulses = 0;
            _phase = Phase.SpinningUp;
            return;
        }

        Begin();
    }

    // Starts on the command, once a WD1772's motors are up to speed.
    private void Begin()
    {
        byte value = _command;
        if (_typeOne)
        {
            // The h bit loads the head as the command starts, the V bit once the steps are done.
            if ((value & 0x08) != 0) { _status |= HeadLoaded; }
            StartStep();
            _wait += SyncCycles;
            return;
        }

        // A WD2795 or WD2797 updates its side select output as a Type II or III command starts.
        if (_sideSelectOutput) { Side = (value >> 1) & 1; }

        if (!Ready)
        {
            _status = NotReady;
            Refuse();
            return;
        }

        bool write = (value & 0xE0) == 0xA0 || (value & 0xF0) == 0xF0;
        if (write && !_wd1772 && Current?.IsWriteProtected == true)
        {
            _status = WriteProtect;
            Refuse();
            return;
        }

        // The E bit adds the head-load delay (SettleCycles). Write track asks for its first byte at once, delay or
        // not; writing starts at the index pulse once it's there.
        _wait = ((value & 0x04) != 0 ? SettleCycles : 1) + SyncCycles;
        _phase = Phase.Delaying;
        if ((value & 0xF0) == 0xF0 && !_wd1772) { _request = true; }
    }

    private void StartStep()
    {
        // A WD1772 with no drive selected never sees track 0, and gives a Restore up after 255 steps.
        int cylinder = _selected >= 0 ? _cylinders[_selected] : _wd1772 ? 255 : 0;
        switch (_command >> 4)
        {
            case 0:
                // Restore steps out to track 0. With no track 0 sensor, or a head it doesn't step, it gives up after 255
                // steps.
                _direction = -1;
                _steps = _sensorsWired ? cylinder : TrackZero ? 0 : 255;
                if ((_sensorsWired && !(_wd1772 && _selected < 0)) || TrackZero) { Track = 0; }
                break;
            case 1:
                _direction = Data > Track ? 1 : -1;
                _steps = Math.Abs(Data - Track);
                Track = Data;
                break;
            default:
                if ((_command & 0x40) != 0) { _direction = (_command & 0x20) != 0 ? -1 : 1; }
                _steps = 1;

                // The u bit updates the track register.
                if ((_command & 0x10) != 0) { Track = (byte)(Track + _direction); }
                break;
        }

        // Before each step out the chip looks for track 0: there it steps no further and clears the track register, even
        // in a seek to another track (the Type I command flow in the data sheets).
        if (_direction < 0 && _sensorsWired && _selected >= 0 && _steps > cylinder)
        {
            _steps = cylinder;
            Track = 0;
        }

        _wait = StepCycles();
        _phase = Phase.Stepping;
        if (_steps == 0) { _wait = 1; }
    }

    private int StepCycles()
    {
        if (StepRates is { } rates) { return rates[_command & 3] * _cyclesPerMillisecond / Speed; }
        if (_wd1772) { return s_stepRates1772[_command & 3] * _cyclesPerMillisecond / Speed; }
        int rate = Is179x ? s_stepRates1791[_command & 3] : s_stepRates1771[_command & 3] * (_fd1771At1Megahertz ? 2 : 1);
        return rate * _cyclesPerMillisecond / (_eightInch ? 2 : 1);
    }

    private void Run()
    {
        if (_wait > 0 && --_wait > 0) { return; }
        switch (_phase)
        {
            case Phase.Stepping:
                if (_steps > 0)
                {
                    if (_selected >= 0 && _sensorsWired)
                    {
                        _cylinders[_selected] = Math.Clamp(_cylinders[_selected] + _direction, 0, LastCylinder);
                    }

                    if (--_steps > 0)
                    {
                        _wait = StepCycles();
                        return;
                    }
                }

                // A Restore that never found track 0 ends with Seek Error, unverified.
                if ((_command >> 4) == 0 && !TrackZero && (!_sensorsWired || (_wd1772 && _selected < 0)))
                {
                    // A WD1772 sets the bit only if the command asks for a verify.
                    if (!_wd1772 || (_command & 0x04) != 0) { _status |= SeekError; }
                    Finish();
                    return;
                }

                // The V bit verifies the track; h and V load the head.
                if ((_command & 0x0C) != 0) { _status |= HeadLoaded; }
                if ((_command & 0x04) != 0)
                {
                    _wait = SettleCycles;
                    _phase = _wd1772 ? Phase.Settling : Phase.Verifying;
                    return;
                }

                Finish();
                return;
            case Phase.Settling:
                // A WD1772 counts the verify's turns once the head has settled.
                _indexPulses = 0;
                _phase = Phase.Verifying;
                return;
            case Phase.Verifying:
                // With READY tied true, the search for the track's ID fields waits for the disk to turn.
                if (_readyTied && !Turning) { return; }
                if (!Ready || Current is not { } disk || !HasTrack(disk))
                {
                    // A WD1772 looks for the track for five turns.
                    if (_wd1772 && _indexPulses < 5) { return; }
                    _status |= SeekError;
                }

                Finish();
                return;
            case Phase.SpinningUp:
                if (_indexPulses < SpinUpPulses) { return; }
                _spunUp = true;
                Begin();
                return;
            case Phase.InterruptingAtIndex:
                if (_indexPulses == 0) { return; }
                _indexPulses = 0;
                InterruptRequest = true;
                return;
            case Phase.Delaying:
                // A WD1772 looks at the write protect line after the delay, and only then asks a write track's data.
                if (_wd1772 && ((_command & 0xE0) == 0xA0 || (_command & 0xF0) == 0xF0))
                {
                    if (Current?.IsWriteProtected == true)
                    {
                        _status |= WriteProtect;
                        Finish();
                        return;
                    }

                    if ((_command & 0xF0) == 0xF0) { _request = true; }
                }

                _indexPulses = 0;
                _phase = (_command & 0xF0) is 0xE0 or 0xF0 ? Phase.AwaitingIndex : Phase.Searching;
                return;
            case Phase.Searching:
                Search();
                return;
            case Phase.Reading:
                ReadByte();
                return;
            case Phase.Writing:
                WriteByte();
                return;
            case Phase.AwaitingIndex:
                AwaitIndex();
                return;
            case Phase.WritingTrack:
                WriteTrackByte();
                return;
            case Phase.Refusing:
                Finish();
                return;
        }
    }

    // The head's track, but none of it to a WD1772 whose clock isn't the one it was written with.
    private IReadOnlyList<FloppySector> SectorsUnderHead(FloppyDisk disk)
    {
        IReadOnlyList<FloppySector> sectors = disk.Track(_cylinders[_selected], Side);

        // Sectors with places of their own can share them, so their lengths don't tell the density. It is always double.
        if (!_wd1772 || sectors.Count == 0) { return sectors; }
        if (sectors[0].Angle is not null) { return IsHighDensity ? [] : sectors; }
        int length = 0;
        foreach (FloppySector sector in sectors) { length += sector.Data.Length; }
        return length > MostDoubleDensityData == IsHighDensity ? sectors : [];
    }

    // Whether the head's track has an ID field for the track register in the selected density.
    private bool HasTrack(FloppyDisk disk)
    {
        foreach (FloppySector sector in SectorsUnderHead(disk))
        {
            if (sector.Track == Track && sector.DoubleDensity == _doubleDensity && !sector.IdCrcError) { return true; }
        }

        return false;
    }

    // Waits for the next ID field: any for read address, else the one the track and sector registers name.
    private void Search()
    {
        if (_readyTied && !Turning) { return; }
        if (!Ready || _selected < 0)
        {
            _status |= NotReady;
            Finish();
            return;
        }

        if (_indexPulses >= (Is179x ? 5 : 2))
        {
            _status |= SeekError;
            Finish();
            return;
        }

        // Only a controller whose sensors are not wired gets here with no disk; it searches until it times out.
        if (Current is not { } disk) { return; }

        IReadOnlyList<FloppySector> sectors = SectorsUnderHead(disk);
        if (Passing(sectors) is not { } sector) { return; }
        if (sector.DoubleDensity != _doubleDensity) { return; }
        bool address = (_command & 0xF0) == 0xC0;
        if (!address && (sector.Track != Track || sector.Sector != Sector)) { return; }
        if (!address && _sideSelectOutput && sector.Side != Side) { return; }

        if (!address)
        {
            // An ID field with a bad CRC isn't the sector's, but the search remembers it until it finds a good one.
            if (sector.IdCrcError)
            {
                _status |= CrcError;
                return;
            }

            // A read of an ID field with no data field after it goes on searching.
            if (!sector.HasData && (_command & 0xE0) == 0x80) { return; }
            _status &= unchecked((byte)~CrcError);
        }

        _sector = sector;
        _sectorDisk = disk;
        _position = 0;
        if (address)
        {
            ushort crc = IdCrc(sector);
            _buffer = [sector.Track, sector.Side, sector.Sector, sector.SizeCode, (byte)(crc >> 8), (byte)crc];
            if (sector.IdCrcError) { _status |= CrcError; }
            Sector = sector.Track;
            _wait = ByteCycles;
            _phase = Phase.Reading;
            return;
        }

        _wait = IdToDataBytes * ByteCycles;
        if ((_command & 0xE0) == 0xA0)
        {
            _buffer = new byte[Length(sector)];
            _request = true;
            _phase = Phase.Writing;
            return;
        }

        // Past the end of a field shorter than the command takes come its CRC and the gap; the gap's bytes stand for both.
        _buffer = new byte[Length(sector)];
        _buffer.AsSpan().Fill(_doubleDensity ? (byte)0x4E : (byte)0xFF);
        ReadData(sector).AsSpan(0, Math.Min(_buffer.Length, sector.Data.Length)).CopyTo(_buffer);
        _phase = Phase.Reading;
    }

    // The sector whose ID field starts to pass the head now, or null.
    private FloppySector? Passing(IReadOnlyList<FloppySector> sectors)
    {
        if (sectors.Count == 0) { return null; }
        if (sectors[0].Angle is not null)
        {
            // The image says where each ID field is.
            foreach (FloppySector sector in sectors)
            {
                if (sector.Angle is { } angle && (long)(angle * _rotationCycles) == _rotation) { return sector; }
            }

            return null;
        }

        int spacing;
        long offset;
        if (SectorLayout is { } layout)
        {
            // The ID fields are where the format puts them, a sector's bytes apart from the first.
            spacing = layout.Pitch * ByteCycles;
            offset = _rotation - (layout.FirstId * ByteCycles);
        }
        else
        {
            spacing = (_rotationCycles - _indexPulseCycles) / sectors.Count;
            offset = _rotation - _indexPulseCycles;
        }

        return offset < 0 || offset % spacing != 0 || offset / spacing >= sectors.Count ? null : sectors[(int)(offset / spacing)];
    }

    // A sector's data as it reads this time: any weakly recorded part of it, and its random bits, are noise.
    private byte[] ReadData(FloppySector sector)
    {
        byte[] data = sector.Data.ToArray();
        for (int index = sector.WeakOffset ?? data.Length; index < data.Length; index++) { data[index] = NextNoise(); }
        ReadOnlySpan<byte> random = sector.RandomBits.Span;
        for (int index = 0; index < random.Length; index++)
        {
            byte bits = random[index];
            if (bits != 0) { data[index] = (byte)((data[index] & ~bits) | (NextNoise() & bits)); }
        }

        return data;
    }

    private byte NextNoise()
    {
        _noise ^= _noise << 13;
        _noise ^= _noise >> 17;
        _noise ^= _noise << 5;
        return (byte)(_noise >> 24);
    }

    // The cycles until the byte after one of those read: as long as the image says that the sector's data took, or its
    // track's bytes spread over the turn, and otherwise the density's.
    private int ByteCyclesAt(int index)
    {
        if (_sector is null)
        {
            // A track read from its image has as many bytes as were read of it, more or fewer than a usual track's.
            return (_command & 0xF0) == 0xE0 && !TrackImage.IsEmpty
                ? Share(_rotationCycles, _buffer.Length, index)
                : ByteCycles;
        }

        if ((_command & 0xF0) == 0xC0) { return ByteCycles; }
        if (_sector.BlockTimes is { IsEmpty: false } times && index / FloppySector.BlockLength < times.Length)
        {
            // A count of 127 is the usual 512 µs, 128 units of 4 µs.
            int units = times.Span[index / FloppySector.BlockLength] + 1;
            return Share(units * 4L * _cyclesPerMillisecond / 1000, FloppySector.BlockLength, index % FloppySector.BlockLength);
        }

        return _sector.ReadTime is { } time && index < _sector.Data.Length
            ? Share((long)time * _cyclesPerMillisecond / 1000, _sector.Data.Length, index)
            : ByteCycles;
    }

    // One of some equal parts of a time, in whole cycles that add up to it.
    private static int Share(long cycles, int parts, int index) =>
        (int)Math.Max(1, (cycles * (index + 1) / parts) - (cycles * index / parts));

    // The bytes a sector command moves: the sector's, or on a WD2795 or WD2797 what its L flag makes of the ID field's
    // length code.
    private int Length(FloppySector sector) => _sideSelectOutput
        ? 128 << (((_command & 0x08) != 0 ? sector.SizeCode : sector.SizeCode + 1) & 3)
        : sector.Data.Length;

    private void ReadByte()
    {
        if (_position < _buffer.Length)
        {
            if (_request) { _status |= TrackZeroOrLost; }
            Data = _buffer[_position++];
            _request = true;
            _wait = ByteCyclesAt(_position - 1);
            return;
        }

        // The data's CRC passes, then the command ends, or a multiple-sector read goes on to the next sector.
        bool address = (_command & 0xF0) == 0xC0;
        if (!address && _sector is { } sector)
        {
            _status |= Is179x
                ? (sector.DataAddressMark == 0xFB ? (byte)0 : HeadLoaded)
                : (byte)((0xFB - sector.DataAddressMark) << 5);

            // The CRC read is the field's only when the command took the field's length, and noise has no CRC.
            if (sector.CrcError || sector.WeakOffset is not null || _buffer.Length != sector.Data.Length)
            {
                _status |= CrcError;
            }
        }

        bool multiple = !address && _sector is not null && (_command & 0x10) != 0;
        if (multiple && (_status & CrcError) == 0)
        {
            Sector++;
            _indexPulses = 0;
            _phase = Phase.Searching;
            _wait = CrcBytes * ByteCycles;
            return;
        }

        // A last byte that nobody read still asks for it: the status shows the request with the command done, as the 1050's
        // does after a long sector (Altirra Hardware Reference Manual, table 54). A WD1772's is dropped, as no source here says
        // what it does.
        bool unread = _request && !_wd1772;
        Finish();
        _request = unread;
    }

    // The first byte must be in the data register when the data field starts, or the write ends with lost data.
    private void WriteByte()
    {
        if (_request)
        {
            _status |= TrackZeroOrLost;
            if (_position == 0)
            {
                Finish();
                return;
            }
        }

        _buffer[_position++] = _request ? (byte)0 : Data;
        if (_position < _buffer.Length)
        {
            _request = true;
            _wait = ByteCycles;
            return;
        }

        // A drive selected or a disk changed during the write leaves the sector's disk out from under the head,
        // unwritten, and a drive does not write a protected disk, which one selected after the command may hold.
        if (_sector is { } sector
            && _sectorDisk is { IsWriteProtected: false } disk
            && ReferenceEquals(disk, Current))
        {
            // The FD1771 writes the mark its a1 a0 bits select; the WD1791's a0 selects $F8.
            byte mark = Is179x
                ? ((_command & 1) != 0 ? (byte)0xF8 : (byte)0xFB)
                : (byte)(0xFB - (_command & 3));

            // A write of another length than the field's leaves a field whose CRC is not where the ID puts it. The disk
            // keeps the bytes that fit; what a longer one writes over past them, the next ID field, it does not lose.
            byte[] data = _buffer;
            if (_buffer.Length != sector.Data.Length)
            {
                data = sector.Data.ToArray();
                _buffer.AsSpan(0, Math.Min(_buffer.Length, data.Length)).CopyTo(data);
            }

            disk.Write(sector, data, mark, crcError: data != _buffer);
        }

        if ((_command & 0x10) != 0)
        {
            Sector++;
            _indexPulses = 0;
            _phase = Phase.Searching;
            _wait = CrcBytes * ByteCycles;
            return;
        }

        Finish();
    }

    // Read track streams the whole track from the index hole; write track takes it from the program.
    private void AwaitIndex()
    {
        if (!Ready || _indexPulses == 0) { return; }
        _position = 0;
        if ((_command & 0xF0) == 0xE0)
        {
            _buffer = RawTrack();
            _sector = null;
            _sectorDisk = null;
            _wait = ByteCycles;
            _phase = Phase.Reading;
            return;
        }

        // A first byte not loaded by the index pulse ends the command with lost data.
        if (_request)
        {
            _status |= TrackZeroOrLost;
            Finish();
            return;
        }

        _trackBytes = [];
        _indexPulses = 0;
        _wait = ByteCycles;
        _phase = Phase.WritingTrack;
    }

    private void WriteTrackByte()
    {
        if (_trackBytes is null) { return; }
        if (_indexPulses > 0)
        {
            CommitTrack();
            Finish();
            return;
        }

        if (_request) { _status |= TrackZeroOrLost; }
        _trackBytes.Add(_request ? (byte)0 : Data);
        _request = true;
        _wait = ByteCycles;
    }

    // The track takes the sectors written to it.
    private void CommitTrack()
    {
        if (_trackBytes is not null && _selected >= 0 && Current is { IsWriteProtected: false } disk)
        {
            disk.Format(_cylinders[_selected], Side, ParseTrack(_trackBytes, _doubleDensity));
        }

        _trackBytes = null;
    }

    // Ends a command at once with its status, or on a WD1770 once the sync delay has passed with busy showing.
    private void Refuse()
    {
        if (SyncCycles == 0)
        {
            Finish();
            return;
        }

        _status |= Busy;
        _wait = SyncCycles;
        _phase = Phase.Refusing;
    }

    private void Finish()
    {
        _status &= unchecked((byte)~Busy);
        _request = false;
        _phase = Phase.Idle;
        _wait = 0;
        InterruptRequest = true;
        if (_wd1772) { TimeMotor(MotorOffPulses); }
    }
}
