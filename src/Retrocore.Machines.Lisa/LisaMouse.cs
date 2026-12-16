// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Lisa;

/// <summary>
///  The Lisa's mouse: its button, and movement as the quadrature steps the I/O board's COP counts (see
///  <see cref="LisaCops.MouseHorizontal"/>), one step on each axis every <see cref="StepClocks"/>.
/// </summary>
/// <remarks>
///  <para>
///   Each axis's two lines step through the Gray code 0, 1, 3, 2 one way and back the other. A step forward through
///   it moves the Office System's pointer left, or up; how far a step moves the pointer is the software's choice,
///   about one and a half pixels across and one down in the Office System.
///  </para>
/// </remarks>
public sealed class LisaMouse
{
    /// <summary>
    ///  The 68000 clocks between steps on an axis: 1 ms, a rate the I/O board's COP counts every step at.
    /// </summary>
    public const ulong StepClocks = LisaMachine.ClocksPerSecond / 1000;

    private static readonly byte[] s_gray = [0, 1, 3, 2];

    private readonly LisaCops _cops;
    private long _right;
    private long _down;
    private int _horizontal;
    private int _vertical;
    private ulong _next = ulong.MaxValue;

    /// <summary>
    ///  Creates the mouse, with nothing pressed.
    /// </summary>
    /// <param name="cops">The COPs that read it.</param>
    internal LisaMouse(LisaCops cops) => _cops = cops;

    /// <summary>
    ///  Gets or sets whether the button is pressed.
    /// </summary>
    public bool ButtonPressed
    {
        get => _cops.MouseButtonPressed;
        set => _cops.MouseButtonPressed = value;
    }

    /// <summary>
    ///  Gets the steps to the right still to move; negative to the left.
    /// </summary>
    public long PendingRight => _right;

    /// <summary>
    ///  Gets the steps down still to move; negative up.
    /// </summary>
    public long PendingDown => _down;

    /// <summary>
    ///  Gets the 68000 clock of the next step, or <see cref="ulong.MaxValue"/> with none to move.
    /// </summary>
    public ulong NextEvent => _next;

    /// <summary>
    ///  Moves the mouse, adding to the steps still to move.
    /// </summary>
    /// <param name="right">The steps to the right; negative to the left.</param>
    /// <param name="down">The steps down; negative up.</param>
    public void Move(int right, int down)
    {
        _right += right;
        _down += down;
        if (_next == ulong.MaxValue && (_right != 0 || _down != 0)) { _next = 0; }
    }

    /// <summary>
    ///  Forgets the steps still to move.
    /// </summary>
    public void Stop()
    {
        _right = 0;
        _down = 0;
        _next = ulong.MaxValue;
    }

    /// <summary>
    ///  Steps each axis that has steps to move, if one is due by a clock.
    /// </summary>
    /// <param name="clock">The 68000 clock.</param>
    internal void Advance(ulong clock)
    {
        if (clock < _next) { return; }
        if (_right == 0 && _down == 0)
        {
            _next = ulong.MaxValue;
            return;
        }

        if (_right != 0)
        {
            // Right is backward through the code.
            int sign = Math.Sign(_right);
            _right -= sign;
            _horizontal = (_horizontal - sign) & 3;
            _cops.MouseHorizontal = s_gray[_horizontal];
        }

        if (_down != 0)
        {
            int sign = Math.Sign(_down);
            _down -= sign;
            _vertical = (_vertical - sign) & 3;
            _cops.MouseVertical = s_gray[_vertical];
        }

        _next = clock + StepClocks;
    }
}
