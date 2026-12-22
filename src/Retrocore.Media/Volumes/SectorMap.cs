// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;

namespace Retrocore.Media.Volumes;

/// <summary>
///  What has each of a volume's sectors, as its file system numbers them.
/// </summary>
/// <param name="Unit">What the file system calls one: <c>sector</c>, <c>block</c>, or <c>record</c> on CP/M.</param>
/// <param name="HasTracks">Whether it numbers them within tracks, or from the volume's start.</param>
/// <param name="PerTrack">How many there are on a track, or in a row when it has no tracks.</param>
/// <param name="First">The first one's number on its track.</param>
/// <param name="Size">The bytes in each.</param>
/// <param name="Sectors">What has each of them.</param>
public sealed record SectorMap(string Unit, bool HasTracks, int PerTrack, int First, int Size, IReadOnlyList<SectorUse> Sectors)
{
    /// <summary>
    ///  Gets a sector's name, such as <c>track 17, sector 0</c>.
    /// </summary>
    /// <param name="index">Its place in <see cref="Sectors"/>.</param>
    /// <returns>The name.</returns>
    public string NameOf(int index) => HasTracks
        ? string.Create(CultureInfo.InvariantCulture, $"track {index / PerTrack}, {Unit} {(index % PerTrack) + First}")
        : string.Create(CultureInfo.InvariantCulture, $"{Unit} {index}");
}
