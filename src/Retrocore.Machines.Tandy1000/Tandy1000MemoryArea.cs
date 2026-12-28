// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Tandy1000;

/// <summary>
///  What an address reaches on a Tandy 1000.
/// </summary>
public enum Tandy1000MemoryArea
{
    /// <summary>
    ///  RAM that is the CPU's alone, from <c>00000h</c> up: on expansion boards in the 1000, on the main board in the SX.
    /// </summary>
    Ram,

    /// <summary>
    ///  The 128K that the CPU shares with the video, at the multiple of 128K that port <c>A0h</c> chooses.
    /// </summary>
    SharedRam,

    /// <summary>
    ///  The window at <c>B8000h</c>-<c>BFFFFh</c> on part of the shared RAM.
    /// </summary>
    VideoWindow,

    /// <summary>
    ///  The BIOS, at <c>F0000h</c>-<c>FFFFFh</c>.
    /// </summary>
    Rom,

    /// <summary>
    ///  The fixed disk adapter's BIOS, at <c>C8000h</c>-<c>C9FFFh</c>.
    /// </summary>
    AdapterRom,

    /// <summary>
    ///  The memory of a display card in a slot, in <c>A0000h</c>-<c>BFFFFh</c>.
    /// </summary>
    DisplayCard,

    /// <summary>
    ///  The BIOS of a display card, at <c>C0000h</c>-<c>C5FFFh</c>.
    /// </summary>
    DisplayCardRom,

    /// <summary>
    ///  Nothing.
    /// </summary>
    Empty
}
