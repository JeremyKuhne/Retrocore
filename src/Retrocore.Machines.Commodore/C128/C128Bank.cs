// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Commodore.C128;

/// <summary>
///  What answers an access in the 128's map in C128 mode, as the MMU's configuration and the 8721 PLA select it.
/// </summary>
public enum C128Bank : byte
{
    /// <summary>
    ///  RAM, in the bank the MMU translates the access to.
    /// </summary>
    Ram,

    /// <summary>
    ///  BASIC's low ROM (318018) at <c>$4000-$7FFF</c>.
    /// </summary>
    BasicLow,

    /// <summary>
    ///  BASIC's high ROM (318019) at <c>$8000-$BFFF</c>, with the monitor at <c>$B000</c>.
    /// </summary>
    BasicHigh,

    /// <summary>
    ///  The kernal ROM (318020) at <c>$C000-$FFFF</c>: the screen editor at <c>$C000</c> and the kernal at
    ///  <c>$E000</c>. Its <c>$D000-$DFFF</c>, the Z80's BIOS, is only the Z80's; there the 8502 sees the character ROM.
    /// </summary>
    Kernal,

    /// <summary>
    ///  The character ROM (390059) at <c>$D000-$DFFF</c>, when the kernal ROM is selected and the I/O is not.
    /// </summary>
    CharacterRom,

    /// <summary>
    ///  The internal function ROM socket's ROM, at <c>$8000-$BFFF</c> or <c>$C000-$FFFF</c>.
    /// </summary>
    InternalFunctionRom,

    /// <summary>
    ///  A cartridge's function ROM in the expansion port, at <c>$8000-$BFFF</c> or <c>$C000-$FFFF</c>.
    /// </summary>
    ExternalFunctionRom,

    /// <summary>
    ///  The I/O at <c>$D000-$DFFF</c>: the VIC-IIe, the SID, the MMU's registers at <c>$D500</c>, the VDC, the colour
    ///  RAM, the CIAs and the expansion port's I/O 1 and I/O 2.
    /// </summary>
    Io,

    /// <summary>
    ///  The MMU's configuration register and load configuration registers at <c>$FF00-$FF04</c>, there in every
    ///  configuration.
    /// </summary>
    Mmu
}
