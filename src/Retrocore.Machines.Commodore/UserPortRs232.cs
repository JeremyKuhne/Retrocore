// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Commodore;

/// <summary>
///  An RS-232 interface on the user port of a VIC-20, 64 or 128, and what is at the other end of its cable: a terminal,
///  which the host shows and types on, or a file.
/// </summary>
/// <remarks>
///  <para>
///   None of the three has a serial chip: the kernal, or a terminal program, times each bit itself. The lines are those
///   of the <i>Commodore 64 Programmer's Reference Guide</i>'s table 6-1, at the port's TTL levels, where a 1 is a mark,
///   the state between characters. Port B has received data (bit 0), RTS (1) and DTR (2), which the computer drives, RI
///   (3), DCD (4), CTS (6) and DSR (7). Received data also reaches the chip's edge input, CIA 2's FLAG on the 64 and 128
///   and VIA 1's CB1 on the VIC-20, so that a start bit interrupts. Sent data is CIA 2's PA2, or VIA 1's CB2.
///  </para>
///  <para>
///   Commodore's interface changes the voltages and leaves a control line's 1 as on: the kernal's x-line handshake takes
///   CTS and DSR at 1 as there. The other end is always there, so DSR and DCD are 1, and RI, as nobody rings, 0. CTS
///   follows RTS, as a half duplex modem's does: the 64's and 128's kernal waits for CTS to fall before it raises RTS,
///   and then for CTS. DTR does nothing. Bit 5 is not connected.
///  </para>
///  <para>
///   The other end runs at <see cref="BaudRate"/>, which has to be the program's too, with eight bits and a stop bit; a
///   parity bit in place of the eighth is in bit 7 of what it gets. It finds a character by its fall, samples each bit
///   in its middle, and drops one without a stop bit (<see cref="FramingErrors"/>). What the host sends goes one
///   character after another, as on a line with no flow control: a program that doesn't keep up loses some.
///  </para>
/// </remarks>
public sealed class UserPortRs232 : ISerialInput
{
    /// <summary>
    ///  The baud rate of the other end unless it is set.
    /// </summary>
    public const int DefaultBaudRate = 1200;

    /// <summary>
    ///  The lowest baud rate, the kernal's lowest.
    /// </summary>
    public const int LowestBaudRate = 50;

    /// <summary>
    ///  The highest baud rate, the highest that the kernal's control register has a code for; its own table ends at 2,400
    ///  baud, or 3,600 on the VIC-20.
    /// </summary>
    public const int HighestBaudRate = 19_200;

    // Port B's lines.
    private const int ReceivedDataLine = 0x01;
    private const int RequestToSendLine = 0x02;
    private const int RingIndicatorLine = 0x08;
    private const int ClearToSendLine = 0x40;

    // A character's bits: the start bit, eight of data and the stop bit.
    private const int Bits = 10;
    private const int Idle = -1;

    private readonly Queue<byte> _waiting = new();
    private readonly double _clockHertz;
    private double _cyclesPerBit;
    private long _now;

    // What the computer sends: the bit that is sampled next, or Idle, and those that were.
    private int _sampledBit = Idle;
    private double _nextSample;
    private int _sampled;
    private bool _lastSentData = true;

    // What the other end sends: a character's bits from the start bit, and when it began and its next bit does.
    private int _sentBit = Idle;
    private int _sent;
    private double _nextBit;

