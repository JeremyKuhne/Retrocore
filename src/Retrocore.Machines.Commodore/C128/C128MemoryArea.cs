// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Commodore.C128;

/// <summary>
///  What answers the 8502 at an address on the 128, as the MMU and the PLA map it now
///  (<see cref="C128Bus.Area(ushort)"/>).
/// </summary>
internal enum C128MemoryArea
{
    /// <summary>
    ///  Nothing answers: a function ROM socket that is empty or has no byte there, or C64 mode's open addresses.
    /// </summary>
    None,

    /// <summary>
    ///  The 8502's port, at <c>$00</c> and <c>$01</c>.
    /// </summary>
    ProcessorPort,

    /// <summary>
    ///  RAM bank 0, which common RAM, and C64 mode's RAM and the VIC-IIe's usually, are.
    /// </summary>
    Ram0,

    /// <summary>
    ///  RAM bank 1.
    /// </summary>
    Ram1,

    /// <summary>
    ///  BASIC 7.0's ROMs at <c>$4000-$BFFF</c>, the monitor's <c>$B000-$BFFF</c> with them.
    /// </summary>
    Basic,

    /// <summary>
    ///  The kernal's ROM at <c>$C000-$FFFF</c>: the screen editor, the Z80's BIOS at <c>$D000</c> under the I/O, and
    ///  the kernal.
    /// </summary>
    Kernal,

    /// <summary>
    ///  The character ROM, at <c>$D000-$DFFF</c>: the 128's set in C128 mode, the 64's in C64 mode.
    /// </summary>
    CharacterRom,

    /// <summary>
    ///  The internal function ROM socket's ROM.
    /// </summary>
    InternalFunctionRom,

    /// <summary>
    ///  The expansion port's function ROM.
    /// </summary>
    ExternalFunctionRom,

    /// <summary>
    ///  C64 mode's BASIC 2, at <c>$A000-$BFFF</c>.
    /// </summary>
    C64Basic,

    /// <summary>
    ///  C64 mode's kernal, at <c>$E000-$FFFF</c>.
    /// </summary>
    C64Kernal,

    /// <summary>
    ///  A 64 cartridge's ROM, at ROML or ROMH in C64 mode.
    /// </summary>
    Cartridge,

    /// <summary>
    ///  The VIC-IIe, at <c>$D000-$D3FF</c>.
    /// </summary>
    Vic,

    /// <summary>
    ///  The SID, at <c>$D400-$D4FF</c>.
    /// </summary>
    Sid,

    /// <summary>
    ///  The MMU's registers, at <c>$D500</c> and <c>$FF00-$FF04</c> in C128 mode.
    /// </summary>
    Mmu,

    /// <summary>
    ///  The VDC's two registers, at <c>$D600</c>.
    /// </summary>
    Vdc,

    /// <summary>
    ///  The colour RAM, at <c>$D800-$DBFF</c>.
    /// </summary>
    ColourRam,

    /// <summary>
    ///  The CIAs, at <c>$DC00-$DDFF</c>.
    /// </summary>
    Cia,

    /// <summary>
    ///  The expansion port's I/O 1 and I/O 2, at <c>$DE00-$DFFF</c>.
    /// </summary>
    ExpansionIo,

    /// <summary>
    ///  The VDC's own 16K of RAM, which the 8502 reaches only through the VDC's registers, at no address of its own.
    /// </summary>
    VdcRam,

    /// <summary>
    ///  A RAM expansion unit's RAM, which only its controller reaches, at no address of the processors'.
    /// </summary>
    ExpansionRam
}
