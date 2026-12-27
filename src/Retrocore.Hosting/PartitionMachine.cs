// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A machine that a blank hard disk can get a partition table for (<see cref="PartitionTables"/>).
/// </summary>
internal enum PartitionMachine
{
    /// <summary>
    ///  A Macintosh, which needs a driver on the disk.
    /// </summary>
    Macintosh,

    /// <summary>
    ///  An Apple II or IIGS with the SCSI card.
    /// </summary>
    AppleII,

    /// <summary>
    ///  An Atari ST.
    /// </summary>
    AtariST,

    /// <summary>
    ///  An IBM PC AT, whose BIOS has its own table of drives.
    /// </summary>
    IbmPcAt,

    /// <summary>
    ///  An IBM PC XT or a Tandy 1000, with the WD1002S-WX2 fixed disk adapter's table of drives.
    /// </summary>
    IbmPcXt
}
