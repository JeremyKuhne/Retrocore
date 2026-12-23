// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Imsai;

/// <summary>
///  IMSAI's SIO 2 serial board: two 8251 USARTs and a control port, in a block of 16 ports.
/// </summary>
/// <remarks>
///  <para>
///   From the <i>IMSAI 8080 User Manual</i>'s SIO 2 section (pp. 9-20 to 9-22) and the board's schematic. The high four
///   address bits are jumpers; the low four each choose something: bit 1 channel A, bit 2 channel B, bit 3 the control
///   port, and bit 0 an 8251's control and status rather than its data. So at base 0 channel A is at $02 and $03,
///   channel B at $04 and $05, and the control port at $08.
///  </para>
///  <para>
///   Written, the control port enables a channel's interrupts (bits 0 and 4) and drives its carrier detect output (1
///   and 5). Read, it gives each channel's carrier detect (2 and 6) and clear to send (3 and 7) inputs; the other bits
///   read 1. A channel's interrupt is its TxRDY, TxEMPTY, RxRDY and SYNDET outputs together, though SYNDET stays low
///   here, as <see cref="Usart8251"/> does not synchronize. The board's jumpers take
///   it to one of the bus's eight vectored interrupt lines, which need a PIC-8, and not to the CPU.
///  </para>
///  <para>
///   The transmit and receive clocks are the CPU's divided by 13, for 9600 baud at 16 clocks a bit, and halved for each
///   rate below; 110 baud is the 2400 baud clock divided by 22.
///  </para>
/// </remarks>
public sealed class ImsaiSio2
{
    // CPU cycles in a clock for 9600 baud and 2400 baud.
    private const int Clock9600 = 13;
    private const int Clock2400 = Clock9600 * 4;

    private const byte ReadsAsOne = 0b0011_0011;
    private const byte ClearToSendIn = 0x08;

    private readonly byte _base;
    private byte _control;

    /// <summary>
    ///  Creates the board.
    /// </summary>
    /// <param name="basePort">The first of its 16 ports.</param>
    /// <param name="baudRate">The baud rate its jumpers give both channels.</param>
    public ImsaiSio2(byte basePort, int baudRate)
    {
        _base = (byte)(basePort & 0xF0);
        ChannelA.CyclesPerClock = ChannelB.CyclesPerClock = CyclesPerClock(baudRate);
    }

    /// <summary>
    ///  Gets the baud rates the jumpers offer, for 16 clocks a bit.
    /// </summary>
    public static IReadOnlyList<int> BaudRates { get; } = [75, 110, 150, 300, 600, 1200, 2400, 4800, 9600];

    /// <summary>
    ///  Gets the first channel's 8251.
    /// </summary>
    public Usart8251 ChannelA { get; } = new(Usart8251Model.I8251);

    /// <summary>
    ///  Gets the second channel's 8251.
    /// </summary>
    public Usart8251 ChannelB { get; } = new(Usart8251Model.I8251);

    /// <summary>
    ///  Gets whether channel A requests an interrupt.
    /// </summary>
    public bool InterruptA => (_control & 0x01) != 0 && Requests(ChannelA);

    /// <summary>
    ///  Gets whether channel B requests an interrupt.
    /// </summary>
    public bool InterruptB => (_control & 0x10) != 0 && Requests(ChannelB);

    /// <summary>
    ///  Gets whether the board answers a port.
    /// </summary>
    /// <param name="port">The port.</param>
    /// <returns><see langword="true"/> when it does.</returns>
    public bool Answers(byte port) => (port & 0xF0) == _base && (port & 0x0E) != 0;

    /// <summary>
    ///  Reads a port.
    /// </summary>
    /// <param name="port">The port.</param>
    /// <returns>The value.</returns>
    public byte Read(byte port) => Chip(port)?.Read(port & 1) ?? ControlStatus;

    /// <summary>
    ///  Reads a port without side effects.
    /// </summary>
    /// <param name="port">The port.</param>
    /// <returns>The value.</returns>
    public byte Peek(byte port) => Chip(port)?.Peek(port & 1) ?? ControlStatus;

    /// <summary>
    ///  Writes a port. An address that chooses more than one part writes them all.
    /// </summary>
    /// <param name="port">The port.</param>
    /// <param name="value">The value.</param>
    public void Write(byte port, byte value)
    {
        if ((port & 0x02) != 0) { ChannelA.Write(port & 1, value); }
        if ((port & 0x04) != 0) { ChannelB.Write(port & 1, value); }
        if ((port & 0x08) != 0) { _control = value; }
    }

    /// <summary>
    ///  Advances both channels one CPU cycle.
    /// </summary>
    public void Tick()
    {
        ChannelA.Tick();
        ChannelB.Tick();
    }

    /// <summary>
    ///  Resets the board, as RESET and EXTERNAL CLEAR do.
    /// </summary>
    public void Reset()
    {
        ChannelA.Reset();
        ChannelB.Reset();
        _control = 0;
    }

    // The manual does not give the bits' sense; 1 is taken as asserted. Nothing is connected to the carrier detect
    // inputs, so theirs read 0.
    private byte ControlStatus
    {
        get
        {
            int channelA = ChannelA.ClearToSend ? ClearToSendIn : 0;
            int channelB = ChannelB.ClearToSend ? ClearToSendIn : 0;
            return (byte)(ReadsAsOne | channelA | (channelB << 4));
        }
    }

    private static bool Requests(Usart8251 chip) => chip.TransmitReady || chip.TransmitEmpty || chip.ReceiveReady;

    private static int CyclesPerClock(int baudRate) => baudRate switch
    {
        110 => Clock2400 * 22,
        _ when BaudRates.Contains(baudRate) => Clock9600 * (9600 / baudRate),
        _ => throw new ArgumentOutOfRangeException(nameof(baudRate))
    };

    private Usart8251? Chip(byte port) => (port & 0x02) != 0 ? ChannelA : (port & 0x04) != 0 ? ChannelB : null;
}
