// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.States;

namespace Retrocore.Machines.Chips;

/// <summary>
///  A MOS Technology 6551 ACIA: one serial port with its own baud rate generator, run from a 1.8432 MHz crystal.
/// </summary>
/// <remarks>
///  <para>
///   Register 0 is the transmit data register when written and the receive data register when read; register 1 the
///   status register when read, and a programmed reset when written; register 2 the command register and register 3 the
///   control register.
///  </para>
///  <para>
///   Status bits: 0 parity error, 1 framing error, 2 overrun, 3 receive data register full (RDRF), 4 transmit data
///   register empty (TDRE), 5 the DCD input (high when there is no carrier), 6 the DSR input (high when the data set is
///   not ready), 7 interrupt. Reading the status clears the interrupt; reading the receive data clears RDRF and the
///   three errors.
///  </para>
///  <para>
///   Control bits: 0-3 the baud rate (1 is 50 baud up to 15, 19,200; 0 is the 16x external clock, which here, as in
///   MAME, is the crystal itself, 115,200 baud), 4 the receiver's clock (1 the baud rate generator; 0 the RxC pin,
///   which nothing here drives), 5-6 the word length (8, 7, 6 or 5 bits), 7 the stop bits (1, or 2: 1½ for 5 bits
///   without parity, 1 for 8 with parity).
///  </para>
///  <para>
///   Command bits: 0 DTR, which enables the receiver, every interrupt and, but for <see cref="TransmitterNeedsDtr"/>,
///   the transmitter; 1 disables the receive interrupt; 2-3 the transmitter: off with RTS high (0), on with its
///   interrupt (1), on without it (2), or on with a break after the character, which here sends like 2 (3); 4 echoes
///   what is received while the transmitter is off; 5-7 the parity (bit 5 enables it).
///  </para>
///  <para>
///   A board that has the chip with nothing attached, as the Apple III's built-in port, builds it unclocked: the
///   transmitter is always empty (though CTS high reads as TDRE clear) and never interrupts, and what is written leaves
///   at once while DTR and the transmitter are on and CTS is low. A board that clocks it builds it with the rate it
///   calls <see cref="Advance"/> at: a character then takes its start bit, data, parity and stop bits at the
///   programmed baud rate in the shift register, and <see cref="Transmitted"/> receives it as its last bit leaves. The
///   other end of the line delivers whole characters with <see cref="Receive"/>, as their last bit arrives, pacing them
///   by <see cref="CyclesPerCharacter"/>.
///  </para>
///  <para>
///   Interrupts: a received character with the receive interrupt enabled; on a clocked ACIA, the transmit data register
///   emptying, or being empty as the interrupt is enabled and then after each character's time for as long as it stays
///   so, with the transmit interrupt enabled; and a change of DCD or DSR, whose status bit then holds until the status is read, or until DTR goes off.
///   Each needs DTR. Writing the command register to disable a source drops what it asked. While DTR is off a
///   transmitter that needs it stops where it is, and a character in the shift register goes on when DTR comes back.
///  </para>
///  <para>
///   A character that arrives while RDRF is still set is lost, and sets the overrun bit; the one in the register stays,
///   and echo sends nothing until the overrun clears. Parity and framing errors cannot arise from whole characters, so
///   they stay clear. A break is not sent.
///  </para>
/// </remarks>
[Stateful]
public sealed partial class Acia6551 : ISerialLine
{
    /// <summary>
    ///  The crystal's frequency, which the baud rate generator divides.
    /// </summary>
    public const int CrystalHertz = 1_843_200;

    /// <summary>
    ///  Parity error.
    /// </summary>
    public const byte ParityError = 0x01;

    /// <summary>
    ///  Framing error.
    /// </summary>
    public const byte FramingError = 0x02;

    /// <summary>
    ///  Overrun: a character arrived before the previous one was read, and was lost.
    /// </summary>
    public const byte Overrun = 0x04;

    /// <summary>
    ///  RDRF: the receive data register holds a character.
    /// </summary>
    public const byte ReceiveFull = 0x08;

    /// <summary>
    ///  TDRE: the transmit data register can take a character.
    /// </summary>
    public const byte TransmitEmpty = 0x10;

    /// <summary>
    ///  The DCD input is high: there is no carrier.
    /// </summary>
    public const byte NoCarrier = 0x20;

    /// <summary>
    ///  The DSR input is high: the data set is not ready.
    /// </summary>
    public const byte DataSetNotReady = 0x40;

