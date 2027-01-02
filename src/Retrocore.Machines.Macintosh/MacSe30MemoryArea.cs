// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Macintosh;

/// <summary>
///  What answers a physical address on the Macintosh SE/30's logic board.
/// </summary>
public enum MacSe30MemoryArea : byte
{
    /// <summary>
    ///  Nothing: the cycle ends in a bus error.
    /// </summary>
    None,

    /// <summary>
    ///  Main memory.
    /// </summary>
    Ram,

    /// <summary>
    ///  The ROM.
    /// </summary>
    Rom,

    /// <summary>
    ///  The first VIA.
    /// </summary>
    Via1,

    /// <summary>
    ///  The second VIA.
    /// </summary>
    Via2,

    /// <summary>
    ///  The serial controller.
    /// </summary>
    Scc,

    /// <summary>
    ///  The SCSI controller's data, each byte once the controller asks for it.
    /// </summary>
    ScsiHandshake,

    /// <summary>
    ///  The SCSI controller's registers.
    /// </summary>
    Scsi,

    /// <summary>
    ///  The SCSI controller's data, without a wait for it.
    /// </summary>
    ScsiData,

    /// <summary>
    ///  The sound chip.
    /// </summary>
    Sound,

    /// <summary>
    ///  The disk controller.
    /// </summary>
    Swim,

    /// <summary>
    ///  The part of the devices' space for expansion, which ends a cycle with nothing there.
    /// </summary>
    Expansion,

    /// <summary>
    ///  The screen's memory.
    /// </summary>
    VideoRam,

    /// <summary>
    ///  The video's declaration ROM, by which the Slot Manager finds it.
    /// </summary>
    VideoRom
}
