// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices;

/// <summary>
///  What a ROM cartridge slot can do while the machine runs.
/// </summary>
[Flags]
public enum CartridgeSlotCapabilities : byte
{
    /// <summary>
    ///  No runtime action is supported.
    /// </summary>
    None = 0,

    /// <summary>
    ///  A cartridge can be inserted or replaced while the machine runs.
    /// </summary>
    Insert = 1,

    /// <summary>
    ///  A cartridge can be ejected while the machine runs.
    /// </summary>
    Eject = 2,

    /// <summary>
    ///  The cartridge can be chosen only at launch; it cannot be inserted or ejected while the machine runs.
    /// </summary>
    LaunchOnly = 4,

    /// <summary>
    ///  A change to the slot requires a machine reset. A slot can also report this only when selected, as a CoCo
    ///  Multi-Pak slot does.
    /// </summary>
    ResetRequired = 8,

    /// <summary>
    ///  A change to the slot resets the machine itself, as the contacts of the PCjr's do.
    /// </summary>
    ResetsMachine = 16
}
