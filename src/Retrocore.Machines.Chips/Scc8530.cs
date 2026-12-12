// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  A Zilog Z8530 Serial Communications Controller's registers: two channels, A and B, each with a control port and a
///  data port. Nothing goes out on a line yet: the transmitter always reads empty, and the receiver only gets what a
///  channel in local loopback sends.
/// </summary>
/// <remarks>
///  <para>
///   A channel's control port reaches its registers through WR0: a write to WR0 sets the register pointer in bits 0-2,
///   and command 1 (bits 3-5 <c>001</c>) adds 8 to it. The next access to the control port reads or writes the register
///   the pointer selects and returns the pointer to 0. WR2 and WR9 are shared by both channels; a read of RR2 on
///   channel A gives WR2's vector, and on channel B the vector unmodified, as MAME's does (the chip's would carry
///   status, 011 with no interrupt pending). RR3, the interrupt pending bits, reads 0 on channel B. RR8 and WR8 are the
///   data port's receive and transmit buffers, RR12 and RR13 read the time constant in WR12 and WR13, and RR15 reads
///   WR15 with its unused bits 0 and 2 clear; RR4-RR7 and RR9-RR11 and RR14 read as RR0-RR3, RR13, RR10 and RR15 do on
///   the NMOS part.
///  </para>
///  <para>
///   In local loopback (WR14 bit 4), a character written to the data port with the transmitter enabled (WR5 bit 3)
///   arrives in the channel's receive buffer, if its receiver is enabled (WR3 bit 0), setting RR0's receive
///   character available bit until the data port is read. It arrives at once, not a character time later, and a
///   character that arrives before the last is read replaces it.
///  </para>
///  <para>
///   The reset values are MAME's (<c>z80scc.cpp</c>, which takes them from the SCC user's manual): RR0 <c>$44</c>
///   (transmit buffer empty, transmit underrun), RR1 <c>$07</c> (all sent, residue code 3), and after a hardware
///   reset WR14 <c>$30</c>, which includes local loopback. WR9's reset command bits 6-7 reset channel B (1), channel
///   A (2) or the whole chip (3).
///  </para>
/// </remarks>
public sealed class Scc8530
{
    /// <summary>
    ///  RR0's transmit buffer empty bit.
    /// </summary>
    public const byte TransmitBufferEmpty = 0x04;

    /// <summary>
    ///  RR0's transmit underrun bit.
    /// </summary>
    public const byte TransmitUnderrun = 0x40;

    /// <summary>
    ///  RR0's receive character available bit.
    /// </summary>
    public const byte ReceiveCharacterAvailable = 0x01;

    /// <summary>
    ///  RR1's all sent bit.
    /// </summary>
    public const byte AllSent = 0x01;

    private const int ChannelCount = 2;
    private const byte ReceiveEnable = 0x01;
    private const byte TransmitEnable = 0x08;
    private const byte LocalLoopback = 0x10;
    private const int RegisterCount = 16;

    private readonly byte[][] _write = [new byte[RegisterCount], new byte[RegisterCount]];
    private readonly int[] _pointer = new int[ChannelCount];
    private readonly byte[] _status = new byte[ChannelCount];
    private readonly byte[] _special = new byte[ChannelCount];
    private readonly byte[] _receive = new byte[ChannelCount];
    private byte _masterControl;

    /// <summary>
    ///  Creates the SCC, reset.
    /// </summary>
    public Scc8530() => Reset();

    /// <summary>
    ///  Gets WR9, the master interrupt control, which both channels share.
    /// </summary>
    public byte MasterInterruptControl => _masterControl;

    /// <summary>
    ///  Resets the chip, as its reset input or WR9's hardware reset command does.
    /// </summary>
    public void Reset()
    {
        // Both channels reset, then the registers whose hardware reset values differ.
        for (int channel = 0; channel < ChannelCount; channel++)
        {
            ResetChannel(channel);
            _write[channel][10] = 0;
            _write[channel][11] = 0x08;
            _write[channel][14] = (byte)((_write[channel][14] & 0xF0) | 0x30);
        }

        _masterControl = (byte)((_masterControl & 0x3C) | 0xC0);
    }

