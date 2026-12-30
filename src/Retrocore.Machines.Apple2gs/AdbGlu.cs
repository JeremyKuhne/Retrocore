// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Apple2gs;

/// <summary>
///  The ADB GLU: the registers through which the 65C816 and the keyboard microcontroller, which run on their own
///  clocks, pass keys, mouse movement, commands and answers.
/// </summary>
/// <remarks>
///  <para>
///   Designed from [1 ch. 6, "The ADB GLU"] and [2 App. E], by the numbers of <c>docs/AppleIIgsHardware.md</c>. Each
///   data register has a flag that is set when it is written and cleared when it is read, and an interrupt that is
///   requested while the flag and its enable are both set [1 ch. 6, Table 6-7].
///  </para>
///  <para>
///   The key's strobe, bit 7 of <c>$C000</c>, stays set until <c>$C010</c> is read or <c>$C010</c>-<c>$C01F</c>
///   written, as on the IIe; [1 ch. 6] names <c>$C010</c> in its text, and any access to <c>$C010</c>-<c>$C01F</c> in
///   Table 6-4, by which reading a switch's state would lose the key. The keyboard register's own flag in the status
///   register is separate, and reading <c>$C000</c> or the status register clears it [1 ch. 6, Table 6-7].
///  </para>
///  <para>
///   [1 ch. 6] and [2 ch. 10] disagree on which half of the mouse's movement comes first. The flag that tells them
///   apart is clear before the first read and set before the second, which is how ROM 01 uses it (<c>$FFC4D2</c>), and
///   the microcontroller chooses what each half is.
///  </para>
/// </remarks>
public sealed class AdbGlu
{
    private const byte MouseEnable = 0x40;
    private const byte DataEnable = 0x10;
    private const byte KeyEnable = 0x04;
    private const byte Enables = MouseEnable | DataEnable | KeyEnable;
    private byte _enables;
    private byte _key;
    private byte _data;
    private byte _command;
    private byte _mouseFirst;
    private byte _mouseSecond;
    private bool _strobe;
    private bool _keyFull;
    private bool _mouseFull;
    private bool _mouseHalfRead;

    /// <summary>
    ///  Gets or sets what is called before the 65C816 or a reset changes something that the microcontroller can read: the
    ///  command or a flag. The members with which the microcontroller answers don't call it, so only the controller may
    ///  use those.
    /// </summary>
    internal Action? Changing { get; set; }

    /// <summary>
    ///  Gets or sets the Modifier Key register, <c>$C025</c>, which the microcontroller keeps up to date.
    /// </summary>
    public byte Modifiers { get; set; }

    /// <summary>
    ///  Gets or sets whether any key is down, which reads in bit 7 of <c>$C010</c>.
    /// </summary>
    public bool AnyKeyDown { get; set; }

    /// <summary>
    ///  Gets whether a key's strobe is set: a program has yet to take the last key.
    /// </summary>
    public bool KeyWaiting => _strobe;

    /// <summary>
    ///  Gets whether the 65C816 has written a command byte the microcontroller has yet to take.
    /// </summary>
    public bool CommandFull { get; private set; }

    /// <summary>
    ///  Gets whether the microcontroller has written a byte the 65C816 has yet to read.
    /// </summary>
    public bool DataFull { get; private set; }

    /// <summary>
    ///  Gets whether the mouse's movement waits for the 65C816 to read both its halves.
    /// </summary>
    public bool MouseFull => _mouseFull;

    /// <summary>
    ///  Gets whether the registers request an interrupt.
    /// </summary>
    public bool InterruptRequest => _enables != 0 && (Status & (_enables << 1) & 0xA8) != 0;

    /// <summary>
    ///  Gets the ADB Status register, <c>$C027</c>.
    /// </summary>
    public byte Status
    {
        get
        {
            int status = _enables;
            if (_mouseFull) { status |= 0x80; }
            if (DataFull) { status |= 0x20; }
            if (_keyFull) { status |= 0x08; }
            if (_mouseHalfRead) { status |= 0x02; }
            if (CommandFull) { status |= 0x01; }
            return (byte)status;
        }
    }

