// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Kaypro;

/// <summary>
///  The Kaypro II's RS-232 serial port, the SIO's channel A, and the device at the other end of its line.
/// </summary>
/// <remarks>
///  <para>
///   A character the program sends goes at once to <see cref="Device"/>, whose file the host names with Record. The
///   host's characters go to the SIO through <see cref="Sender"/> at the rate the program sets, each once the program
///   has read the last, as a line with flow control would, and only while the SIO's receiver is enabled. The far end
///   is taken as ready, as the SIO's DCD and CTS always read here.
///  </para>
///  <para>
///   The COM8116 baud rate generator gives the SIO sixteen clocks a bit at the rate in port 0, and the SIO divides
///   them by 1, 16, 32 or 64 as its write register 4 says; the ROM sets 300 baud and 16. The rates are the Kaypro II
///   Dealer Reference Manual's table 2-2.
///  </para>
/// </remarks>
public sealed class KayproSerialPort : ISerialLine
{
    private const int Channel = 0;

    // The rates of port 0's codes, in tenths of a baud.
    private static ReadOnlySpan<int> Rates =>
    [
        500, 750, 1100, 1345, 1500, 3000, 6000, 12_000,
        18_000, 20_000, 24_000, 36_000, 48_000, 72_000, 96_000, 192_000
    ];

    private readonly Z80Sio _sio;

    /// <summary>
    ///  Creates the port on the SIO.
    /// </summary>
    /// <param name="sio">The SIO, whose channel A the port is.</param>
    internal KayproSerialPort(Z80Sio sio)
    {
        _sio = sio;
        Sender = new(this);
        Device.Input = Sender;
    }

    /// <summary>
    ///  Gets the port's output, which the host sends to a file.
    /// </summary>
    public OutputDevice Device { get; } = OutputDevice.SerialPort(
        "serial",
        "Serial port",
        "RS-232 serial port",
        "Z80 SIO channel A");

    /// <summary>
    ///  Gets the far end of the line, which sends the host's characters to the SIO at its rate.
    /// </summary>
    public SerialSender Sender { get; }

    /// <summary>
    ///  Gets or sets the baud rate's code, port 0's low four bits: 0 (50 baud) to 15 (19,200).
    /// </summary>
    public int Rate { get; internal set; }

    /// <inheritdoc/>
    public Action<byte>? Transmitted { get; set; }

    /// <summary>
    ///  Gets the T-states one character takes on the line, its start, data, parity and stop bits.
    /// </summary>
    public int CyclesPerCharacter =>
        (int)(10L * KayproTiming.ClockHertz * _sio.HalfClocksPerCharacter(Channel) / (2 * 16 * Rates[Rate]));

    /// <inheritdoc/>
    public bool CanReceive => _sio.ReceiveEnabled(Channel) && !_sio.ReceiveFull(Channel);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The SIO gives a character of fewer than eight bits with ones above them.
    ///  </para>
    /// </remarks>
    public void Receive(byte value) => _sio.Receive(Channel, _sio.Assembled(Channel, value));

    /// <summary>
    ///  Takes a character the SIO sends.
    /// </summary>
    /// <param name="value">The character.</param>
    internal void Send(byte value)
    {
        Device.Send(value);
        Transmitted?.Invoke(value);
    }

    /// <summary>
    ///  Runs for a T-state: sends the program the host's next character when it is time.
    /// </summary>
    internal void Tick()
    {
        // What is left of the last character's time waits with nothing to send, so an idle line costs one test.
        if (Sender.Pending != 0) { Sender.Advance(1); }
    }
}
