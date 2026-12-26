// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  A mouse with two buttons on a serial port, which speaks as Microsoft's does.
/// </summary>
/// <remarks>
///  <para>
///   From "Microsoft Compatible Data Format" and the sections around it in Logitech's <i>LOGIMOUSE C7 Technical
///   Reference Manual</i>, firmware 3.0 (January 1986), whose C7-M stands in for Microsoft's mouse. The port's RTS and
///   DTR power it, and the mouse ties CTS to RTS and DSR to DTR. When RTS comes on it says <c>M</c>. It reports, at
///   1200 baud, only when it has moved or a button has changed: three characters of seven bits, the first of which
///   alone has bit 6, with the buttons and the upper bits of the movement, which is positive to the right and down. Each
///   change of a button has a report of its own, so that a quick click isn't lost.
///  </para>
///  <para>
///   The manual doesn't say how long the mouse takes to start, and <see cref="StartCycles"/> is a guess. It says that a
///   movement too large for a report is lost, but here the rest goes in the next ones, as a host's pointer comes in
///   leaps that a hand's doesn't. The C7 has power from RTS and DTR whether they are on or off, but here it has none
///   while both are off, so that it is quiet until a program wants it.
///  </para>
/// </remarks>
public sealed class PcSerialMouse
{
    /// <summary>
    ///  The cycles of the port's 1.8432 MHz crystal from RTS to the mouse's <c>M</c>: 10 ms.
    /// </summary>
    public const int StartCycles = 18_432;

    /// <summary>
    ///  The crystal's cycles in a character: a start bit, seven of data and two stop bits at 1200 baud.
    /// </summary>
    public const int CharacterCycles = 10 * 16 * BaudDivisor;

    /// <summary>
    ///  The divisor that gives a port the mouse's 1200 baud.
    /// </summary>
    public const int BaudDivisor = 96;

    private const byte Identity = (byte)'M';
    private const byte First = 0x40;
    private const byte Left = 0x20;
    private const byte Right = 0x10;

    // Changes of the buttons that wait for a report. Past these only the last state is sure to have one.
    private const int MostChanges = 16;

    private readonly Queue<byte> _changes = [];
    private readonly byte[] _characters = new byte[3];
    private int _count;
    private int _next;
    private int _wait;
    private int _right;
    private int _down;
    private byte _buttons;
    private byte _reported;
    private bool _isRequesting;

    /// <summary>
    ///  Gets or sets the callback when host input changes.
    /// </summary>
    internal Action? Wake { get; set; }

    /// <summary>
    ///  Gets whether the mouse is powered and has something to send.
    /// </summary>
    internal bool IsActive => IsPowered
        && (_next != _count || _right != 0 || _down != 0 || _changes.Count != 0 || _buttons != _reported);

    /// <summary>
    ///  Gets whether RTS or DTR powers the mouse.
    /// </summary>
    public bool IsPowered { get; private set; }

    /// <summary>
    ///  Moves the mouse.
    /// </summary>
    /// <param name="right">The steps to the right; negative to the left.</param>
    /// <param name="down">The steps down, toward the hand; negative up.</param>
    public void Move(int right, int down)
    {
        if (!IsPowered) { return; }
        _right = Math.Clamp(_right + right, short.MinValue, short.MaxValue);
        _down = Math.Clamp(_down + down, short.MinValue, short.MaxValue);
        Wake?.Invoke();
    }

    /// <summary>
    ///  Presses the buttons, or lets go of them.
    /// </summary>
    /// <param name="left">Whether the left one is down.</param>
    /// <param name="right">Whether the right one is.</param>
    public void SetButtons(bool left, bool right)
    {
        byte buttons = (byte)((left ? Left : 0) | (right ? Right : 0));
        if (buttons == _buttons) { return; }
        _buttons = buttons;
        if (IsPowered && _changes.Count < MostChanges) { _changes.Enqueue(buttons); }
        Wake?.Invoke();
    }

    /// <summary>
    ///  Sets the lines that power the mouse.
    /// </summary>
    /// <param name="requestToSend">RTS.</param>
    /// <param name="dataTerminalReady">DTR.</param>
    internal void SetLines(bool requestToSend, bool dataTerminalReady)
    {
        bool isStarting = requestToSend && !_isRequesting;
        _isRequesting = requestToSend;
        IsPowered = requestToSend || dataTerminalReady;
        if (IsPowered && !isStarting) { return; }
        _right = 0;
        _down = 0;
        _changes.Clear();
        _reported = 0;
        _characters[0] = Identity;
        _count = isStarting ? 1 : 0;
        _next = 0;
        _wait = StartCycles;
    }

    /// <summary>
    ///  Runs one cycle of the port's crystal.
    /// </summary>
    /// <param name="character">The character whose last bit has come.</param>
    /// <returns>Whether one has.</returns>
    internal bool Clock(out byte character)
    {
        character = 0;
        if (!IsPowered) { return false; }
        if (_next == _count)
        {
            if (_right == 0 && _down == 0 && _changes.Count == 0 && _buttons == _reported) { return false; }
            Report();
        }

        if (--_wait > 0) { return false; }
        character = _characters[_next++];
        _wait = CharacterCycles;
        return true;
    }

    private void Report()
    {
        int right = Math.Clamp(_right, -127, 127);
        int down = Math.Clamp(_down, -127, 127);
        _right -= right;
        _down -= down;
        _reported = _changes.TryDequeue(out byte change) ? change : _buttons;
        _characters[0] = (byte)(First | _reported | ((down >> 4) & 0x0C) | ((right >> 6) & 0x03));
        _characters[1] = (byte)(right & 0x3F);
        _characters[2] = (byte)(down & 0x3F);
        _count = 3;
        _next = 0;
        _wait = CharacterCycles;
    }
}
