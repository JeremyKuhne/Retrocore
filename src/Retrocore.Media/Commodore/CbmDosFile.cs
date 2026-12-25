// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Commodore;

/// <summary>
///  A file in a Commodore disk's directory.
/// </summary>
/// <param name="Name">The name, without its padding.</param>
/// <param name="Type">The type, from the entry's low three bits.</param>
/// <param name="IsClosed">Whether the file was closed, the entry's bit 7; an open file was never finished.</param>
/// <param name="Track">The first block's track.</param>
/// <param name="Sector">The first block's sector.</param>
/// <param name="Blocks">The length in blocks, as the directory lists it.</param>
public sealed record CbmDosFile(string Name, CbmDosFileType Type, bool IsClosed, int Track, int Sector, int Blocks)
{
    /// <summary>
    ///  Gets whether the file is locked, the entry's bit 6, which a listing shows as <c>&lt;</c> after the type.
    /// </summary>
    public bool IsLocked { get; init; }

    /// <summary>
    ///  Gets where its entry is: its directory sector, times eight, and its place there.
    /// </summary>
    internal int Place { get; init; }

    /// <summary>
    ///  Gets whether it is a 1581's partition: a run of <see cref="Blocks"/> sectors from its first.
    /// </summary>
    internal bool IsPartition { get; init; }

    /// <summary>
    ///  Gets the first of a relative file's side sectors, or on track 0 none.
    /// </summary>
    internal (int Track, int Sector) Side { get; init; }

    /// <summary>
    ///  Gets the length of a relative file's records.
    /// </summary>
    internal int RecordLength { get; init; }

    /// <summary>
    ///  Gets whether it is only a line of the directory, as many disks have between their files: a deleted entry that is
    ///  listed and counts no blocks, wherever it leads.
    /// </summary>
    internal bool IsLine => Type == CbmDosFileType.Deleted && (Track == 0 || Blocks == 0);

    /// <summary>
    ///  Gets whether a file that is not relative has what only a relative one's entry should: sectors, or a kind of its
    ///  own, that another system than the DOS gave it.
    /// </summary>
    internal bool HasMore => Type != CbmDosFileType.Relative && !IsPartition && (Side.Track != 0 || RecordLength != 0);
}
