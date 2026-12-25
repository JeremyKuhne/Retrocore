// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Partitions;

/// <summary>
///  What a partition is for.
/// </summary>
public enum PartitionRole
{
    /// <summary>
    ///  Files, or what another system keeps on the disk.
    /// </summary>
    Volume,

    /// <summary>
    ///  The partition table itself.
    /// </summary>
    Table,

    /// <summary>
    ///  The disk's driver.
    /// </summary>
    Driver
}
