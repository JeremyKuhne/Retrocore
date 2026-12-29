// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6800;
using Retrocore.Machines.Chips;

namespace Retrocore.Machines.AtariST;

/// <summary>
///  What the pins of the keyboard's microcomputer connect to: the keys, the mouse or joysticks, and the serial line to
///  the computer (see <see cref="StKeyboard"/>).
/// </summary>
/// <remarks>
///  Serial input changes are reported to the microcomputer at the start of <see cref="StKeyboard.Run"/>, not
///  synchronously when the computer's ACIA changes its output.
/// </remarks>
public sealed class StKeyboardPins : IM6801Pins
{
    private const byte RightButton = 0x04;
    private const byte LeftButton = 0x02;
    private const byte ReceivesLine = 0x08;
    private const byte SendsLine = 0x10;

    private readonly Acia6850 _computer;
    private Action<bool>? _serialInputChanged;
    private bool _serialInput;

    // The keys down, a bit a row for each column.
    private readonly byte[] _down = new byte[StKeyboard.Columns];
    private int _columns = 0xFFFF;

    /// <summary>
    ///  Creates the pins, with nothing pressed.
    /// </summary>
    /// <param name="computer">The computer's end of the serial line.</param>
    internal StKeyboardPins(Acia6850 computer) => _computer = computer;

    /// <summary>
    ///  Gets the level the keyboard sends.
    /// </summary>
    internal bool Sends { get; private set; } = true;

    /// <summary>
    ///  Gets or sets the closed switches of the port the mouse or a joystick is in, joystick 0's.
    /// </summary>
    internal StJoystick MousePort { get; set; }

    /// <summary>
    ///  Gets or sets the closed switches of the other port, joystick 1's.
    /// </summary>
    internal StJoystick JoystickPort { get; set; }

    /// <inheritdoc/>
    public bool HasCaptureInput => false; // P20 is held high.

    /// <inheritdoc/>
    public bool TrySubscribeSerialInput(Action<bool> changed)
    {
        _serialInputChanged = changed;
        _serialInput = _computer.TransmitLevel;
        changed(_serialInput);
        return true;
    }

    /// <summary>
    ///  Reports a changed ACIA transmit level at the start of a keyboard run.
    /// </summary>
    internal void FollowSerialInput()
    {
        bool level = _computer.TransmitLevel;
        if (level == _serialInput) { return; }
        _serialInput = level;
        _serialInputChanged?.Invoke(level);
    }

    /// <inheritdoc/>
    public byte ReadPort(int port) => port switch
    {
        1 => Rows(),
        2 => (byte)~((MousePort.HasFlag(StJoystick.Fire) ? LeftButton : 0)
            | (JoystickPort.HasFlag(StJoystick.Fire) ? RightButton : 0)
            | (_computer.TransmitLevel ? 0 : ReceivesLine)),

        4 => (byte)~(((int)MousePort & 0x0F) | (((int)JoystickPort & 0x0F) << 4)),
        _ => 0xFF
    };

    /// <inheritdoc/>
    public void WritePort(int port, byte value, byte driven)
    {
        byte level = (byte)(value | ~driven);
        switch (port)
        {
            case 2:
                Sends = (level & SendsLine) != 0;
                break;
            case 3:
                _columns = (_columns & 0xFF00) | level;
                break;
            case 4:
                _columns = (level << 8) | (_columns & 0xFF);
                break;
        }
    }

    /// <inheritdoc/>
    public void StrobeOutput()
    {
    }

    /// <summary>
    ///  Presses or releases a key.
    /// </summary>
    /// <param name="column">Its column, from 0.</param>
    /// <param name="row">Its row, the bit of port 1.</param>
    /// <param name="down">Whether it is down.</param>
    internal void SetKey(int column, int row, bool down) =>
        _down[column] = (byte)(down ? _down[column] | (1 << row) : _down[column] & ~(1 << row));

    /// <summary>
    ///  Gets whether a key is down.
    /// </summary>
    /// <param name="column">Its column, from 0.</param>
    /// <param name="row">Its row.</param>
    /// <returns>Whether it is.</returns>
    internal bool IsDown(int column, int row) => (_down[column] & (1 << row)) != 0;

    /// <summary>
    ///  Releases every key.
    /// </summary>
    internal void ReleaseAll() => Array.Clear(_down);

    // A key down in a column that is low pulls its row low. Port 3's bit 0 has no column.
    private byte Rows()
    {
        int rows = 0;
        for (int column = 0; column < _down.Length; column++)
        {
            if ((_columns & (2 << column)) == 0) { rows |= _down[column]; }
        }

        return (byte)~rows;
    }
}
