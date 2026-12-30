// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  Yamaha's YM2148, the MKS: a serial port for MIDI, a scanner for a music keyboard, and the vectors that let a Z80
///  tell its interrupts from others. The FM unit of Yamaha's CX5M has one.
/// </summary>
/// <remarks>
///  <para>
///   There is no data sheet. The registers are those of the FM unit's I/O map, from Yamaha's documentation, and what
///   their bits do is from the FM unit's own program, which reads the status before it takes or sends a byte, and
///   turns the interrupts on and off. Which of the two error bits is which is from MAME's <c>ym2148.cpp</c>
///   (BSD-3-Clause, Wilbert Pol), which THIRD-PARTY-NOTICES lists. The eight registers:
///  </para>
///  <list type="bullet">
///   <item>
///    <description>
///     0 and 1 are not the chip's: it selects the sound chip beside it for them.
///    </description>
///   </item>
///   <item>
///    <description>
///     2: written, the eight lines that select parts of the keyboard; read, the eight that come back.
///    </description>
///   </item>
///   <item>
///    <description>
///     3 and 4, written: the vector for its own interrupt, and the one for any other.
///    </description>
///   </item>
///   <item>
///    <description>
///     5: the byte received, or the byte to send.
///    </description>
///   </item>
///   <item>
///    <description>
///     6, read: the status, <see cref="TransmitReady"/>, <see cref="ReceiveFull"/>, <see cref="Overrun"/> and
///     <see cref="FramingError"/>. Written, the command: bit 0 lets it send, bit 1 has it interrupt when it can take
///     a byte to send, bits 2 and 3 are the same for receiving, bit 4 clears the errors and bit 7 resets the serial
///     port. The program also sets bits 5 and 6, whose use isn't known.
///    </description>
///   </item>
///  </list>
///  <para>
///   Whole characters pass, one each <see cref="CyclesPerCharacter"/>, and none has a framing error.
///  </para>
/// </remarks>
public sealed class Ym2148 : ISerialLine
{
    /// <summary>
    ///  The status bit for room for a byte to send.
    /// </summary>
    public const byte TransmitReady = 0x01;

    /// <summary>
    ///  The status bit for a byte received and not read yet.
    /// </summary>
    public const byte ReceiveFull = 0x02;

    /// <summary>
    ///  The status bit for a byte lost since the last one wasn't read in time.
    /// </summary>
    public const byte Overrun = 0x10;

    /// <summary>
    ///  The status bit for a character without its stop bit.
    /// </summary>
    public const byte FramingError = 0x20;

    private const int KeyboardRegister = 2;
    private const int VectorRegister = 3;
    private const int OtherVectorRegister = 4;
    private const int DataRegister = 5;
    private const int CommandRegister = 6;

    private const byte SendEnable = 0x01;
    private const byte SendInterrupt = 0x02;
    private const byte ReceiveEnable = 0x04;
    private const byte ReceiveInterrupt = 0x08;
    private const byte ClearErrors = 0x10;
    private const byte ResetPort = 0x80;
    private const byte Floating = 0xFF;

    private byte _status = TransmitReady;
    private byte _command;
    private byte _received;
    private byte _toSend;
    private byte _sending;
    private int _remaining;
    private byte _vector = Floating;
    private byte _otherVector = Floating;

    /// <inheritdoc/>
    public int CyclesPerCharacter { get; init; } = 1;

    /// <inheritdoc/>
    public bool CanReceive => (_command & ReceiveEnable) != 0 && (_status & ReceiveFull) == 0;

    /// <inheritdoc/>
    public Action<byte>? Transmitted { get; set; }

    /// <summary>
    ///  Gets the lines to the keyboard, ST0 to ST7.
    /// </summary>
    public byte KeyboardSelect { get; private set; }

    /// <summary>
    ///  Gets or sets the lines from the keyboard, SD0 to SD7, which are pulled up.
    /// </summary>
    public byte KeyboardInput { get; set; } = Floating;

    /// <summary>
    ///  Gets the status register.
    /// </summary>
    public byte Status => _status;

    /// <summary>
    ///  Gets whether the chip asks for an interrupt.
    /// </summary>
    public bool Interrupt =>
        ((_status & TransmitReady) != 0 && (_command & SendInterrupt) != 0)
            || ((_status & ReceiveFull) != 0 && (_command & ReceiveInterrupt) != 0);

    /// <summary>
    ///  Gets the byte the chip puts on the bus when the processor acknowledges an interrupt, its own or another's.
    /// </summary>
    public byte InterruptData => Interrupt ? _vector : _otherVector;

    /// <summary>
    ///  Reads a register.
    /// </summary>
    /// <param name="register">The register, 0 to 7.</param>
    /// <returns>The value, <c>$FF</c> where there is none.</returns>
    public byte Read(int register)
    {
        byte value = Peek(register);
        if (register == DataRegister) { _status &= unchecked((byte)~ReceiveFull); }
        return value;
    }

    /// <summary>
    ///  Reads a register for a debugger, changing nothing.
    /// </summary>
    /// <param name="register">The register, 0 to 7.</param>
    /// <returns>The value, <c>$FF</c> where there is none.</returns>
    public byte Peek(int register) => register switch
    {
        KeyboardRegister => KeyboardInput,
        DataRegister => _received,
        CommandRegister => _status,
        _ => Floating
    };

    /// <summary>
    ///  Writes a register.
    /// </summary>
    /// <param name="register">The register, 0 to 7.</param>
    /// <param name="value">The value.</param>
    public void Write(int register, byte value)
    {
        switch (register)
        {
            case KeyboardRegister:
                KeyboardSelect = value;
                break;
            case VectorRegister:
                _vector = value;
                break;
            case OtherVectorRegister:
                _otherVector = value;
                break;
            case DataRegister:
                _toSend = value;
                _status &= unchecked((byte)~TransmitReady);
                break;
            case CommandRegister:
                _command = value;
                if ((value & ClearErrors) != 0) { _status &= unchecked((byte)~(Overrun | FramingError)); }
                if ((value & ResetPort) != 0) { ResetSerialPort(); }
                break;
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A byte that comes before the last was read takes its place, and sets <see cref="Overrun"/>.
    ///  </para>
    /// </remarks>
    public void Receive(byte value)
    {
        if ((_command & ReceiveEnable) == 0) { return; }
        if ((_status & ReceiveFull) != 0) { _status |= Overrun; }
        _received = value;
        _status |= ReceiveFull;
    }

    /// <summary>
    ///  Runs one of the cycles that <see cref="CyclesPerCharacter"/> counts: a byte to send moves on when the last one
    ///  has left.
    /// </summary>
    public void Tick()
    {
        if (_remaining > 0 && --_remaining == 0) { Transmitted?.Invoke(_sending); }
        if (_remaining == 0 && (_status & TransmitReady) == 0 && (_command & SendEnable) != 0)
        {
            _sending = _toSend;
            _remaining = CyclesPerCharacter;
            _status |= TransmitReady;
        }
    }

    /// <summary>
    ///  Gets whether the chip sends nothing, so that <see cref="Tick"/> does nothing until a write.
    /// </summary>
    internal bool IsIdle => _remaining == 0 && ((_status & TransmitReady) != 0 || (_command & SendEnable) == 0);

    /// <summary>
    ///  Resets the chip.
    /// </summary>
    public void Reset()
    {
        _command = 0;
        _received = 0;
        _vector = Floating;
        _otherVector = Floating;
        KeyboardSelect = 0;
        ResetSerialPort();
    }

    private void ResetSerialPort()
    {
        _status = TransmitReady;
        _remaining = 0;
    }
}
