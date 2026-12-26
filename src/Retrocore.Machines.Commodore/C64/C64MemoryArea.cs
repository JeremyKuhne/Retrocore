// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Commodore.C64;

/// <summary>
///  What backs an address on the 64, as the PLA maps it now.
/// </summary>
internal enum C64MemoryArea
{
    /// <summary>
    ///  Nothing answers.
    /// </summary>
    None,

    /// <summary>
    ///  RAM.
    /// </summary>
    Ram,

    /// <summary>
    ///  The 6510's port, at <c>$00</c> and <c>$01</c>.
    /// </summary>
    ProcessorPort,

    /// <summary>
    ///  BASIC.
    /// </summary>
    Basic,

    /// <summary>
    ///  The kernal.
    /// </summary>
    Kernal,

    /// <summary>
    ///  The character ROM.
    /// </summary>
    CharacterRom,

    /// <summary>
    ///  The VIC-II's registers.
    /// </summary>
    Vic,

    /// <summary>
    ///  The SID's registers.
    /// </summary>
    Sid,

    /// <summary>
    ///  The colour RAM's nybbles.
    /// </summary>
    ColourRam,

    /// <summary>
    ///  CIA 1 or CIA 2.
    /// </summary>
    Cia,

    /// <summary>
    ///  The expansion port's I/O 1 and I/O 2, at <c>$DE00</c> and <c>$DF00</c>.
    /// </summary>
    ExpansionIo,

    /// <summary>
    ///  A cartridge's ROML or ROMH.
    /// </summary>
    Cartridge,

    /// <summary>
    ///  A RAM expansion unit's RAM, which only its controller reaches, at no address of the 6510's.
    /// </summary>
    ExpansionRam
}
