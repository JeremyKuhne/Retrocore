// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  An Intel 8251 or 8251A USART: one serial port, whose format software sets, with a transmit buffer ahead of its
///  shift register and a receive buffer behind its own.
/// </summary>
/// <remarks>
///  <para>
///   From Intel's data sheets: the 8251's in the <i>8080 Microcomputer Systems User's Manual</i> (98-153B, September
///   1975, pp. 5-135 to 5-143) and the 8251A's (205222-003, September 1993). Address 0 is data and address 1 is
///   control when written and status when read.
///  </para>
///  <para>
///   <b>Setup.</b> The first control byte after a reset is the mode: bits 0-1 the clock rate factor (1, 16 or 64
///   clocks a bit, or 0 for synchronous), 2-3 the character length (5 to 8), 4 parity enable, 5 even parity, 6-7 the
///   stop bits (1, 1 1/2 or 2). In synchronous mode bit 7 means one sync character rather than two, and they follow.
///   Every control byte after that is a command: 0 transmit enable, 1 DTR, 2 receive enable, 3 send break, 4 error
///   reset, 5 RTS, 6 internal reset, which makes the next control byte a mode again, and 7 enter hunt.
///  </para>
///  <para>
///   Status bits: 0 TxRDY, 1 RxRDY, 2 TxE (nothing left to send), 3 parity error, 4 overrun, 5 framing error, 6
///   SYNDET, 7 DSR. An overrun loses the older character, as the new one replaces it.
///  </para>
///  <para>
///   The board steps it once per CPU cycle with <see cref="Tick"/>, and gives the cycles in one of its transmit and
///   receive clocks, which are taken to be the same (<see cref="CyclesPerClock"/>). A character's time follows from the
///   mode. Whole characters pass between the chip and the line, so parity and framing errors do not arise.
///  </para>
///  <para>
///   <b>Not modeled:</b> synchronous operation beyond its setup and its character time (no sync characters are sent,
///   and SYNDET stays low), and the 8251A's break detection. What the 8251 does with a character already leaving when
///   the transmitter is disabled is not in its data sheet; here it finishes.
///  </para>
/// </remarks>
public sealed class Usart8251 : ISerialLine
{
    /// <summary>
    ///  TxRDY: the transmit buffer can take a character.
    /// </summary>
    public const byte TransmitReadyBit = 0x01;

    /// <summary>
    ///  RxRDY: the receive buffer holds a character.
    /// </summary>
    public const byte ReceiveReadyBit = 0x02;

    /// <summary>
    ///  TxE: the transmitter has nothing to send.
    /// </summary>
    public const byte TransmitEmptyBit = 0x04;

    /// <summary>
    ///  PE: a character had the wrong parity.
    /// </summary>
    public const byte ParityErrorBit = 0x08;

    /// <summary>
    ///  OE: a character arrived before the previous one was read, and replaced it.
    /// </summary>
    public const byte OverrunBit = 0x10;

    /// <summary>
    ///  FE: a character had no stop bit.
    /// </summary>
    public const byte FramingErrorBit = 0x20;

    /// <summary>
    ///  SYNDET: the receiver has found the sync characters.
    /// </summary>
    public const byte SyncDetectBit = 0x40;

    /// <summary>
    ///  DSR: the data set ready input is asserted (low).
    /// </summary>
    public const byte DataSetReadyBit = 0x80;

    private const byte TransmitEnable = 0x01;
    private const byte ReceiveEnable = 0x04;
    private const byte SendBreak = 0x08;
    private const byte ErrorReset = 0x10;
    private const byte InternalReset = 0x40;

    private const int AwaitingMode = 3;

    // What the next control byte is: the mode, one of the sync characters still to come (2 or 1), or a command (0).
    private int _setup = AwaitingMode;
    private byte _transmitData;
    private bool _transmitFull;

