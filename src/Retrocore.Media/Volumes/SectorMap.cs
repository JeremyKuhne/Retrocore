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
/// <param name="PerTrack">
///  How many there are on a track, the most when not all have as many, or in a row when it has no tracks.
/// </param>
/// <param name="First">The first one's number, on its track or of all of them.</param>
/// <param name="Size">The bytes in each, the most when they are not all alike.</param>
/// <param name="Sectors">What has each of them.</param>
public sealed record SectorMap(string Unit, bool HasTracks, int PerTrack, int First, int Size, IReadOnlyList<SectorUse> Sectors)
{
    /// <summary>
    ///  Gets how many there are on each track, when not all have <see cref="PerTrack"/>, or null when they do.
    /// </summary>
    public IReadOnlyList<int>? TrackLengths { get; init; }

    /// <summary>
    ///  Gets the first track's number.
    /// </summary>
    public int FirstTrack { get; init; }

    /// <summary>
    ///  Gets each sector's name, when they are not numbered in turn, or null when they are.
    /// </summary>
    public IReadOnlyList<string>? Names { get; init; }

    /// <summary>
    ///  Gets what the sectors that the file system keeps for itself are, such as <c>Catalog</c>, by their places in
    ///  <see cref="Sectors"/>, for those that it says more of than <see cref="SectorUse.Kind"/> does.
    /// </summary>
    public IReadOnlyDictionary<int, string> Parts { get; init; } = new Dictionary<int, string>();

    /// <summary>
    ///  Gets how many bytes at the start of each of the directory's sectors only say which sector is next, or 0.
    /// </summary>
    public int DirectoryLink { get; init; }

    /// <summary>
    ///  Gets how many bytes at the start of each of a file's sectors are not its contents but say which is next, or 0.
    /// </summary>
    public int LinkAtStart { get; init; }

    /// <summary>
    ///  Gets how many bytes at the end of each of a file's sectors are not its contents but say which is next, or 0.
    /// </summary>
    public int LinkAtEnd { get; init; }

    /// <summary>
    ///  Gets how many tracks, or rows, there are.
    /// </summary>
    public int Tracks => TrackLengths?.Count ?? (Sectors.Count + PerTrack - 1) / PerTrack;

    /// <summary>
    ///  Gets the track, or the row, that a sector is on, and its place there, each from 0.
    /// </summary>
    /// <param name="index">Its place in <see cref="Sectors"/>.</param>
    /// <returns>The track and the place.</returns>
    public (int Track, int Place) PlaceOf(int index)
    {
        if (TrackLengths is not { } lengths) { return (index / PerTrack, index % PerTrack); }
        int track = 0;
        while (track < lengths.Count - 1 && index >= lengths[track]) { index -= lengths[track++]; }
        return (track, index);
    }

    /// <summary>
    ///  Gets the sector at a place on a track, or in a row.
    /// </summary>
    /// <param name="track">The track, from 0.</param>
    /// <param name="place">The place there, from 0.</param>
    /// <returns>Its place in <see cref="Sectors"/>, or -1 when there is none.</returns>
    public int IndexOf(int track, int place)
    {
        if (track < 0 || track >= Tracks || place < 0 || place >= (TrackLengths?[track] ?? PerTrack))
        {
            return -1;
        }

        int index = TrackLengths is { } lengths ? lengths.Take(track).Sum() + place : (track * PerTrack) + place;
        return index < Sectors.Count ? index : -1;
    }

    /// <summary>
    ///  Gets a sector's name, such as <c>track 17, sector 0</c>.
    /// </summary>
    /// <param name="index">Its place in <see cref="Sectors"/>.</param>
    /// <returns>The name.</returns>
    public string NameOf(int index)
    {
        if (Names is { } names) { return names[index]; }
        if (!HasTracks)
        {
            return string.Create(CultureInfo.InvariantCulture, $"{Unit} {index + First}");
        }

        (int track, int place) = PlaceOf(index);
        return string.Create(CultureInfo.InvariantCulture, $"track {track + FirstTrack}, {Unit} {place + First}");
    }
}
