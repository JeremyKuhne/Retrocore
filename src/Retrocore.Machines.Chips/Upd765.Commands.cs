// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Upd765
{
    // The most steps a recalibrate takes to find track 0.
    private const int RecalibrateSteps = 77;

    // The microseconds a step takes when the waits are skipped: no time to speak of, but longer than the
    // program takes to be told that the seek began.
    private const int SkippedStepTime = 100;

    private bool IsMfm => (_command[0] & 0x40) != 0;

    private bool IsMultiTrack => (_command[0] & 0x80) != 0;

    private bool SkipsMarks => (_command[0] & 0x20) != 0;

    // Whether the data goes from the disk to the program.
    private bool IsRead => _operation is Operation.ReadData or Operation.ReadDeleted or Operation.ReadTrack or Operation.ReadId;

    private bool IsWrite => _operation is Operation.WriteData or Operation.WriteDeleted or Operation.Format;

    private bool IsScan => _operation is Operation.ScanEqual or Operation.ScanLowOrEqual or Operation.ScanHighOrEqual;

    // How many bytes a command has, or 0 for one there isn't.
    private static int LengthOf(byte first)
    {
        // Each command has bits that are always 0: bits 7 to 5 but for the multitrack, MFM and skip flags it takes.
        int flags = (Operation)(first & 0x1F) switch
        {
            Operation.ReadData or Operation.ReadDeleted => 0xE0,
            Operation.ScanEqual or Operation.ScanLowOrEqual or Operation.ScanHighOrEqual => 0xE0,
            Operation.WriteData or Operation.WriteDeleted => 0xC0,
            Operation.ReadTrack => 0x60,
            Operation.ReadId or Operation.Format => 0x40,
            _ => 0
        };

        if ((first & 0xE0 & ~flags) != 0) { return 0; }
        return (Operation)(first & 0x1F) switch
        {
            Operation.SenseInterrupt => 1,
            Operation.SenseDrive or Operation.Recalibrate or Operation.ReadId => 2,
            Operation.Specify or Operation.Seek => 3,
            Operation.Format => 6,
            Operation.ReadData or Operation.ReadDeleted or Operation.ReadTrack => 9,
            Operation.WriteData or Operation.WriteDeleted => 9,
            Operation.ScanEqual or Operation.ScanLowOrEqual or Operation.ScanHighOrEqual => 9,
            _ => 0
        };
    }

    private void TakeCommand(byte value)
    {
        _requestDue = Time + Microseconds(RequestDelay);
        if (_commandCount == 0)
        {
            _commandLength = LengthOf(value);
            _operation = (Operation)(value & 0x1F);
            if (_commandLength == 0)
            {
                Give(Invalid);
                return;
            }

            if (_operation != Operation.SenseInterrupt)
            {
                Array.Clear(_changes);
                DropAttention();
            }
        }

        _command[_commandCount++] = value;
        if (_commandCount == _commandLength) { Execute(); }
    }

    private void Execute()
    {
        if (_commandLength > 1 && _operation != Operation.Specify)
        {
            Unit = _command[1] & 3;
            Head = (_command[1] >> 2) & 1;
        }

        switch (_operation)
        {
            case Operation.Specify:
                _stepTime = 16 - (_command[1] >> 4);
                _unloadTime = (_command[1] & 0x0F) * 16;
                _loadTime = Math.Max(1, _command[2] >> 1) * 2;
                _nonDma = (_command[2] & 1) != 0;
                AwaitCommand();
                break;
            case Operation.SenseDrive:
                Give(DriveStatus());
                break;
            case Operation.SenseInterrupt:
                SenseInterrupt();
                break;
            case Operation.Recalibrate:
                _seeks[Unit].Start(Time, target: 0, head: 0, recalibrate: true);
                Head = 0;
                DropAttention();
                AwaitCommand();
                Schedule();
                break;
            case Operation.Seek:
                _seeks[Unit].Start(Time, _command[2], Head, recalibrate: false);
                DropAttention();
                AwaitCommand();
                Schedule();
                break;
            default:
                StartTransfer();
                break;
        }
    }

    // Ends the interrupt for seeks and READY changes unless a seek's end is still to be read.
    private void DropAttention() => _attention &= _seeks.Any(seek => seek.IsEnded);

    private byte DriveStatus()
    {
        IUpd765Drive? drive = _board.Drive(Unit);
        int status = Unit | (Head << 2);
        if (drive?.IsTwoSided == true) { status |= 0x08; }
        if (drive?.IsTrackZero == true) { status |= 0x10; }
        if (_board.IsReady(Unit)) { status |= 0x20; }
        if (drive?.IsWriteProtected == true) { status |= 0x40; }
        if (drive?.HasFault == true) { status |= 0x80; }
        return (byte)status;
    }

    // Gives the first unit's seek that has ended or change of its READY line, and stops the interrupt.
    private void SenseInterrupt()
    {
        _attention = false;
        for (int unit = 0; unit < UnitCount; unit++)
        {
            Seek seek = _seeks[unit];
            if (seek.IsEnded)
            {
                byte status = seek.Status;
                seek.Clear();
                Give(status, seek.Present);
                return;
            }

            if (_changes[unit] != 0)
            {
                byte change = _changes[unit];
                _changes[unit] = 0;
                Give(change, seek.Present);
                return;
            }
        }

        Give(Invalid);
    }

    // Gives a command's results.
    private void Give(params ReadOnlySpan<byte> results)
    {
        results.CopyTo(_results);
        _resultLength = results.Length;
        _resultCount = 0;
        _phase = Phase.Result;
        _phaseDue = long.MaxValue;
    }

    // Takes a unit's heads a step on, or ends its seek.
    private void StepUnit(int unit)
    {
        Seek seek = _seeks[unit];
        int status = SeekEnd | (seek.Head << 2) | unit;
        if (!_board.IsReady(unit))
        {
            EndSeek(seek, status | Abnormal | NotReady);
            return;
        }

        IUpd765Drive? drive = _board.Drive(unit);
        if (seek.IsRecalibrate ? drive?.IsTrackZero == true : seek.Present == seek.Target)
        {
            EndSeek(seek, status);
            return;
        }

        if (seek.IsRecalibrate && seek.Steps == RecalibrateSteps)
        {
            EndSeek(seek, status | Abnormal | EquipmentCheck);
            return;
        }

        bool inward = !seek.IsRecalibrate && seek.Present < seek.Target;
        drive?.Step(inward);
        if (!seek.IsRecalibrate) { seek.Present = (byte)(seek.Present + (inward ? 1 : -1)); }
        seek.Steps++;
        seek.Due = Time + (SkipsWaits ? Microseconds(SkippedStepTime) : Milliseconds(_stepTime));
    }

    private void EndSeek(Seek seek, int status)
    {
        seek.End((byte)status);
        _attention = true;
    }
}
