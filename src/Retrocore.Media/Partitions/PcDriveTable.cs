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
    ///  The Western Digital WD1002S-WX2 adapter's, of the IBM PC XT and the Tandy 1000.
    /// </summary>
    Xt
}
