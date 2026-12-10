// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Trs80Model100;

/// <summary>
///  The Model 100's serial port: the IM6402 UART, clocked by the 81C55's timer, on the RS-232 connector or the modem
///  as port B bit 3 chooses.
/// </summary>
/// <remarks>
///  <para>
///   The UART's 16x clock is the timer's output (TO), as the <i>Technical Reference Manual</i> gives it; the ROM sets
///   the timer's count to 16 times the bit's length in CPU cycles (8 for 19,200 baud, 512 for 300). With port B bit 3
///   low the UART is on the RS-232 connector: what it sends goes to <see cref="Device"/>, whose file the host names
///   with Record, and to <see cref="Transmitted"/>, and the other end of the line delivers characters with
///   <see cref="Receive"/>, as <see cref="Sender"/> does with the host's. With bit 3 high it is on the modem, which has
///   no telephone line here: what it sends is lost, nothing arrives, and there is never a carrier.
///  </para>
/// </remarks>
public sealed class Trs80Model100Serial : ISerialLine
{
    private readonly Pio8155 _pio;

    /// <summary>
    ///  Builds the port.
    /// </summary>
    /// <param name="pio">The 81C55, whose timer clocks the UART and whose port B bit 3 picks the modem.</param>
    internal Trs80Model100Serial(Pio8155 pio)
    {
        _pio = pio;
        Uart.Transmitted = Send;
        Sender = new(this);
        Device.Input = Sender;
    }

    /// <summary>
    ///  Gets the UART.
    /// </summary>
    public Uart6402 Uart { get; } = new();

    /// <summary>
    ///  Gets the RS-232 port's output, which the host sends to a file.
    /// </summary>
    public OutputDevice Device { get; } = OutputDevice.SerialPort(
        "serial",
        "RS-232 port",
        "RS-232C serial port",
        "IM6402 UART at $C8 and $D8");

    /// <summary>
    ///  Gets the far end of the RS-232 line, which sends the host's characters to the UART at its rate, each once the
    ///  last has been read, as a line with flow control would.
    /// </summary>
    public SerialSender Sender { get; }

    /// <summary>
    ///  Gets whether port B bit 3 puts the UART on the modem rather than the RS-232 connector.
    /// </summary>
    public bool OnModem => (_pio.PortB & 0x08) != 0;

    /// <inheritdoc/>
    public Action<byte>? Transmitted { get; set; }

    /// <summary>
    ///  Gets the CPU cycles one character takes: the UART's 16x clocks for its format, each the timer's count.
    /// </summary>
    public int CyclesPerCharacter => Uart.ClocksPerCharacter * _pio.TimerCount;

    /// <summary>
    ///  Gets whether the UART can take a character from the RS-232 line: it is on the RS-232 connector, the timer is
    ///  clocking it, and its receive buffer is empty.
    /// </summary>
    public bool CanReceive => !OnModem && _pio.TimerRunning && !Uart.HasData;

    /// <summary>
    ///  Delivers a character from the RS-232 line to the UART; while it is on the modem, the character is lost.
    /// </summary>
    /// <param name="value">The character.</param>
    public void Receive(byte value)
    {
        if (!OnModem) { Uart.Receive(value); }
    }

    /// <summary>
    ///  Advances the far end of the line one CPU cycle.
    /// </summary>
    internal void Tick() => Sender.Advance(1);

    private void Send(byte value)
    {
        if (OnModem) { return; }
        Device.Send(value);
        Transmitted?.Invoke(value);
    }
}
