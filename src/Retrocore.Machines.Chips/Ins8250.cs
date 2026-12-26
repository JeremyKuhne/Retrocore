// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  National Semiconductor's INS8250 Asynchronous Communications Element: a serial port with its own baud rate
///  generator, modem lines and four levels of interrupts.
/// </summary>
/// <remarks>
///  <para>
///   From its description in "IBM Asynchronous Communications Adapter" in the <i>IBM Personal Computer Technical
///   Reference</i> (April 1983) and the later one of the PC AT's Serial/Parallel Adapter in the <i>IBM Options and
///   Adapters Technical Reference</i>, volume 2.
///  </para>
///  <para>
///   <see cref="Clock"/> is one cycle of the crystal, 1.8432 MHz on IBM's cards. A bit is 16 times the divisor of them,
///   for the receiver too, whose clock is the transmitter's (BAUDOUT to RCLK). A character moves from the holding
///   register to the idle shift register at the next cycle, and <see cref="Transmitted"/> receives it as its last bit
///   leaves. The other end of the line delivers whole characters with <see cref="Receive"/>, so parity and framing
///   errors and a break come only from a program's write to the line status register, which is how the manual has it test
///   its interrupts. A break isn't sent.
///  </para>
///  <para>
///   Readings where the manual is silent: a divisor of 0 stops the generator, the register at address 7 reads
///   <c>FFh</c>, and enabling the transmitter's interrupt while the holding register is empty asks for one. The outputs
///   keep their levels in the loopback mode.
///  </para>
/// </remarks>
public sealed class Ins8250 : ISerialLine
{
    // The interrupt enable register's bits.
    private const int EnableData = 0x01;
    private const int EnableTransmitter = 0x02;
    private const int EnableErrors = 0x04;
    private const int EnableModem = 0x08;

    // The line status register's bits.
    private const int DataReady = 0x01;
    private const int OverrunError = 0x02;
    private const int Errors = 0x1E;
    private const int HoldingEmpty = 0x20;
    private const int ShiftEmpty = 0x40;

    // The modem status register's: the lines, and what has changed in the four bits below them.
    private const int RingIndicator = 0x04;

    private int _enabled;
    private int _errors;
    private int _changes;
    private int _lines;
    private bool _transmitterInterrupt;
    private byte _holding;
    private bool _isHoldingFull;
    private byte _shift;
    private long _shiftClocks;

    /// <summary>
    ///  Gets the baud rate generator's divisor, which a reset leaves.
    /// </summary>
    public int Divisor { get; private set; }

    /// <summary>
    ///  Gets the line control register: the character's format, a break, and which registers are at addresses 0 and 1.
    /// </summary>
    public byte LineControl { get; private set; }

    /// <summary>
    ///  Gets the modem control register: DTR, RTS, OUT 1 and OUT 2 in bits 0 to 3, and the loopback mode in bit 4.
    /// </summary>
    public byte ModemControl { get; private set; }

    /// <summary>
    ///  Gets whether OUT 2 is active, which IBM's cards let the interrupt out with.
    /// </summary>
    public bool Out2 => (ModemControl & 0x08) != 0;

    /// <summary>
    ///  Gets the receiver buffer.
    /// </summary>
    public byte ReceiverBuffer { get; private set; }

    /// <summary>
    ///  Gets whether the receiver buffer has a character that hasn't been read.
    /// </summary>
    public bool HasData { get; private set; }

    /// <summary>
    ///  Gets the interrupt line, INTRPT.
    /// </summary>
    public bool Interrupt => Identification != 0x01;

    /// <summary>
    ///  Gets the character's length in data bits, 5 to 8.
    /// </summary>
    public int WordLength => 5 + (LineControl & 3);

    /// <summary>
    ///  Gets the crystal's cycles that one character takes: its start bit, data, parity and stop bits. It is 0 while the
    ///  generator is stopped.
    /// </summary>
    public int CyclesPerCharacter
    {
        get
        {
            int stopHalves = (LineControl & 0x04) == 0 ? 2 : WordLength == 5 ? 3 : 4;
            int parity = (LineControl & 0x08) != 0 ? 1 : 0;
            return ((2 * (1 + WordLength + parity)) + stopHalves) * 8 * Divisor;
        }
    }

    /// <inheritdoc/>
    public bool CanReceive => !HasData && Divisor != 0 && !IsLoop;

    /// <summary>
    ///  Gets whether a crystal clock can move or shift a transmit byte.
    /// </summary>
    public bool IsTransmitting => Divisor != 0 && (_shiftClocks != 0 || _isHoldingFull);

    /// <inheritdoc/>
    public Action<byte>? Transmitted { get; set; }

    /// <summary>
    ///  Gets or sets the callback when an access can change the interrupt or start work.
    /// </summary>
    internal Action? Wake { get; set; }

    private bool IsLoop => (ModemControl & 0x10) != 0;

    // Bit 0 is 0 while an interrupt waits, and bits 1 and 2 say which, the first of these.
    private byte Identification
    {
        get
        {
            if ((_enabled & EnableErrors) != 0 && _errors != 0) { return 0x06; }
            if ((_enabled & EnableData) != 0 && HasData) { return 0x04; }
            if ((_enabled & EnableTransmitter) != 0 && _transmitterInterrupt) { return 0x02; }
            return (_enabled & EnableModem) != 0 && _changes != 0 ? (byte)0x00 : (byte)0x01;
        }
    }

