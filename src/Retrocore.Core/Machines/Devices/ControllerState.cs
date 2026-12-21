// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices;

/// <summary>
///  What a connected controller is doing: its sticks and its buttons. Machines map it onto their own inputs, such as
///  the Apple II's game port.
/// </summary>
/// <param name="Name">The controller's name, such as "Xbox Series X Controller".</param>
/// <param name="LeftX">The left stick's X, from -32768 (left) to 32767 (right).</param>
/// <param name="LeftY">The left stick's Y, from -32768 (up) to 32767 (down).</param>
/// <param name="Buttons">The buttons held down.</param>
/// <param name="RightX">The right stick's X, from -32768 (left) to 32767 (right).</param>
/// <param name="RightY">The right stick's Y, from -32768 (up) to 32767 (down).</param>
public readonly record struct ControllerState(
    string Name,
    short LeftX,
    short LeftY,
    ControllerButtons Buttons,
    short RightX = 0,
    short RightY = 0)
{
    /// <summary>
    ///  Gets the left stick or d-pad's X as a joystick's potentiometer has it.
    /// </summary>
    /// <returns>0 at the left to 255 at the right, 128 centered; the d-pad pushes it all the way.</returns>
    public byte StickX() => Axis(LeftX, ControllerButtons.Left, ControllerButtons.Right);

    /// <summary>
    ///  Gets the left stick or d-pad's Y as a joystick's potentiometer has it.
    /// </summary>
    /// <returns>0 at the top to 255 at the bottom, 128 centered; the d-pad pushes it all the way.</returns>
    public byte StickY() => Axis(LeftY, ControllerButtons.Up, ControllerButtons.Down);

    private byte Axis(short stick, ControllerButtons low, ControllerButtons high)
    {
        if (Buttons.HasFlag(low) && !Buttons.HasFlag(high)) { return 0; }
        if (Buttons.HasFlag(high) && !Buttons.HasFlag(low)) { return 255; }
        return (byte)((stick + 32768) >> 8);
    }
}