    /// <summary>
    ///  The ACIA requests an interrupt.
    /// </summary>
    public const byte InterruptRequest = 0x80;

    // The baud rate generator's divisors of the crystal for the 16x clock, by the control register's bits 0-3.
    private static readonly int[] s_divisors = [1, 2304, 1536, 1048, 856, 768, 384, 192, 96, 64, 48, 32, 24, 16, 12, 6];

    // What asks for an interrupt.
    private const int ReceiveSource = 1;
    private const int TransmitSource = 2;
    private const int ModemSource = 4;

    private readonly ClockRate _tickRate;

    // Time is kept in units of 1 / (CrystalHertz × the tick rate's numerator) seconds: a tick is CrystalHertz × the
    // denominator of them, and a half bit 8 × divisor × numerator.
    private readonly long _tickLength;

    private byte _status;
    private byte _transmitData;
    private byte _shiftData;
    private bool _shifting;
    private long _shiftRemaining;
    private long _idleRemaining;
    private int _sources;
    private bool _noCarrier;
    private bool _notReady;

    // The DCD and DSR status bits, which hold a change until the status is read.
    private bool _noCarrierStatus;
    private bool _notReadyStatus;

    /// <summary>
    ///  Creates an unclocked ACIA, as a board with nothing attached has it: what is written leaves at once while DTR
    ///  and the transmitter are on and CTS is low.
    /// </summary>
    public Acia6551() => Reset();

    /// <summary>
    ///  Creates an ACIA the board clocks with <see cref="Advance"/>.
    /// </summary>
    /// <param name="tickRate">The rate of the ticks the board passes to <see cref="Advance"/>.</param>
    /// <exception cref="ArgumentOutOfRangeException">
    ///  The rate has no ticks or no seconds, or more than <see cref="int.MaxValue"/> ticks.
    /// </exception>
    public Acia6551(ClockRate tickRate)
    {
        if (tickRate.Numerator == 0 || tickRate.Denominator == 0 || tickRate.Numerator > int.MaxValue)
        {
            throw new ArgumentOutOfRangeException(nameof(tickRate));
        }

        _tickRate = tickRate;
        _tickLength = CrystalHertz * (long)tickRate.Denominator;
        Reset();
    }

    /// <summary>
    ///  Gets whether the board clocks the ACIA.
    /// </summary>
    public bool Clocked => _tickLength != 0;

    /// <summary>
    ///  Gets whether DTR off stops the transmitter as well as the receiver, as Rockwell's R6551 does; Synertek's SY6551
    ///  goes on sending.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Rockwell's 1985 data book says of the command register's bit 0 that "DTR also enables and disables the
    ///   transmitter and receiver"; figure 7 of the SY6551's sheet in Synertek's 1983 one has "Disable Receiver and All
    ///   Interrupts".
    ///  </para>
    /// </remarks>
    public bool TransmitterNeedsDtr { get; init; } = true;

    /// <summary>
    ///  Gets the command register.
    /// </summary>
    public byte Command { get; private set; }

    /// <summary>
    ///  Gets the control register.
    /// </summary>
    public byte Control { get; private set; }

    /// <summary>
    ///  Gets the last byte written to the transmit data register.
    /// </summary>
    public byte TransmitData => _transmitData;

    /// <summary>
    ///  Gets the receive data register.
    /// </summary>
    public byte ReceiveData { get; private set; }

    /// <summary>
    ///  Gets the programmed baud rate.
    /// </summary>
    public double BaudRate => CrystalHertz / (16.0 * s_divisors[Control & 0x0F]);

    /// <summary>
    ///  Gets the status register as a read would return it.
    /// </summary>
    public byte Status
    {
        get
        {
            int status = _status;
            if (ClearToSend) { status &= ~TransmitEmpty; }
            if (_noCarrierStatus) { status |= NoCarrier; }
            if (_notReadyStatus) { status |= DataSetNotReady; }
            return (byte)(status | (Interrupt ? InterruptRequest : 0));
        }
    }

    /// <summary>
    ///  Gets whether the ACIA drives its IRQ output.
    /// </summary>
    public bool Interrupt => _sources != 0;

    /// <summary>
    ///  Gets or sets the DCD input: high when there is no carrier. A change shows in the status and interrupts while
    ///  DTR is on.
    /// </summary>
    public bool DataCarrierDetect
    {
        get => _noCarrier;
        set
        {
            if (value == _noCarrier) { return; }
            _noCarrier = value;
            ModemChanged();
        }
    }

