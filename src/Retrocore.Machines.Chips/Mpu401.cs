// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  Roland's MPU-401 MIDI Processing Unit: a MIDI interface with a processor that plays and records eight tracks by its
///  own clock, or passes bytes through in its UART mode.
/// </summary>
/// <remarks>
///  <para>
///   From Roland's <i>MPU-401 Technical Reference Manual</i>, version 1.5 (May 1985), which describes the unit's version
///   1.5A program by what the host sends and gets. This does what the manual says, and doesn't run the program.
///  </para>
///  <para>
///   The manual gives no times but the music's. These are readings: a byte from the host is taken
///   <see cref="Latency"/> microseconds after it is written, the next byte for the host comes as long after the last was
///   read, and a tempo that changes by degrees moves on each MIDI clock. The status's six other bits, which the manual
///   doesn't mention, read 1. In UART mode the unit holds one byte beside the one that it is sending, as its processor's
///   serial port does.
///  </para>
///  <para>
///   Left out are the tape and DIN sync connectors, so that the unit's clock stands still while it is told to follow the
///   tape, the metronome's sound, and the play counters that recording sends first once <c>EDh</c> has chosen them: the
///   manual doesn't say in what form. An incoming common message that repeats one of the host's isn't dropped, and an
///   exclusive message from MIDI IN that stops short holds MIDI OUT until another status comes.
///  </para>
/// </remarks>
public sealed partial class Mpu401
{
    /// <summary>
    ///  The microseconds that the unit takes over a byte from or for the host.
    /// </summary>
    public const int Latency = 40;

    // The status's bits, both active low: the unit has a byte for the host (DSR), and can take one (DRR).
    private const byte NoData = 0x80;
    private const byte Busy = 0x40;
    private const byte OtherBits = 0x3F;

    private const byte Acknowledge = 0xFE;
    private const byte ResetCommand = 0xFF;
    private const byte UartCommand = 0x3F;

    // A start bit, eight bits and a stop bit at 31,250 baud.
    private const int MicrosecondsPerByte = 320;

    // The bytes that may wait for MIDI OUT before the unit stops taking more from the host.
    private const int TransmitLimit = 64;

    private const long Never = long.MaxValue;

    // Time is counted so that both a clock and a microsecond's million are whole numbers of units.
    private readonly long _unitsPerSecond;
    private readonly long _unitsPerClock;
    private readonly long _latency;
    private readonly long _byteTime;

    private readonly Queue<byte> _toHost = [];

    private long _now;
    private long _due = Never;

    private byte _hostByte;
    private bool _hasHostByte;
    private long _hostByteAt = Never;

    private byte _written;
    private bool _isCommand;
    private long _writtenAt = Never;

    private byte _transmitting;
    private long _transmitEnds = Never;

    private bool _isUart;

    /// <summary>
    ///  Creates the unit.
    /// </summary>
    /// <param name="clock">The clock that <see cref="Advance"/> counts.</param>
    public Mpu401(ClockRate clock)
    {
        _unitsPerSecond = checked((long)clock.Numerator);
        _unitsPerClock = checked((long)clock.Denominator);
        _latency = _unitsPerSecond * Latency / 1_000_000;
        _byteTime = _unitsPerSecond * MicrosecondsPerByte / 1_000_000;
        ResetState();
        Schedule();
    }

    /// <summary>
    ///  Gets or sets what takes a byte that MIDI OUT has sent, as its last bit goes.
    /// </summary>
    public Action<byte>? Transmitted { get; set; }

    /// <summary>
    ///  Sets the callback for when the unit starts to have something to do.
    /// </summary>
    public Action? Wake { private get; set; }

    /// <summary>
    ///  Gets whether the unit is in its UART mode.
    /// </summary>
    public bool IsUart => _isUart;

    /// <summary>
    ///  Gets the interrupt line: the unit has a byte for the host.
    /// </summary>
    public bool Interrupt => _hasHostByte;

    /// <summary>
    ///  Gets whether time matters to the unit, or an interrupt is asked for.
    /// </summary>
    public bool IsActive => _due != Never || _hasHostByte || _clockSource == ClockSource.Midi;

