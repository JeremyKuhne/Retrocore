// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Ti99;

/// <summary>
///  A TI-99/4A joystick's closed switches, each on the keyboard row the console technical data gives it [3 A.5]:
///  fire on INT3, left INT4, right INT5, down INT6 and up INT7.
/// </summary>
[Flags]
public enum Ti99Joystick : byte
{
    /// <summary>
    ///  Centered, fire released.
    /// </summary>
    None = 0,

    /// <summary>
    ///  The fire button.
    /// </summary>
    Fire = 1 << 0,

    /// <summary>
    ///  Left.
    /// </summary>
    Left = 1 << 1,

    /// <summary>
    ///  Right.
    /// </summary>
    Right = 1 << 2,

    /// <summary>
    ///  Down.
    /// </summary>
    Down = 1 << 3,

    /// <summary>
    ///  Up.
    /// </summary>
    Up = 1 << 4
}
