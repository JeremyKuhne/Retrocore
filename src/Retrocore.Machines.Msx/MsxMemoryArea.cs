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
    ///  <c>$8000</c>-<c>$FFFF</c>. The NMS 8250's, with MSX BASIC 2.1, is there once.
    /// </summary>
    Rom,

    /// <summary>
    ///  The 16K extension ROM of an MSX2's BIOS and BASIC, in the NMS 8250's slot 3-0.
    /// </summary>
    SubRom,

    /// <summary>
    ///  The computer's RAM, 64K in the SVI-728's slot 1, or what the mapper shows of the NMS 8250's 128K in slot 3-2.
    /// </summary>
    Ram,

    /// <summary>
    ///  The cartridge, in the SVI-728's slot 2 or the NMS 8250's slot 1.
    /// </summary>
    Cartridge,

    /// <summary>
    ///  The second cartridge, in the NMS 8250's slot 2.
    /// </summary>
    Cartridge2,

    /// <summary>
    ///  The disk interface's ROM and registers, on the expansion bus, the SVI-728's slot 3, or in the NMS 8250's slot
    ///  3-3.
    /// </summary>
    DiskInterface,

    /// <summary>
    ///  The register at <c>$FFFF</c> of the NMS 8250's slot 3 that selects among its four.
    /// </summary>
    SlotRegister,

    /// <summary>
    ///  Nothing: an address the cartridge doesn't answer, or an empty slot.
    /// </summary>
    Empty
}
