// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.States;

namespace Retrocore.Machines.Apple2;

/// <summary>
///  The Apple IIc's mouse port and the interrupts of its IOU: the mouse's movement and vertical blanking.
/// </summary>
/// <remarks>
///  <para>
///   The IIe's IOU has neither. The mouse has two square waves for each axis, a quarter wave apart: one, X0 or Y0,
///   interrupts at the edge a switch picks, and the other, X1 or Y1, then says which way the mouse went. The manual [1
///   ch. 11] has X1 low for a move to the right as X0 rises; the firmware counts up for X1 high and Y1 low, in every
///   version of the ROM, and so does this.
///  </para>
///  <para>
///   Reading <c>$C015</c>, <c>$C017</c> or <c>$C019</c> gives an interrupt's flag and does not clear it. The manual
///   [1 table 9-2] says that it does, but the ROM reads the first two twice for one interrupt (<c>$C528</c>-<c>$C540</c>
///   in the first version), and Apple's technical note 9 for the IIc says so of the third. An access to
///   <c>$C048</c>-<c>$C04F</c> clears the mouse's flags, and one to <c>$C070</c>-<c>$C07F</c> vertical blanking's.
///  </para>
///  <para>
///   Vertical blanking interrupts as the blanking starts: the manual has it when the signal is asserted [1 ch. 9], and
///   at the end of the active-low signal in another place [1 app. D].
///  </para>
///  <para>
///   Reference: [1] <em>Apple IIc Technical Reference Manual</em>, second edition (Apple, 1989).
///  </para>
/// </remarks>
[Stateful]
public sealed partial class Apple2cMousePort
{
    // The time each half of X0's and Y0's waves lasts, and how much of a move the port keeps for later.
    private const int HalfWaveCycles = 256;
    private const int MostPending = 4096;

    private int _pendingX;
    private int _pendingY;
    private int _wait;
    private bool _x0;
    private bool _y0;
    private bool _isMovementMasked;
    private bool _isBlankMasked;
    private bool _isXFalling;
    private bool _isYFalling;
    private bool _xInterrupt;
    private bool _yInterrupt;
    private bool _blankInterrupt;

    /// <summary>
    ///  Creates the port.
    /// </summary>
    internal Apple2cMousePort() => Reset();

    /// <summary>
    ///  Gets or sets whether a mouse is in the port, rather than a joystick, paddles or nothing.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A mouse grounds the port's pin 1, which holds the paddle timers' threshold at 5 volts, so that they never time
    ///   out (schematic 050-0093-A, sheet 3).
    ///  </para>
    /// </remarks>
    public bool IsConnected { get; set; } = true;

    /// <summary>
    ///  Gets or sets whether the mouse's button is down.
    /// </summary>
    public bool Button { get; set; }

    /// <summary>
    ///  Gets whether a movement interrupts.
    /// </summary>
    public bool IsMovementEnabled => !_isMovementMasked;

    /// <summary>
    ///  Gets the X1 line, which reads at <c>$C066</c>.
    /// </summary>
    internal bool X1 { get; private set; } = true;

    /// <summary>
    ///  Gets the Y1 line, which reads at <c>$C067</c>.
    /// </summary>
    internal bool Y1 { get; private set; } = true;

    /// <summary>
    ///  Gets whether any of the three interrupts is asked for.
    /// </summary>
    internal bool InterruptRequested => _xInterrupt || _yInterrupt || _blankInterrupt;

    /// <summary>
    ///  Moves the mouse. The movement reaches the program at the mouse's own pace, a count at a time.
    /// </summary>
    /// <param name="right">The counts to the right, or to the left if negative.</param>
    /// <param name="down">The counts down, or up if negative.</param>
    public void Move(int right, int down)
    {
        if (!IsConnected) { return; }
        _pendingX = Math.Clamp(_pendingX + right, -MostPending, MostPending);
        _pendingY = Math.Clamp(_pendingY + down, -MostPending, MostPending);
    }

    /// <summary>
    ///  Masks the interrupts and picks the rising edges, as the reset line does.
    /// </summary>
    internal void Reset()
    {
        _isMovementMasked = true;
        _isBlankMasked = true;
        _isXFalling = false;
        _isYFalling = false;
        _xInterrupt = false;
        _yInterrupt = false;
        _blankInterrupt = false;
        _pendingX = 0;
        _pendingY = 0;
    }

    /// <summary>
    ///  Follows an access to a switch at <c>$C058</c>-<c>$C05F</c> while the IOU has them.
    /// </summary>
    /// <param name="address">The address.</param>
    internal void AccessSwitch(ushort address)
    {
        bool odd = (address & 1) != 0;
        switch (address & 6)
        {
            case 0:
                _isMovementMasked = !odd;
                if (_isMovementMasked) { ClearMovement(); }
                break;
            case 2:
                _isBlankMasked = !odd;
                if (_isBlankMasked) { ClearBlank(); }
                break;
            case 4:
                _isXFalling = odd;
                break;
            default:
                _isYFalling = odd;
                break;
        }
    }

    /// <summary>
    ///  Gets a status bit.
    /// </summary>
    /// <param name="address">
    ///  <c>$C015</c>, <c>$C017</c> or <c>$C019</c> for the flag of X's, Y's or vertical blanking's interrupt;
    ///  <c>$C040</c> or <c>$C041</c> for whether the mouse or vertical blanking is masked; <c>$C042</c> or <c>$C043</c> for
    ///  whether X0's or Y0's falling edge is picked.
    /// </param>
    /// <returns>The bit.</returns>
    internal bool Status(ushort address) => address switch
    {
        0xC015 => _xInterrupt,
        0xC017 => _yInterrupt,
        0xC019 => _blankInterrupt,
        0xC040 => _isMovementMasked,
        0xC041 => _isBlankMasked,
        0xC042 => _isXFalling,
        0xC043 => _isYFalling,
        _ => false
    };

    /// <summary>
    ///  Clears both of the mouse's interrupts.
    /// </summary>
    internal void ClearMovement() => _xInterrupt = _yInterrupt = false;

    /// <summary>
    ///  Clears vertical blanking's interrupt.
    /// </summary>
    internal void ClearBlank() => _blankInterrupt = false;

    /// <summary>
    ///  Starts vertical blanking.
    /// </summary>
    internal void VerticalBlank() => _blankInterrupt |= !_isBlankMasked;

    /// <summary>
    ///  Advances the mouse by a cycle.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The mouse waits for an interrupt to be dealt with before it goes on, where a real one would lose the movement,
    ///   as while a disk is read.
    ///  </para>
    /// </remarks>
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    internal void Tick()
    {
        if ((_pendingX | _pendingY) != 0) { Advance(); }
    }

    private void Advance()
    {
        if (_wait > 0) { _wait--; }
        if (_wait > 0 || _xInterrupt || _yInterrupt) { return; }
        _wait = HalfWaveCycles;
        if (_pendingX != 0)
        {
            _x0 = !_x0;
            X1 = _x0 == _pendingX > 0;
            _xInterrupt = !_isMovementMasked && _x0 != _isXFalling;

            // A count is a whole wave.
            if (!_x0) { _pendingX -= Math.Sign(_pendingX); }
        }

        if (_pendingY != 0)
        {
            _y0 = !_y0;
            Y1 = _y0 == _pendingY < 0;
            _yInterrupt = !_isMovementMasked && _y0 != _isYFalling;
            if (!_y0) { _pendingY -= Math.Sign(_pendingY); }
        }
    }
}
