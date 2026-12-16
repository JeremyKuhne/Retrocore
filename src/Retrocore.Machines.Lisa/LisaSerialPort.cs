// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Lisa;

/// <summary>
///  One of the Lisa's two RS-232 serial ports, a channel of the I/O board's Z8530 serial controller, as the other end
///  of its line sees it.
/// </summary>
/// <remarks>
///  <para>
///   What the channel sends goes to <see cref="Device"/>, whose file the host names with Record, and to <see
///   cref="Transmitted"/>, each character as its last bit leaves. The host's characters reach the channel through <see
///   cref="Sender"/>, each once the receiver is enabled and holds none, as a line with flow control sends them, a
///   character's time apart (<see cref="CyclesPerCharacter"/>); while the receiver is off, in local loopback, or held
///   off by auto enables without DCD, they wait. The time is the transmitter's: the receiver's own clock and word
///   length (WR11 bits 5-6, WR3 bits 6-7) are not consulted, as the Lisa's software sets both sides alike, and a
///   character arrives with all 8 bits.
///  </para>
///  <para>
///   The far end is a ready device by default (<see cref="FarEndReady"/>): it asserts the port's DCD and CTS, as
///   LisaEm's generic port does, so software that waits for carrier or clear to send, or sets the controller's auto
///   enables, sends and receives. Not ready, it asserts neither, as with nothing plugged in. The port's DTR and RTS
///   outputs are <see cref="DataTerminalReady"/> and <see cref="RequestToSend"/>; the far end does not act on them.
///  </para>
/// </remarks>
public sealed class LisaSerialPort : ISerialLine
{
    private readonly Scc8530 _scc;
    private readonly bool _channelB;

    /// <summary>
    ///  Creates the port on a channel of the serial controller.
    /// </summary>
    /// <param name="scc">The serial controller.</param>
    /// <param name="channelB">Whether it is channel B, else channel A.</param>
    internal LisaSerialPort(Scc8530 scc, bool channelB)
    {
        _scc = scc;
        _channelB = channelB;
        char letter = channelB ? 'B' : 'A';
        string id = $"serial{letter}";
        string name = $"Serial port {letter}";
        string controller = $"Z8530 SCC channel {letter}";
        Device = OutputDevice.SerialPort(id, name, "RS-232 serial port", controller);
        Sender = new SerialSender(this);
        Device.Input = Sender;
        FarEndReady = true;
    }

    /// <summary>
    ///  Gets or sets whether the far end of the line is a ready device, asserting the port's DCD and CTS; otherwise it
    ///  asserts neither, as with nothing plugged in.
    /// </summary>
    public bool FarEndReady
    {
        get;
        set
        {
            field = value;
            _scc.SetModemInputs(_channelB, carrierDetect: value, clearToSend: value);
        }
    }

    /// <summary>
    ///  Gets whether the port asserts DTR, as the channel's WR5 bit 7 sets it.
    /// </summary>
    public bool DataTerminalReady => _scc.DataTerminalReady(_channelB);

    /// <summary>
    ///  Gets whether the port asserts RTS, as the channel's WR5 bit 1 sets it.
    /// </summary>
    public bool RequestToSend => _scc.RequestToSend(_channelB);

    /// <summary>
    ///  Gets the port's output, which the host sends to a file, and through its input the host's characters.
    /// </summary>
    public OutputDevice Device { get; }

    /// <summary>
    ///  Gets the far end of the line, which sends the host's characters to the channel, its time counted in 68000
    ///  clocks.
    /// </summary>
    public SerialSender Sender { get; }

    /// <inheritdoc/>
    public Action<byte>? Transmitted { get; set; }

    /// <summary>
    ///  Gets the 68000 clocks one character takes at the channel's transmit settings, or 0 while its transmit clock has
    ///  no rate.
    /// </summary>
    public int CyclesPerCharacter => (int)Math.Min(_scc.CharacterTicks(_channelB), int.MaxValue);

    /// <inheritdoc/>
    public bool CanReceive => _scc.CanReceive(_channelB);

    /// <inheritdoc/>
    public void Receive(byte value) => _scc.ReceiveFromLine(_channelB, value);

    /// <summary>
    ///  Takes a character the channel has sent, as its last bit leaves.
    /// </summary>
    /// <param name="value">The character.</param>
    internal void Send(byte value)
    {
        Device.Send(value);
        Transmitted?.Invoke(value);
    }
}