    // On the 8251A, whether the transmitter could send at some time since the character went into the transmit buffer,
    // so that it goes out even after a disable.
    private bool _transmitCommitted;
    private bool _shifting;
    private byte _shiftData;
    private int _shiftCycles;
    private byte _receiveData;
    private bool _receiveFull;
    private bool _overrun;

    /// <summary>
    ///  Creates a USART as RESET leaves it, waiting for its mode.
    /// </summary>
    /// <param name="model">The version of the chip.</param>
    public Usart8251(Usart8251Model model = Usart8251Model.I8251A) => Model = model;

    /// <summary>
    ///  Gets the version of the chip.
    /// </summary>
    public Usart8251Model Model { get; }

    /// <summary>
    ///  Gets the mode last set, or 0 since a reset.
    /// </summary>
    public byte Mode { get; private set; }

    /// <summary>
    ///  Gets the command last given, or 0 since a reset.
    /// </summary>
    public byte Command { get; private set; }

    /// <summary>
    ///  Gets or sets the CPU cycles in one cycle of the transmit and receive clocks.
    /// </summary>
    /// <exception cref="ArgumentOutOfRangeException">The value is not positive.</exception>
    public int CyclesPerClock
    {
        get;
        set => field = value > 0 ? value : throw new ArgumentOutOfRangeException(nameof(value));
    } = 1;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   This follows from the mode. Until one is set it is the time of ten bits of 16 clocks each.
    ///  </para>
    /// </remarks>
    public int CyclesPerCharacter => _setup == AwaitingMode ? CyclesPerClock * 160 : CharacterCycles();

    /// <inheritdoc/>
    public Action<byte>? Transmitted { get; set; }

    /// <summary>
    ///  Gets or sets whether the CTS input is asserted (low), which lets the transmitter send. It is asserted until
    ///  the board says otherwise.
    /// </summary>
    public bool ClearToSend { get; set; } = true;

    /// <summary>
    ///  Gets or sets whether the DSR input is asserted (low), which sets status bit 7.
    /// </summary>
    public bool DataSetReady { get; set; }

    /// <summary>
    ///  Gets whether the DTR output is asserted (low).
    /// </summary>
    public bool DataTerminalReady => (Command & 0x02) != 0;

    /// <summary>
    ///  Gets whether the RTS output is asserted (low).
    /// </summary>
    public bool RequestToSend => (Command & 0x20) != 0;

    /// <summary>
    ///  Gets whether the transmitter holds its output low, as a break. A character that leaves meanwhile is lost.
    /// </summary>
    public bool Break => (Command & SendBreak) != 0;

    /// <summary>
    ///  Gets the TxRDY output: the transmit buffer is empty, the transmitter is enabled and CTS is asserted.
    /// </summary>
    public bool TransmitReady => !_transmitFull && CanSend;

    /// <summary>
    ///  Gets the TxEMPTY output: the transmitter has nothing to send. On the 8251A it is also high while the
    ///  transmitter is disabled and has finished.
    /// </summary>
    public bool TransmitEmpty =>
        !_shifting
            && (!_transmitFull
                || (Model == Usart8251Model.I8251A && !_transmitCommitted && (Command & TransmitEnable) == 0));

    /// <summary>
    ///  Gets the RxRDY output: the receive buffer holds a character.
    /// </summary>
    public bool ReceiveReady => _receiveFull;

    /// <inheritdoc/>
    public bool CanReceive => Receiving && !_receiveFull;

    /// <summary>
    ///  Gets the status as a read returns it.
    /// </summary>
    public byte Status
    {
        get
        {
            int status = 0;
            if (Model == Usart8251Model.I8251A ? !_transmitFull : TransmitReady) { status |= TransmitReadyBit; }
            if (_receiveFull) { status |= ReceiveReadyBit; }
            if (TransmitEmpty) { status |= TransmitEmptyBit; }
            if (_overrun) { status |= OverrunBit; }
            if (DataSetReady) { status |= DataSetReadyBit; }
            return (byte)status;
        }
    }

    private bool CanSend => (Command & TransmitEnable) != 0 && ClearToSend;

