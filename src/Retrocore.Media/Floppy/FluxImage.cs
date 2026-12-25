// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Floppy;

/// <summary>
///  Reads the image formats that hold a disk's flux or its cells, whichever one an image is in, as the sectors that a
///  Western Digital controller reads from it.
/// </summary>
/// <remarks>
///  <para>
///   Those of flux are only read: no image of one holds a disk that a machine has changed, so it saves in another format.
///   HFE, of cells, is written too (<see cref="HfeFormat"/>).
///  </para>
/// </remarks>
public static class FluxImage
{
    /// <summary>
    ///  Gets whether a format, by its name, is one that this reads.
    /// </summary>
    /// <param name="format">The name, such as <c>SCP</c>.</param>
    /// <returns>Whether it is.</returns>
    public static bool IsFormat(string format) => format is "A2R" or ScpImage.Name or KryoFluxImage.Name or HfeFormat.Name;

    /// <summary>
    ///  Finds which of the formats an image is in, by its signature or else its extension.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <param name="extension">The file's extension, with its dot, or null to go by the signature alone.</param>
    /// <returns>The format's name, or null when the image is in none of them.</returns>
    public static string? Find(ReadOnlySpan<byte> image, string? extension = null)
    {
        if (A2rImage.IsA2r(image)) { return "A2R"; }
        if (ScpImage.IsScp(image)) { return ScpImage.Name; }
        if (HfeFormat.IsHfe(image)) { return HfeFormat.Name; }
        if (KryoFluxImage.IsKryoFlux(image) || KryoFluxStream.IsStream(image)) { return KryoFluxImage.Name; }
        string named = (extension ?? "").TrimStart('.').ToUpperInvariant();
        return IsFormat(named) ? named : null;
    }

    /// <summary>
    ///  Reads an image as a disk when its extension or its signature is one of the formats'.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <param name="extension">The file's extension, with its dot, or null.</param>
    /// <returns>The disk and its format's name, or null when the image is in none of them.</returns>
    /// <exception cref="InvalidDataException">
    ///  The image is damaged, or not in the format its extension says.
    /// </exception>
    public static (FloppyDisk Disk, string Format)? Read(byte[] image, string? extension) =>
        Find(image, extension) is { } format ? (Decode(image, format).Disk, format) : null;

    /// <summary>
    ///  Reads an image as a disk, with what each track held.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <param name="format">Its format, one that <see cref="IsFormat"/> has.</param>
    /// <returns>The disk, its tracks, and what is wrong with the image itself.</returns>
    /// <exception cref="InvalidDataException">The image is damaged, or not in the format.</exception>
    public static (FloppyDisk Disk, IReadOnlyList<FluxTrack> Tracks, IReadOnlyList<string> Notes) Decode(byte[] image, string format)
    {
        if (format == "A2R")
        {
            (FloppyDisk read, IReadOnlyList<FluxTrack> held) = A2rFormat.Decode(image);
            return (read, held, []);
        }

        if (format == HfeFormat.Name) { return HfeFormat.Decode(image); }
        if (format == KryoFluxImage.Name)
        {
            KryoFluxImage streams = KryoFluxImage.Read(image);
            (FloppyDisk captured, IReadOnlyList<FluxTrack> places, _) = FluxDisk.Decode(streams.Captures(), FluxDisk.Revolution300);
            return (
                captured,
                places,
                [.. streams.Failed.Select(track => $"The KryoFlux says that it lost some of track {track.Cylinder}, side {track.Side}, or found no index.")]);
        }

        ScpImage scp = ScpImage.Read(image);
        (FloppyDisk disk, IReadOnlyList<FluxTrack> tracks, _) = FluxDisk.Decode(
            scp.Captures(),
            scp.IsFast ? FluxDisk.Revolution360 : FluxDisk.Revolution300);

        return (disk, tracks, scp.IsDamaged ? ["The image's checksum does not match, so something in it has changed since it was made."] : []);
    }
}
