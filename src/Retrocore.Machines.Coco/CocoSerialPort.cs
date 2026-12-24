// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Coco;

/// <summary>
///  The Color Computer's serial I/O port, the four-pin DIN that BASIC drives bit by bit (the "bit-banger"): PIA 1's
///  PA1 sends, PB0 reads.
/// </summary>
/// <remarks>
///  <para>
///   Both lines are at TTL levels inside the machine, where a 1 is a mark (the line's idle state): BASIC holds PA1 at 1
///   and sends a character as a 0 start bit, eight data bits from bit 0 (seven in Color BASIC 1.0), and a 1 stop bit,
///   timing each bit in a loop (<c>PRINTR</c>, at <c>LPTBTD</c>'s rate, 600 baud from power on). What the port sends is
///   read here as a receiver at the other end of the cable would read it, at <see cref="BaudRate"/>: a fall starts a
///   character, the start bit is checked half way through, each bit is sampled in its middle, and a character whose
///   stop bit is a 0 is dropped and counted in <see cref="FramingErrors"/>. Whole characters go to
///   <see cref="Printer"/>, or without one to <see cref="Device"/>, whose file the host names with Record, and to
///   <see cref="Transmitted"/>. Each goes as its stop bit is sampled, half way through it.
///  </para>
///  <para>
///   What PB0 reads depends on the cable. A serial printer's cable (<see cref="CocoSerialCable.Printer"/>) connects the
///   printer's busy line, which Color BASIC waits on after each character (and 1.2 and later before each one too): PB0
///   reads 0 while the printer that <see cref="Connect"/> gave it is ready, and always without one. A line's cable
///   (<see cref="CocoSerialCable.Line"/>) connects the other end's data: idle at 1, and each character from
///   <see cref="Receive"/> as a start bit, eight data bits and a stop bit at <see cref="BaudRate"/>, one after another.
///   The carrier detect pin, on PIA 1's CA1, is not driven.
///  </para>
///  <para>
///   On the CoCo 3 the serial input also reaches the GIME, whose serial interrupt (bit 2 of <c>$FF92</c> and
///   <c>$FF93</c>) the bus raises as PB0 falls, at each start bit.
///  </para>
///  <para>
///   The port is the cable and what is at its other end, which the RESET button does not reach: a character coming in
///   goes on. One going out is cut short, as PIA 1's reset returns PA1 to a mark and the rest of its bits read as 1s.
///   Changing <see cref="BaudRate"/> or <see cref="Cable"/> while a character is on the line garbles it, as changing
///   the other end's settings would; characters waiting to be sent stay waiting.
///  </para>
/// </remarks>
public sealed class CocoSerialPort : ISerialLine, ISerialInput
{
    /// <summary>
    ///  The baud rate the port starts at, Color BASIC's from power on.
    /// </summary>
    public const int DefaultBaudRate = 600;

    private readonly Queue<byte> _incoming = new();
    private double _unitsPerBit;

    // The receiver of what PA1 sends: -1 idle, 0 the start bit, 1-8 the data bits, 9 the stop bit.
    private int _receiveBit = -1;
    private ulong _receiveStart;
    private double _nextSample;
    private int _receiveShift;
    private bool _lastOutput = true;

    // When the printer was last run to.
    private ulong _printerTime;

    // The sender of what PB0 reads on a line's cable.
    private bool _sending;
    private ulong _sendStart;
    private byte _sendData;

    /// <summary>
    ///  Creates the port with a printer's cable at 600 baud.
    /// </summary>
    public CocoSerialPort()
    {
        BaudRate = DefaultBaudRate;
        Device.Input = this;
    }

    /// <summary>
    ///  Gets the port's output, which the host sends to a file.
    /// </summary>
    public OutputDevice Device { get; } = OutputDevice.SerialPort(
        "serial",
        "Serial I/O",
        "Serial I/O port (4-pin DIN), driven bit by bit",
        "PIA 1: PA1 sends, PB0 receives");

    /// <summary>
    ///  Gets or sets what the cable connects to PB0.
    /// </summary>
    public CocoSerialCable Cable
    {
        get;
        set
        {
            field = value;
            if (!_sending) { Input = value == CocoSerialCable.Line; }
        }
    }

    /// <summary>
    ///  Gets the printer's serial interface, or null without one, when what is sent goes to <see cref="Device"/>.
    /// </summary>
    public SerialPrinterInterface? Printer { get; private set; }

    /// <summary>
    ///  Connects a printer to a printer's cable, before the machine starts.
    /// </summary>
    /// <param name="printer">Its interface, whose ticks are the machine's time units.</param>
    /// <exception cref="InvalidOperationException">There is one already, or the cable is a line's.</exception>
    public void Connect(SerialPrinterInterface printer)
    {
        ArgumentNullException.ThrowIfNull(printer);
        if (Printer is not null) { throw new InvalidOperationException("The serial I/O port has a printer."); }
        if (Cable != CocoSerialCable.Printer)
        {
            throw new InvalidOperationException("The serial I/O port has a line's cable.");
        }

        Printer = printer;
    }

