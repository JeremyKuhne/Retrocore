// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  What tells whether a kind's empty disk is of an image's size and format.
/// </summary>
/// <param name="System">The disk's file system, or nothing when it has none.</param>
/// <param name="IsReadAlike">Whether it has the same file system under the image's own extension.</param>
/// <param name="Capacity">The bytes of all its sectors, or null when they are not known.</param>
/// <param name="Sides">The sides its sectors are on.</param>
/// <param name="LargestSector">Its largest sector's bytes.</param>
internal sealed record EmptyDisk(string System, bool IsReadAlike, long? Capacity, int Sides, int LargestSector)
{
    /// <summary>
    ///  Makes a kind's empty disk and describes it.
    /// </summary>
    /// <param name="kind">The kind.</param>
    /// <param name="extension">The extension to make it for.</param>
    /// <param name="kilobytes">Its size, for a kind that has several.</param>
    /// <param name="readAs">The image's extension.</param>
    /// <param name="hasSectors">Whether the image has sectors to compare its own with.</param>
    /// <returns>The description.</returns>
    public static EmptyDisk Of(NewImageKind kind, string extension, int? kilobytes, string readAs, bool hasSectors)
    {
        byte[] image = NewImage.Create(kind, extension, name: null, kilobytes);
        string system = SystemOf(image, extension);
        bool isReadAlike = readAs == extension || SystemOf(image, readAs) == system;
        if (!hasSectors) { return new(system, isReadAlike, Capacity: null, Sides: 0, LargestSector: 0); }

        RawDisk disk = RawDisk.Open(image, extension);
        return new(system, isReadAlike, disk.FullCapacity, SidesOf(disk), LargestSectorOf(disk));
    }

    /// <summary>
    ///  Gets the sides that a disk's sectors are on.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <returns>The sides.</returns>
    public static int SidesOf(RawDisk disk) => 1 + disk.Sectors.Select(sector => sector.Side ?? 0).DefaultIfEmpty().Max();

    /// <summary>
    ///  Gets the size of a disk's largest sector.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <returns>The size in bytes.</returns>
    public static int LargestSectorOf(RawDisk disk) => disk.Sectors.Select(sector => sector.Size).DefaultIfEmpty().Max();

    private static string SystemOf(byte[] image, string extension) =>
        MediaRecognizer.Read(image, extension)[0].Volumes is [IMediaVolume volume, ..] ? volume.FileSystem : "";
}
