// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Volumes;

namespace Retrocore.Media.Partitions;

/// <summary>
///  A partition of a hard disk.
/// </summary>
/// <param name="Number">
///  Its number, from 1. Those of an Apple disk are its entries' places in the map, where free space has entries too, so
///  they can have gaps. An edit can change the numbers.
/// </param>
/// <param name="Name">Its name in the table, or an empty string: an Atari's have none.</param>
/// <param name="Type">Its type in the table, such as <c>Apple_HFS</c> or <c>GEM</c>.</param>
/// <param name="Role">What it is for.</param>
/// <param name="Blocks">Its blocks.</param>
/// <param name="Starts">Whether the machine starts from it.</param>
/// <param name="Drive">The drive letter that an Atari ST gives it, or null.</param>
/// <param name="Volume">Its files, or null when it has none that Retrocore reads.</param>
public sealed record Partition(
    int Number,
    string Name,
    string Type,
    PartitionRole Role,
    BlockRun Blocks,
    bool Starts,
    string? Drive,
    IMediaVolume? Volume);
