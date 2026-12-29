// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media;

/// <summary>
///  A disk of 16 or 13 sectors a track read into a sector image, with what the image could not hold.
/// </summary>
/// <param name="Bytes">
///  The image: 4,096 or 3,328 bytes for each track, a sector that did not read left as zeros.
/// </param>
/// <param name="Tracks">Its tracks, 35 to 40.</param>
/// <param name="Losses">Everything of the disk the image lost, the tracks that did not read among them.</param>
/// <param name="Unreadable">The tracks that did not read as all their sectors.</param>
public sealed record SectorImage(byte[] Bytes, int Tracks, IReadOnlyList<string> Losses, IReadOnlyList<string> Unreadable)
{
    /// <summary>
    ///  Gets what the read should say though nothing is lost: a sector whose copy had a bad checksum where another
    ///  copy of it read, and how many sectors of a 13-sector disk were never written.
    /// </summary>
    public IReadOnlyList<string> Notes { get; init; } = [];

    /// <summary>
    ///  Gets how many of the disk's sectors read, of all its tracks.
    /// </summary>
    public int SectorsRead { get; init; }

    /// <summary>
    ///  Gets whether the disk has sectors that the image has no place for: a second one with a sector's number and other data,
    ///  one that names another track or a sector past the last, or a half track of its own.
    /// </summary>
    internal bool HasStrays { get; init; }

    /// <summary>
    ///  Gets which sectors of each track read: a bit for each place that a sector has on the track in <see cref="Bytes"/>.
    /// </summary>
    internal IReadOnlyList<int> Found { get; init; } = [];
}
