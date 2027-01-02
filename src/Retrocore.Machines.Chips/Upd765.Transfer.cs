// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Floppy;

namespace Retrocore.Machines.Chips;

public sealed partial class Upd765
{
    private const byte DataMark = 0xFB;
    private const byte DeletedMark = 0xF8;
    private const int CrcBytes = 2;

    // The part of a turn before the first ID field, for a disk whose image doesn't say: the 162 bytes that the
    // double-density format puts there, of 6250.
    private const double FirstSector = 162.0 / 6250;

    // The byte on its way between the disk and the program: whether the controller asks for it to be moved, and whether
    // one the program gave waits to be used.
    private byte _data;
    private bool _request;
    private bool _supplied;

    // Whether the terminal count has come.
    private bool _terminated;

    private byte _status0;
    private byte _status1;
    private byte _status2;

    // The ID the command looks for.
    private byte _cylinderNumber;
    private byte _headNumber;
    private byte _sectorNumber;
    private byte _sizeNumber;

    // Whether the head is loaded, on which unit, and when it unloads.
    private bool _isLoaded;
    private int _loadedUnit;
    private long _unloadsAt;

    // Where the disk was when it was last looked at, the index holes since the search began, and whether an ID field's
    // mark has been seen.
    private double? _position;
    private int _indexPulses;
    private bool _markSeen;

    // The sector being moved, its bytes, how many of them have passed, how many the program has, and when they began.
    private FloppySector? _sector;
    private byte[] _buffer = [];
    private int _passed;
    private int _moved;
    private long _dataStart;
    private int _sectorsRead;

    // Whether every byte of the sector so far equals the program's in a scan, and is as the scan looks for.
    private bool _isEqual;
    private bool _isSatisfied;

    private uint _noise = SectorNoise.Seed;

    // Whether what passes is the sector's data at the length that all of its size code's bits give.
    private bool _isLong;

    // The bytes from the first of an ID field to the first of its data: the ID and its CRC, gap 2, the sync and the mark.
    private int IdToData => IsMfm ? 4 + CrcBytes + 22 + 12 + 4 : 4 + CrcBytes + 11 + 6 + 1;

    private void StartTransfer()
    {
        _status0 = (byte)(Unit | (Head << 2));
        _status1 = _status2 = 0;
        _request = _supplied = _terminated = false;
        _sector = null;
        if (_operation is not (Operation.ReadId or Operation.Format))
        {
            _cylinderNumber = _command[2];
            _headNumber = _command[3];
            _sectorNumber = _command[4];
            _sizeNumber = _command[5];
        }

        IUpd765Drive? drive = _board.Drive(Unit);
        if (!_board.IsReady(Unit) || (Head == 1 && drive?.IsTwoSided == false))
        {
            _status0 |= NotReady;
            Fail();
            return;
        }

        if (IsWrite && drive?.IsWriteProtected == true)
        {
            Fail(NotWritable);
            return;
        }

        bool loaded = _isLoaded && _loadedUnit == Unit && Time < _unloadsAt;
        _isLoaded = true;
        _loadedUnit = Unit;
        _phase = Phase.Loading;
        Wait(loaded ? 0 : CanSkipWaits && SkipsWaits ? ByteTicks(1) : Milliseconds(_loadTime));
    }

    private void RunPhase()
    {
        switch (_phase)
        {
            case Phase.Loading:
                _sectorsRead = 0;
                Search();
                if (_operation is Operation.ReadTrack or Operation.Format) { _phase = Phase.AwaitingIndex; }
                break;
            case Phase.AwaitingIndex:
                if (!Turn())
                {
                    Wait(ByteTicks(1));
                    break;
                }

                if (_operation == Operation.Format)
                {
                    StartFormat();
                    break;
                }

                // The search begins at the hole itself.
                Search();
                _position = 0;
                break;
            case Phase.Searching:
                Look();
                break;
            case Phase.ReadingId:
                Finish();
                break;
            case Phase.Reading:
                ReadByte();
                break;
            case Phase.Writing:
                WriteByte();
                break;
            case Phase.Scanning:
                ScanByte();
                break;
            case Phase.Ending:
                EndSector();
                break;
            case Phase.Formatting:
                FormatByte();
                break;
        }
    }