    /// <summary>
    ///  Gets or sets the baud rate the other end of the cable runs at.
    /// </summary>
    /// <exception cref="ArgumentOutOfRangeException">The rate is not 50 to 19,200 baud.</exception>
    public int BaudRate
    {
        get;
        set
        {
            ArgumentOutOfRangeException.ThrowIfLessThan(value, 50);
            ArgumentOutOfRangeException.ThrowIfGreaterThan(value, 19_200);
            field = value;
            _unitsPerBit = CocoTiming.TimeRate.Hertz / value;
        }
    }

    /// <summary>
    ///  Gets how many characters PA1 sent whose stop bit was a 0.
    /// </summary>
    public int FramingErrors { get; private set; }

    /// <summary>
    ///  Gets the level PB0 reads: true for a 1.
    /// </summary>
    public bool Input { get; private set; }

    /// <inheritdoc/>
    public Action<byte>? Transmitted { get; set; }

    /// <summary>
    ///  Gets the CPU cycles, at the slow rate, one character takes at <see cref="BaudRate"/>: ten bits.
    /// </summary>
    public int CyclesPerCharacter => (int)Math.Ceiling(10 * CocoTiming.ClockHertz / BaudRate);

    /// <summary>
    ///  Gets whether a line's cable is idle: nothing is being sent to PB0 or waiting to be.
    /// </summary>
    public bool CanReceive => Cable == CocoSerialCable.Line && !_sending && _incoming.Count == 0;

    /// <summary>
    ///  Gets the number of characters waiting to be sent to PB0.
    /// </summary>
    public int Pending => _incoming.Count;

    /// <inheritdoc/>
    public string? Refusal => Cable == CocoSerialCable.Line
        ? null
        : "The serial I/O port has a printer's cable, which carries no data to the machine: "
            + "launch with serialCable \"line\".";

    /// <summary>
    ///  Sends a character to PB0 on a line's cable, after any already waiting; a printer's cable has no data to
    ///  carry, so it is dropped.
    /// </summary>
    /// <param name="value">The character.</param>
    public void Receive(byte value)
    {
        if (Cable == CocoSerialCable.Line) { _incoming.Enqueue(value); }
    }

    /// <summary>
    ///  Sends characters to PB0 on a line's cable, after any already waiting, one after another at
    ///  <see cref="BaudRate"/>, as a line without flow control would: a program that does not keep up loses them.
    /// </summary>
    /// <param name="values">The characters.</param>
    /// <exception cref="InvalidOperationException">The cable is a printer's (<see cref="Refusal"/>).</exception>
    public void Send(ReadOnlySpan<byte> values)
    {
        if (Refusal is { } refusal) { throw new InvalidOperationException(refusal); }
        foreach (byte value in values) { _incoming.Enqueue(value); }
    }

    /// <summary>
    ///  Forgets the characters waiting to be sent to PB0; one on the line goes on.
    /// </summary>
    public void Clear() => _incoming.Clear();

    /// <summary>
    ///  Advances the port to a time: samples PA1 for the receiver, and moves PB0 through what is being sent.
    /// </summary>
    /// <param name="now">The machine's time, in its time units.</param>
    /// <param name="output">PA1's level: true for a 1.</param>
    /// <returns>Whether PB0 fell.</returns>
    internal bool Tick(ulong now, bool output)
    {
        ReceiveFromMachine(now, output);
        Printer?.Advance((long)(now - _printerTime));
        _printerTime = now;
        bool input = SendToMachine(now);
        bool fell = Input && !input;
        Input = input;
        return fell;
    }

    private void ReceiveFromMachine(ulong now, bool output)
    {
        if (_receiveBit < 0)
        {
            if (_lastOutput && !output)
            {
                _receiveBit = 0;
                _receiveStart = now;
                _nextSample = now + (_unitsPerBit / 2);
            }
        }
        else if (now >= _nextSample)
        {
            switch (_receiveBit)
            {
                case 0:
                    // A start bit that is a 1 half way through was a glitch.
                    if (output) { _receiveBit = -2; }
                    _receiveShift = 0;
                    break;
                case <= 8:
                    if (output) { _receiveShift |= 1 << (_receiveBit - 1); }
                    break;
                default:
                    if (output)
                    {
                        if (Printer is { } printer) { printer.Receive((byte)_receiveShift); }
                        else { Device.Send((byte)_receiveShift); }
                        Transmitted?.Invoke((byte)_receiveShift);
                    }
                    else
                    {
                        FramingErrors++;
                    }

                    _receiveBit = -2;
                    break;
            }

            _receiveBit++;
            _nextSample = _receiveStart + ((_receiveBit + 0.5) * _unitsPerBit);
        }

        _lastOutput = output;
    }

    private bool SendToMachine(ulong now)
    {
        if (Cable == CocoSerialCable.Printer)
        {
            _sending = false;
            return Printer is { IsReady: false };
        }

        if (!_sending)
        {
            if (!_incoming.TryDequeue(out _sendData)) { return true; }
            _sending = true;
            _sendStart = now;
        }

        int bit = (int)((now - _sendStart) / _unitsPerBit);
        if (bit >= 10)
        {
            // The stop bit has ended; the next character starts here.
            _sending = false;
            return SendToMachine(now);
        }

        return bit switch
        {
            0 => false,
            <= 8 => (_sendData & (1 << (bit - 1))) != 0,
            _ => true
        };
    }
}
