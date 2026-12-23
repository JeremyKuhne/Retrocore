// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Hdc9234
{
    // The termination codes: the sequence a command that failed was in.
    private const int Success = 0;
    private const int ReadIdFailed = 1;
    private const int VerifyFailed = 2;
    private const int TransferFailed = 3;

    // The byte times without an ID field, or without the desired one, after which a command gives up.
    private const int SearchBytes = 33_792;

    // The bytes of an ID field from its sync field to its CRC, and those from there to the data field.
    private const int IdBytes = 22;
    private const int DataGapBytes = 37;

    // The most steps of a restore.
    private const int RestoreSteps = 4096;

    // How often a waiting command looks at the seek complete line: 50 µs.
    private const int PollTicks = 500;

    // The time of a command that only sets something, a guess: the data sheet gives none.
    private const int ShortCommandTicks = 100;

    private const byte FormatFill = 0xE5;

    // The 5¼-inch drives' step rates in ticks, by mode bits 2-0, in MFM; an 8-inch drive's are half of them and a hard
    // disk's a twentieth.
    private static readonly int[] s_stepTicks = [4360, 10_000, 20_000, 40_000, 80_000, 160_000, 320_000, 640_000];

    private byte _command;
    private Phase _phase;
    private long _wait;
    private long _time;
    private int _steps;
    private bool _inward;
    private int _retries;
    private Hdc9234Sector _found;

    // The result the Finishing phase gives.
    private byte _error;
    private int _code;

    /// <summary>
    ///  Runs the controller.
    /// </summary>
    /// <param name="ticks">The clocks, of 100 ns.</param>
    public void Advance(long ticks)
    {
        while (_phase != Phase.Idle && ticks >= _wait)
        {
            ticks -= _wait;
            _time += _wait;
            _wait = 0;
            Continue();
        }

        _time += ticks;
        if (_phase != Phase.Idle)
        {
            _wait -= ticks;
        }
    }

    /// <summary>
    ///  Writes a command. One written while another runs is ignored, but for a reset.
    /// </summary>
    /// <param name="value">The command.</param>
    public void WriteCommand(byte value)
    {
        if (_inReset)
        {
            return;
        }

        if (value == 0)
        {
            Clear();
            return;
        }

        if (IsBusy)
        {
            return;
        }

        _command = value;
        _interruptStatus = 0;
        if (value is >= 0x40 and <= 0x4A)
        {
            _pointer = value & 0x0F;
            Finish(Success);
            return;
        }

        _chipStatus = 0;
        switch (value)
        {
            case 0x02 or 0x03:
                _steps = RestoreSteps;
                After(ShortCommandTicks, Phase.Restoring);
                break;
            case >= 0x04 and <= 0x07:
                Selected?.Step(value < 0x06);
                After(StepTicks, (value & 1) != 0 ? Phase.Settling : Phase.Finishing);
                break;
            case >= 0x08 and <= 0x0F:
                Finish(TransferFailed);
                break;
            case >= 0x10 and <= 0x1F:
                After(ShortCommandTicks, Phase.Polling);
                break;
            case >= 0x20 and <= 0x3F:
                SelectDrive();
                break;
            case >= 0x50 and <= 0x57:
                After(ShortCommandTicks, Phase.FindingId);
                break;
            case 0x5A or 0x5B:
                AfterRevolution(Phase.ReadingTrack);
                break;
            case >= 0x60 and <= 0x7F:
                if (StopsOnWriteProtect(Selected))
                {
                    Finish(TransferFailed);
                    break;
                }

                AfterRevolution(Phase.Formatting);
                break;
            case >= 0x58:
                _retries = (~_registers[RetryRegister] >> 4) & 0x0F;
                After(ShortCommandTicks, IsSeekImplied ? Phase.FindingId : Phase.FindingSector);
                break;
            default:
                // Deselect, and the commands the data sheet doesn't list.
                if (value == 0x01)
                {
                    _select = -1;
                }

                After(ShortCommandTicks, Phase.Finishing);
                break;
        }
    }

    private bool IsWrite => _command >= 0x80;

    // Bit 4 of a write or format writes normal data marks: the reading the class remarks give.
    private bool IsDeletedWrite => (_command & 0x10) == 0;

    // The physical commands take the sectors as they pass once the first is found; the logical ones look for each.
    private bool IsPhysical => IsWrite ? (_command & 0x20) == 0 : _command < 0x5A;

    // Bit 6 of a write and bit 1 of a logical read turn the implied seek off.
    private bool IsSeekImplied => IsWrite ? (_command & 0x40) == 0 : IsPhysical || (_command & 2) == 0;

    private bool IsSeekCommand => _command is >= 0x50 and <= 0x57;

    // The ticks of a byte on the disk: 1.6 µs on a hard disk, 16 on a floppy at 500 kilobits a second and 32 at 250.
    private int ByteTicks => _type switch
    {
        DriveType.FastFloppy => 160,
        DriveType.Floppy => 320,
        _ => 16
    } << (IsSingleDensity ? 1 : 0);

    private int StepTicks => s_stepTicks[_registers[ModeRegister] & 7] * (IsSingleDensity ? 2 : 1) / _type switch
    {
        DriveType.FastFloppy => 2,
        DriveType.Floppy => 1,
        _ => 20
    };

    private static int RotationTicks(IHdc9234Drive drive) => (int)(ClockHz * 60L / drive.RotationsPerMinute);

    private void After(long ticks, Phase phase)
    {
        _wait = ticks;
        _phase = phase;
    }

    // Waits for the index and then for the whole revolution after it.
    private void AfterRevolution(Phase phase)
    {
        if (Selected is not { } drive)
        {
            GiveUp(SyncError);
            return;
        }

        int rotation = RotationTicks(drive);
        After(rotation - (_time % rotation) + rotation, phase);
    }

    private void Finish(int code)
    {
        _phase = Phase.Idle;
        _wait = 0;
        _interruptStatus |= (byte)(Done | (code << 3));
        if ((_registers[TerminationRegister] & InterruptOnDone) != 0)
        {
            _interruptStatus |= InterruptPending;
        }
    }

    private void Fail(byte error, int code)
    {
        _chipStatus |= error;
        Finish(code);
    }

    // Ends the command when the search's time is over, with the sequence it is in as the code.
    private void GiveUp(byte error)
    {
        _error = error;
        _code = _phase is Phase.FindingSector ? VerifyFailed : ReadIdFailed;
        After((long)SearchBytes * ByteTicks, Phase.Finishing);
    }

    private void SelectDrive()
    {
        _select = _command & 3;
        UserOutputs = _registers[RetryRegister] & 0x0F;
        _type = (DriveType)((_command >> 2) & 3);
        _idTable = DmaAddress;
        long delay = (_type, IsSingleDensity) switch
        {
            // The head load timer's units: 4 ms or 8 for a 5¼-inch drive, 2 or 4 for an 8-inch one, 200 or 400 µs for a
            // hard disk.
            (DriveType.Floppy, _) => 40_000,
            (DriveType.FastFloppy, _) => 20_000,
            _ => 2000
        };

        delay *= IsSingleDensity ? 2 : 1;
        After((_command & 0x10) != 0 ? delay * _registers[DataRegister] : ShortCommandTicks, Phase.Finishing);
    }

    private void Continue()
    {
        IHdc9234Drive? drive = Selected;
        switch (_phase)
        {
            case Phase.Finishing:
                byte error = _error;
                int code = _code;
                _error = 0;
                _code = Success;
                Fail(error, code);
                break;
            case Phase.Polling:
                Poll();
                break;
            case Phase.Restoring:
                Restore(drive);
                break;
            case Phase.Settling:
                if (drive is null or { IsSeekComplete: true })
                {
                    Finish(Success);
                    break;
                }

                _wait = PollTicks;
                break;
            case Phase.FindingId:
                FindSector(drive, any: true);
                break;
            case Phase.ReadingId:
                ReadId();
                break;
            case Phase.Stepping:
                drive?.Step(_inward);
                _steps--;
                if (_steps == 0)
                {
                    After(StepTicks, AfterSeek);
                }
                else
                {
                    _wait = StepTicks;
                }

                break;
            case Phase.FindingSector:
                FindSector(drive, any: false);
                break;
            case Phase.Verifying:
                Verify(drive);
                break;
            case Phase.Transferring or Phase.Writing:
                Transfer(drive);
                break;
            case Phase.ReadingTrack:
                ReadTrack(drive);
                break;
            case Phase.Formatting:
                Format(drive);
                break;
            default:
                Debug.Fail($"Nothing to do in {_phase}.");
                Finish(Success);
                break;
        }
    }

    // Bits 0-3 of the command are the drives polled; the first found settled stays selected.
    private void Poll()
    {
        for (int drive = 0; drive < 4; drive++)
        {
            if ((_command & (1 << drive)) != 0 && _board.Drive(drive, UserOutputs)?.IsSeekComplete == true)
            {
                _select = drive;
                Finish(Success);
                return;
            }
        }

        _wait = PollTicks;
    }

    private void Restore(IHdc9234Drive? drive)
    {
        if (drive is null or { IsReady: false } || _steps == 0)
        {
            Finish(VerifyFailed);
        }
        else if (drive.IsTrackZero)
        {
            _phase = (_command & 1) != 0 ? Phase.Settling : Phase.Finishing;
        }
        else
        {
            drive.Step(inward: false);
            _steps--;
            _wait = StepTicks;
        }
    }

    // What follows a seek: the desired sector, but for a seek command that doesn't verify.
    private Phase AfterSeek => (IsSeekCommand, _command & 3) switch
    {
        (true, 0) => Phase.Finishing,
        (true, 2) => Phase.Settling,
        _ => Phase.FindingSector
    };

    // Finds when an ID field passes next, any or the desired sector's, once the heads have settled.
    private void FindSector(IHdc9234Drive? drive, bool any)
    {
        if (drive is null)
        {
            GiveUp(SyncError);
            return;
        }

        if (!drive.IsSeekComplete)
        {
            _wait = PollTicks;
            return;
        }

        IReadOnlyList<Hdc9234Sector> sectors = drive.Sectors(Head, IsSingleDensity);
        int rotation = RotationTicks(drive);
        long now = _time % rotation;
        long soonest = long.MaxValue;
        for (int index = 0; index < sectors.Count; index++)
        {
            if (!any && !IsDesired(sectors[index]))
            {
                continue;
            }

            long until = ((long)rotation * index / sectors.Count) - now;
            if (until < 0)
            {
                until += rotation;
            }

            if (until < soonest)
            {
                soonest = until;
                _found = sectors[index];
            }
        }

        if (soonest == long.MaxValue)
        {
            GiveUp(sectors.Count == 0 ? SyncError : CompareError);
            return;
        }

        After(soonest + ((long)IdBytes * ByteTicks), any ? Phase.ReadingId : Phase.Verifying);
    }

    // The bad sector flag is not part of a hard disk's head byte.
    private bool IsDesired(Hdc9234Sector sector) =>
        sector.Sector == _registers[DesiredSectorRegister]
            && sector.Cylinder == _registers[CylinderRegister]
            && (IsHardDisk ? sector.Head & 0x7F : sector.Head) == _registers[HeadRegister];

    private void TakeId(Hdc9234Sector sector)
    {
        _currentHead = sector.Head;
        _currentCylinder = sector.Cylinder;
        _currentIdent = sector.Ident;
    }

    // The first ID field tells how far the desired cylinder is.
    private void ReadId()
    {
        TakeId(_found);
        if (_found.HasIdError)
        {
            Fail(CrcError, ReadIdFailed);
            return;
        }

        int distance = Cylinder(_registers[HeadRegister], _registers[CylinderRegister])
            - Cylinder(_found.Head, _found.Cylinder);

        _steps = Math.Abs(distance);
        _inward = distance > 0;
        if (_steps == 0 || (IsSeekCommand && (_command & 4) == 0))
        {
            _phase = AfterSeek;
            return;
        }

        After(ShortCommandTicks, Phase.Stepping);
    }

    // A hard disk's head byte has the cylinder's high bits.
    private int Cylinder(byte head, byte cylinder) => cylinder | (IsHardDisk ? (head & 0x70) << 4 : 0);

    private void Verify(IHdc9234Drive? drive)
    {
        if (_found.HasIdError)
        {
            Fail(CrcError, VerifyFailed);
            return;
        }

        if (IsHardDisk && (_found.Head & 0x80) != 0)
        {
            _interruptStatus |= BadSector;
            Finish(VerifyFailed);
            return;
        }

        if (IsSeekCommand)
        {
            Finish(Success);
            return;
        }

        BeginTransfer(drive);
    }

    private void BeginTransfer(IHdc9234Drive? drive)
    {
        if (IsWrite && StopsOnWriteProtect(drive))
        {
            Finish(TransferFailed);
            return;
        }

        if (_found.Length == 0 && !IsWrite)
        {
            Fail(SyncError, TransferFailed);
            return;
        }

        After((long)(DataGapBytes + DataLength) * ByteTicks, IsWrite ? Phase.Writing : Phase.Transferring);
    }

    // The found sector's data field; one that has none is written with the size its ID field gives.
    private int DataLength => _found.Length != 0 ? _found.Length : 128 << (_found.SizeCode & 7);

    private bool StopsOnWriteProtect(IHdc9234Drive? drive) =>
        drive?.IsWriteProtected == true && (_registers[TerminationRegister] & StopOnWriteProtect) != 0;

    private void Transfer(IHdc9234Drive? drive)
    {
        if (drive is null)
        {
            Fail(SyncError, TransferFailed);
            return;
        }

        if (IsWrite)
        {
            byte[] data = new byte[DataLength];
            for (int index = 0; index < data.Length; index++)
            {
                data[index] = _board.ReadDma(DmaAddress + index);
            }

            if (!drive.IsWriteProtected)
            {
                drive.Write(Head, _found, data, deleted: IsDeletedWrite);
            }
        }
        else
        {
            TakeId(_found);
            if ((_command & 1) != 0)
            {
                Store(DmaAddress, drive.Read(Head, _found));
            }

            if (_found.IsDeleted)
            {
                _chipStatus |= DeletedData;
            }

            if (_found.HasDataError)
            {
                if (_retries == 0)
                {
                    Fail(CrcError, TransferFailed);
                    return;
                }

                _retries--;
                _chipStatus |= RetryAttempted;
                if (IsPhysical)
                {
                    // Not the desired sector but this one, whose data field ends again a revolution on.
                    _wait = RotationTicks(drive);
                    return;
                }

                _phase = Phase.FindingSector;
                return;
            }
        }

        DmaAddress += DataLength;
        _registers[CountRegister]--;
        bool stops = !IsWrite && _found.IsDeleted && (_registers[TerminationRegister] & StopOnDeletedData) != 0;
        if (_registers[CountRegister] == 0 || stops)
        {
            Finish(Success);
            return;
        }

        _retries = (~_registers[RetryRegister] >> 4) & 0x0F;
        _registers[DesiredSectorRegister]++;
        if (IsPhysical)
        {
            NextPhysicalSector(drive);
            return;
        }

        _phase = Phase.FindingSector;
    }

    private void Store(int address, ReadOnlySpan<byte> data)
    {
        for (int index = 0; index < data.Length; index++)
        {
            _board.WriteDma(address + index, data[index]);
        }
    }

    // The sector that passes after the last one, whatever its number; a physical command ends at the index.
    private void NextPhysicalSector(IHdc9234Drive drive)
    {
        IReadOnlyList<Hdc9234Sector> sectors = drive.Sectors(Head, IsSingleDensity);
        int place = 0;
        while (place < sectors.Count && sectors[place].Index != _found.Index)
        {
            place++;
        }

        if (place + 1 >= sectors.Count)
        {
            Finish(Success);
            return;
        }

        _found = sectors[place + 1];
        int rotation = RotationTicks(drive);
        long until = ((long)rotation * (place + 1) / sectors.Count) - (_time % rotation);
        After(Math.Max(until, 0) + ((long)IdBytes * ByteTicks), Phase.Verifying);
    }

    // The track's ID fields, each with its data field when bit 0 says so.
    private void ReadTrack(IHdc9234Drive? drive)
    {
        IReadOnlyList<Hdc9234Sector> sectors = drive?.Sectors(Head, IsSingleDensity) ?? [];
        int address = DmaAddress;
        foreach (Hdc9234Sector sector in sectors)
        {
            byte[] id = [sector.Ident, sector.Cylinder, sector.Head, sector.Sector, sector.SizeCode];
            Store(address, id.AsSpan(HasIdent ? 0 : 1, IdLength));
            address += IdLength;
            if ((_command & 1) != 0 && drive is not null)
            {
                Store(address, drive.Read(Head, sector));
                address += sector.Length;
            }
        }

        DmaAddress = address;
        if (sectors.Count == 0)
        {
            Fail(SyncError, ReadIdFailed);
            return;
        }

        Finish(Success);
    }

    // FM ID fields have no ident byte, and the PC/AT's no size byte.
    private bool HasIdent => IsHardDisk || !IsSingleDensity;

    private int IdLength => HasIdent && _type != DriveType.HardDiskAt ? 5 : 4;

    // Writes the ID fields of the table the last drive select left the address of, each with a data field of the size
    // the parameters give.
    private void Format(IHdc9234Drive? drive)
    {
        int count = (byte)~_registers[CountRegister];
        int length = (byte)~_registers[RetryRegister] * 128;
        List<Hdc9234Sector> sectors = [];
        int address = _idTable;
        for (int index = 0; index < count; index++)
        {
            byte ident = HasIdent ? _board.ReadDma(address++) : (byte)0xFE;
            byte cylinder = _board.ReadDma(address++);
            byte head = _board.ReadDma(address++);
            byte number = _board.ReadDma(address++);
            byte size = _type == DriveType.HardDiskAt ? (byte)2 : _board.ReadDma(address++);
            sectors.Add(new(cylinder, head, number, size, length)
            {
                Ident = ident,
                Index = index,
                IsDeleted = IsDeletedWrite
            });
        }

        if (drive is { IsWriteProtected: false })
        {
            drive.Format(Head, IsSingleDensity, sectors, FormatFill);
        }

        Finish(Success);
    }
}
