// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  What <see cref="ImageFormatter"/> knows of the image that it formats.
/// </summary>
/// <param name="Extension">Its extension, with its dot, in small letters.</param>
/// <param name="Container">
///  The format's name, when it has something around the disk's sectors, or an empty string for sectors alone.
/// </param>
/// <param name="Disk">Its sectors, or null when it has none, as an unformatted disk does not.</param>
/// <param name="Systems">The file systems on it now.</param>
/// <param name="Names">Its volumes' names.</param>
internal sealed record FormatTarget(
    string Extension,
    string Container,
    RawDisk? Disk,
    IReadOnlyList<string> Systems,
    IReadOnlyList<string> Names)
{
    /// <summary>
    ///  Reads what an image is.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <param name="extension">Its extension, with or without its dot, or null.</param>
    /// <returns>What it is.</returns>
    /// <exception cref="InvalidDataException">It is not a disk's image.</exception>
    internal static FormatTarget Of(byte[] image, string? extension)
    {
        IReadOnlyList<MediaReading> readings = MediaRecognizer.Read(image, extension);
        RawDisk disk = RawDisk.Open(image, extension, readings[0]);
        string format = disk.Format;
        IMediaVolume[] volumes = [.. readings.SelectMany(reading => reading.Volumes)];
        return new(
            $".{(extension ?? "").TrimStart('.').ToLowerInvariant()}",
            format is "DMK" or "JV3" or "IMD" or "2MG" or "WOZ" or "MSA" or "DiskCopy 4.2" or "G64" or "ATR" or "ATX" or "TD0" or "A2R" or "STX" ? format : "",
            disk.Sectors.Count == 0 ? null : disk,
            [.. volumes.Select(volume => volume.FileSystem)],
            [.. volumes.Select(volume => volume.Name)]);
    }

    /// <summary>
    ///  Gets the <see cref="Container"/> of a new image.
    /// </summary>
    /// <param name="extension">Its extension, with its dot.</param>
    /// <returns>The format's name, or an empty string.</returns>
    internal static string ContainerOf(string extension) => extension switch
    {
        ".dmk" => "DMK",
        ".jv3" => "JV3",
        ".imd" => "IMD",
        ".2mg" => "2MG",
        ".woz" => "WOZ",
        ".msa" => "MSA",
        ".dc42" => "DiskCopy 4.2",
        ".g64" => "G64",
        ".atr" => "ATR",
        _ => ""
    };
}