    /// <summary>
    ///  Reads a channel's control port: the register its pointer selects, which returns the pointer to 0.
    /// </summary>
    /// <param name="channelB">Whether it is channel B's port, else channel A's.</param>
    /// <returns>The register's value.</returns>
    public byte ReadControl(bool channelB)
    {
        int channel = channelB ? 1 : 0;
        int register = _pointer[channel];
        _pointer[channel] = 0;
        return register switch
        {
            0 or 4 => _status[channel],
            1 or 5 => _special[channel],
            2 or 6 => _write[0][2],
            3 or 7 => 0,
            8 => ReadData(channelB),
            9 or 13 => _write[channel][13],
            10 or 14 => 0,
            12 => _write[channel][12],
            // Bits 0 and 2 of WR15 are unused and read 0.
            _ => (byte)(_write[channel][15] & 0xFA)
        };
    }

    /// <summary>
    ///  Writes a channel's control port: WR0, or the register its pointer selects, which returns the pointer to 0.
    /// </summary>
    /// <param name="channelB">Whether it is channel B's port, else channel A's.</param>
    /// <param name="value">The value.</param>
    public void WriteControl(bool channelB, byte value)
    {
        int channel = channelB ? 1 : 0;
        int register = _pointer[channel];
        _pointer[channel] = 0;
        switch (register)
        {
            case 0:
                _pointer[channel] = (value & 7) | (((value >> 3) & 7) == 1 ? 8 : 0);
                break;
            case 9:
                _masterControl = value;
                switch (value >> 6)
                {
                    case 1:
                        ResetChannel(1);
                        break;
                    case 2:
                        ResetChannel(0);
                        break;
                    case 3:
                        Reset();
                        break;
                }

                break;
            case 8:
                WriteData(channelB, value);
                break;
            case 2:
                // The interrupt vector is shared.
                _write[0][2] = value;
                _write[1][2] = value;
                break;
            default:
                _write[channel][register] = value;
                break;
        }
    }

    /// <summary>
    ///  Gets or sets what receives each character written to a data port with the transmitter enabled, with whether it
    ///  was channel B's; the transmit buffer stays empty.
    /// </summary>
    public Action<bool, byte>? Transmitted { get; set; }

    /// <summary>
    ///  Reads a channel's data port, its receive buffer, which clears RR0's receive character available bit.
    /// </summary>
    /// <param name="channelB">Whether it is channel B's port, else channel A's.</param>
    /// <returns>The received character, or the last one again.</returns>
    public byte ReadData(bool channelB)
    {
        int channel = channelB ? 1 : 0;
        _status[channel] &= unchecked((byte)~ReceiveCharacterAvailable);
        return _receive[channel];
    }

    /// <summary>
    ///  Writes a channel's data port, its transmit buffer (see <see cref="Transmitted"/>), looping it back to the
    ///  receive buffer in local loopback.
    /// </summary>
    /// <param name="channelB">Whether it is channel B's port, else channel A's.</param>
    /// <param name="value">The character.</param>
    public void WriteData(bool channelB, byte value)
    {
        int channel = channelB ? 1 : 0;
        byte[] write = _write[channel];
        if ((write[5] & TransmitEnable) == 0) { return; }
        Transmitted?.Invoke(channelB, value);
        if ((write[14] & LocalLoopback) != 0 && (write[3] & ReceiveEnable) != 0)
        {
            _receive[channel] = value;
            _status[channel] |= ReceiveCharacterAvailable;
        }
    }

    /// <summary>
    ///  Gets a write register's value.
    /// </summary>
    /// <param name="channelB">Whether it is channel B's register, else channel A's.</param>
    /// <param name="register">The register, 1-15; 9 is <see cref="MasterInterruptControl"/>.</param>
    /// <returns>The value.</returns>
    public byte WriteRegister(bool channelB, int register)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(register, 1);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(register, RegisterCount - 1);
        return register == 9 ? _masterControl : _write[channelB ? 1 : 0][register];
    }

    // A channel reset, as MAME's z80scc.cpp does it.
    private void ResetChannel(int channel)
    {
        byte[] write = _write[channel];
        _pointer[channel] = 0;
        write[1] &= 0x24;
        write[3] &= 0x01;
        write[4] = 0x04;
        write[5] = 0;
        write[10] &= 0x60;
        write[14] = (byte)((write[14] & 0xC3) | 0x20);
        write[15] = 0xF8;
        _masterControl &= 0xDF;
        _status[channel] = TransmitBufferEmpty | TransmitUnderrun;
        _special[channel] = 0x06 | AllSent;
    }
}