    private bool Receiving => (Command & ReceiveEnable) != 0;

    private int DataMask => (0x20 << ((Mode >> 2) & 3)) - 1;

    /// <summary>
    ///  Reads the status, or the received character, which clears RxRDY.
    /// </summary>
    /// <param name="address">The C/D input: 0 data, 1 status.</param>
    /// <returns>The value.</returns>
    public byte Read(int address)
    {
        if ((address & 1) != 0) { return Status; }
        _receiveFull = false;
        return _receiveData;
    }

    /// <summary>
    ///  Reads without side effects.
    /// </summary>
    /// <param name="address">The C/D input: 0 data, 1 status.</param>
    /// <returns>The value.</returns>
    public byte Peek(int address) => (address & 1) != 0 ? Status : _receiveData;

    /// <summary>
    ///  Writes a character to send, or a mode, sync character or command, as the sequence since the last reset has it.
    /// </summary>
    /// <param name="address">The C/D input: 0 data, 1 control.</param>
    /// <param name="value">The value.</param>
    public void Write(int address, byte value)
    {
        if ((address & 1) == 0)
        {
            _transmitData = value;
            _transmitFull = true;
            _transmitCommitted = CanSend;
            return;
        }

        if (_setup == AwaitingMode)
        {
            Mode = value;
            _setup = 0;
            if ((value & 3) == 0) { _setup = (value & 0x80) != 0 ? 1 : 2; }
            return;
        }

        if (_setup != 0)
        {
            _setup--;
            return;
        }

        if ((value & InternalReset) != 0)
        {
            Reset();
            return;
        }

        Command = value;
        if ((value & ErrorReset) != 0) { _overrun = false; }
        if (!Receiving) { _receiveFull = false; }
    }

    /// <summary>
    ///  Delivers a character from the line to the receive buffer. One that was not read yet is replaced and lost, and
    ///  the overrun flag is set. A disabled receiver ignores it.
    /// </summary>
    /// <param name="value">The character; bits past the character length are dropped.</param>
    public void Receive(byte value)
    {
        if (!Receiving) { return; }
        if (_receiveFull) { _overrun = true; }
        _receiveData = (byte)(value & DataMask);
        _receiveFull = true;
    }

    /// <summary>
    ///  Advances one CPU cycle: the character shifting out leaves when its time is up, and a waiting one takes its
    ///  place.
    /// </summary>
    public void Tick()
    {
        if (_shifting && --_shiftCycles <= 0)
        {
            _shifting = false;
            if (!Break) { Transmitted?.Invoke(_shiftData); }
        }

        if (!_transmitFull) { return; }
        bool canSend = CanSend;
        _transmitCommitted |= canSend;
        if (!_shifting && (canSend || (_transmitCommitted && Model == Usart8251Model.I8251A)))
        {
            _shiftData = (byte)(_transmitData & DataMask);
            _shiftCycles = CyclesPerCharacter;
            _shifting = true;
            _transmitFull = false;
        }
    }

    /// <summary>
    ///  RESET, or the internal reset command: the chip stops, drops its characters and errors, and waits for a mode.
    /// </summary>
    public void Reset()
    {
        _setup = AwaitingMode;
        Mode = 0;
        Command = 0;
        _transmitFull = _transmitCommitted = _shifting = false;
        _receiveFull = _overrun = false;
    }

    // In half bits, as a stop bit can be one and a half: start, data, parity and stop bits, times the clocks a bit.
    private int CharacterCycles()
    {
        int halfBits = 2 * (5 + ((Mode >> 2) & 3) + ((Mode >> 4) & 1));
        int factor = 1;
        if ((Mode & 3) != 0)
        {
            factor = (Mode & 3) switch { 1 => 1, 2 => 16, _ => 64 };

            // Stop bits 0 is invalid; it is taken as one stop bit.
            halfBits += 3 + Math.Max(Mode >> 6, 1);
        }

        return Math.Max(CyclesPerClock * factor * halfBits / 2, 1);
    }
}
