// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  The Apple Desktop Bus mouse: the movement and button of register 0.
/// </summary>
/// <remarks>
///  From the <em>Guide to the Macintosh Family Hardware</em>, second edition (1990), Table 8-4: handler 1 counts 100 to
///  the inch, and handler 2 200. Its register 0 is sent only when something has changed.
/// </remarks>
public sealed class AdbMouse : AdbDevice
{
    private int _x;
    private int _y;
    private int _sentX;
    private int _sentY;
    private bool _button;
    private bool _sentButton;
    private bool _reportedButton;

    /// <summary>
    ///  Creates the mouse.
    /// </summary>
    public AdbMouse()
        : base(address: 3)
    {
    }

    /// <summary>
    ///  Gets or sets whether the button is down.
    /// </summary>
    public bool Button
    {
        get => _button;
        set
        {
            if (_button == value) { return; }
            Changing?.Invoke();
            _button = value;
        }
    }

    /// <summary>
    ///  Gets the movement not yet sent, right and down.
    /// </summary>
    public (int X, int Y) Pending
    {
        get
        {
            // The machine may have run the mouse ahead.
            Changing?.Invoke();
            return (_x, _y);
        }
    }

    /// <inheritdoc/>
    protected override bool HasData => _x != 0 || _y != 0 || _button != _reportedButton;

    /// <inheritdoc/>
    protected override bool Activated => _button;

    /// <summary>
    ///  Moves the mouse.
    /// </summary>
    /// <param name="x">The counts to the right, or to the left if negative.</param>
    /// <param name="y">The counts down, or up if negative.</param>
    public void Move(int x, int y)
    {
        Changing?.Invoke();
        _x += x;
        _y += y;
    }

    /// <summary>
    ///  Forgets the counts not yet sent.
    /// </summary>
    public void Stop()
    {
        Changing?.Invoke();
        _x = 0;
        _y = 0;
    }

    /// <inheritdoc/>
    internal override void CopyFrom(AdbDevice other)
    {
        base.CopyFrom(other);
        if (other is not AdbMouse mouse) { return; }
        _x = mouse._x;
        _y = mouse._y;
        _sentX = mouse._sentX;
        _sentY = mouse._sentY;
        _button = mouse._button;
        _sentButton = mouse._sentButton;
        _reportedButton = mouse._reportedButton;
    }

    /// <inheritdoc/>
    protected override int Talk(int register, Span<byte> data)
    {
        if (register != 0 || !HasData) { return 0; }

        _sentX = Math.Clamp(_x, -64, 63);
        _sentY = Math.Clamp(_y, -64, 63);
        _sentButton = _button;
        data[0] = (byte)((_button ? 0 : 0x80) | (_sentY & 0x7F));
        data[1] = (byte)(0x80 | (_sentX & 0x7F));
        return 2;
    }

    /// <inheritdoc/>
    protected override void Sent(int register)
    {
        _x -= _sentX;
        _y -= _sentY;
        _reportedButton = _sentButton;
    }

    /// <inheritdoc/>
    protected override void Flush()
    {
        _x = 0;
        _y = 0;
        _reportedButton = _button;
    }

    /// <inheritdoc/>
    protected override bool Supports(byte handler) => handler is 1 or 2;
}
