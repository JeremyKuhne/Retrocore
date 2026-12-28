// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Spectrum;

/// <summary>
///  The ZX Interface 1's RS-232 port, whose bits its ROM sends and takes one by one, and what is at the other end of its
///  cable: a file, or a printer.
/// </summary>
/// <remarks>
///  <para>
///   From Ian Logan's <i>Spectrum Microdrive Book</i> (1983), chapters 1 and 5, and what the ROM does. A line's 1 is a space and
///   its 0 a mark, the state between characters: a character is a 1, its eight bits inverted, bit 0 first, and at least two
///   0s from the ROM, or one from the other end. The names are the other end's, so the Spectrum sends on RX DATA and
///   takes from TX DATA. It sends only while DTR is 1, and shows with CTS at 1 that it takes characters.
///  </para>
///  <para>
///   The other end runs at <see cref="BaudRate"/>, which has to be the rate that <c>FORMAT "b"</c> or <c>FORMAT "t"</c>
///   has set for the Spectrum's. It samples each bit in its middle, and drops a character that has no stop bit
///   (<see cref="FramingErrors"/>). A character goes to <see cref="Printer"/>, or without one to <see cref="Device"/>,
///   which is always ready.
///  </para>
///  <para>
///   What the host sends waits for CTS, and one character goes each time. The ROM lowers CTS after a character, and also
///   takes one that comes soon after, but a sender that watches CTS has none to give. CTS is 0 after a reset until
///   the ROM raises it, which is this class's choice.
///  </para>
/// </remarks>
public sealed class SpectrumSerialPort : ISerialInput
{
    /// <summary>
    ///  The baud rate that the ROM starts with.
    /// </summary>
    public const int DefaultBaudRate = 9600;

    /// <summary>
    ///  The lowest baud rate of <c>FORMAT "b"</c>.
    /// </summary>
    public const int LowestBaudRate = 50;

    /// <summary>
    ///  The highest baud rate of <c>FORMAT "b"</c>.
    /// </summary>
    public const int HighestBaudRate = 19_200;

    // A character's bits: the start bit, eight of data and the stop bit.
    private const int Bits = 10;
    private const int Idle = -1;

    private readonly Queue<byte> _waiting = new();
    private double _bitTime;
    private long _now;

    // What the ROM sends: the bit that is sampled next, or Idle, and those that were.
    private int _receivedBit = Idle;
    private double _nextSample;
    private int _received;
    private bool _last;

    // What the other end sends: a character's bits from the start bit, as the line has them, and when it began.
    private int _sent;
    private long _sentAt;
    private bool _sends;

    /// <summary>
    ///  Creates the port with nothing but a file on it.
    /// </summary>
    /// <param name="clockHertz">The machine's clock.</param>
    internal SpectrumSerialPort(int clockHertz)
    {
        ClockHertz = clockHertz;
        BaudRate = DefaultBaudRate;
        Device.Input = this;
    }

    /// <summary>
    ///  Gets the port's output, which the host sends to a file.
    /// </summary>
    public OutputDevice Device { get; } = OutputDevice.SerialPort(
        "serial",
        "Serial port",
        "The ZX Interface 1's RS-232 port",
        "the ZX Interface 1, bit by bit");

    /// <summary>
    ///  Gets the printer's serial interface, or null without one.
    /// </summary>
    public SerialPrinterInterface? Printer { get; private set; }

    /// <summary>
    ///  Gets the machine's clock, whose T-states are the port's time.
    /// </summary>
    public int ClockHertz { get; }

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
            _bitTime = (double)ClockHertz / value;
        }
    }

    /// <summary>
    ///  Gets how many characters came without a stop bit, as at another baud rate than the ROM's.
    /// </summary>
    public int FramingErrors { get; private set; }

    /// <inheritdoc/>
    public int Pending => _waiting.Count;

    /// <inheritdoc/>
    public string? Refusal => Printer is null
        ? null
        : "The ZX Interface 1's serial port has a printer, which sends nothing.";

    /// <summary>
    ///  Gets DTR: whether the other end takes a character.
    /// </summary>
    internal bool IsReady => Printer is null || Printer.IsReady;

    /// <summary>
    ///  Gets TX DATA, the line to the Spectrum: <see langword="true"/> for a 1, a space.
    /// </summary>
    internal bool Input { get; private set; }

    /// <summary>
    ///  Connects a printer.
    /// </summary>
    /// <param name="printer">Its serial interface, whose ticks are the machine's T-states.</param>
    /// <exception cref="InvalidOperationException">There is one.</exception>
    public void Connect(SerialPrinterInterface printer)
    {
        ArgumentNullException.ThrowIfNull(printer);
        if (Printer is not null)
        {
            throw new InvalidOperationException("The ZX Interface 1's serial port has a printer.");
        }

        Printer = printer;
    }

    /// <inheritdoc/>
    public void Send(ReadOnlySpan<byte> values)
    {
        if (Refusal is { } refusal) { throw new InvalidOperationException(refusal); }
        foreach (byte value in values) { _waiting.Enqueue(value); }
    }

    /// <summary>
    ///  Forgets the characters that wait; one on the line goes on.
    /// </summary>
    public void Clear() => _waiting.Clear();

    /// <summary>
    ///  Runs a T-state.
    /// </summary>
    /// <param name="output">RX DATA, the line from the Spectrum: <see langword="true"/> for a 1, a space.</param>
    /// <param name="takes">CTS: whether the Spectrum takes a character.</param>
    internal void Tick(bool output, bool takes)
    {
        _now++;
        Printer?.Advance(1);
        if (_receivedBit != Idle)
        {
            if (_now >= _nextSample) { Sample(output); }
        }
        else if (output && !_last)
        {
            _receivedBit = 0;
            _received = 0;
            _nextSample = _now + (_bitTime / 2);
        }

        _last = output;

        if (_sends)
        {
            int bit = (int)((_now - _sentAt) / _bitTime);
            _sends = bit < Bits;
            Input = _sends && ((_sent >> bit) & 1) != 0;
        }
        else if (takes && _waiting.TryDequeue(out byte value))
        {
            _sends = true;
            _sentAt = _now;
            _sent = 1 | ((value ^ 0xFF) << 1);
            Input = true;
        }
    }

    private void Sample(bool output)
    {
        if (output) { _received |= 1 << _receivedBit; }

        // A start bit that is gone in its middle was none.
        if (_receivedBit == 0 && !output)
        {
            _receivedBit = Idle;
            return;
        }

        _nextSample += _bitTime;
        if (++_receivedBit < Bits) { return; }
        _receivedBit = Idle;
        if (output)
        {
            FramingErrors++;
            return;
        }

        byte value = (byte)~(_received >> 1);
        if (Printer is { } printer) { printer.Receive(value); }
        else { Device.Send(value); }
    }
}
