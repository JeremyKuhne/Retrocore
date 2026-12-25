// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Altair;

/// <summary>
///  The tracks and sectors of one of MITS's hard-sectored disks for the Altair, whose sectors are all
///  <see cref="AltairDisk.SectorBytes"/> bytes, and the size of its image.
/// </summary>
/// <param name="Name">The disk's name, such as <c>8-inch</c>.</param>
/// <param name="Tracks">The tracks on the disk.</param>
/// <param name="SectorsPerTrack">The sectors on a track.</param>
/// <param name="TrailerBytes">
///  The bytes that follow the sectors in many images. The tools that made the archives' images were CP/M programs, whose
///  files are whole 128-byte records, and these fill out the last one.
/// </param>
public sealed record AltairDiskLayout(string Name, int Tracks, int SectorsPerTrack, int TrailerBytes)
{
    /// <summary>
    ///  Gets the 88-DCDD's 8-inch disk's: 77 tracks of 32 sectors.
    /// </summary>
    public static AltairDiskLayout EightInch { get; } = new(
        "8-inch",
        AltairDisk.Tracks,
        AltairDisk.SectorsPerTrack,
        AltairDisk.TrailerBytes);

    /// <summary>
    ///  Gets the 88-MDS Minidisk's, a 5.25-inch disk: 35 tracks of 16 sectors, as the <i>Altair 88-MDS Minidisk
    ///  Documentation</i> (July 1977) specifies it in section 1-2.
    /// </summary>
    public static AltairDiskLayout Minidisk { get; } = new("Minidisk", 35, SectorsPerTrack: 16, 80);

    /// <summary>
    ///  Gets the bytes of the image's sectors.
    /// </summary>
    public int ImageBytes => Tracks * SectorsPerTrack * AltairDisk.SectorBytes;

    /// <summary>
    ///  Gets whether an image is of such a disk, with or without the trailer.
    /// </summary>
    /// <param name="length">The image's length.</param>
    /// <returns>True for either length.</returns>
    public bool IsImage(long length) => length == ImageBytes || length == ImageBytes + TrailerBytes;

    /// <summary>
    ///  Gets the layout of the disk an image is of, which its length says.
    /// </summary>
    /// <param name="length">The image's length.</param>
    /// <returns>The layout, or null when no disk's image is of that length.</returns>
    public static AltairDiskLayout? Find(long length) =>
        EightInch.IsImage(length) ? EightInch : Minidisk.IsImage(length) ? Minidisk : null;
}
