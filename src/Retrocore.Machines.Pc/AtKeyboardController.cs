// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  The IBM Personal Computer AT's keyboard controller: an Intel 8042 with IBM's program, which also drives the
///  processor's RESET and the gate of address line 20.
/// </summary>
/// <remarks>
///  <para>
///   Port <c>60h</c> is its data, both ways, and port <c>64h</c> its status and its commands. This does what IBM's
///   <i>Personal Computer AT Technical Reference</i> (1502494, March 1984, pages 1-31 to 1-44) says of the program, and
///   doesn't run it. The manual gives no time for its answers: they take 100 µs here, but the self-test 150 ms, about
///   what the program takes for it when MAME runs its dump. It has to be long, because the BIOS drops an answer that
///   comes at once, and then waits for one until it gives up.
///  </para>
///  <para>
///   Known limits: a transmission has no parity errors, and the diagnostic dump, command <c>ACh</c>, isn't there.
///  </para>
/// </remarks>
public sealed class AtKeyboardController
{
    /// <summary>
    ///  The AT keyboard's key that the first PC's doesn't have, Sys Req.
    /// </summary>
    public const PcKey SystemRequest = (PcKey)0x54;

    // The status register's bits.
    private const byte OutputFull = 0x01;
    private const byte InputFull = 0x02;
    private const byte SystemFlag = 0x04;
    private const byte IsCommand = 0x08;
    private const byte NotInhibited = 0x10;
    private const byte TransmitTimeout = 0x20;

    // The command byte's bits; bit 2 is the status register's.
    private const byte InterruptEnable = 0x01;
    private const byte InhibitOverride = 0x08;
    private const byte KeyboardDisable = 0x10;
    private const byte PersonalComputerMode = 0x20;
    private const byte Translate = 0x40;

    private const byte ReadCommandByte = 0x20;
    private const byte WriteCommandByte = 0x60;
    private const byte WriteOutputPort = 0xD1;

    private const byte ResetLine = 0x01;
    private const byte GateA20 = 0x02;

    private const byte SelfTestPassed = 0x55;
    private const byte NoAnswer = 0xFE;

    /// <summary>
    ///  The first PC's scan codes by the keyboard's.
    /// </summary>
    internal static ReadOnlySpan<byte> Translation =>
    [
        0xFF, 0x43, 0x41, 0x3F, 0x3D, 0x3B, 0x3C, 0x58, 0x64, 0x44, 0x42, 0x40, 0x3E, 0x0F, 0x29, 0x59,
        0x65, 0x38, 0x2A, 0x70, 0x1D, 0x10, 0x02, 0x5A, 0x66, 0x71, 0x2C, 0x1F, 0x1E, 0x11, 0x03, 0x5B,
        0x67, 0x2E, 0x2D, 0x20, 0x12, 0x05, 0x04, 0x5C, 0x68, 0x39, 0x2F, 0x21, 0x14, 0x13, 0x06, 0x5D,
        0x69, 0x31, 0x30, 0x23, 0x22, 0x15, 0x07, 0x5E, 0x6A, 0x72, 0x32, 0x24, 0x16, 0x08, 0x09, 0x5F,
        0x6B, 0x33, 0x25, 0x17, 0x18, 0x0B, 0x0A, 0x60, 0x6C, 0x34, 0x35, 0x26, 0x27, 0x19, 0x0C, 0x61,
        0x6D, 0x73, 0x28, 0x74, 0x1A, 0x0D, 0x62, 0x6E, 0x3A, 0x36, 0x1C, 0x1B, 0x75, 0x2B, 0x63, 0x76,
        0x55, 0x56, 0x77, 0x78, 0x79, 0x7A, 0x0E, 0x7B, 0x7C, 0x4F, 0x7D, 0x4B, 0x47, 0x7E, 0x7F, 0x6F,
        0x52, 0x53, 0x50, 0x4C, 0x4D, 0x48, 0x01, 0x45, 0x57, 0x4E, 0x51, 0x4A, 0x37, 0x49, 0x46, 0x54,
        0x80, 0x81, 0x82, 0x41, 0x54
    ];

    private readonly int _answerClocks;
    private readonly int _byteClocks;
    private readonly int _timeoutClocks;
    private readonly int _pulseClocks;
    private readonly int _testClocks;

    private byte _status;
    private byte _commandByte = KeyboardDisable;
    private byte _outputPort = 0xFF;
    private byte _output;
    private byte _input;

    // The command that waits for its data, or 0.
    private byte _dataOf;

    // The clocks until the controller reads its input buffer, until the keyboard has the byte that is sent to it, until
    // the next one from it, until the self-test's answer, and until the end of a pulse on the output port.
    private int _reading;
    private int _sending;
    private int _receiving;
    private int _testing;
    private int _pulse;
    private byte _pulsed;
    private byte _toKeyboard;
    private bool _isBreak;
    private bool _isRetry;