    /// <summary>
    ///  Gives the 65C816 a key, replacing any it has not taken.
    /// </summary>
    /// <param name="code">The key's ASCII code.</param>
    public void SendKey(byte code)
    {
        _key = (byte)(code & 0x7F);
        _strobe = true;
        _keyFull = true;
    }

    /// <summary>
    ///  Gives the 65C816 an answer or status byte.
    /// </summary>
    /// <param name="value">The byte.</param>
    public void SendData(byte value)
    {
        _data = value;
        DataFull = true;
    }

    /// <summary>
    ///  Gives the 65C816 the mouse's movement and buttons.
    /// </summary>
    /// <param name="first">The byte its first read gives.</param>
    /// <param name="second">The byte its second read gives.</param>
    public void SendMouse(byte first, byte second)
    {
        _mouseFirst = first;
        _mouseSecond = second;
        _mouseFull = true;
        _mouseHalfRead = false;
    }

    /// <summary>
    ///  Takes the command byte the 65C816 wrote.
    /// </summary>
    /// <returns>The byte.</returns>
    public byte TakeCommand()
    {
        CommandFull = false;
        return _command;
    }

    /// <summary>
    ///  Puts the interrupts off, as a reset does [2 ch. 10], and marks the registers empty, as it is taken to.
    /// </summary>
    internal void Reset()
    {
        Changing?.Invoke();
        _enables = 0;
        _strobe = false;
        _keyFull = false;
        _mouseFull = false;
        _mouseHalfRead = false;
        CommandFull = false;
        DataFull = false;
    }

    /// <summary>
    ///  Reads one of the registers, changing nothing.
    /// </summary>
    /// <param name="address">The address, <c>$C000</c>-<c>$C010</c> or <c>$C024</c>-<c>$C027</c>.</param>
    /// <returns>The value.</returns>
    internal byte Peek(ushort address) => address switch
    {
        <= 0xC00F => (byte)(_key | (_strobe ? 0x80 : 0)),
        0xC010 => (byte)(_key | (AnyKeyDown ? 0x80 : 0)),
        0xC024 => _mouseHalfRead ? _mouseSecond : _mouseFirst,
        0xC025 => Modifiers,
        0xC026 => _data,
        _ => Status
    };

    /// <summary>
    ///  Reads one of the registers, with what the read does.
    /// </summary>
    /// <param name="address">The address, <c>$C000</c>-<c>$C010</c> or <c>$C024</c>-<c>$C027</c>.</param>
    /// <returns>The value.</returns>
    internal byte Read(ushort address)
    {
        byte value = Peek(address);
        switch (address)
        {
            case <= 0xC00F or 0xC027: _keyFull = false; break;
            case 0xC010: ClearStrobe(); break;
            case 0xC024:
                if (_mouseHalfRead)
                {
                    Changing?.Invoke();
                    _mouseFull = false;
                }

                _mouseHalfRead = _mouseFull && !_mouseHalfRead;
                break;
            case 0xC026 when DataFull:
                Changing?.Invoke();
                DataFull = false;
                break;
        }

        return value;
    }

    /// <summary>
    ///  Writes the Command register, <c>$C026</c>.
    /// </summary>
    /// <param name="value">The value.</param>
    internal void WriteCommand(byte value)
    {
        Changing?.Invoke();
        _command = value;
        CommandFull = true;
    }

    /// <summary>
    ///  Writes the ADB Status register, <c>$C027</c>, whose interrupt enables alone can be written.
    /// </summary>
    /// <param name="value">The value.</param>
    internal void WriteStatus(byte value) => _enables = (byte)(value & Enables);

    /// <summary>
    ///  Clears the key's strobe, as any access to <c>$C010</c> and any write to <c>$C011</c>-<c>$C01F</c> does.
    /// </summary>
    internal void ClearStrobe()
    {
        if (!_strobe) { return; }
        Changing?.Invoke();
        _strobe = false;
    }
}