    private void Wait(long ticks) => WaitUntil(Time + ticks);

    private void WaitUntil(long time)
    {
        _phaseDue = time;
        Schedule();
    }

    // Starts to look for the next sector from here.
    private void Search()
    {
        _phase = Phase.Searching;
        _indexPulses = 0;
        _markSeen = false;
        if (SkipsWaits && CanSkipWaits) { TurnToSector(); }
        _position = _board.Drive(Unit)?.Position;
        Wait(ByteTicks(1));
    }

    // Turns the disk to the first sector to come that the command looks for. Where there is none, or its ID has an error,
    // the disk turns on as it does, and the command fails in its own time, with what it saw of the others in its status.
    private void TurnToSector()
    {
        if (_board.Drive(Unit) is not { Position: { } from } drive) { return; }
        FloppySector? nearest = null;
        double position = 0;
        double least = 1;
        IReadOnlyList<FloppySector> sectors = drive.Sectors(Head, DataRate);
        for (int index = 0; index < sectors.Count; index++)
        {
            if (sectors[index].DoubleDensity != IsMfm || !Matches(sectors[index])) { continue; }
            double angle = Angle(sectors, index);
            double ahead = angle >= from ? angle - from : angle + 1 - from;
            if (ahead < least) { (nearest, position, least) = (sectors[index], angle, ahead); }
        }

        if (nearest is { IdCrcError: false }) { drive.TurnTo(position); }
    }

    // Where a sector's ID field begins, as a fraction of a turn.
    private static double Angle(IReadOnlyList<FloppySector> sectors, int index) =>
        sectors[index].Angle ?? FirstSector + (index * (1 - FirstSector) / sectors.Count);

    private bool Matches(FloppySector sector) =>
        sector.Track == _cylinderNumber
            && sector.Side == _headNumber
            && sector.Sector == _sectorNumber
            && sector.SizeCode == _sizeNumber;

    // Looks at how far the disk has turned; gives whether its index hole passed.
    private bool Turn()
    {
        double? before = _position;
        _position = _board.Drive(Unit)?.Position;
        return _position < before;
    }

    private void Look()
    {
        double? before = _position;
        if (Turn() && ++_indexPulses == 2)
        {
            // The data sheet has Read ID set No Data too "if no data is found", which is taken to be for IDs that can't be
            // read: the Spectrum +3's ROM formats a blank disk, as its manual says, only when this is all it is told.
            Fail(_markSeen ? NoData : MissingAddressMark);
            return;
        }

        if (before is { } from && _position is { } to && Passing(from, to) is { } sector && Take(sector)) { return; }
        Wait(ByteTicks(1));
    }

    // The sector of the command's density whose ID field began to pass the head between two positions, or null.
    private FloppySector? Passing(double from, double to)
    {
        IReadOnlyList<FloppySector> sectors = _board.Drive(Unit)?.Sectors(Head, DataRate) ?? [];
        for (int index = 0; index < sectors.Count; index++)
        {
            FloppySector sector = sectors[index];
            double angle = Angle(sectors, index);
            bool passes = from <= to ? angle >= from && angle < to : angle >= from || angle < to;
            if (passes && sector.DoubleDensity == IsMfm) { return sector; }
        }

        return null;
    }