    // The modem status register's upper four bits: the inputs, or in the loopback mode RTS, DTR, OUT 1 and OUT 2.
    private int ModemLines => IsLoop
        ? ((ModemControl & 0x02) << 3) | ((ModemControl & 0x01) << 5) | ((ModemControl & 0x0C) << 4)
        : _lines;

    /// <summary>
    ///  Sets the modem's lines.
    /// </summary>
    /// <param name="clearToSend">CTS.</param>
    /// <param name="dataSetReady">DSR.</param>
    /// <param name="ring">RI.</param>
    /// <param name="carrier">RLSD, the carrier.</param>
    public void SetModemLines(bool clearToSend, bool dataSetReady, bool ring, bool carrier)
    {
        int old = ModemLines;
        _lines = (clearToSend ? 0x10 : 0)
            | (dataSetReady ? 0x20 : 0)
            | (ring ? 0x40 : 0)
            | (carrier ? 0x80 : 0);

        NoteChanges(old);
        Wake?.Invoke();
    }

    /// <summary>
    ///  Takes MR, the master reset. It leaves the buffers and the divisor.
    /// </summary>
    public void Reset()
    {
        _enabled = 0;
        LineControl = 0;
        ModemControl = 0;
        _errors = 0;
        _changes = 0;
        _transmitterInterrupt = false;
        _isHoldingFull = false;
        _shiftClocks = 0;
        HasData = false;
        Wake?.Invoke();
    }

    /// <summary>
    ///  Reads a register.
    /// </summary>
    /// <param name="address">The address, of which three bits count.</param>
    /// <returns>The byte.</returns>
    public byte Read(int address)
    {
        bool isDivisor = (LineControl & 0x80) != 0;
        switch (address & 7)
        {
            case 0 when isDivisor:
                return (byte)Divisor;
            case 0:
                HasData = false;
                Wake?.Invoke();
                return ReceiverBuffer;
            case 1:
                return isDivisor ? (byte)(Divisor >> 8) : (byte)_enabled;
            case 2:
                byte identification = Identification;
                if (identification == 0x02)
                {
                    _transmitterInterrupt = false;
                    Wake?.Invoke();
                }

                return identification;
            case 3:
                return LineControl;
            case 4:
                return ModemControl;
            case 5:
                int status = (HasData ? DataReady : 0)
                    | _errors
                    | (_isHoldingFull ? 0 : HoldingEmpty)
                    | (_shiftClocks == 0 ? ShiftEmpty : 0);

                _errors = 0;
                Wake?.Invoke();
                return (byte)status;
            case 6:
                int modem = ModemLines | _changes;
                _changes = 0;
                Wake?.Invoke();
                return (byte)modem;
            default:
                return 0xFF;
        }
    }

    /// <summary>
    ///  Writes a register.
    /// </summary>
    /// <param name="address">The address, of which three bits count.</param>
    /// <param name="value">The byte.</param>
    public void Write(int address, byte value)
    {
        bool isDivisor = (LineControl & 0x80) != 0;
        switch (address & 7)
        {
            case 0 when isDivisor:
                Divisor = (Divisor & 0xFF00) | value;
                break;
            case 0:
                _holding = value;
                _isHoldingFull = true;
                _transmitterInterrupt = false;
                break;
            case 1 when isDivisor:
                Divisor = (Divisor & 0x00FF) | (value << 8);
                break;
            case 1:
                if ((value & ~_enabled & EnableTransmitter) != 0 && !_isHoldingFull) { _transmitterInterrupt = true; }
                _enabled = value & 0x0F;
                break;
            case 3:
                LineControl = value;
                break;
            case 4:
                int old = ModemLines;
                ModemControl = (byte)(value & 0x1F);
                NoteChanges(old);
                break;
            case 5:
                HasData = (value & DataReady) != 0;
                _errors = value & Errors;
                if ((value & HoldingEmpty) != 0) { _transmitterInterrupt = true; }
                break;
            case 6:
                _changes = value & 0x0F;
                break;
        }

        Wake?.Invoke();
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   One that hasn't been read is lost, which is an overrun. In the loopback mode the line is disconnected.
    ///  </para>
    /// </remarks>
    public void Receive(byte value)
    {
        if (IsLoop) { return; }
        Take(Mask(value));
        Wake?.Invoke();
    }

    /// <summary>
    ///  Runs one cycle of the crystal.
    /// </summary>
    public void Clock()
    {
        if (Divisor == 0) { return; }
        if (_shiftClocks > 0 && --_shiftClocks == 0)
        {
            if (IsLoop) { Take(_shift); }
            else { Transmitted?.Invoke(_shift); }
        }

        if (_shiftClocks != 0 || !_isHoldingFull) { return; }
        _shift = Mask(_holding);
        _shiftClocks = CyclesPerCharacter;
        _isHoldingFull = false;
        _transmitterInterrupt = true;
    }

    private void Take(byte value)
    {
        if (HasData) { _errors |= OverrunError; }
        ReceiverBuffer = value;
        HasData = true;
    }

    // CTS, DSR and the carrier are noted at any change, and the ring at its end.
    private void NoteChanges(int old)
    {
        int lines = ModemLines;
        int changed = (old ^ lines) >> 4;
        if ((lines & 0x40) != 0) { changed &= ~RingIndicator; }
        _changes |= changed;
    }

    private byte Mask(byte value) => (byte)(value & (0xFF >> (8 - WordLength)));
}
