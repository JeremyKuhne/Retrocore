// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Floppy;

/// <summary>
///  Reads an Applesauce A2R flux image (<see cref="A2rImage"/>) of a soft-sectored disk as the sectors a Western
///  Digital controller reads from it (<see cref="FluxDecoder"/>), in FM, MFM or both.
/// </summary>
/// <remarks>
///  <para>
///   Each track's captures are read together (<see cref="FluxDisk"/>), and what did not read is counted
///   (<see cref="FluxTrack"/>).
///  </para>
///  <para>
///   A drive stepped in quarter tracks gives each whole track's captures at a location that is a multiple of four;
///   captures between tracks are skipped. Other drives give the track times two plus the side ("RWCP Chunk",
///   Location). A disk is read, not written back: no image keeps flux, so a changed disk saves in another format.
///  </para>
/// </remarks>
public static class A2rFormat
{
    /// <summary>
    ///  Reads an image as a disk.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <returns>The disk.</returns>
    /// <exception cref="InvalidDataException">The image is not A2R 2 or 3.</exception>
    public static FloppyDisk Read(ReadOnlySpan<byte> image) => Decode(image).Disk;

    /// <summary>
    ///  Reads an image as a disk, with what each track held.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <returns>The disk and its tracks.</returns>
    /// <exception cref="InvalidDataException">The image is not A2R 2 or 3.</exception>
    public static (FloppyDisk Disk, IReadOnlyList<FluxTrack> Tracks) Decode(ReadOnlySpan<byte> image)
    {
        A2rImage a2r = A2rImage.Read(image);
        (FloppyDisk disk, IReadOnlyList<FluxTrack> tracks, _) = FluxDisk.Decode(
            Captures(a2r).Where(capture => capture.QuarterTrack is not { } quarter || quarter % 4 == 0),
            a2r.DriveType == 6 ? FluxDisk.Revolution360 : FluxDisk.Revolution300);

        disk.IsWriteProtected = a2r.IsWriteProtected;
        return (disk, tracks);
    }

    /// <summary>
    ///  Lists an image's captures, those between the whole tracks too.
    /// </summary>
    /// <param name="a2r">The image.</param>
    /// <returns>The captures, in the image's order.</returns>
    internal static IEnumerable<FluxCapture> Captures(A2rImage a2r) => a2r.Captures.Select(capture => Capture(a2r, capture));

    // Version 2's captures start at the index, and version 3's have its times ("RWCP Chunk", Index Signals). A
    // hard-sectored disk's index times are its sectors' too, so they are not used.
    private static FluxCapture Capture(A2rImage a2r, A2rCapture capture)
    {
        (int cylinder, int side) = a2r.QuarterTracks ? (capture.Location / 4, 0) : (capture.Location >> 1, capture.Location & 1);
        return new(cylinder, side, capture.TickPicoseconds / 1000.0, () => capture.Intervals)
        {
            QuarterTrack = a2r.QuarterTracks ? capture.Location : null,
            RevolutionTicks = capture.RevolutionTicks,
            IndexTicks = a2r.HardSectors == 0 ? [.. capture.IndexTicks.Select(index => (double)index)] : [],
            IsLoop = capture.Type == A2rCaptureType.Solved,
        };
    }
}
