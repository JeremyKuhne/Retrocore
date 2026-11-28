// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Commodore.C64;

/// <summary>
///  What the 64's PLA selects for an access.
/// </summary>
public enum C64Bank : byte
{
    /// <summary>
    ///  The 64K of RAM.
    /// </summary>
    Ram,

    /// <summary>
    ///  BASIC, at <c>$A000</c>.
    /// </summary>
    Basic,

    /// <summary>
    ///  The kernal, at <c>$E000</c>.
    /// </summary>
    Kernal,

    /// <summary>
    ///  The character ROM, at <c>$D000</c>, or in the VIC-II's banks at <c>$0000</c> and <c>$8000</c>.
    /// </summary>
    CharacterRom,

    /// <summary>
    ///  The I/O at <c>$D000</c>: the VIC-II, the SID, the colour RAM, the CIAs and the expansion port's I/O.
    /// </summary>
    Io,

    /// <summary>
    ///  A cartridge's ROML, at <c>$8000</c>.
    /// </summary>
    RomL,

    /// <summary>
    ///  A cartridge's ROMH, at <c>$A000</c>, or at <c>$E000</c> in Ultimax.
    /// </summary>
    RomH,

    /// <summary>
    ///  Nothing, as most of the map is in Ultimax.
    /// </summary>
    None
}
