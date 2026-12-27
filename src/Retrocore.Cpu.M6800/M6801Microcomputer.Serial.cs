// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M6800;

public sealed partial class M6801Microcomputer<TBus, TPins>
{
    private const byte WakeUp = 0x01;
    private const byte TransmitEnable = 0x02;
    private const byte TransmitInterruptEnable = 0x04;
    private const byte ReceiveEnable = 0x08;
    private const byte ReceiveInterruptEnable = 0x10;
    private const byte TransmitEmpty = 0x20;
    private const byte OverrunFramingError = 0x40;
    private const byte ReceiveFull = 0x80;
    private const byte SerialFlags = TransmitEmpty | OverrunFramingError | ReceiveFull;
    private const int Preamble = 9;
    private const int WakeUpClocks = 80;

    private byte _rateControl;
    private byte _serialStatus;
    private byte _serialFlagsArmed;
    private byte _receiveData;
    private byte _transmitData;

    private bool _transmitLevel;
    private bool _clockOut;
    private int _preambleBits;
    private int _transmitBit;
    private byte _transmitShift;

    private bool _lastExternalClock;
    private int _externalClocks;
    private bool _receiving;
    private bool _receiverReady;
    private int _receivePhase;
    private int _receiveBit;
    private byte _receiveShift;
    private int _idleClocks;
    private int _onesClocks;

    private void ResetSerial()
    {
        _rateControl = 0;
        _serialStatus = TransmitEmpty;
        _serialFlagsArmed = 0;
        _transmitLevel = true;
        _clockOut = false;
        _preambleBits = 0;
        _transmitBit = 0;
        _lastExternalClock = false;
        _externalClocks = 0;
        _receiving = false;
        _receiverReady = false;
        _idleClocks = 0;
        _onesClocks = 0;
    }

    private void WriteRateControl(byte value)
    {
        _rateControl = (byte)(value & 0x0F);
        ForcePort2Directions();
        UpdatePort(2);
    }

    private void WriteSerialControl(byte value)
    {
        byte enabled = (byte)(value & ~_serialStatus);
        _serialStatus = (byte)((_serialStatus & SerialFlags) | (value & ~SerialFlags));
        if ((enabled & TransmitEnable) != 0)
        {
            // A preamble of 1s, nine bits on the MC6801 and ten on the HD6301V1, after which the transmitter sends what
            // the data register holds.
            _preambleBits = _isHd6301 ? Preamble + 1 : Preamble;
            _transmitBit = 0;
            _transmitLevel = true;
        }

        if ((enabled & ReceiveEnable) != 0)
        {
            _receiving = false;
            _receiverReady = false;
            _idleClocks = 0;

            // The receiver counts its ten 1s for wake-up from when it is enabled.
            _onesClocks = 0;
        }

        ForcePort2Directions();
        UpdatePort(2);
    }

    private void WriteTransmitData(byte value)
    {
        _transmitData = value;
        if ((_serialFlagsArmed & TransmitEmpty) != 0)
        {
            _serialFlagsArmed &= unchecked((byte)~TransmitEmpty);
            _serialStatus &= unchecked((byte)~TransmitEmpty);
        }
    }

    private byte ReadReceiveData()
    {
        byte cleared = (byte)(_serialFlagsArmed & (OverrunFramingError | ReceiveFull));
        if (cleared != 0 && _events is { } events) { events.Quiet = 0; }
        _serialFlagsArmed &= unchecked((byte)~cleared);
        _serialStatus &= unchecked((byte)~cleared);
        return _receiveData;
    }