    /// <summary>
    ///  Creates the controller and its keyboard with the power just on.
    /// </summary>
    /// <param name="clockHertz">How many <see cref="Clock"/>s make a second.</param>
    public AtKeyboardController(int clockHertz)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(clockHertz, 1_000_000);
        Keyboard = new(clockHertz / 1000);
        _answerClocks = clockHertz / 10_000;
        _byteClocks = clockHertz / 1000;
        _timeoutClocks = _byteClocks * 15;
        _pulseClocks = clockHertz / 1_000_000 * 6;
        _testClocks = clockHertz / 20 * 3;
        _receiving = _byteClocks;
    }

    /// <summary>
    ///  Gets the keyboard.
    /// </summary>
    public AtKeyboard Keyboard { get; }

    /// <summary>
    ///  Gets or sets the callback when the host changes the controller's inputs or clears its interrupt.
    /// </summary>
    internal Action? Wake { get; set; }

    /// <summary>
    ///  Gets or sets whether the lock on the front of the machine is locked, so that keys do nothing.
    /// </summary>
    public bool IsLocked { get; set; }

    /// <summary>
    ///  Gets or sets what the input port's bits 4 to 6 read: memory of 512 KB on the board, no manufacturing jumper,
    ///  and the color/graphics adapter as the first display.
    /// </summary>
    public byte Jumpers { get; set; } = 0x30;

    /// <summary>
    ///  Gets whether a byte waits in the output buffer with its interrupt on: interrupt 1.
    /// </summary>
    public bool Interrupt => (_status & OutputFull) != 0 && (_commandByte & InterruptEnable) != 0;

    /// <summary>
    ///  Gets whether the output port lets address line 20 through; the board holds it low otherwise.
    /// </summary>
    public bool IsA20Enabled => (OutputPort & GateA20) != 0;

    /// <summary>
    ///  Gets whether the output port holds the processor's RESET active.
    /// </summary>
    public bool IsResetting => (OutputPort & ResetLine) == 0;

    private int OutputPort => _outputPort & ~_pulsed;

    // The keyboard's clock line is low, so that it doesn't send, while it is off and while a byte waits to be read.
    private bool IsKeyboardHeld => (_commandByte & KeyboardDisable) != 0 || (_status & OutputFull) != 0;

    /// <summary>
    ///  Gets whether a clock can advance a delay or a keyboard byte.
    /// </summary>
    internal bool IsActive => _pulse != 0
        || _testing != 0
        || _reading != 0
        || _sending != 0
        || Keyboard.IsTiming
        || (IsKeyboardHeld ? _receiving != _byteClocks : Keyboard.Pending != 0);

    /// <summary>
    ///  Takes the board's RESET. The keyboard, which has a processor of its own, goes on.
    /// </summary>
    public void Reset()
    {
        _status = 0;
        _commandByte = KeyboardDisable;
        _outputPort = 0xFF;
        _dataOf = 0;
        _reading = _sending = _pulse = _testing = 0;
        _pulsed = 0;
        _receiving = _byteClocks;
        _isBreak = _isRetry = false;
        Wake?.Invoke();
    }

    /// <summary>
    ///  Runs one clock.
    /// </summary>
    public void Clock()
    {
        Keyboard.Clock(IsKeyboardHeld);
        if (_pulse != 0 && --_pulse == 0) { _pulsed = 0; }

        // The self-test is all it does.
        if (_testing != 0)
        {
            if (--_testing == 0) { Put(SelfTestPassed); }
            return;
        }

        // While it sends to the keyboard it reads nothing. The input buffer's bit says so, which programs wait for.
        if (_sending == 0 && _reading != 0 && --_reading == 0) { TakeInput(); }
        if (_sending != 0)
        {
            if (--_sending == 0) { EndSending(); }
            return;
        }

        if (IsKeyboardHeld)
        {
            _receiving = _byteClocks;
        }
        else if (Keyboard.Pending != 0 && --_receiving <= 0)
        {
            _receiving = _byteClocks;
            if (Keyboard.TrySend(out byte value, out bool isKey)) { Receive(value, isKey); }
        }
    }

    /// <summary>
    ///  Reads a register.
    /// </summary>
    /// <param name="isStatus">Whether it is the status register, port <c>64h</c>, or else the output buffer.</param>
    /// <returns>The byte.</returns>
    public byte Read(bool isStatus)
    {
        byte value = Peek(isStatus);
        if (!isStatus)
        {
            _status &= unchecked((byte)~OutputFull);
            Wake?.Invoke();
        }

        return value;
    }

    /// <summary>
    ///  Gets what <see cref="Read"/> would read, and leaves the output buffer as it is.
    /// </summary>
    /// <param name="isStatus">Whether it is the status register, or else the output buffer.</param>
    /// <returns>The byte.</returns>
    public byte Peek(bool isStatus) => isStatus ? _status : _output;

    /// <summary>
    ///  Writes the input buffer.
    /// </summary>
    /// <param name="isCommand">Whether the byte is a command, port <c>64h</c>, or else data.</param>
    /// <param name="value">The byte.</param>
    public void Write(bool isCommand, byte value)
    {
        _input = value;
        _status = (byte)((_status & ~IsCommand) | InputFull | (isCommand ? IsCommand : 0));
        _reading = _answerClocks;
        Wake?.Invoke();
    }

    private void TakeInput()
    {
        _status &= unchecked((byte)~InputFull);
        if ((_status & IsCommand) != 0)
        {
            _dataOf = 0;
            Command(_input);
            return;
        }

        byte command = _dataOf;
        _dataOf = 0;
        switch (command)
        {
            case WriteCommandByte:
                _commandByte = _input;
                _status = (byte)((_status & ~SystemFlag) | (_input & SystemFlag));
                break;
            case WriteOutputPort:
                _outputPort = _input;
                break;
            default:
                // A byte for the keyboard turns its interface on.
                _commandByte &= unchecked((byte)~KeyboardDisable);
                _toKeyboard = _input;
                _sending = _byteClocks;
                break;
        }
    }

    private void Command(byte command)
    {
        switch (command)
        {
            case ReadCommandByte:
                Put(_commandByte);
                break;
            case WriteCommandByte or WriteOutputPort:
                _dataOf = command;
                break;
            case 0xAA:
                // The self-test lets address line 20 through again. The manual doesn't say so, but after a program
                // shuts the processor down with the line held, the BIOS tests the controller, never asks for the line,
                // and stops unless it has it.
                _outputPort = 0xFF;
                _testing = _testClocks;
                break;
            case 0xAB:
                Put(0);
                break;
            case 0xAD:
                _commandByte |= KeyboardDisable;
                break;
            case 0xAE:
                _commandByte &= unchecked((byte)~KeyboardDisable);
                break;
            case 0xC0:
                // Bits 0 to 3 are undefined, and their lines, which nothing drives, are high.
                Put((byte)((Jumpers & 0x70) | 0x0F | (IsLocked ? 0 : 0x80)));
                break;
            case 0xD0:
                Put(ReadOutputPort());
                break;
            case 0xE0:
                // The keyboard's clock and data lines, of which this holds the clock low.
                Put((byte)((_commandByte & KeyboardDisable) != 0 ? 2 : 3));
                break;
            case >= 0xF0:
                _pulsed = (byte)(~command & 0x0F);
                _pulse = _pulseClocks;
                break;
        }
    }

    // Bits 4 to 7 are the buffers' state and the keyboard's lines, and not what was written.
    private byte ReadOutputPort()
    {
        int value = (OutputPort & 0x0F) | 0x80;
        if ((_status & OutputFull) != 0) { value |= 0x10; }
        if ((_status & InputFull) == 0) { value |= 0x20; }
        if ((_commandByte & KeyboardDisable) == 0) { value |= 0x40; }
        return (byte)value;
    }

    private void EndSending()
    {
        if (Keyboard.Receive(_toKeyboard))
        {
            // A key's release may be half sent, and still comes unless the command emptied the keyboard's buffer.
            _isBreak &= Keyboard.HasKeys;
            _isRetry = false;
            _receiving = _byteClocks;
            return;
        }

        // The keyboard doesn't take the byte; the controller waits, and gives up.
        if (!_isRetry)
        {
            _isRetry = true;
            _sending = _timeoutClocks;
            return;
        }

        _isRetry = false;
        Put(NoAnswer);
        _status |= TransmitTimeout;
    }

    private void Receive(byte value, bool isKey)
    {
        // With the machine locked the keys do nothing, and the keyboard's answers still come.
        if (isKey && IsLocked && (_commandByte & InhibitOverride) == 0) { return; }
        if ((_commandByte & (Translate | PersonalComputerMode)) == Translate)
        {
            if (value == AtKeyboard.BreakPrefix)
            {
                _isBreak = true;
                return;
            }

            // An answer isn't in the table, and may come between a release's two codes.
            if (value < Translation.Length)
            {
                value = Translation[value];
                if (_isBreak) { value |= 0x80; }
                _isBreak = false;
            }
        }

        Put(value);
    }

    private void Put(byte value)
    {
        _output = value;
        _status = (byte)((_status & ~(NotInhibited | TransmitTimeout)) | OutputFull | (IsLocked ? 0 : NotInhibited));
    }
}
