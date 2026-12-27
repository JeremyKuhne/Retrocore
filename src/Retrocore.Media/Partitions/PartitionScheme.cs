// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Partitions;

/// <summary>
///  How a hard disk's partition table is laid out.
/// </summary>
public enum PartitionScheme
{
    /// <summary>
    ///  Apple's partition map, with a block for each partition, of the Macintosh's SCSI disks and the Apple II's.
    /// </summary>
    Apple,

    /// <summary>
    ///  Apple's older map, of the Macintosh Plus, with 12 bytes for each partition. It is only read.
    /// </summary>
    AppleOld,

    /// <summary>
    ///  Atari's root sector, as its driver AHDI has it.
    /// </summary>
    Atari,

    /// <summary>
    ///  An IBM PC's master boot record, with the extended DOS partition of FDISK from DOS 3.30.
    /// </summary>
    Pc
}
