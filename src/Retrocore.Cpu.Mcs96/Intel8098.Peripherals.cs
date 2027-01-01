// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Mcs96;

public sealed partial class Intel8098<TBus>
{
    private const int EventRegisters = 8;
    private const int ConversionStates = 88;

    private readonly (int Command, ulong At)[] _events = new (int, ulong)[EventRegisters];
    private ulong _nextEvent;
    private ulong _timerStart;
    private ulong _overflowAt;
    private ulong _sentAt;
    private ulong _receivedAt;

    // When the stop bits have gone, after which the next byte can start.
    private ulong _sendFreeAt;
    private ulong _receiveFreeAt;
    private ulong _convertedAt;
    private ulong _watchdogAt;
    private byte _watchdogKey;
    private byte _eventCommand;
    private byte _expired;
    private byte _control1;
    private byte _port2;
    private byte _serialControl;
    private byte _serialStatus;
    private ushort _baudRate;
    private bool _hasBaudLow;
    private byte _sending;
    private byte? _sendNext;
    private byte _arriving;
    private byte _received;
    private ushort _analogResult;
    private byte _analogChannel;
    private int _pulseWidth;
    private bool _externalLevel;

    /// <summary>
    ///  Gets the interrupts that the mask register lets through.
    /// </summary>
    public Mcs96Interrupts Mask { get; private set; }

    /// <summary>
    ///  Gets the interrupts that wait.
    /// </summary>
    public Mcs96Interrupts Pending { get; private set; }

    /// <summary>
    ///  Gets the share of the time, in 256ths, for which the PWM pin is high.
    /// </summary>
    public int PulseWidth => (_control1 & 1) != 0 ? _pulseWidth : 0;

    /// <summary>
    ///  Gets whether the last byte at the RXD pin has gone with its stop bit, so that the next can start.
    /// </summary>
    public bool CanReceive => States >= _receiveFreeAt;

    /// <summary>
    ///  Gets the states that the serial port takes over a byte with its start and stop bits.
    /// </summary>
    public int SerialStates => BitStates * 10;

    private ushort Timer1 => (ushort)((States - _timerStart) >> 3);

    // The baud rate is the crystal's over 64 times the register's low 15 bits and one.
    private int BitStates => 64 * ((_baudRate & 0x7FFF) + 1) / 3;

    /// <summary>
    ///  Sets the level of the EXTINT pin, whose rise is an interrupt.
    /// </summary>
    /// <param name="level">The level.</param>
    public void SetExternalInterrupt(bool level)
    {
        if (level && !_externalLevel && (_control1 & 2) == 0)
        {
            Pending |= Mcs96Interrupts.External;
        }

        _externalLevel = level;
    }

    /// <summary>
    ///  Starts a byte at the RXD pin.
    /// </summary>
    /// <param name="value">The byte.</param>
    public void Receive(byte value)
    {
        _arriving = value;
        _receivedAt = States + (ulong)(BitStates * 17 / 2);
        _receiveFreeAt = States + (ulong)SerialStates;
        ScheduleEvents();
    }

    private void ResetPeripherals()
    {
        Array.Fill(_events, (0, ulong.MaxValue));
        _timerStart = States;
        _overflowAt = States + 0x80000;
        _sentAt = _receivedAt = _convertedAt = _watchdogAt = ulong.MaxValue;
        _sendFreeAt = _receiveFreeAt = States;
        _watchdogKey = 0;
        _eventCommand = 0;
        _expired = 0;
        _control1 = 1;
        _port2 = 1;
        _serialControl = 0;
        _serialStatus = 0;
        _baudRate = 0;
        _hasBaudLow = false;
        _sendNext = null;
        _analogResult = 0;
        _pulseWidth = 0;
        Mask = Mcs96Interrupts.None;
        Pending = Mcs96Interrupts.None;
        ScheduleEvents();
    }

    private void ScheduleEvents()
    {
        ulong next = Math.Min(Math.Min(_overflowAt, _sentAt), Math.Min(_receivedAt, _convertedAt));
        next = Math.Min(next, _watchdogAt);
        foreach ((_, ulong at) in _events) { next = Math.Min(next, at); }
        _nextEvent = next;
    }

    private void RunEvents()
    {
        if (States >= _watchdogAt)
        {
            Reset();
            return;
        }

        if (States >= _overflowAt)
        {
            _overflowAt += 0x80000;
            _expired |= 0x20;
            if ((_control1 & 4) != 0) { Pending |= Mcs96Interrupts.TimerOverflow; }
        }

        if (States >= _convertedAt)
        {
            _convertedAt = ulong.MaxValue;
            _analogResult = (ushort)((_bus.ReadAnalog(_analogChannel) << 6) | _analogChannel);
            Pending |= Mcs96Interrupts.Converted;
        }

        if (States >= _sentAt)
        {
            _sentAt = ulong.MaxValue;
            _serialStatus |= 0x20;
            Pending |= Mcs96Interrupts.Serial;
            _bus.Transmit(_sending);
            if (_sendNext is { } value)
            {
                _sendNext = null;
                StartSending(value);
            }
        }

        if (States >= _receivedAt)
        {
            _receivedAt = ulong.MaxValue;
            if ((_serialControl & 8) != 0)
            {
                _received = _arriving;
                _serialStatus |= 0x40;
                Pending |= Mcs96Interrupts.Serial;
            }
        }

        for (int i = 0; i < EventRegisters; i++)
        {
            if (States < _events[i].At) { continue; }
            RunCommand(_events[i].Command);
            _events[i].At = ulong.MaxValue;
        }

        ScheduleEvents();
    }

