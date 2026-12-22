// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Acorn;

namespace Retrocore.Media.Volumes;

/// <summary>
///  A side of an Acorn DFS disk as a volume.
/// </summary>
internal static class AcornVolumes
{
    /// <summary>
    ///  Splits an image into its sides.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <param name="doubleSided">Whether it is a <c>.dsd</c> image, whose sides' tracks alternate.</param>
    /// <returns>Each side's sectors.</returns>
    internal static IReadOnlyList<byte[]> Sides(byte[] image, bool doubleSided)
    {
        if (!doubleSided) { return [image]; }
        List<byte>[] sides = [[], []];
        for (int offset = 0; offset < image.Length; offset += AcornDiskImage.TrackSize)
        {
            int length = Math.Min(AcornDiskImage.TrackSize, image.Length - offset);
            sides[offset / AcornDiskImage.TrackSize % 2].AddRange(image.AsSpan(offset, length));
        }

        return [[.. sides[0]], [.. sides[1]]];
    }

    /// <summary>
    ///  Reads a side.
    /// </summary>
    /// <param name="image">The side's sectors; the ones an image leaves off its end are zeros.</param>
    /// <param name="named">
    ///  Whether the image's extension says it is a DFS disk. If not, its catalogue must have a disk's 400 or 800 sectors
    ///  and only files that fit them.
    /// </param>
    /// <returns>The volume, or null when the side has no DFS catalogue.</returns>
    internal static IMediaVolume? Read(byte[] image, bool named)
    {
        const int SectorSize = AcornDiskImage.SectorSize;
        if (image.Length < 2 * SectorSize || image.Length > 80 * AcornDiskImage.TrackSize) { return null; }
        int count = image[SectorSize + 5];
        int sectors = ((image[SectorSize + 6] & 3) << 8) | image[SectorSize + 7];
        if ((count & 7) != 0 || sectors is < 2 or > 800 || (!named && sectors is not (400 or 800))) { return null; }

        byte[] side = new byte[Math.Max(image.Length, sectors * SectorSize)];
        image.CopyTo(side, 0);
        List<(AcornDfsEntry Entry, string? Problem)> entries = [];
        for (int index = 0; index < count / 8; index++) { entries.Add(AcornDfsDisk.ReadEntry(side, index, sectors)); }
        if (!named && entries.Any(entry => entry.Problem is not null || entry.Entry.File.FullName.Any(character => character is < ' ' or > '~')))
        {
            return null;
        }

        Span<char> title = stackalloc char[AcornDfsDisk.MaximumTitleLength];
        for (int index = 0; index < title.Length; index++)
        {
            title[index] = (char)(side[index < 8 ? index : SectorSize + index - 8] & 0x7F);
        }

        int end = title.IndexOf('\0');
        string name = title[..(end < 0 ? title.Length : end)].TrimEnd(' ').ToString();
        int used = 2;
        for (int index = 0; index < entries.Count; index++)
        {
            // From the catalogue, since an entry with a problem has no contents: the sectors it has on the disk.
            ReadOnlySpan<byte> info = side.AsSpan(SectorSize + 8 + (index * 8), 8);
            int length = (((info[6] >> 4) & 3) << 16) | (info[5] << 8) | info[4];
            used += Math.Clamp(sectors - entries[index].Entry.StartSector, 0, SectorsFor(length));
        }

        FlatVolume volume = new("Acorn DFS", name, new(Math.Max(0, sectors - used), sectors, SectorSize, "sectors"));
        foreach ((AcornDfsEntry entry, string? damage) in entries)
        {
            AcornDfsFile file = entry.File;
            byte[]? contents = damage is null ? file.Data : null;
            string? problem = damage;
            if (contents is { Length: > 0 } && (entry.StartSector * SectorSize) + contents.Length > image.Length)
            {
                problem = "The image ends before the file does, and the rest reads as zeros.";
            }

            volume.Add(
                new(
                    file.FullName,
                    file.FullName,
                    "",
                    contents?.Length,
                    Locked: file.Locked,
                    Address: file.LoadAddress,
                    ExecutionAddress: file.ExecutionAddress,
                    Sectors: contents is null ? null : SectorsFor(contents.Length),
                    Problem: problem),
                contents,
                inf: $"{file.FullName} {file.LoadAddress:X8} {file.ExecutionAddress:X8} {file.Data.Length:X8}{(file.Locked ? " L" : "")}\n");
        }

        return volume;
    }

    private static int SectorsFor(int length) => (length + AcornDiskImage.SectorSize - 1) / AcornDiskImage.SectorSize;
}
