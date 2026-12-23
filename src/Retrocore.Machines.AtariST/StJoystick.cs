// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.AtariST;

/// <summary>
///  A joystick's switches that are closed. The directions are in the order of the port's pins and of the keyboard's
///  reports.
/// </summary>
[Flags]
public enum StJoystick
{
    /// <summary>
    ///  None: the stick is centered.
    /// </summary>
    None = 0,

    /// <summary>
    ///  Up.
    /// </summary>
    Up = 1,

    /// <summary>
    ///  Down.
    /// </summary>
    Down = 2,

    /// <summary>
    ///  Left.
    /// </summary>
    Left = 4,

    /// <summary>
    ///  Right.
    /// </summary>
    Right = 8,

    /// <summary>
    ///  The fire button.
    /// </summary>
    Fire = 16
}