    /// <summary>
    ///  Gets or sets the DSR input: high when the data set is not ready. A change shows in the status and interrupts
    ///  while DTR is on.
    /// </summary>
    public bool DataSetReady
    {
        get => _notReady;
        set
        {
            if (value == _notReady) { return; }
            _notReady = value;
            ModemChanged();
        }
    }

    /// <summary>
    ///  Gets or sets the CTS input: high when the other end cannot take characters, which holds the transmitter and
    ///  clears TDRE as read. A character already shifting out finishes.
    /// </summary>
    public bool ClearToSend { get; set; }

    /// <summary>
    ///  Gets whether the DTR output is on (low): command bit 0.
    /// </summary>
    public bool DataTerminalReady => (Command & 0x01) != 0;

    /// <summary>
    ///  Gets whether the RTS output is on (low): the transmitter is on, or echo is.
    /// </summary>
    public bool RequestToSend => TransmitterControl != 0 || (Command & 0x10) != 0;

    /// <summary>
    ///  Gets whether a character is in the transmit shift register.
    /// </summary>
    public bool Shifting => _shifting;

    /// <inheritdoc/>
    [NotState("Set as the machine is built")]
    public Action<byte>? Transmitted { get; set; }

    /// <summary>
    ///  Gets the ticks one character takes at the programmed baud rate and format, start and stop bits included; 1 for
    ///  an unclocked ACIA.
    /// </summary>
    public int CyclesPerCharacter => Clocked
        ? (int)Math.Max(1, (CharacterLength() + _tickLength - 1) / _tickLength)
        : 1;

    /// <summary>
    ///  Gets whether the receiver can take another character without losing one: DTR is on, the receiver is clocked
    ///  by the baud rate generator, and the receive data register is empty.
    /// </summary>
    public bool CanReceive => ReceiverEnabled && (_status & ReceiveFull) == 0;

    private bool TransmitterEnabled => DataTerminalReady || !TransmitterNeedsDtr;

    private bool ReceiverEnabled => DataTerminalReady && (Control & 0x10) != 0;

    private int TransmitterControl => (Command >> 2) & 3;

    private int WordLength => 8 - ((Control >> 5) & 3);

    private bool ParityEnabled => (Command & 0x20) != 0;

    /// <summary>
    ///  Resets as the RES pin does: command and control cleared, the transmitter empty and idle, nothing received.
    /// </summary>
    public void Reset()
    {
        Command = 0;
        Control = 0;
        _status = TransmitEmpty;
        _shifting = false;
        _shiftRemaining = 0;
        _sources = 0;
        _noCarrierStatus = _noCarrier;
        _notReadyStatus = _notReady;
    }

    /// <summary>
    ///  Reads a register: the receive data, which clears RDRF and the errors, or the status, which clears the
    ///  interrupt.
    /// </summary>
    /// <param name="register">The register, 0-3.</param>
    /// <returns>The value.</returns>
    public byte Read(int register)
    {
        switch (register & 3)
        {
            case 0:
                _status &= unchecked((byte)~(ParityError | FramingError | Overrun | ReceiveFull));
                return ReceiveData;
            case 1:
                byte status = Status;
                _sources = 0;

                // A change held while the last one waited shows now, and interrupts again.
                ModemChanged();
                return status;
            default:
                return Peek(register);
        }
    }

    /// <summary>
    ///  Reads a register without side effects.
    /// </summary>
    /// <param name="register">The register, 0-3.</param>
    /// <returns>The value.</returns>
    public byte Peek(int register) => (register & 3) switch
    {
        0 => ReceiveData,
        1 => Status,
        2 => Command,
        _ => Control
    };

    /// <summary>
    ///  Writes a register.
    /// </summary>
    /// <param name="register">The register, 0-3; writing the status register resets the chip by program.</param>
    /// <param name="value">The value.</param>
    public void Write(int register, byte value)
    {
        switch (register & 3)
        {
            case 0:
                _transmitData = value;
                if (Clocked)
                {
                    _status &= unchecked((byte)~TransmitEmpty);
                }
                else if (TransmitterEnabled && TransmitterControl != 0 && !ClearToSend)
                {
                    Transmitted?.Invoke(Mask(value));
                }

                break;
            case 1:
                // A programmed reset clears the command register's low five bits (DTR among them), the overrun and a
                // modem change's interrupt.
                _status &= unchecked((byte)~Overrun);
                _sources &= ~ModemSource;
                WriteCommand((byte)(Command & 0xE0));
                break;
            case 2:
                WriteCommand(value);
                break;
            default:
                Control = value;
                break;
        }
    }

