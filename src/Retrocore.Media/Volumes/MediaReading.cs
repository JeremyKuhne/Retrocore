// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Partitions;

namespace Retrocore.Media.Volumes;

/// <summary>
///  One way an image reads: its format and the volumes it holds that way.
/// </summary>
/// <param name="Format">The image's format, such as <c>WOZ</c> or <c>DOS order</c>.</param>
/// <param name="Volumes">
///  The volumes, none when the image's file system is not one Retrocore reads. A two-sided Acorn disk has one for each side,
///  and a disk made to hold two file systems has both.
/// </param>
/// <param name="Notes">What of the image did not read, such as a sector with a bad checksum.</param>
public sealed record MediaReading(string Format, IReadOnlyList<IMediaVolume> Volumes, IReadOnlyList<string> Notes)
{
    /// <summary>
    ///  Gets the disk's partitions, or null when it is no hard disk with a partition table.
    /// </summary>
    public PartitionedDisk? Partitions { get; init; }
}
