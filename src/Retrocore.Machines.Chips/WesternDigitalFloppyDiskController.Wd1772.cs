// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Floppy;

namespace Retrocore.Machines.Chips;

public sealed partial class WesternDigitalFloppyDiskController
{
    // A quarter more than the bytes of a double-density track.
    private const int MostDoubleDensityData = 6250 * 5 / 4;

    // The index pulses a command waits for the motors to come up to speed, and those after the last command at which
    // they stop.
    private const int SpinUpPulses = 6;
    private const int MotorOffPulses = 10;

    // The step rates in milliseconds. Atari's documents have these: the BIOS's seekrate variable takes the command's
    // two bits (A Hitchhiker's Guide to the BIOS, $440), and its note on interfacing the chip has a seek with both bits
    // set as one "with the correct step rate" for the ST. Western Digital's data sheet lists 2, 3, 5 and 6 instead,
    // and the developer's kit's page on the FD1772 6, 5, 3 and 2.
    private static readonly int[] s_stepRates1772 = [6, 12, 2, 3];

    private (FloppyDisk? Disk, long Version, int Cylinder, int Side, bool HighDensity) _idTrack;
    private long _idAfter;
    private long _nextIdRotation;

    /// <summary>
    ///  Gets the number of T-states before the next possible command event, or <see cref="long.MaxValue"/> if none
    ///  is scheduled. Advance one more T-state to reach the event itself. Register, drive, clock-rate and density changes,
    ///  inserting a disk, and formatting or replacing the track's sectors can move the deadline. Reads must still advance
    ///  the controller to see the current rotation and motor state.
    /// </summary>
    internal long QuietTicks
    {
        get
        {
            if (_phase == Phase.Idle) { return long.MaxValue; }
            if (_wait > 0) { return _wait - 1; }

            // What waits without a count waits for the disk: a verify for it to turn, the rest for an index pulse or an ID
            // field, which they take on the T-state it comes.
            if (Current is not { } disk || _motorCycles == 0) { return long.MaxValue; }
            if (_phase == Phase.Verifying || (!_wasIndex && _rotation + 1 < _indexPulseCycles)) { return 0; }
            long next = _rotationCycles - _rotation;
            return (_phase == Phase.Searching ? Math.Min(next, TicksToNextId(disk)) : next) - 1;
        }
    }

    private void AdvanceWd1772(long ticks)
    {
        while (ticks > 0)
        {
            long quiet = Math.Min(ticks, QuietTicks);
            if (quiet == 0)
            {
                Step();
                ticks--;
                continue;
            }

            _idleTicks += quiet;
            if (_phase == Phase.Idle) { return; }
            if (_wait > 0) { _wait -= (int)quiet; }
            Settle();
            ticks -= quiet;
        }
    }

    private long TicksToNextId(FloppyDisk disk)
    {
        if (SectorLayout is not null) { return 1; }

        // Most bus slices end before the next ID field. Reuse its position until the head reaches it or the track changes.
        var track = (disk, disk.Version, _cylinders[_selected], Side, IsHighDensity);
        if (_idTrack != track || _rotation < _idAfter || _rotation >= _nextIdRotation)
        {
            _idTrack = track;
            _idAfter = _rotation;
            _nextIdRotation = NextIdRotation(SectorsUnderHead(disk));
        }

        return _nextIdRotation - _rotation;
    }

    private long NextIdRotation(IReadOnlyList<FloppySector> sectors)
    {
        if (sectors.Count == 0) { return _rotationCycles; }
        if (sectors[0].Angle is not null)
        {
            long next = _rotationCycles;
            foreach (FloppySector sector in sectors)
            {
                if (sector.Angle is not { } angle) { continue; }
                long position = (long)(angle * _rotationCycles);
                if (position > _rotation) { next = Math.Min(next, position); }
            }

            return next;
        }

        int spacing = (_rotationCycles - _indexPulseCycles) / sectors.Count;
        long offset = _rotation - _indexPulseCycles;
        if (offset < 0) { return _indexPulseCycles; }
        long number = (offset / spacing) + 1;
        return number < sectors.Count ? _indexPulseCycles + (number * spacing) : _rotationCycles;
    }

    // The index pulses until the motors stop, or 0 while they are stopped or a command runs.
    private int MotorPulsesLeft
    {
        get
        {
            if (!_wd1772 || !MotorOn || IsBusy) { return 0; }
            return _motorHeld ? _motorPulses : (_motorCycles + _rotationCycles - 1) / _rotationCycles;
        }
    }

    // Has the motors stop at an index pulse, some pulses from now: that is a count of cycles while a disk makes the
    // pulses, and while none does the motors run on. 0 changes nothing.
    private void TimeMotor(int pulses)
    {
        if (pulses == 0) { return; }
        _motorPulses = pulses;
        _motorHeld = Current is null;
        _motorCycles = _motorHeld ? 1 : (int)(_rotationCycles - _rotation) + ((pulses - 1) * _rotationCycles);
    }

    // Starts the motors for a command, and says whether the command must wait for them to come up to speed. The data
    // sheet's flag summary has the h bit disable the spin-up sequence, though its text has the bit enable it; that the
    // motors start all the same is the model's reading.
    private bool StartMotor()
    {
        bool stopped = !MotorOn;
        _motorHeld = true;
        _motorCycles = 1;
        if (!stopped) { return false; }
        _spunUp = false;
        return (_command & 0x08) == 0;
    }

    // Force interrupt: I3 interrupts at once, and holds INTRQ until a $D0 lets the next status read or command clear it;
    // I2 interrupts at each index pulse. Without either the command running ends without an interrupt.
    private void ForceInterruptWd1772(byte value)
    {
        if (IsBusy)
        {
            if (_phase == Phase.WritingTrack) { CommitTrack(); }
            _status &= unchecked((byte)~Busy);
            TimeMotor(MotorOffPulses);
        }
        else
        {
            _typeOne = true;
            _status = 0;
        }

        _request = false;
        _wait = 0;

        // Like any command it clears INTRQ, but not an immediate interrupt's: only $D0 lets the next one do that.
        InterruptRequest = _interruptLatched;
        if ((value & 0x08) != 0) { InterruptRequest = _interruptLatched = true; }
        else if ((value & 0x0F) == 0) { _interruptLatched = false; }
        _indexPulses = 0;
        bool interruptAtIndex = (value & 0x04) != 0;
        if (interruptAtIndex && !MotorOn)
        {
            // Antiques uses $D4 to start the next batch of reads after the spindle has stopped.
            _spunUp = false;
            TimeMotor(MotorOffPulses);
            _wasIndex = Index;
        }

        _phase = interruptAtIndex ? Phase.InterruptingAtIndex : Phase.Idle;
    }

    private bool ShowsRemoval => SensesRemoval && _selected >= 0 && (Current is null || DiskChanged);

    // Bit 7 is the motors, and after a Type I command bit 5 the spin-up sequence; the rest are a WD179x's.
    private byte Wd1772Status()
    {
        byte status = MotorOn ? NotReady : (byte)0;
        if (!_typeOne)
        {
            return (byte)(status | (_status & ~(IndexOrRequest | NotReady)) | (_request ? IndexOrRequest : 0));
        }

        status |= (byte)(_status & (Busy | CrcError | SeekError));
        if (Index) { status |= IndexOrRequest; }
        if (TrackZero) { status |= TrackZeroOrLost; }
        if (_spunUp && MotorOn) { status |= HeadLoaded; }
        if (Current?.IsWriteProtected == true || ShowsRemoval) { status |= WriteProtect; }
        return status;
    }
}
