// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Cpc;

/// <summary>
///  The switches of a joystick, as the bits of the keyboard's row that read them.
/// </summary>
[Flags]
public enum CpcJoystick : byte
{
    /// <summary>
    ///  None.
    /// </summary>
    None = 0,

    /// <summary>
    ///  Up.
    /// </summary>
    Up = 0x01,

    /// <summary>
    ///  Down.
    /// </summary>
    Down = 0x02,

    /// <summary>
    ///  Left.
    /// </summary>
    Left = 0x04,

    /// <summary>
    ///  Right.
    /// </summary>
    Right = 0x08,

    /// <summary>
    ///  Fire 2, the one that a joystick with one button has.
    /// </summary>
    Fire2 = 0x10,

    /// <summary>
    ///  Fire 1.
    /// </summary>
    Fire1 = 0x20
}
