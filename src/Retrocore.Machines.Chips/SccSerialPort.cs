// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Chips;

/// <summary>
///  A serial port on a channel of an <see cref="Scc8530"/>, as the other end of its line sees it: one of the two
///  ports of the Lisa (RS-232), the Apple IIgs or the Macintosh (RS-422).
/// </summary>
/// <remarks>
///  <para>
///   What the channel sends goes to <see cref="Device"/>, whose file the host names with Record, and to <see
///   cref="Transmitted"/>, each character as its last bit leaves. The host's characters reach the channel through <see
///   cref="Sender"/>, each once the receiver is enabled and holds none, as a line with flow control sends them, a
///   character's time apart (<see cref="CyclesPerCharacter"/>); while the receiver is off, in local loopback, or held
///   off by auto enables without DCD, they wait. The time is the transmitter's: the receiver's own clock and word
///   length (WR11 bits 5-6, WR3 bits 6-7) are not consulted, as Apple's software sets both sides alike, and a
///   character arrives with all 8 bits.
///  </para>
///  <para>
///   The far end is a ready device by default (<see cref="FarEndReady"/>): it asserts the port's DCD and CTS, as
///   LisaEm's generic port does, so software that waits for carrier or clear to send, or sets the controller's auto
///   enables, sends and receives. Not ready, it asserts neither, as with nothing plugged in. A board that wires those
///   inputs another way, as the Macintosh's does, drives them itself, and says what each means there. The port's DTR
///   and RTS outputs are <see cref="DataTerminalReady"/> and <see cref="RequestToSend"/>; the far end does not act on
///   them.
///  </para>
/// </remarks>
public sealed class SccSerialPort : ISerialLine
{
    private readonly Scc8530 _scc;
    private readonly bool _channelB;
    private readonly Action? _readyChanged;
    private ISerialPrinter? _printer;

    /// <summary>
    ///  Creates the port on a channel of the serial controller.
    /// </summary>
    /// <param name="scc">The serial controller.</param>
    /// <param name="channelB">Whether it is channel B, else channel A.</param>
    /// <param name="id">Its device's identifier, such as <c>serialA</c>.</param>
    /// <param name="name">Its device's name, such as <c>Serial port A</c>.</param>
    /// <param name="description">What its device is, such as <c>RS-232 serial port</c>.</param>
    /// <param name="readyChanged">
    ///  Drives the channel's modem inputs when <see cref="FarEndReady"/> is set, on a board that doesn't take both from
    ///  the port; null has a ready far end assert DCD and CTS.
    /// </param>
    public SccSerialPort(
        Scc8530 scc,
        bool channelB,
        string id,
        string name,
        string description,
        Action? readyChanged = null)
    {
        ArgumentNullException.ThrowIfNull(scc);
        _readyChanged = readyChanged;
        _scc = scc;
        _channelB = channelB;
        string controller = $"Z8530 SCC channel {(channelB ? 'B' : 'A')}";
        Device = OutputDevice.SerialPort(id, name, description, controller);
        Sender = new SerialSender(this);
        Device.Input = Sender;
        FarEndReady = true;
    }

    /// <summary>
    ///  Gets or sets whether the far end of the line is a ready device, asserting the port's DCD and CTS; otherwise it
    ///  asserts neither, as with nothing plugged in. A board that drives those inputs itself gives them their levels.
    /// </summary>
    public bool FarEndReady
    {
        get;
        set
        {
            field = value;
            if (_readyChanged is not null) { _readyChanged(); }
            else { _scc.SetModemInputs(_channelB, carrierDetect: value, clearToSend: value); }
        }
    }

    /// <summary>
    ///  Connects a printer to the port, which is the ready far end while it can take characters and gets them in
    ///  <see cref="Device"/>'s place. The board runs it.
    /// </summary>
    /// <param name="printer">The printer, or the serial interface of one.</param>
    public void Connect(ISerialPrinter printer)
    {
        ArgumentNullException.ThrowIfNull(printer);
        printer.ReadyChanged = () => FarEndReady = printer.IsReady;
        printer.AnswerTo(Sender.Send);
        _printer = printer;
    }

    /// <summary>
    ///  Gets whether the port asserts DTR, as the channel's WR5 bit 7 sets it.
    /// </summary>
    public bool DataTerminalReady => _scc.DataTerminalReady(_channelB);

    /// <summary>
    ///  Gets whether the port asserts RTS (<see cref="Scc8530.RequestToSend"/>).
    /// </summary>
    public bool RequestToSend => _scc.RequestToSend(_channelB);

    /// <summary>
    ///  Gets the port's output, which the host sends to a file, and through its input the host's characters.
    /// </summary>
    public OutputDevice Device { get; }

    /// <summary>
    ///  Gets the far end of the line, which sends the host's characters to the channel, its time counted in the
    ///  controller's ticks.
    /// </summary>
    public SerialSender Sender { get; }

    /// <inheritdoc/>
    public Action<byte>? Transmitted { get; set; }

    /// <summary>
    ///  Gets the controller's ticks that one character takes at the channel's transmit settings, or 0 while its
    ///  transmit clock has no rate.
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
    public void Send(byte value)
    {
        if (_printer is { } printer) { printer.Receive(value); }
        else { Device.Send(value); }
        Transmitted?.Invoke(value);
    }
}