    private void RunCommand(int command)
    {
        int channel = command & 0x0F;
        if (channel is >= 8 and < 12) { _expired |= (byte)(1 << (channel - 8)); }
        if (channel == 15) { StartConversion(); }
        if ((command & 0x10) != 0)
        {
            Pending |= channel < 8 ? Mcs96Interrupts.HighSpeedOutput : Mcs96Interrupts.SoftwareTimer;
        }
    }

    private void StartConversion()
    {
        _convertedAt = States + ConversionStates;
        _analogResult = (ushort)(_analogChannel | 8);
        ScheduleEvents();
    }

    private void StartSending(byte value)
    {
        ulong start = Math.Max(States, _sendFreeAt);
        _sending = value;
        _sentAt = start + (ulong)(BitStates * 9);
        _sendFreeAt = start + (ulong)SerialStates;
        ScheduleEvents();
    }

    private byte ReadPeripheral(int register)
    {
        switch (register)
        {
            case 0x02:
                return (byte)_analogResult;
            case 0x03:
                return (byte)(_analogResult >> 8);
            case 0x07:
                return _received;
            case 0x08:
                return (byte)Mask;
            case 0x09:
                return (byte)Pending;
            case 0x0A:
                return (byte)Timer1;
            case 0x0B:
                return (byte)(Timer1 >> 8);
            case 0x0E:
                return _bus.ReadPort0();
            case 0x10:
                return (byte)((_port2 & 0x21) | (_externalLevel ? 0x04 : 0) | 0x02);
            case 0x11:
                byte status = _serialStatus;
                _serialStatus = 0;
                return status;
            case 0x15:
                return (byte)(HasFreeEvent() ? 0 : 0x40);
            case 0x16:
                byte expired = _expired;
                _expired = 0;
                return expired;
            default:
                return 0;
        }
    }

    private bool HasFreeEvent() => Array.Exists(_events, value => value.At == ulong.MaxValue);

    private ushort ReadPeripheralWord(int register) => register == 0x0A
        ? Timer1
        : (ushort)(ReadPeripheral(register) | (ReadPeripheral(register + 1) << 8));

    private void WritePeripheral(int register, byte value)
    {
        switch (register)
        {
            case 0x02:
                _analogChannel = (byte)(value & 7);
                if ((value & 8) != 0) { StartConversion(); }
                break;
            case 0x06:
                _eventCommand = value;
                break;
            case 0x07:
                // The transmitter keeps one more byte while the last has data to go, and starts it after
                // the stop bit.
                if (_sentAt == ulong.MaxValue) { StartSending(value); }
                else { _sendNext = value; }
                break;
            case 0x08:
                Mask = (Mcs96Interrupts)value;
                break;
            case 0x09:
                Pending = (Mcs96Interrupts)value;
                break;
            case 0x0A:
                if (value == 0xE1 && _watchdogKey == 0x1E)
                {
                    _watchdogAt = States + 0xFF00;
                    ScheduleEvents();
                }

                _watchdogKey = value;
                break;
            case 0x0E:
                // The low byte comes first.
                _baudRate = (ushort)(_hasBaudLow ? (_baudRate & 0xFF) | (value << 8) : (_baudRate & 0xFF00) | value);
                _hasBaudLow = !_hasBaudLow;
                break;
            case 0x10:
                _port2 = value;
                break;
            case 0x11:
                _serialControl = value;
                break;
            case 0x16:
                _control1 = value;
                break;
            case 0x17:
                _pulseWidth = value;
                break;
        }
    }

    private void WritePeripheralWord(int register, ushort value)
    {
        if (register != 0x04)
        {
            WritePeripheral(register, (byte)value);
            WritePeripheral(register + 1, (byte)(value >> 8));
            return;
        }

        // Timer 2 has no clock here, so a command that waits for it never comes.
        if ((_eventCommand & 0x40) != 0) { return; }
        int free = Array.FindIndex(_events, entry => entry.At == ulong.MaxValue);
        if (free < 0) { return; }
        ulong now = (States - _timerStart) >> 3;
        ulong wait = (ushort)(value - (ushort)now);
        _events[free] = (_eventCommand, _timerStart + ((now + wait) << 3));
        ScheduleEvents();
    }
}
