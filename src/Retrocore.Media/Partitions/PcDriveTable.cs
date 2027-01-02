// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Partitions;

/// <summary>
///  The table of fixed disk drives whose cylinders and heads a new IBM PC partition table follows, as the machine's BIOS
///  finds them by the disk's size.
/// </summary>
public enum PcDriveTable
{
    /// <summary>
    ///  The IBM PC AT's BIOS, types 1 to 14.
    /// </summary>
    At,

    /// <summary>
    ///  The Western Digital WD1002S-WX2's, the Tandy 1000's fixed disk adapter.
    /// </summary>
    Tandy1000,

    /// <summary>
    ///  That of IBM's Fixed Disk Adapter of 1982, the PC XT's.
    /// </summary>
    Xt,

    /// <summary>
    ///  None: a BIOS that takes a disk of any size, such as Retrocore's own, by the disk's own cylinders, heads and
    ///  sectors.
    /// </summary>
    Any
}