    // Takes a sector whose ID field passes; gives whether the command goes on with it, or ends.
    private bool Take(FloppySector sector)
    {
        _markSeen = true;
        if (_operation == Operation.ReadId)
        {
            if (sector.IdCrcError) { return false; }
            (_cylinderNumber, _headNumber, _sectorNumber, _sizeNumber) = (sector.Track, sector.Side, sector.Sector, sector.SizeCode);
            _phase = Phase.ReadingId;
            Wait(ByteTicks(4 + CrcBytes));
            return true;
        }

        bool matches = Matches(sector);
        if (_operation == Operation.ReadTrack)
        {
            // Read a track takes every sector, and only notes one that isn't the next or whose ID has an error.
            if (!matches) { _status1 |= NoData; }
            if (sector.IdCrcError) { _status1 |= DataError; }
        }
        else if (!matches)
        {
            if (!sector.IdCrcError && sector.Track != _cylinderNumber)
            {
                _status2 |= sector.Track == 0xFF ? (byte)(WrongCylinder | BadCylinder) : WrongCylinder;
            }

            return false;
        }
        else if (sector.IdCrcError)
        {
            Fail(DataError);
            return true;
        }

        _status2 &= unchecked((byte)~(WrongCylinder | BadCylinder));
        _sector = sector;
        _passed = 0;
        _dataStart = Time + ByteTicks(IdToData);
        if (IsWrite)
        {
            StartWriting(sector);
            return true;
        }

        if (!sector.HasData)
        {
            _status2 |= MissingDataMark;
            Fail(MissingAddressMark);
            return true;
        }

        bool deleted = sector.DataAddressMark != DataMark;
        if (deleted != (_operation == Operation.ReadDeleted) && _operation != Operation.ReadTrack)
        {
            _status2 |= ControlMark;
            if (SkipsMarks)
            {
                NextSector();
                return true;
            }
        }

        // Past the end of a field shorter than the ID says come its CRC and the gap, for which the gap's bytes stand.
        _buffer = new byte[Length];
        _buffer.AsSpan().Fill(IsMfm ? (byte)0x4E : (byte)0xFF);
        _isLong = !sector.LongData.IsEmpty && _buffer.Length == sector.LongData.Length;
        ReadOnlySpan<byte> data = _isLong ? sector.LongData.Span : SectorNoise.Read(sector, ref _noise);
        data[..Math.Min(data.Length, _buffer.Length)].CopyTo(_buffer);
        _moved = MovedLength;
        if (IsScan)
        {
            _isEqual = _isSatisfied = true;
            _phase = Phase.Scanning;
            _supplied = false;
            _request = true;
        }
        else
        {
            _phase = Phase.Reading;
        }

        WaitUntil(_dataStart + ByteTicks(1));
        return true;
    }

    // The length of the sectors the command names.
    private int Length => 128 << (_sizeNumber & 7);

    // The bytes of each sector the program moves: for 128-byte sectors, as many as the command's last byte says.
    private int MovedLength => _sizeNumber == 0 && !IsScan ? Math.Min(128, (int)_command[8]) : Length;

    private void Supply(byte value)
    {
        _data = value;
        _request = false;
        _supplied = true;
    }

    private void ReadByte()
    {
        if (_request)
        {
            Fail(OverRun);
            return;
        }

        byte value = _buffer[_passed];
        if (_passed < _moved && !_terminated)
        {
            _data = value;
            _request = true;
        }

        WaitForNext();
    }

    // Waits for the byte after the one that just passed, or for the sector's CRC.
    private void WaitForNext()
    {
        if (++_passed < _buffer.Length)
        {
            // A byte read or compared is there once it has passed, and one written has to be there before it.
            WaitUntil(_dataStart + ByteTicks(_passed + (_phase == Phase.Writing ? 0 : 1)));
            return;
        }

        WaitUntil(_dataStart + ByteTicks(_buffer.Length + CrcBytes));
        _phase = Phase.Ending;
    }

    private void StartWriting(FloppySector sector)
    {
        // Stopped partway, the writing leaves the rest of the field as it was.
        _buffer = sector.Data.ToArray();
        _moved = Math.Min(MovedLength, _buffer.Length);
        _phase = Phase.Writing;
        _supplied = false;
        _request = _moved > 0;
        WaitUntil(_dataStart);
    }

    private void WriteByte()
    {
        bool moves = _passed < _moved && (!_terminated || _supplied);
        if (moves && !_supplied)
        {
            StopWriting();
            Fail(OverRun);
            return;
        }

        // Zeros fill what is left of the sector after the terminal count.
        _buffer[_passed] = moves ? _data : (byte)0;
        _supplied = false;
        _request = _passed + 1 < _moved && !_terminated;
        WaitForNext();
    }

    // Leaves on the disk what a write or a format that ends too soon has written.
    private void StopWriting()
    {
        if (_phase == Phase.Formatting)
        {
            if (_formatted.Count > 0) { CommitFormat(); }
            return;
        }

        if (IsWrite && _phase is Phase.Writing or Phase.Ending && _passed > 0 && _sector is { } sector)
        {
            _board.Drive(Unit)?.Write(Head, sector, _buffer, WrittenMark, crcError: true);
        }
    }

