// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Spectrum;

/// <summary>
///  The switches of a joystick, as the bits a Kempston interface reads them in.
/// </summary>
[Flags]
public enum SpectrumJoystick : byte
{
    /// <summary>
    ///  None.
    /// </summary>
    None = 0,

    /// <summary>
    ///  Right.
    /// </summary>
    Right = 0x01,

    /// <summary>
    ///  Left.
    /// </summary>
    Left = 0x02,

    /// <summary>
    ///  Down.
    /// </summary>
    Down = 0x04,

    /// <summary>
    ///  Up.
    /// </summary>
    Up = 0x08,

    /// <summary>
    ///  Fire.
    /// </summary>
    Fire = 0x10
}
