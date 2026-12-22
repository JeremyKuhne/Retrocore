// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;

namespace Retrocore.Machines.Chips;

/// <summary>
///  A Z80 SIO's two serial channels: each transmitter is always empty, a received character waits in the channel's
///  buffer until it is read, and it never interrupts. Its registers are written and read back as the chip's pointer
///  selects them.
/// </summary>
public sealed class Z80Sio : IZ80DaisyDevice
{
    // Read register 0: transmit buffer empty, with DCD and CTS high.
    private const byte TransmitEmpty = 0x2C;

    // Read register 0: a received character is waiting.
    private const byte ReceivedCharacter = 0x01;

    private readonly int[] _pointer = new int[2];
    private readonly byte[,] _registers = new byte[2, 8];
    private readonly byte[] _received = new byte[2];
    private readonly bool[] _receiveFull = new bool[2];
    private readonly Action<int, byte> _transmit;

    /// <summary>
    ///  Creates the SIO.
    /// </summary>
    /// <param name="transmit">
    ///  What takes each character a channel transmits: the channel, 0 for A or 1 for B, and the character, such as a
    ///  serial port's <see cref="Devices.OutputDevice"/>, or the keyboard on the Kaypro's channel B.
    /// </param>
    public Z80Sio(Action<int, byte> transmit)
    {
        ArgumentNullException.ThrowIfNull(transmit);
        _transmit = transmit;
    }

    /// <summary>
    ///  Gets whether a channel's received character is still waiting to be read.
    /// </summary>
    /// <param name="channel">0 for A, 1 for B.</param>
    /// <returns>Whether it is.</returns>
    public bool ReceiveFull(int channel) => _receiveFull[channel];

    /// <summary>
    ///  Receives a character on a channel, replacing one that was not read.
    /// </summary>
    /// <param name="channel">0 for A, 1 for B.</param>
    /// <param name="value">The character.</param>
    public void Receive(int channel, byte value)
    {
        _received[channel] = value;
        _receiveFull[channel] = true;
    }

    /// <summary>
    ///  Gets whether a channel's receiver is enabled, write register 3's bit 0. <see cref="Receive"/> does not ask.
    /// </summary>
    /// <param name="channel">0 for A, 1 for B.</param>
    /// <returns>Whether it is.</returns>
    public bool ReceiveEnabled(int channel) => (_registers[channel, 3] & 0x01) != 0;

    /// <summary>
    ///  Gets the half clocks a character a channel receives takes: twice its start bit, data bits, parity bit and
    ///  stop bits, by the clocks of each, 1, 16, 32 or 64 (write register 4's bits 6 and 7).
    /// </summary>
    /// <param name="channel">0 for A, 1 for B.</param>
    /// <returns>The half clocks, as there can be one and a half stop bits.</returns>
    public int HalfClocksPerCharacter(int channel)
    {
        // Stop bits: 1, 1½ or 2 for codes 1, 2 and 3. Code 0 is a synchronous mode, taken here as one stop bit.
        int format = _registers[channel, 4];
        int halfStops = Math.Max(1, (format >> 2) & 0x03) + 1;
        int clocks = (format >> 6) switch
        {
            0 => 1,
            int rate => 8 << rate
        };

        return ((2 * (1 + ReceivedBits(channel) + (format & 0x01))) + halfStops) * clocks;
    }

    /// <summary>
    ///  Gets a character as a channel's receiver assembles it from a line with the format the program set: one of
    ///  fewer than eight bits has its parity bit, if there is parity, above it, and ones above that (Zilog's Z80 CPU
    ///  Peripherals manual, "Asynchronous Receive").
    /// </summary>
    /// <param name="channel">0 for A, 1 for B.</param>
    /// <param name="value">The character's data; bits past its format's are left out.</param>
    /// <returns>The character the program reads.</returns>
    public byte Assembled(int channel, byte value)
    {
        int bits = ReceivedBits(channel);
        if (bits == 8) { return value; }
        int data = value & ((1 << bits) - 1);
        int format = _registers[channel, 4];
        if ((format & 0x01) != 0)
        {
            // Write register 4's bit 1 is set for even parity, whose bit makes the count of ones even.
            int odd = BitOperations.PopCount((uint)data) & 1;
            int parity = (format & 0x02) != 0 ? odd : odd ^ 1;
            data |= parity << bits++;
        }

        return (byte)(data | (0xFF << bits));
    }

    // The data bits in a received character, write register 3's bits 6 and 7: 5, 7, 6 or 8.
    private int ReceivedBits(int channel) => (_registers[channel, 3] >> 6) switch
    {
        0 => 5,
        1 => 7,
        2 => 6,
        _ => 8
    };

    /// <summary>
    ///  Reads a register.
    /// </summary>
    /// <param name="register">0 A data, 1 A control, 2 B data, 3 B control.</param>
    /// <returns>The value.</returns>
    public byte Read(int register)
    {
        int channel = (register >> 1) & 1;
        if ((register & 1) == 0)
        {
            _receiveFull[channel] = false;
            return _received[channel];
        }

        int pointer = _pointer[channel];
        _pointer[channel] = 0;
        return pointer switch
        {
            0 => (byte)(TransmitEmpty | (_receiveFull[channel] ? ReceivedCharacter : 0)),
            1 => 0x01,
            2 when channel == 1 => _registers[0, 2],
            _ => 0
        };
    }

    /// <summary>
    ///  Writes a register.
    /// </summary>
    /// <param name="register">0 A data, 1 A control, 2 B data, 3 B control.</param>
    /// <param name="value">The value.</param>
    public void Write(int register, byte value)
    {
        int channel = (register >> 1) & 1;
        if ((register & 1) == 0)
        {
            _transmit(channel, value);
            return;
        }

        int pointer = _pointer[channel];
        _registers[channel, pointer] = value;
        _pointer[channel] = pointer == 0 ? value & 0x07 : 0;
    }

    /// <inheritdoc/>
    public bool CanInterrupt => false;

    /// <inheritdoc/>
    public int PollInterrupt() => -1;

    /// <inheritdoc/>
    public byte? PendingVector => null;

    /// <inheritdoc/>
    public bool InService => false;

    /// <inheritdoc/>
    void IZ80DaisyDevice.Acknowledge()
    {
    }

    /// <inheritdoc/>
    void IZ80DaisyDevice.ReturnFromInterrupt()
    {
    }
}
