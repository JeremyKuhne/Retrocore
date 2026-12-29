// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media.Chd;
using Retrocore.Media.Floppy;

namespace Retrocore.Media;

/// <summary>
///  Reads Disk II images into disks, and gives the codec that writes each format: WOZ, 16-sector images in DOS's or
///  ProDOS's sector order, and 13-sector <c>.d13</c> ones. A <c>.nib</c> and a flux image (<see cref="AppleFlux"/>)
///  are read only.
/// </summary>
/// <remarks>
///  <para>
///   A <c>.dsk</c> image's sector order is found from its file system rather than assumed: DOS 3.3's catalog,
///   ProDOS's volume directory and Apple Pascal's directory each read back whole only in the order the image is in.
///   One with none of them is taken as DOS order, as <c>.dsk</c> images usually are, and saved back in the order it
///   was read.
///  </para>
/// </remarks>
public static class DiskIIImage
{
    private const int TrackSize = 16 * 256;

    /// <summary>
    ///  Gets the formats a Disk II disk saves as.
    /// </summary>
    public static IReadOnlyList<string> SaveFormats { get; } = ["WOZ", "DSK", "DO", "PO", "D13"];

    /// <summary>
    ///  Reads an image into a disk: write-protected, unless writable says the lock is the image's own, which a WOZ
    ///  keeps in its write-protection flag and a sector image does not keep at all.
    /// </summary>
    /// <param name="image">The image's bytes.</param>
    /// <param name="extension">Its extension, such as <c>dsk</c>, with or without the dot, in any case.</param>
    /// <param name="writable">
    ///  Whether the disk takes the image's lock (a WOZ's flag, and unlocked for a sector image) rather than coming in
    ///  write-protected.
    /// </param>
    /// <returns>The disk, and the codec that writes it back to the image as it was.</returns>
    /// <exception cref="InvalidDataException">The image is not a disk of its format.</exception>
    public static LoadedDisk Load(ReadOnlySpan<byte> image, string extension, bool writable = false)
    {
        // Its length can be that of a disk's sectors.
        if (ChdImage.IsChd(image))
        {
            throw new InvalidDataException("A CHD is of a hard disk, which this drive has no place for.");
        }

        string format = Normalize(extension);
        if (format != "WOZ" && FluxImage.Find(image, extension) is { } flux)
        {
            WozDisk captured = AppleFlux.Read(image.ToArray(), flux).DiskII
                ?? throw new InvalidDataException($"No Apple II disk's sectors read from the {flux} image.");

            captured.IsWriteProtected |= !writable;
            return new(captured, Codec: null, flux);
        }

        switch (format)
        {
            case "WOZ":
                WozDisk woz = WozDisk.Load(image, writable);
                return new(woz, new WozCodec(woz.SourceVersion), format);
            case SectorImageCodec.ThirteenSector:
                WozDisk thirteen = SectorDiskConverter.ConvertThirteenSector(image);
                thirteen.IsWriteProtected = !writable;
                return new(thirteen, new SectorImageCodec(format, proDosOrder: false), format);
            case NibImage.Name:
                WozDisk nibbles = NibImage.Read(image);
                nibbles.IsWriteProtected = !writable;
                return new(nibbles, Codec: null, format);
            default:
                bool proDosOrder = format is "PO" or "HDV" || (format is "DSK" or "RAW" && IsProDosOrder(image));
                WozDisk disk = SectorDiskConverter.Convert(image, proDosOrder);
                disk.IsWriteProtected = !writable;
                return new(disk, new SectorImageCodec(format, proDosOrder), format);
        }
    }

    /// <summary>
    ///  Gets the codec that writes a disk to a new image of a format, as a save to another file does: DOS order for
    ///  <c>.dsk</c> and <c>.do</c>, ProDOS order for <c>.po</c>, and 13 sectors a track for <c>.d13</c>.
    /// </summary>
    /// <param name="extension">The image's extension, such as <c>po</c>, with or without the dot, in any case.</param>
    /// <returns>The codec, or null for a format a Disk II disk cannot be saved as.</returns>
    public static IImageCodec? CodecFor(string extension) => Normalize(extension) switch
    {
        "WOZ" => new WozCodec(),
        "DSK" => new SectorImageCodec("DSK", proDosOrder: false),
        "DO" => new SectorImageCodec("DO", proDosOrder: false),
        "PO" => new SectorImageCodec("PO", proDosOrder: true),
        SectorImageCodec.ThirteenSector => new SectorImageCodec(SectorImageCodec.ThirteenSector, proDosOrder: false),
        _ => null,
    };

    /// <summary>
    ///  Finds whether a 16-sector image is in ProDOS's sector order, from the file system on it.
    /// </summary>
    /// <param name="image">The image: 35 to 40 tracks of 4,096 bytes.</param>
    /// <returns>True when its file system reads whole in ProDOS's order and not better in DOS's.</returns>
    public static bool IsProDosOrder(ReadOnlySpan<byte> image) => Score(image, proDosOrder: true) > Score(image, proDosOrder: false);

    // The extension as a format: upper case, with no dot, and DSK for none.
    private static string Normalize(string extension)
    {
        string format = extension.TrimStart('.').ToUpperInvariant();
        return format.Length == 0 ? "DSK" : format;
    }

    // How well the image's file system reads when the image is taken to be in an order: the links that hold up.
    private static int Score(ReadOnlySpan<byte> image, bool proDosOrder)
    {
        if (image.Length % TrackSize != 0 || image.Length / TrackSize < 35) { return 0; }
        return Math.Max(DosScore(image, proDosOrder), Math.Max(ProDosScore(image, proDosOrder), PascalScore(image, proDosOrder)));
    }

