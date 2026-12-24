// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore;
using Retrocore.Machines.Devices;

namespace Retrocore.Hosting;

/// <summary>
///  A joystick as the keys or a game controller hold it, for machines that read a position and those that read
///  switches.
/// </summary>
/// <param name="X">The horizontal position, 0 (left) to 255 (right), 128 centered.</param>
/// <param name="Y">The vertical position, 0 (up) to 255 (down), 128 centered.</param>
/// <param name="Fire">Whether the button is down.</param>
/// <param name="Second">Whether a second button is down, for a joystick that has one.</param>
internal readonly record struct JoystickPosition(byte X, byte Y, bool Fire, bool Second)
{
    /// <summary>
    ///  Gets a joystick let go of.
    /// </summary>
    internal static JoystickPosition Centered { get; } = new(128, 128, Fire: false, Second: false);

    /// <summary>
    ///  Gets the switches of a joystick that has them, each closed past half way.
    /// </summary>
    internal CommodoreJoystick Switches =>
        (Y < 64 ? CommodoreJoystick.Up : 0)
            | (Y > 192 ? CommodoreJoystick.Down : 0)
            | (X < 64 ? CommodoreJoystick.Left : 0)
            | (X > 192 ? CommodoreJoystick.Right : 0)
            | (Fire || Second ? CommodoreJoystick.Fire : 0);

    /// <summary>
    ///  Gets the joystick a game controller holds: its left stick or d-pad, A or X (Cross or Square) the button, and B
    ///  or Y (Circle or Triangle) the second.
    /// </summary>
    /// <param name="controller">The controller.</param>
    /// <returns>The joystick.</returns>
    internal static JoystickPosition Of(ControllerState controller) => new(
        controller.StickX(),
        controller.StickY(),
        (controller.Buttons & (ControllerButtons.South | ControllerButtons.West)) != 0,
        (controller.Buttons & (ControllerButtons.East | ControllerButtons.North)) != 0);

    /// <summary>
    ///  Gets the two held together: an axis the other has pushed is where it pushed it.
    /// </summary>
    /// <param name="other">The other, whose position comes first.</param>
    /// <returns>The joystick.</returns>
    internal JoystickPosition With(JoystickPosition other) => new(
        other.X == 128 ? X : other.X,
        other.Y == 128 ? Y : other.Y,
        Fire || other.Fire,
        Second || other.Second);
}