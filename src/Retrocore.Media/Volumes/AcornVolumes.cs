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
    /// <param name="save">
    ///  Makes the whole image from the side's new sectors, given with how many bytes of them it must have; or null when
    ///  the image is only read.
    /// </param>
    /// <param name="isLost">
    ///  Whether an image that has each sector by itself lacks one or has it damaged, or null for an image that is bare sectors.
    /// </param>
    /// <returns>The volume, or null when the side has no DFS catalogue.</returns>
    internal static IMediaVolume? Read(byte[] image, bool named, Func<byte[], int, byte[]>? save, Func<int, bool>? isLost = null)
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
        List<int> taken = [];
        for (int index = 0; index < entries.Count; index++)
        {
            // From the catalogue, since an entry with a problem has no contents: the sectors it has on the disk.
            ReadOnlySpan<byte> info = side.AsSpan(SectorSize + 8 + (index * 8), 8);
            int length = (((info[6] >> 4) & 3) << 16) | (info[5] << 8) | info[4];
            taken.Add(Math.Clamp(sectors - entries[index].Entry.StartSector, 0, SectorsFor(length)));
            used += taken[^1];
        }

        FlatVolume volume = new("Acorn DFS", name, new(Math.Max(0, sectors - used), sectors, SectorSize, "sectors"))
        {
            Listing = AcornFiles.WithDirectory
        };

        bool second = HasSecondCatalogue(side);
        if (second)
        {
            volume.Report("It has a second catalogue, as Watford's DFS gives a disk of 62 files, and its files are not listed.");
        }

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
                inf: $"{(file.FullName.Any(char.IsWhiteSpace) ? $"\"{file.FullName}\"" : file.FullName)} {file.LoadAddress:X8} {file.ExecutionAddress:X8} {file.Data.Length:X8}{(file.Locked ? " L" : "")}\n");
        }

        return save is null ? volume : new AcornFiles(volume, [.. entries.Select(entry => entry.Entry)], taken, image, sectors, second ? 4 : 2, isLost ?? (_ => false), save);
    }

    /// <summary>
    ///  Makes an image with one of its sides changed. An image that leaves off the sectors at its end still does, but for
    ///  those that are needed.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <param name="doubleSided">Whether it is a <c>.dsd</c> image.</param>
    /// <param name="side">The side, from 0.</param>
    /// <param name="changed">The side's sectors.</param>
    /// <param name="needed">How many bytes of them the image must have.</param>
    /// <returns>The new image.</returns>
    internal static byte[] With(byte[] image, bool doubleSided, int side, byte[] changed, int needed)
    {
        int sides = doubleSided ? 2 : 1;
        int length = needed == 0 ? image.Length : Math.Max(image.Length, Place(needed - 1) + 1);
        byte[] result = new byte[length];
        image.CopyTo(result, 0);

        // Making one side longer does so to the other.
        if (doubleSided && length > image.Length)
        {
            byte[] other = Sides(image, doubleSided)[1 - side];
            if (Sides(result, doubleSided)[1 - side].Length > other.Length && CutFile(other) is { } cut)
            {
                throw AcornFiles.Cut(cut);
            }
        }

        for (int offset = 0; offset < changed.Length && Place(offset) < length; offset += AcornDiskImage.TrackSize)
        {
            int count = Math.Min(Math.Min(AcornDiskImage.TrackSize, changed.Length - offset), length - Place(offset));
            changed.AsSpan(offset, count).CopyTo(result.AsSpan(Place(offset)));
        }

        return result;

        int Place(int offset)
        {
            int track = offset / AcornDiskImage.TrackSize;
            return (((track * sides) + side) * AcornDiskImage.TrackSize) + (offset % AcornDiskImage.TrackSize);
        }
    }

    // The first file of a side that its image ends before the end of, or null.
    private static AcornDfsEntry? CutFile(byte[] side)
    {
        if (Read(side, named: true, save: null) is null) { return null; }
        int sectors = ((side[AcornDiskImage.SectorSize + 6] & 3) << 8) | side[AcornDiskImage.SectorSize + 7];
        byte[] whole = new byte[Math.Max(side.Length, sectors * AcornDiskImage.SectorSize)];
        side.CopyTo(whole, 0);
        return Enumerable.Range(0, side[AcornDiskImage.SectorSize + 5] / 8)
            .Select(index => AcornDfsDisk.ReadEntry(whole, index, sectors).Entry)
            .FirstOrDefault(entry => AcornFiles.IsCut(entry, side.Length));
    }

    // Watford's DFS puts another catalogue in sectors 2 and 3, with $AA for its title's first characters. A file there
    // could start so too, but would not have a catalogue's counts as well.
    private static bool HasSecondCatalogue(byte[] side)
    {
        const int Second = 2 * AcornDiskImage.SectorSize;
        const int Counts = Second + AcornDiskImage.SectorSize;
        return side.Length >= 2 * Second
            && !side.AsSpan(Second, 8).ContainsAnyExcept((byte)0xAA)
            && (side[Counts + 5] & 7) == 0
            && (side[Counts + 6] & 3) == (side[Counts + 6 - Second] & 3)
            && side[Counts + 7] == side[Counts + 7 - Second];
    }

    private static int SectorsFor(int length) => (length + AcornDiskImage.SectorSize - 1) / AcornDiskImage.SectorSize;
}