    /// <summary>
    ///  Delivers a character from the line, as its last bit arrives. If the previous one has not been read, the new
    ///  one is lost and the overrun bit set. With echo on and the transmitter off, it goes back out. With DTR off, or
    ///  the receiver clocked from RxC, it is dropped.
    /// </summary>
    /// <param name="value">The character.</param>
    public void Receive(byte value)
    {
        if (!ReceiverEnabled) { return; }
        if ((_status & ReceiveFull) != 0)
        {
            _status |= Overrun;
        }
        else
        {
            ReceiveData = Mask(value);
            _status |= ReceiveFull;
        }

        if ((Command & 0x02) == 0) { _sources |= ReceiveSource; }
        if ((Command & 0x10) != 0 && TransmitterControl == 0 && (_status & Overrun) == 0)
        {
            Transmitted?.Invoke(Mask(value));
        }
    }

    /// <summary>
    ///  Advances the transmitter: the character shifting out leaves once its time is up, and a waiting one moves into
    ///  the idle shift register at the end of the call, so its time starts there.
    /// </summary>
    /// <param name="ticks">The ticks, at the rate the ACIA was built with.</param>
    public void Advance(int ticks)
    {
        if (!Clocked || !TransmitterEnabled) { return; }
        if (_shifting)
        {
            _shiftRemaining -= ticks * _tickLength;
            if (_shiftRemaining > 0) { return; }
            _shifting = false;
            Transmitted?.Invoke(_shiftData);
            if ((_status & TransmitEmpty) != 0) { RaiseTransmit(); }
        }
        else if (TransmitterControl == 1 && (_status & TransmitEmpty) != 0)
        {
            // Apple's diagnostic for the IIc counts on another interrupt when a status read for the receiver has
            // cleared the first.
            _idleRemaining -= ticks * _tickLength;
            if (_idleRemaining <= 0) { RaiseTransmit(); }
        }

        if ((_status & TransmitEmpty) == 0 && TransmitterControl != 0 && !ClearToSend)
        {
            _shiftData = Mask(_transmitData);

            // A character that follows straight on keeps the time the last one overran into.
            _shiftRemaining = CharacterLength() + Math.Min(_shiftRemaining, 0);
            _shifting = true;
            _status |= TransmitEmpty;
            RaiseTransmit();
        }
        else
        {
            _shiftRemaining = 0;
        }
    }

    // A character's length in time units: the start bit, the data, the parity and the stop bits, in half bits.
    private long CharacterLength()
    {
        int length = WordLength;
        bool parity = ParityEnabled;
        int stopHalves = (Control & 0x80) switch
        {
            0 => 2,
            _ when length == 5 && !parity => 3,
            _ when length == 8 && parity => 2,
            _ => 4
        };

        int halves = (2 * (1 + length + (parity ? 1 : 0))) + stopHalves;
        return halves * 8L * s_divisors[Control & 0x0F] * (long)_tickRate.Numerator;
    }

    private byte Mask(byte value) => (byte)(value & (0xFF >> (8 - WordLength)));

    private void WriteCommand(byte value)
    {
        bool idle = !DataTerminalReady || TransmitterControl != 1;
        Command = value;
        if (!DataTerminalReady)
        {
            // Nothing interrupts, and the DCD and DSR status bits follow the inputs again.
            _sources = 0;
            ModemChanged();
            return;
        }

        if ((value & 0x02) != 0) { _sources &= ~ReceiveSource; }
        if (TransmitterControl != 1)
        {
            _sources &= ~TransmitSource;
        }
        else if (Clocked && idle && (_status & TransmitEmpty) != 0 && !_shifting)
        {
            RaiseTransmit();
        }
    }

    private void RaiseTransmit()
    {
        if (!DataTerminalReady || TransmitterControl != 1) { return; }
        _sources |= TransmitSource;
        _idleRemaining = CharacterLength();
    }

    // A change of DCD or DSR shows in the status, and interrupts with DTR on, unless the interrupt of an earlier one
    // has not yet been cleared by a status read.
    private void ModemChanged()
    {
        if ((_sources & ModemSource) != 0) { return; }
        if (_noCarrierStatus == _noCarrier && _notReadyStatus == _notReady) { return; }
        _noCarrierStatus = _noCarrier;
        _notReadyStatus = _notReady;
        if (DataTerminalReady) { _sources |= ModemSource; }
    }
}
