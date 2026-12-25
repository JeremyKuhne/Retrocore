// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Partitions;

/// <summary>
///  A partition as its table describes it, which an edit changes before the table is written again.
/// </summary>
internal sealed class PartitionEntry
{
    /// <summary>
    ///  Gets the entry's number in the table as it was read, or 0 for a new one.
    /// </summary>
    internal int Number { get; init; }

    /// <summary>
    ///  Gets or sets the partition's name.
    /// </summary>
    internal string Name { get; set; } = "";

    /// <summary>
    ///  Gets or sets the partition's type.
    /// </summary>
    internal string Type { get; set; } = "";

    /// <summary>
    ///  Gets or sets the first block.
    /// </summary>
    internal long Start { get; set; }

    /// <summary>
    ///  Gets or sets the number of blocks.
    /// </summary>
    internal long Length { get; set; }

    /// <summary>
    ///  Gets the block after the last.
    /// </summary>
    internal long End => Start + Length;

    /// <summary>
    ///  Gets or sets the root sector of an Atari's partition that is in an extended one, or null.
    /// </summary>
    internal long? Root { get; set; }

    /// <summary>
    ///  Gets the first block that is the partition's, its root sector included.
    /// </summary>
    internal long First => Root ?? Start;

    /// <summary>
    ///  Gets or sets an Atari's flags.
    /// </summary>
    internal byte Flags { get; set; }

    /// <summary>
    ///  Gets the block of the table that has the entry, whose other fields stay, or zeros.
    /// </summary>
    internal byte[] Sector { get; init; } = new byte[PartitionTable.BlockSize];

    /// <summary>
    ///  Gets or sets whether none of its blocks are on the disk, or some are another partition's.
    /// </summary>
    internal bool IsMisplaced { get; set; }
}
