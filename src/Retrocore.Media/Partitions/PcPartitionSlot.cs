// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Partitions;

/// <summary>
///  An entry of an IBM PC's master boot record's table, or an extended boot record's, that has a system indicator.
/// </summary>
/// <param name="Flags">The boot indicator: <c>80H</c> for the partition to start from, or 0.</param>
/// <param name="Type">The system indicator.</param>
/// <param name="Start">
///  The relative sector: from the disk's start, or from the boot record's or the extended partition's.
/// </param>
/// <param name="Length">The number of sectors.</param>
/// <param name="SectorsPerTrack">The larger of the sectors' numbers where it starts and ends, from 1, or 0.</param>
/// <param name="Heads">One more than the larger of the heads where it starts and ends.</param>
internal readonly record struct PcPartitionSlot(byte Flags, byte Type, long Start, long Length, int SectorsPerTrack, int Heads);