    /// <summary>
    ///  Scores how well an image's DOS 3.3 catalog reads when the image is taken to be in an order.
    /// </summary>
    /// <param name="image">Whole tracks of 4,096 bytes, 35 or more.</param>
    /// <param name="proDosOrder">Whether to take it to be in ProDOS's sector order.</param>
    /// <returns>The links that hold up, 0 when it has none.</returns>
    internal static int DosScore(ReadOnlySpan<byte> image, bool proDosOrder)
    {
        int tracks = image.Length / TrackSize;
        ReadOnlySpan<byte> vtoc = DosSector(image, proDosOrder, track: 17, sector: 0);
        if (vtoc[3] != 3 || vtoc[0x27] != 122 || vtoc[0x35] != 16 || vtoc[1] >= tracks || vtoc[2] > 15) { return 0; }

        int score = 1;
        int catalogTrack = vtoc[1];
        int sector = vtoc[2];
        for (int step = 0; step < 15 && sector > 1; step++)
        {
            ReadOnlySpan<byte> catalog = DosSector(image, proDosOrder, catalogTrack, sector);
            if (catalog[1] != catalogTrack || catalog[2] != sector - 1) { break; }
            score++;
            sector--;
        }

        return score;
    }

    /// <summary>
    ///  Scores how well an image's ProDOS or SOS volume directory reads when the image is taken to be in an order.
    /// </summary>
    /// <param name="image">Whole tracks of 4,096 bytes, 35 or more.</param>
    /// <param name="proDosOrder">Whether to take it to be in ProDOS's sector order.</param>
    /// <returns>The links that hold up, 0 when it has none.</returns>
    internal static int ProDosScore(ReadOnlySpan<byte> image, bool proDosOrder)
    {
        Span<byte> block = stackalloc byte[512];
        Block(image, proDosOrder, number: 2, block);
        if (BinaryPrimitives.ReadUInt16LittleEndian(block) != 0 || (block[4] >> 4) != 0xF || block[0x23] != 0x27 || block[0x24] is not (12 or 13))
        {
            return 0;
        }

        int score = 1;
        int previous = 2;
        int next = BinaryPrimitives.ReadUInt16LittleEndian(block[2..]);
        for (int step = 0; step < 8 && next is > 2 and < 280; step++)
        {
            Block(image, proDosOrder, next, block);
            if (BinaryPrimitives.ReadUInt16LittleEndian(block) != previous) { break; }
            score++;
            previous = next;
            next = BinaryPrimitives.ReadUInt16LittleEndian(block[2..]);
        }

        return score;
    }

    /// <summary>
    ///  Scores how well an image's Pascal directory reads when the image is taken to be in an order.
    /// </summary>
    /// <param name="image">Whole tracks of 4,096 bytes, 35 or more.</param>
    /// <param name="proDosOrder">Whether to take it to be in ProDOS's sector order.</param>
    /// <returns>The links that hold up, 0 when it has none.</returns>
    internal static int PascalScore(ReadOnlySpan<byte> image, bool proDosOrder)
    {
        Span<byte> block = stackalloc byte[512];
        Block(image, proDosOrder, number: 2, block);
        int length = block[6];
        int blocks = BinaryPrimitives.ReadUInt16LittleEndian(block[14..]);
        if (BinaryPrimitives.ReadUInt16LittleEndian(block) != 0
            || BinaryPrimitives.ReadUInt16LittleEndian(block[2..]) is not (6 or 10)
            || length is < 1 or > 7
            || blocks != image.Length / 512)
        {
            return 0;
        }

        foreach (byte letter in block.Slice(7, length))
        {
            if (letter is < 0x20 or > 0x7E) { return 0; }
        }

        return 2;
    }

    // A sector by its DOS 3.3 number, from an image taken to be in an order.
    private static ReadOnlySpan<byte> DosSector(ReadOnlySpan<byte> image, bool proDosOrder, int track, int sector) =>
        Sector(image, proDosOrder, track, Physical(sector, proDosOrder: false));

    // A ProDOS block: the two sectors ProDOS numbers 2n and 2n + 1 on its track, from an image taken to be in an order.
    private static void Block(ReadOnlySpan<byte> image, bool proDosOrder, int number, Span<byte> block)
    {
        int track = number / 8;
        if ((track + 1) * TrackSize > image.Length)
        {
            block.Clear();
            return;
        }

        int first = number % 8 * 2;
        Sector(image, proDosOrder, track, Physical(first, proDosOrder: true)).CopyTo(block);
        Sector(image, proDosOrder, track, Physical(first + 1, proDosOrder: true)).CopyTo(block[256..]);
    }

    // A physical sector, from an image taken to be in an order.
    private static ReadOnlySpan<byte> Sector(ReadOnlySpan<byte> image, bool proDosOrder, int track, int physical) =>
        image.Slice((track * TrackSize) + (Logical(physical, proDosOrder) * 256), 256);

    // Where an order puts a physical sector, as SectorDiskConverter does.
    private static int Logical(int physical, bool proDosOrder) => physical == 15 ? 15 : physical * (proDosOrder ? 8 : 7) % 15;

    // The physical sector an order puts at a place.
    private static int Physical(int logical, bool proDosOrder)
    {
        for (int physical = 0; physical < 16; physical++)
        {
            if (Logical(physical, proDosOrder) == logical) { return physical; }
        }

        throw new UnreachableException();
    }
}