    /// <summary>
    ///  Creates the interface with an idle line.
    /// </summary>
    /// <param name="clockHertz">How often <see cref="Tick"/> is called in a second.</param>
    public UserPortRs232(double clockHertz)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(clockHertz);
        _clockHertz = clockHertz;
        BaudRate = DefaultBaudRate;
        Device.Input = this;
    }

    /// <summary>
    ///  Gets the port's output, which the host sends to a file or shows.
    /// </summary>
    public OutputDevice Device { get; } = OutputDevice.SerialPort(
        "rs232",
        "RS-232",
        "RS-232 interface on the user port",
        "the user port, bit by bit");

    /// <summary>
    ///  Gets or sets the baud rate of the other end.
    /// </summary>
    /// <exception cref="ArgumentOutOfRangeException">The rate isn't 50 to 19,200 baud.</exception>
    public int BaudRate
    {
        get;
        set
        {
            ArgumentOutOfRangeException.ThrowIfLessThan(value, LowestBaudRate);
            ArgumentOutOfRangeException.ThrowIfGreaterThan(value, HighestBaudRate);
            field = value;
            _cyclesPerBit = _clockHertz / value;
        }
    }

    /// <summary>
    ///  Gets how many characters came without a stop bit, as at another baud rate than the program's.
    /// </summary>
    public int FramingErrors { get; private set; }

    /// <summary>
    ///  Gets received data, the line to the computer: <see langword="true"/> for a 1.
    /// </summary>
    public bool ReceivedData { get; private set; } = true;

    /// <inheritdoc/>
    public int Pending => _waiting.Count;

    /// <inheritdoc/>
    public string? Refusal => null;

    /// <inheritdoc/>
    public void Send(ReadOnlySpan<byte> values)
    {
        foreach (byte value in values) { _waiting.Enqueue(value); }
    }

    /// <summary>
    ///  Forgets the characters that wait; one on the line goes on.
    /// </summary>
    public void Clear() => _waiting.Clear();

    /// <summary>
    ///  Gets the levels that the interface puts on port B.
    /// </summary>
    /// <param name="output">What the computer drives there, with its inputs at 1.</param>
    /// <returns>The levels.</returns>
    public byte PortB(byte output)
    {
        int levels = 0xFF & ~RingIndicatorLine;
        if (!ReceivedData) { levels &= ~ReceivedDataLine; }
        if ((output & RequestToSendLine) == 0) { levels &= ~ClearToSendLine; }
        return (byte)levels;
    }

    /// <summary>
    ///  Runs a cycle of the computer's clock.
    /// </summary>
    /// <param name="sentData">Sent data, the line from the computer: <see langword="true"/> for a 1.</param>
    /// <returns>Whether <see cref="ReceivedData"/> changed.</returns>
    public bool Tick(bool sentData)
    {
        _now++;
        if (_sampledBit != Idle)
        {
            if (_now >= _nextSample) { Sample(sentData); }
        }
        else if (!sentData && _lastSentData)
        {
            _sampledBit = 0;
            _sampled = 0;
            _nextSample = _now + (_cyclesPerBit / 2);
        }

        _lastSentData = sentData;
        return (_sentBit != Idle || _waiting.Count != 0) && SendToComputer();
    }

    private void Sample(bool sentData)
    {
        // A start bit that is gone in its middle was none.
        if (_sampledBit == 0 && sentData)
        {
            _sampledBit = Idle;
            return;
        }

        if (sentData) { _sampled |= 1 << _sampledBit; }
        _nextSample += _cyclesPerBit;
        if (++_sampledBit < Bits) { return; }

        _sampledBit = Idle;
        if (sentData) { Device.Send((byte)(_sampled >> 1)); }
        else { FramingErrors++; }
    }

    private bool SendToComputer()
    {
        if (_sentBit == Idle)
        {
            Start(_now);
        }
        else if (_now < _nextBit)
        {
            return false;
        }
        else if (++_sentBit < Bits)
        {
            _nextBit += _cyclesPerBit;
        }
        else if (_waiting.Count != 0)
        {
            Start(_nextBit);
        }
        else
        {
            _sentBit = Idle;
        }

        bool level = _sentBit == Idle || ((_sent >> _sentBit) & 1) != 0;
        bool changed = level != ReceivedData;
        ReceivedData = level;
        return changed;

        void Start(double at)
        {
            _sentBit = 0;
            _sent = (_waiting.Dequeue() << 1) | (1 << (Bits - 1));
            _nextBit = at + _cyclesPerBit;
        }
    }
}
