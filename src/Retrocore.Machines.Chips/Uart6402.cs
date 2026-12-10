// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  An Intersil IM6402 UART: one serial port with no baud rate generator of its own, run from a clock at 16 times the
///  rate.
/// </summary>
/// <remarks>
///  <para>
///   The board decodes its registers: the receive buffer (read), the transmit buffer (written), the control register
///   (written, as CRL loads it) and the status lines (read). The control register's bits, as the TRS-80 Model 100
///   wires them (its <i>Technical Reference Manual</i>, Table 3-5): 0 SBS, two stop bits (one and a half for 5-bit
///   characters), 1 EPE, even parity, 2 PI, no parity, 3 and 4 CLS1 and CLS2, the character's length, 5 to 8 bits.
///   <see cref="Status"/> gives DR, OE, TBRE and TRE as flags for the board to place; FE and PE are never set
///   here.
///  </para>
///  <para>
///   <see cref="Clock"/> is one cycle of the 16x clock, which the transmitter and receiver share here (TRC and RRC
///   tied, as on the Model 100). A character written to the empty transmit buffer moves to the idle shift register at
///   the next clock, which empties the buffer (TBRE); it takes its start bit, data, parity and stop bits, 16 clocks a
///   bit, and <see cref="Transmitted"/> receives it as its last bit leaves. The other end of the line delivers whole
///   characters with <see cref="Receive"/>, pacing them by <see cref="ClocksPerCharacter"/>. Each goes into the receive
///   buffer and sets DR; OE tells whether DR was still set, so a character not read in time is overwritten and OE stays
///   set until the next one arrives in time, as the data sheet in the <i>Technical Reference Manual</i> has it. <see
///   cref="ReadData"/> clears DR alone, as the board's read pulses DRR. Parity and framing errors cannot arise from
///   whole characters, so PE and FE stay clear. A break is not sent.
///  </para>
/// </remarks>
public sealed partial class Uart6402
{
    /// <summary>
    ///  DR: the receive buffer holds a character.
    /// </summary>
    public const byte DataReady = 0x01;

    /// <summary>
    ///  OE: the last character arrived before the one before it was read, and overwrote it.
    /// </summary>
    public const byte OverrunError = 0x02;

    /// <summary>
    ///  FE: a character's stop bit was missing.
    /// </summary>
    public const byte FramingError = 0x04;

    /// <summary>
    ///  PE: a character's parity was wrong.
    /// </summary>
    public const byte ParityError = 0x08;

    /// <summary>
    ///  TBRE: the transmit buffer can take a character.
    /// </summary>
    public const byte TransmitBufferEmpty = 0x10;

    /// <summary>
    ///  TRE: the transmit shift register is idle.
    /// </summary>
    public const byte TransmitterEmpty = 0x20;

    private byte _transmitBuffer;
    private bool _transmitFull;
    private byte _shiftData;
    private int _shiftRemaining;
    private bool _overrun;

    /// <summary>
    ///  Creates a reset UART.
    /// </summary>
    public Uart6402() => Reset();

    /// <summary>
    ///  Gets the control register last loaded.
    /// </summary>
    public byte Control { get; private set; }

    /// <summary>
    ///  Gets the receive buffer.
    /// </summary>
    public byte ReceiveData { get; private set; }

    /// <summary>
    ///  Gets whether the receive buffer holds a character not yet read: DR, which the Model 100 wires to RST 6.5.
    /// </summary>
    public bool HasData { get; private set; }

    /// <summary>
    ///  Gets the status flags: <see cref="DataReady"/>, <see cref="OverrunError"/>, <see cref="TransmitBufferEmpty"/>
    ///  and <see cref="TransmitterEmpty"/>.
    /// </summary>
    public byte Status
    {
        get
        {
            int status = HasData ? DataReady : 0;
            if (_overrun) { status |= OverrunError; }
            if (!_transmitFull) { status |= TransmitBufferEmpty; }
            if (_shiftRemaining == 0) { status |= TransmitterEmpty; }
            return (byte)status;
        }
    }

    /// <summary>
    ///  Gets the character's length in data bits, 5 to 8.
    /// </summary>
    public int WordLength => 5 + ((Control >> 3) & 3);

    /// <summary>
    ///  Gets whether a parity bit is sent.
    /// </summary>
    public bool ParityEnabled => (Control & 0x04) == 0;

    /// <summary>
    ///  Gets the 16x clocks one character takes in the programmed format: its start bit, data, parity and stop bits.
    /// </summary>
    public int ClocksPerCharacter
    {
        get
        {
            int stopHalves = (Control & 0x01) == 0 ? 2 : WordLength == 5 ? 3 : 4;
            return (2 * (1 + WordLength + (ParityEnabled ? 1 : 0)) + stopHalves) * 8;
        }
    }

    /// <summary>
    ///  Gets or sets what receives each character sent, as its last bit leaves.
    /// </summary>
    public Action<byte>? Transmitted { get; set; }

    /// <summary>
    ///  Resets as the MR pin does: the transmitter empty and idle, nothing received, no errors. The control register
    ///  keeps its value.
    /// </summary>
    public void Reset()
    {
        _transmitFull = false;
        _shiftRemaining = 0;
        HasData = false;
        _overrun = false;
    }

    /// <summary>
    ///  Loads the control register, as CRL does.
    /// </summary>
    /// <param name="value">The value.</param>
    public void WriteControl(byte value) => Control = value;

    /// <summary>
    ///  Writes the transmit buffer, which clears TBRE until the shift register takes the character.
    /// </summary>
    /// <param name="value">The character.</param>
    public void WriteData(byte value)
    {
        _transmitBuffer = value;
        _transmitFull = true;
    }

    /// <summary>
    ///  Reads the receive buffer, which clears DR, as the board's read pulses DRR; OE stays.
    /// </summary>
    /// <returns>The character.</returns>
    public byte ReadData()
    {
        HasData = false;
        return ReceiveData;
    }

    /// <summary>
    ///  Delivers a character from the line, as its last bit arrives: it goes into the receive buffer, overwriting one
    ///  not yet read, which sets OE; one that arrives in time clears it.
    /// </summary>
    /// <param name="value">The character.</param>
    public void Receive(byte value)
    {
        _overrun = HasData;
        ReceiveData = Mask(value);
        HasData = true;
    }

    /// <summary>
    ///  Advances one cycle of the 16x clock: the character shifting out leaves once its time is up, and a waiting one
    ///  moves into the idle shift register.
    /// </summary>
    public void Clock()
    {
        if (_shiftRemaining > 0 && --_shiftRemaining == 0)
        {
            Transmitted?.Invoke(_shiftData);
        }

        if (_shiftRemaining == 0 && _transmitFull)
        {
            _shiftData = Mask(_transmitBuffer);
            _shiftRemaining = ClocksPerCharacter;
            _transmitFull = false;
        }
    }

    private byte Mask(byte value) => (byte)(value & (0xFF >> (8 - WordLength)));
}
