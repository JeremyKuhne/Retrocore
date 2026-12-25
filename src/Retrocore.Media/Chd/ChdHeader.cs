// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Chd;

/// <summary>
///  What a CHD says of its disk, whatever its version.
/// </summary>
/// <param name="Length">The disk's bytes.</param>
/// <param name="HunkSize">The bytes of a hunk.</param>
/// <param name="Hunks">The hunks, of which the last can go on past the disk's end.</param>
/// <param name="Metadata">Where the first entry of the metadata is, or 0 for none.</param>
internal readonly record struct ChdHeader(long Length, int HunkSize, ChdHunk[] Hunks, ulong Metadata);
