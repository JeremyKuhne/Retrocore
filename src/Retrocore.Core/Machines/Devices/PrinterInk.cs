// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices;

/// <summary>
///  The inks of a printer's ribbon, which make other colors where they are on top of each other: yellow and magenta
///  orange, yellow and cyan green, and magenta and cyan purple.
/// </summary>
[Flags]
public enum PrinterInk : byte
{
    /// <summary>
    ///  Bare paper.
    /// </summary>
    None = 0,

    /// <summary>
    ///  Yellow.
    /// </summary>
    Yellow = 0x01,

    /// <summary>
    ///  Magenta.
    /// </summary>
    Magenta = 0x02,

    /// <summary>
    ///  Cyan.
    /// </summary>
    Cyan = 0x04,

    /// <summary>
    ///  Black, which hides the others.
    /// </summary>
    Black = 0x08
}
