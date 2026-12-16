// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Coleco;

/// <summary>
///  A ColecoVision hand controller's joystick directions, fire buttons and keypad keys.
/// </summary>
public enum ColecoButton
{
    /// <summary>
    ///  The joystick pushed up.
    /// </summary>
    Up,

    /// <summary>
    ///  The joystick pushed right.
    /// </summary>
    Right,

    /// <summary>
    ///  The joystick pushed down.
    /// </summary>
    Down,

    /// <summary>
    ///  The joystick pushed left.
    /// </summary>
    Left,

    /// <summary>
    ///  The left fire button, read with the joystick.
    /// </summary>
    LeftFire,

    /// <summary>
    ///  The right fire button, read with the keypad.
    /// </summary>
    RightFire,

    /// <summary>
    ///  The keypad's 0.
    /// </summary>
    Key0,

    /// <summary>
    ///  The keypad's 1.
    /// </summary>
    Key1,

    /// <summary>
    ///  The keypad's 2.
    /// </summary>
    Key2,

    /// <summary>
    ///  The keypad's 3.
    /// </summary>
    Key3,

    /// <summary>
    ///  The keypad's 4.
    /// </summary>
    Key4,

    /// <summary>
    ///  The keypad's 5.
    /// </summary>
    Key5,

    /// <summary>
    ///  The keypad's 6.
    /// </summary>
    Key6,

    /// <summary>
    ///  The keypad's 7.
    /// </summary>
    Key7,

    /// <summary>
    ///  The keypad's 8.
    /// </summary>
    Key8,

    /// <summary>
    ///  The keypad's 9.
    /// </summary>
    Key9,

    /// <summary>
    ///  The keypad's <c>*</c>.
    /// </summary>
    Star,

    /// <summary>
    ///  The keypad's <c>#</c>.
    /// </summary>
    Pound,

    /// <summary>
    ///  The Super Action Controller's third (blue) action button, read on the keypad's lines as code <c>$4</c>.
    /// </summary>
    Blue,

    /// <summary>
    ///  The Super Action Controller's fourth (purple) action button, read on the keypad's lines as code <c>$8</c>.
    /// </summary>
    Purple
}