    // The SCI's clock: eight receiver sub-intervals to a bit, from the counter (E / 16, 128, 1024 or 4096 a bit) or
    // from P22's rising edges (eight a bit).
    private void TickSerial()
    {
        int control = (_rateControl >> 2) & 3;
        if (control == 0)
        {
            // Bi-phase is not modeled; the SCI stays idle.
            return;
        }

        bool subInterval;
        bool bitBoundary;
        if (control == 3)
        {
            bool clock = (_pins.ReadPort(2) & 0x04) != 0;
            subInterval = clock && !_lastExternalClock;
            _lastExternalClock = clock;
            if (!subInterval) { return; }
            _externalClocks = (_externalClocks + 1) & 7;
            bitBoundary = _externalClocks == 0;
        }
        else
        {
            int divisor = (_rateControl & 3) switch { 0 => 16, 1 => 128, 2 => 1024, _ => 4096 };
            int position = _counter & (divisor - 1);
            subInterval = (position & ((divisor >> 3) - 1)) == 0;
            bitBoundary = position == 0;
            if (control == 2)
            {
                // A free-running bit rate clock at P22, rising at mid-bit.
                bool level = position >= divisor >> 1;
                if (level != _clockOut)
                {
                    _clockOut = level;
                    UpdatePort(2);
                }
            }
        }

        if (subInterval)
        {
            Receive();
        }

        if (bitBoundary)
        {
            Transmit();
        }
    }

    private void Transmit()
    {
        if ((_serialStatus & TransmitEnable) == 0) { return; }
        bool level;
        if (_preambleBits > 0)
        {
            _preambleBits--;
            level = true;
        }
        else if (_transmitBit == 0)
        {
            if ((_serialStatus & TransmitEmpty) != 0)
            {
                level = true;
            }
            else
            {
                _transmitShift = _transmitData;
                _serialStatus |= TransmitEmpty;
                _transmitBit = 1;
                level = false;
            }
        }
        else if (_transmitBit <= 8)
        {
            level = (_transmitShift & 1) != 0;
            _transmitShift >>= 1;
            _transmitBit++;
        }
        else
        {
            level = true;
            _transmitBit = 0;
        }

        if (level != _transmitLevel)
        {
            _transmitLevel = level;
            UpdatePort(2);
        }
    }

    private void Receive()
    {
        if ((_serialStatus & ReceiveEnable) == 0) { return; }
        bool line = (_pins.ReadPort(2) & 0x08) != 0;

        // Ten bit times of 1s, counted whether or not WU is set (data, stop bits and idle line alike), clear
        // wake-up (manual 6.5.1); WU set on a line already idle that long clears at the next sub-interval.
        _onesClocks = line ? Math.Min(_onesClocks + 1, WakeUpClocks) : 0;
        if ((_serialStatus & WakeUp) != 0)
        {
            if (_onesClocks >= WakeUpClocks)
            {
                _serialStatus &= unchecked((byte)~WakeUp);
                _receiverReady = true;
            }

            _receiving = false;
            return;
        }

        if (!_receiving)
        {
            if (!_receiverReady)
            {
                // The receiver accepts data once the line has been idle for a quarter bit time.
                _idleClocks = line ? _idleClocks + 1 : 0;
                _receiverReady = _idleClocks >= 2;
                return;
            }

            if (!line)
            {
                _receiving = true;
                _receivePhase = 0;
                _receiveBit = 0;
            }

            return;
        }

        // Each bit is sampled at the center of its eight sub-intervals.
        if (++_receivePhase % 8 != 4) { return; }
        if (_receiveBit == 0)
        {
            if (line) { _receiving = false; }
            _receiveBit = 1;
            return;
        }

        if (_receiveBit <= 8)
        {
            _receiveShift = (byte)((_receiveShift >> 1) | (line ? 0x80 : 0));
            _receiveBit++;
            return;
        }

        _receiving = false;

        // An overrun (RDRF set) keeps the byte already received, and a framing error keeps the first misframed byte
        // over later ones (6.1.2 and the SCI chapter's footnote on misframed characters). A framing error transfers
        // its byte without setting RDRF.
        if ((_serialStatus & ReceiveFull) != 0)
        {
            _serialStatus |= OverrunFramingError;
        }
        else if ((_serialStatus & OverrunFramingError) == 0)
        {
            _receiveData = _receiveShift;
            _serialStatus |= line ? ReceiveFull : OverrunFramingError;
        }
    }
}
