// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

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
        _phase = (value & 0x04) != 0 ? Phase.InterruptingAtIndex : Phase.Idle;
    }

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
        if (Current?.IsWriteProtected == true) { status |= WriteProtect; }
        return status;
    }
}
