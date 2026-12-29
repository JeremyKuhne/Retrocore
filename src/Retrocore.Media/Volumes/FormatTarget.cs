// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Chd;
using Retrocore.Media.Commodore;
using Retrocore.Media.Floppy;
using Retrocore.Media.Partitions;
using Retrocore.Media.Trs80;

namespace Retrocore.Media.Volumes;

/// <summary>
///  What <see cref="ImageFormatter"/> knows of the image that it formats.
/// </summary>
/// <param name="Extension">Its extension, with its dot, in small letters.</param>
/// <param name="Container">
///  The format's name, when it has something around the disk's sectors or tags in them, or an empty string for sectors alone.
/// </param>
/// <param name="Disk">
///  Its sectors, or null when it has none, as an unformatted disk does not. A WOZ or MOOF of a 3.5-inch disk says what
///  size it is without any.
/// </param>
/// <param name="Systems">The file systems on it now.</param>
/// <param name="IsPc">
///  Whether it is an IBM PC's disk and not an Atari ST's (<see cref="PcDiskFormat.IsPc"/>), or an IBM PC's fixed disk.
/// </param>
/// <param name="Names">Its name, in each way that it reads. A partition's is not the disk's.</param>
internal sealed record FormatTarget(
    string Extension,
    string Container,
    RawDisk? Disk,
    IReadOnlyList<string> Systems,
    bool IsPc,
    IReadOnlyList<string> Names)
{
    // The formats with something around the sectors, or tags in them.
    private static readonly string[] s_containers =
    [
        "DMK", "JV3", "IMD", "VDK", "2MG", "WOZ", "MOOF", "MSA", "DiskCopy 4.2", "G64", "G71", "ATR", "ATX", "TD0", "A2R", "SCP", "STX", "IPF", CpcDskFormat.Name,
        NibImage.Name, NibFormat.Name, NbzFormat.Name, KryoFluxImage.Name, ChdImage.Name, ShrinkItArchive.Name, HfeFormat.Name, MediaRecognizer.ProFile, MediaRecognizer.ProFileDiskCopy
    ];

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
        if (readings.Any(reading => reading.Volumes.Any(volume => volume is ITapeVolume)))
        {
            throw new InvalidDataException("The image is a tape's, which has no format. Delete its files, or make a new one.");
        }

        RawDisk disk = RawDisk.Open(image, extension, readings[0]);
        string format = disk.Format;
        IMediaVolume[] volumes = [.. readings.SelectMany(reading => reading.Volumes)];
        return new(
            $".{(extension ?? "").TrimStart('.').ToLowerInvariant()}",
            s_containers.Contains(format) ? format : "",
            disk.Sectors.Count == 0 && !RecordedDisk35.IsImage(image) ? null : disk,
            [.. volumes.Select(volume => volume.FileSystem)],
            IsPcDisk(disk) || readings.Any(reading => reading.Partitions?.Scheme == PartitionScheme.Pc),
            [.. readings.Where(reading => reading.Volumes.Count != 0).Select(reading => reading.Volumes[0].Name)]);
    }

    // The boot sector and the starts of the tables say it, with the disk's size.
    private static bool IsPcDisk(RawDisk disk)
    {
        const int Told = 4;
        if (disk.Sectors.Count < Told
            || disk.FullCapacity > PcDiskShape.All[^1].Disk.Length
            || disk.Sectors.Take(Told).Any(sector => !sector.HasData || sector.Size != StGeometry.SectorSize))
        {
            return false;
        }

        byte[] start = new byte[disk.FullCapacity];
        for (int index = 0; index < Told; index++)
        {
            disk.ReadSector(index).CopyTo(start, index * StGeometry.SectorSize);
        }

        return PcDiskFormat.IsPc(start);
    }

    /// <summary>
    ///  Gets the <see cref="Container"/> of a new image.
    /// </summary>
    /// <param name="kind">Its kind.</param>
    /// <param name="extension">Its extension, with its dot.</param>
    /// <returns>The format's name, or an empty string.</returns>
    internal static string ContainerOf(NewImageKind kind, string extension) => extension switch
    {
        ".image" when kind.Id == "lisa-hd" => MediaRecognizer.ProFile,
        ".dc42" when kind.Id == "lisa-hd" => MediaRecognizer.ProFileDiskCopy,
        ".dmk" => "DMK",
        ".jv3" => "JV3",
        ".imd" => "IMD",
        ".vdk" => VdkFormat.Name,
        ".hfe" => HfeFormat.Name,
        ".2mg" => "2MG",
        ".woz" => "WOZ",
        ".moof" => "MOOF",
        ".msa" => "MSA",
        ".dc42" or ".image" => "DiskCopy 4.2",
        ".g64" => "G64",
        ".g71" => "G71",
        ".atr" => "ATR",
        _ => ""
    };
}
