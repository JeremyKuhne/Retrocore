// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Msx;

/// <summary>
///  What an address reaches on an MSX, through the slot selected for its page.
/// </summary>
public enum MsxMemoryArea
{
    /// <summary>
    ///  The BIOS and MSX BASIC, 32K at <c>$0000</c>-<c>$7FFF</c> in the SVI-728's slot 0, and again at
    ///  <c>$8000</c>-<c>$FFFF</c>. The others' is there once.
    /// </summary>
    Rom,

    /// <summary>
    ///  The 16K extension ROM of an MSX2's BIOS and BASIC, in the NMS 8250's slot 3-0 or
    ///  the Panasonics' 3-1.
    /// </summary>
    SubRom,

    /// <summary>
    ///  The computer's RAM, 64K in the SVI-728's slot 1, 32K from <c>$8000</c> in the CX5M's slot 0, or what the mapper shows of the NMS 8250's 128K in
    ///  slot 3-2 or, in slot 3-0, the FS-A1WX's 64K or the FS-A1ST's 256K.
    /// </summary>
    Ram,

    /// <summary>
    ///  The cartridge, in the SVI-728's slot 2 or the other models' slot 1.
    /// </summary>
    Cartridge,

    /// <summary>
    ///  The second cartridge, in slot 2 of every model but the SVI-728.
    /// </summary>
    Cartridge2,

    /// <summary>
    ///  The disk interface's ROM and registers, on the expansion bus, the SVI-728's slot 3, or in the CX5M's slot 2, the NMS 8250's
    ///  3-3 or the Panasonics' 3-2.
    /// </summary>
    DiskInterface,

    /// <summary>
    ///  The register at <c>$FFFF</c> of an expanded slot, the NMS 8250's slot 3 or the Panasonics' 0 and 3, that
    ///  selects among its four.
    /// </summary>
    SlotRegister,

    /// <summary>
    ///  The Panasonics' Kanji driver, 32K at <c>$4000</c>-<c>$BFFF</c> in their slot 3-1.
    /// </summary>
    KanjiDriver,

    /// <summary>
    ///  The Panasonics' MSX-MUSIC ROM, 16K at <c>$4000</c>-<c>$7FFF</c> in their slot 0-2.
    /// </summary>
    Music,

    /// <summary>
    ///  The Panasonics' own programs, in banks at <c>$0000</c>-<c>$BFFF</c> in their slot 3-3
    ///  (<see cref="MsxFirmware"/>).
    /// </summary>
    Firmware,

    /// <summary>
    ///  The ROM of the CX5M's FM unit, in its slot 3 (<see cref="MsxFmUnit"/>).
    /// </summary>
    FmRom,

    /// <summary>
    ///  The registers of the CX5M's FM unit, <c>$3FF0</c> to <c>$3FF7</c> of each 16K.
    /// </summary>
    FmRegisters,

    /// <summary>
    ///  Nothing: an address the cartridge doesn't answer, or an empty slot.
    /// </summary>
    Empty
}
