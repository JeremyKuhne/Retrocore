// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Macintosh;

/// <summary>
///  The mouse of the 128K, 512K (and enhanced) and Plus: its button, and movement as the two lines of each axis.
/// </summary>
/// <remarks>
///  <para>
///   An axis's interrupt line, X1 or Y1, is a DCD input of the serial controller, and its quadrature line, X2 or Y2, an
///   input of the VIA's port B. An edge of the interrupt line is a step: to the right, or up, if the quadrature line is
///   then at the level the interrupt line went to, and to the left, or down, otherwise [1]. How far a step moves the
///   pointer is the software's choice.
///  </para>
///  <para>
///   Reference: [1] <em>Inside Macintosh</em>, "The Macintosh Hardware", second draft (Apple, February 1985), "The
///   Mouse".
///  </para>
///  <para>
///   The Macintosh SE's mouse is on the Apple Desktop Bus instead, and sends its steps from the next poll on.
///  </para>
/// </remarks>
public sealed class MacMouse
{
    /// <summary>
    ///  The 68000 clocks a step on an axis takes: 1 ms, which the ROM keeps up with.
    /// </summary>
    public const ulong StepClocks = MacintoshMachine.ClocksPerSecond / 1000;

    private long _right;
    private long _down;
    private int _stepRight;
    private int _stepDown;
    private bool _halfway;
    private readonly AdbMouse? _adb;

    /// <summary>
    ///  Creates the mouse.
    /// </summary>
    /// <param name="adb">The one on the Macintosh SE's Apple Desktop Bus that this one's moves go to, or null.</param>
    internal MacMouse(AdbMouse? adb = null) => _adb = adb;

    /// <summary>
    ///  Gets or sets whether the button is pressed.
    /// </summary>
    public bool ButtonPressed
    {
        get;
        set
        {
            field = value;
            _adb?.Button = value;
        }
    }

    /// <summary>
    ///  Gets the steps to the right still to move; negative to the left.
    /// </summary>
    public long PendingRight => _adb?.Pending.X ?? _right;

    /// <summary>
    ///  Gets the steps down still to move; negative up.
    /// </summary>
    public long PendingDown => _adb?.Pending.Y ?? _down;

    /// <summary>
    ///  Gets the level of X1, the serial controller's DCDA.
    /// </summary>
    public bool X1 { get; private set; }

    /// <summary>
    ///  Gets the level of X2, the VIA's PB4.
    /// </summary>
    public bool X2 { get; private set; }

    /// <summary>
    ///  Gets the level of Y1, the serial controller's DCDB.
    /// </summary>
    public bool Y1 { get; private set; }

    /// <summary>
    ///  Gets the level of Y2, the VIA's PB5.
    /// </summary>
    public bool Y2 { get; private set; }

    /// <summary>
    ///  Gets the 68000 clock of the next change of a line, or <see cref="ulong.MaxValue"/> with none to come.
    /// </summary>
    internal ulong NextEvent { get; private set; } = ulong.MaxValue;

    /// <summary>
    ///  Moves the mouse, adding to the steps still to move.
    /// </summary>
    /// <param name="right">The steps to the right; negative to the left.</param>
    /// <param name="down">The steps down; negative up.</param>
    public void Move(int right, int down)
    {
        if (_adb is not null)
        {
            _adb.Move(right, down);
            return;
        }

        _right += right;
        _down += down;
        if (NextEvent == ulong.MaxValue && (_right != 0 || _down != 0)) { NextEvent = 0; }
    }

    /// <summary>
    ///  Forgets the steps still to move.
    /// </summary>
    public void Stop()
    {
        _adb?.Stop();
        _right = 0;
        _down = 0;
        _halfway = false;
        NextEvent = ulong.MaxValue;
    }

    /// <summary>
    ///  Changes the lines due by a clock: first the quadrature lines, and half a step later the interrupt lines.
    /// </summary>
    /// <param name="clock">The 68000 clock.</param>
    internal void Advance(ulong clock)
    {
        if (clock < NextEvent) { return; }
        if (!_halfway && _right == 0 && _down == 0)
        {
            NextEvent = ulong.MaxValue;
            return;
        }

        if (!_halfway)
        {
            // Each interrupt line is about to change; the quadrature line goes to the level it will have, or not.
            _stepRight = Math.Sign(_right);
            _stepDown = Math.Sign(_down);
            if (_stepRight != 0) { X2 = !X1 == _stepRight > 0; }
            if (_stepDown != 0) { Y2 = !Y1 == _stepDown < 0; }
        }
        else
        {
            if (_stepRight != 0) { X1 = !X1; }
            if (_stepDown != 0) { Y1 = !Y1; }
            _right -= _stepRight;
            _down -= _stepDown;
        }

        _halfway = !_halfway;
        NextEvent = clock + (StepClocks / 2);
    }
}
