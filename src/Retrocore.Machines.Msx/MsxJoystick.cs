// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Msx;

/// <summary>
///  The switches of an MSX joystick, as the bits of the sound chip's port A that read them.
/// </summary>
[Flags]
public enum MsxJoystick : byte
{
    /// <summary>
    ///  None.
    /// </summary>
    None = 0,

    /// <summary>
    ///  Up, pin 1.
    /// </summary>
    Up = 0x01,

    /// <summary>
    ///  Down, pin 2.
    /// </summary>
    Down = 0x02,

    /// <summary>
    ///  Left, pin 3.
    /// </summary>
    Left = 0x04,

    /// <summary>
    ///  Right, pin 4.
    /// </summary>
    Right = 0x08,

    /// <summary>
    ///  Trigger A, pin 6; the only one on a joystick of the standard's type A.
    /// </summary>
    TriggerA = 0x10,

    /// <summary>
    ///  Trigger B, pin 7.
    /// </summary>
    TriggerB = 0x20
}