    private byte WrittenMark => _operation == Operation.WriteDeleted ? DeletedMark : DataMark;

    private void ScanByte()
    {
        if (!_supplied && !_terminated)
        {
            Fail(OverRun);
            return;
        }

        if (_supplied)
        {
            byte disk = _buffer[_passed];
            _isEqual &= disk == _data;
            _isSatisfied &= _operation switch
            {
                Operation.ScanLowOrEqual => disk <= _data,
                Operation.ScanHighOrEqual => disk >= _data,
                _ => disk == _data
            };
        }
        else if (_passed == 0)
        {
            // The terminal count came before any byte to compare.
            _isEqual = _isSatisfied = false;
        }

        _supplied = false;
        if (_terminated)
        {
            if (_isEqual)
            {
                _status2 |= ScanHit;
            }
            else if (!_isSatisfied)
            {
                _status2 |= ScanNotSatisfied;
            }

            Finish();
            return;
        }

        _request = _passed + 1 < _buffer.Length;
        WaitForNext();
    }

    // The data and its CRC have passed.
    private void EndSector()
    {
        if (_sector is not { } sector) { return; }
        if (IsWrite)
        {
            IUpd765Drive? drive = _board.Drive(Unit);
            drive?.Write(Head, sector, _buffer, WrittenMark, crcError: false);
            if (drive?.HasFault == true)
            {
                _status0 |= EquipmentCheck;
                Fail();
                return;
            }

            NextSector();
            return;
        }

        if (_request)
        {
            Fail(OverRun);
            return;
        }

        // Noise has no CRC, and neither has a part of a field.
        bool isBad = _isLong
            ? sector.LongCrcError
            : sector.CrcError || sector.WeakOffset is not null || _buffer.Length != sector.Data.Length;

        if (isBad)
        {
            _status2 |= DataErrorInData;
            if (_operation != Operation.ReadTrack)
            {
                Fail(DataError);
                return;
            }

            _status1 |= DataError;
        }

        if (IsScan && _isSatisfied)
        {
            if (_isEqual) { _status2 |= ScanHit; }
            Finish();
            return;
        }

        if (_operation == Operation.ReadTrack)
        {
            _sectorNumber++;
            if (_terminated || ++_sectorsRead >= _command[6])
            {
                Finish();
                return;
            }

            Search();
            return;
        }

        if ((_status2 & ControlMark) != 0 && !SkipsMarks)
        {
            if (IsScan) { _status2 |= ScanNotSatisfied; }
            Finish();
            return;
        }

        NextSector();
    }

    // Goes on to the next sector, or ends the command.
    private void NextSector()
    {
        bool last = _sectorNumber == _command[6];
        int step = IsScan ? _command[8] : 1;
        if (last && !_terminated && !IsScan && (!IsMultiTrack || Head == 1))
        {
            Fail(EndOfCylinder);
            return;
        }

        if (!last)
        {
            _sectorNumber = (byte)(_sectorNumber + step);
        }
        else
        {
            _sectorNumber = 1;
            if (!IsMultiTrack || Head == 1) { _cylinderNumber++; }
            if (IsMultiTrack) { _headNumber ^= 1; }
        }

        if (_terminated)
        {
            if (IsScan) { _status2 |= ScanNotSatisfied; }
            Finish();
            return;
        }

        if (last)
        {
            if (!IsMultiTrack || Head == 1)
            {
                _status2 |= ScanNotSatisfied;
                Finish();
                return;
            }

            Head = 1;
            _status0 |= 0x04;
        }

        Search();
    }

    private void Fail(byte status1 = 0)
    {
        _status0 |= Abnormal;
        _status1 |= status1;
        Finish();
    }

    private void Finish()
    {
        _request = _supplied = false;

        // A command refused at its start has not loaded the head.
        if (_phase != Phase.Command) { _unloadsAt = Time + Milliseconds(_unloadTime); }
        Give(_status0, _status1, _status2, _cylinderNumber, _headNumber, _sectorNumber, _sizeNumber);
        _requestDue = Time;
        _resultInterrupt = true;
    }
}
