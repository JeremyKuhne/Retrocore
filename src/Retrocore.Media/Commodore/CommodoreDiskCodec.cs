// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Floppy;

namespace Retrocore.Media.Commodore;

/// <summary>
///  Writes a Commodore GCR disk as a G64 image, which holds every cell of one side, a G71, which holds both sides,
///  or as an image of its sectors, D64 for DOS 2, D67 for DOS 1 or D71 for both sides of a 1571's disk, which loses
///  anything else on the disk and any sector the drive could not read.
/// </summary>
/// <remarks>
///  <para>
///   A sector image lists as losses the sectors that do not read, the good sectors its layout has no place for (a
///   DOS 1 disk's 20th sector on tracks 18-24, in a D64), and anything at a half-track or past track 35, so a save
///   asks before dropping them. A single-sided image lists anything written on the disk's second side.
///  </para>
/// </remarks>
/// <param name="format"><c>G64</c>, <c>G71</c>, <c>D64</c>, <c>D67</c> or <c>D71</c>.</param>
public sealed class CommodoreDiskCodec(string format = "G64") : IImageCodec
{
    /// <inheritdoc/>
    public string Format { get; } = format is "G64" or "G71" or "D64" or "D67" or "D71"
        ? format
        : throw new ArgumentException("A Commodore disk is written as G64, G71, D64, D67 or D71.", nameof(format));

    /// <summary>
    ///  Reads a disk image, G64, G71, D64, D67 or D71, by its contents.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <returns>The disk, and the codec that writes it back.</returns>
    /// <exception cref="InvalidDataException">The file is none of them.</exception>
    public static (CommodoreDisk Disk, CommodoreDiskCodec Codec) Load(ReadOnlySpan<byte> image)
    {
        if (G64Format.IsG64(image)) { return (G64Format.Read(image), new("G64")); }
        if (G64Format.IsG71(image)) { return (G64Format.Read(image), new("G71")); }
        if (D64Format.IsD64(image)) { return (D64Format.Read(image), new("D64")); }
        if (D67Format.IsD67(image)) { return (D67Format.Read(image), new("D67")); }
        if (D71Format.IsD71(image)) { return (D71Format.Read(image), new("D71")); }
        throw new InvalidDataException("The file is neither a G64 or G71 image nor a D64, D67 or D71 image's size.");
    }

    /// <summary>
    ///  Reads a disk image as <see cref="Load"/> does, or a NIB or NBZ image of a 1541's disk or flux captures of one, which are
    ///  only read.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <returns>
    ///  The disk, the codec that writes it back, or null for a format that is only read, and the format as the drives
    ///  show it.
    /// </returns>
    /// <exception cref="InvalidDataException">The file is none of them, or is damaged.</exception>
    public static (CommodoreDisk Disk, CommodoreDiskCodec? Codec, string Format) LoadAny(ReadOnlySpan<byte> image)
    {
        if (NibFormat.FormatOf(image) is { } packed)
        {
            return (NibFormat.Read(image, out _), Codec: null, packed == NbzFormat.Name ? "NBZ" : "NIB");
        }

        if (FluxImage.Find(image) is { } flux && flux != HfeFormat.Name)
        {
            CommodoreDisk captured = CommodoreFlux.Read(image.ToArray(), flux)
                ?? throw new InvalidDataException($"The {flux} image is not of a Commodore disk: no sectors of one read from its tracks.");

            return (captured, Codec: null, flux);
        }

        (CommodoreDisk disk, CommodoreDiskCodec codec) = Load(image);
        return (disk, codec, codec.Format);
    }

    /// <inheritdoc/>
    public EncodedImage Encode(MediumSnapshot snapshot)
    {
        ArgumentNullException.ThrowIfNull(snapshot);
        if (snapshot.Kind != CommodoreDisk.SnapshotKind)
        {
            throw new ArgumentException($"A {Format} image holds a Commodore disk, not a {snapshot.Kind} snapshot.", nameof(snapshot));
        }

        // None of the formats keeps the write-protect tab, as bare block images keep no lock.
        CommodoreDisk disk = G64Format.Read(snapshot.Image.Span);
        if (Format == "G64" && disk.Back is null) { return new(snapshot.Image.ToArray(), Losses: []); }
        if (Format == "G71")
        {
            disk.TakeBack();
            return new(G64Format.Write(disk, both: true), Losses: []);
        }

        List<string> backLost = [];
        if (disk.Back is { HasWriting: true })
        {
            backLost.Add($"side 1 (tracks 36-70), which a {Format} image has no place for.");
        }

        if (Format == "G64") { return new(G64Format.Write(FrontOf(disk)), Losses: backLost); }
        if (Format == "D71")
        {
            (byte[] both, IReadOnlyList<string> lost) = D71Format.Write(disk);
            return new(both,
            [
                .. lost.Select(sector => $"{sector}, which does not read, written as zeros."),
                .. D64Format.Omitted(disk, CommodoreDos.Dos2, side: 0, sided: true).Select(place => $"{place}, which a D71 image has no place for."),
                .. (disk.Back is { } other ? D64Format.Omitted(other, CommodoreDos.Dos2, side: 1, sided: true) : [])
                    .Select(place => $"{place}, which a D71 image has no place for."),
                .. D64Format.Conflicting(disk, CommodoreDos.Dos2).Select(Conflict),
                .. (disk.Back is { } again ? D64Format.Conflicting(again, CommodoreDos.Dos2, side: 1) : []).Select(Conflict)
            ]);
        }

        CommodoreDos dos = Format == "D67" ? CommodoreDos.Dos1 : CommodoreDos.Dos2;
        (byte[] image, IReadOnlyList<string> unreadable) = D64Format.WriteSectors(disk, dos, out IReadOnlyList<string> unwritten);
        return new(image,
        [
            .. unreadable.Select(sector => $"{sector}, which does not read, written as zeros."),
            .. D64Format.Omitted(disk, dos).Select(place => $"{place}, which a {Format} image has no place for."),
            .. D64Format.Conflicting(disk, dos).Select(Conflict),
            .. backLost
        ])
        {
            // DOS 1 formats a sector's header alone; its zeros are what the sector holds until it is first written.
            Notes = unwritten.Count == 0
                ? []
                : [$"{unwritten.Count} sector{(unwritten.Count == 1 ? "" : "s")} DOS 1 formatted but never wrote, kept as zeros."]
        };
    }

    private static string Conflict(string sector) => $"{sector}, which holds two good copies that differ; the first is kept.";

    // The disk's first side alone, for an image that holds one side.
    private static CommodoreDisk FrontOf(CommodoreDisk disk)
    {
        if (disk.Back is null) { return disk; }
        CommodoreDisk front = new();
        for (int position = 0; position < CommodoreDisk.Positions; position++)
        {
            int bits = disk.BitCount(position);
            if (bits != 0) { front.SetTrack(position, disk.Track(position), bits, disk.Zone(position)); }
        }

        return front;
    }
}