    /// <summary>
    ///  Gets the status: bit 7 is 0 while there is a byte for the host, and bit 6 is 0 while the unit can take one.
    /// </summary>
    public byte Status =>
        (byte)(OtherBits | (_hasHostByte ? 0 : NoData) | (_writtenAt == Never ? 0 : Busy));

    /// <summary>
    ///  Reads the byte for the host, which is the last one again when there is no new one.
    /// </summary>
    /// <returns>The byte.</returns>
    public byte ReadData()
    {
        if (_hasHostByte)
        {
            _hasHostByte = false;
            if (_toHost.Count != 0) { _hostByteAt = _now + _latency; }
            Schedule();
        }

        return _hostByte;
    }

    /// <summary>
    ///  Writes a data byte.
    /// </summary>
    /// <param name="value">The byte.</param>
    public void WriteData(byte value) => Write(value, isCommand: false);

    /// <summary>
    ///  Writes a command.
    /// </summary>
    /// <param name="value">The command.</param>
    public void WriteCommand(byte value) => Write(value, isCommand: true);

    /// <summary>
    ///  Runs clocks.
    /// </summary>
    /// <param name="clocks">The clocks.</param>
    public void Advance(int clocks)
    {
        _now += clocks * _unitsPerClock;
        while (_now >= _due) { RunDue(); }
    }

    /// <summary>
    ///  Takes the RESET line, which leaves the unit as it is at power-on. A byte that MIDI OUT is sending ends.
    /// </summary>
    public void Reset()
    {
        ResetState();
        Schedule();
    }

    private void Write(byte value, bool isCommand)
    {
        // A byte that comes while the last one waits takes its place.
        _written = value;
        _isCommand = isCommand;
        if (_writtenAt == Never) { _writtenAt = _now + _latency; }
        Schedule();
    }

    private void ResetState()
    {
        _toHost.Clear();
        ResetTransmitter();
        _hasHostByte = false;
        _hostByteAt = _writtenAt = Never;
        _isUart = false;
        ResetSequencer();
        ResetReceiver();
    }

    // Does the one thing that is due first.
    private void RunDue()
    {
        long now = _now;
        _now = _due;
        if (_transmitEnds == _due)
        {
            _transmitEnds = Never;
            Transmitted?.Invoke(_transmitting);
        }
        else if (_hostByteAt == _due)
        {
            _hostByteAt = Never;
            if (_toHost.TryDequeue(out _hostByte)) { _hasHostByte = true; }
        }
        else if (_writtenAt == _due)
        {
            TakeWritten();
        }
        else
        {
            RunTempoClock();
        }

        Schedule();
        _now = now;
    }

    private void Schedule()
    {
        if (_transmitEnds == Never
            && (_transmitRealTime.TryDequeue(out _transmitting) || _transmit.TryDequeue(out _transmitting)))
        {
            _transmitEnds = _now + _byteTime;
        }

        bool wasActive = IsActive;
        _due = Math.Min(Math.Min(_transmitEnds, _hostByteAt), Math.Min(_writtenAt, _tempoClockAt));
        if (!wasActive && IsActive) { Wake?.Invoke(); }
    }

    private void TakeWritten()
    {
        if (!_isCommand && _transmit.Count >= (_isUart ? 1 : TransmitLimit))
        {
            // The host waits until there is room.
            _writtenAt = _transmitEnds + 1;
            return;
        }

        _writtenAt = Never;
        byte value = _written;
        if (!_isUart)
        {
            if (_isCommand) { TakeCommand(value); }
            else { TakeData(value); }
        }
        else if (!_isCommand)
        {
            _transmit.Enqueue(value);
        }
        else if (value == ResetCommand)
        {
            // Leaving this mode is the one command that isn't acknowledged.
            ResetState();
        }
    }

    private void SendToHost(byte value)
    {
        _toHost.Enqueue(value);
        if (!_hasHostByte && _hostByteAt == Never) { _hostByteAt = _now + _latency; }
    }
}
