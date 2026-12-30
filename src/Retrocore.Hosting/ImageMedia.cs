// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Collections.Concurrent;
using Retrocore.Hosting.Catalog;

namespace Retrocore.Hosting;

/// <summary>
///  Tells what images are of: a tape, or which size of disk.
/// </summary>
internal static class ImageMedia
{
    // The largest floppy disk here holds 1.44 MB; a file can have a header too.
    private const long LargestFloppy = 1_600_000;

    // What was read, by the file and when it changed, so that each is read once.
    private static readonly ConcurrentDictionary<(string Path, long Length, DateTime Written), ImageMedium> s_read = new();

    /// <summary>
    ///  Tells what an image is of by its name and length, without reading it.
    /// </summary>
    /// <param name="path">The image.</param>
    /// <param name="medium">What it is of, when that is known.</param>
    /// <returns>False when only what it holds could tell, so <see cref="Read"/> may.</returns>
    internal static bool TryKnow(string path, out ImageMedium medium)
    {
        long length;
        try
        {
            FileInfo file = new(path);
            medium = ImageMedium.Unknown;
            if (!file.Exists) { return true; }
            length = file.Length;
            if (s_read.TryGetValue((path, length, file.LastWriteTimeUtc), out medium)) { return true; }
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            medium = ImageMedium.Unknown;
            return true;
        }

        ImageMedium? known = PackedImage.IsCompressed(path) ? KnownByName(KindOf(path)) : Known(KindOf(path), length);
        medium = known ?? ImageMedium.Unknown;
        return known is not null;
    }

    /// <summary>
    ///  Tells what an image is of, reading it when its name and length don't say. Not for the UI thread.
    /// </summary>
    /// <param name="path">The image.</param>
    /// <returns>What it is of.</returns>
    internal static ImageMedium Read(string path)
    {
        if (TryKnow(path, out ImageMedium known)) { return known; }
        try
        {
            // One whose bytes are in the cloud only is not fetched for this.
            FileInfo file = new(path);
            if ((file.Attributes & MediaLibrary.InTheCloud) != 0) { return ImageMedium.Unknown; }
            ImageMedium? unpacked = PackedImage.IsCompressed(path) ? Known(KindOf(path), PackedImage.LengthOf(path) ?? 0) : null;
            return s_read[(path, file.Length, file.LastWriteTimeUtc)] = unpacked ?? Held(path);
        }
        catch (Exception exception) when (exception is IOException
            or UnauthorizedAccessException
            or InvalidDataException
            or NotSupportedException)
        {
            return ImageMedium.Unknown;
        }
    }

    /// <summary>
    ///  Names what an image is of, for the VS Code extension's icons.
    /// </summary>
    /// <param name="path">The image.</param>
    /// <param name="reads">Whether to read the image when its name and length don't say.</param>
    /// <returns>
    ///  <c>disk525</c>, <c>disk35</c>, <c>disk8</c>, <c>tape</c>, <c>cartridge</c> or <c>hardDisk</c>, or null when it
    ///  isn't known.
    /// </returns>
    internal static string? Named(string path, bool reads)
    {
        ImageMedium medium = ImageMedium.Unknown;
        if (reads) { medium = Read(path); }
        else if (TryKnow(path, out ImageMedium known)) { medium = known; }
        return medium switch
        {
            ImageMedium.Disk525 => "disk525",
            ImageMedium.Disk35 => "disk35",
            ImageMedium.Disk8 => "disk8",
            ImageMedium.Tape => "tape",
            ImageMedium.Cartridge => "cartridge",
            ImageMedium.HardDisk => "hardDisk",
            _ => null
        };
    }

    /// <summary>
    ///  Tells what an image is of by its extension and length.
    /// </summary>
    /// <param name="extension">The extension, in lower case without the dot.</param>
    /// <param name="length">The file's length.</param>
    /// <returns>What it is of, or null when what it holds has to say.</returns>
    internal static ImageMedium? Known(string extension, long length) => (extension, length) switch
    {
        ("d64" or "g64" or "d71" or "g71" or "d67" or "nib" or "nbz" or "atr" or "xfd" or "atx", _) => ImageMedium.Disk525,
        ("ssd" or "dsd" or "vdk" or "jvc" or "jv1" or "d13" or "nsi", _) => ImageMedium.Disk525,
        ("st" or "msa" or "stx" or "ipf" or "moof" or "dc42" or "image" or "d81" or "pdd1" or "pdd2", _) => ImageMedium.Disk35,
        ("cas" or "wav" or "tap" or "t64" or "uef" or "tzx" or "cdt" or "ddp", _) => ImageMedium.Tape,
        ("crt" or "car" or "ccc" or "dgn" or "rom" or "col" or "rpk", _) => ImageMedium.Cartridge,
        ("a0" or "b0" or "20" or "40" or "60" or "70", _) => ImageMedium.Cartridge,
        ("hdv" or "hda" or "chd", _) => ImageMedium.HardDisk,

        // An 88-DCDD's disk and an 88-MDS's, with and without the bytes some images end with.
        ("dsk", 337_568 or 337_664) => ImageMedium.Disk8,
        ("dsk", 76_720 or 76_800) => ImageMedium.Disk525,

        // IBM's 3740 format, 77 tracks of 26 sectors.
        ("dsk" or "img", 256_256) => ImageMedium.Disk8,

        // Apple's 5.25-inch disks, of 16 or 13 sectors, and the sizes of 3.5-inch ones that no 5.25-inch disk has.
        ("dsk" or "do" or "po", 143_360 or 116_480) => ImageMedium.Disk525,
        ("po", 409_600 or 819_200) => ImageMedium.Disk35,
        ("dsk" or "do" or "po" or "img" or "ima", 737_280 or 1_474_560) => ImageMedium.Disk35,

        // An IBM PC's disks, up to 360K, and an AT's.
        ("img" or "ima", 163_840 or 184_320 or 327_680 or 368_640 or 1_228_800) => ImageMedium.Disk525,
        ("po" or "2mg", > LargestFloppy) => ImageMedium.HardDisk,
        ("2mg", >= 400_000) => ImageMedium.Disk35,
        ("2mg", _) => ImageMedium.Disk525,

        // Those that hold a disk of any size.
        ("dsk" or "do" or "po" or "img" or "ima" or "woz" or "a2r" or "scp" or "raw" or "hfe" or "imd" or "dmk" or "jv3" or "td0", _) => null,
        _ => ImageMedium.Unknown
    };

    // A compressed file's length is not its image's, so only a kind that is the same at any length is known.
    private static ImageMedium? KnownByName(string extension) =>
        Known(extension, 0) is { } known && known == Known(extension, long.MaxValue) ? known : null;

    // The extension, of a compressed image that of the image in it.
    private static string KindOf(string path) => StartFile.Extension(PackedImage.PlainPath(path));

    // What it holds says: a capture's header, or the machine it is most likely for.
    private static ImageMedium Held(string path)
    {
        string extension = KindOf(path);
        if (extension is "woz" or "a2r")
        {
            using Stream file = PackedImage.IsCompressed(path)
                ? new MemoryStream(PackedImage.ReadFile(path).Bytes)
                : new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete);

            byte[] start = new byte[64];
            int read = file.ReadAtLeast(start, start.Length, throwOnEndOfStream: false);

            // The INFO chunk's disk type, after the chunk's version, and in an A2R file after its creator too.
            return read < start.Length ? ImageMedium.Unknown : start[extension == "woz" ? 21 : 49] switch
            {
                1 or 3 or 4 => ImageMedium.Disk525,
                2 or 5 or 7 or 8 => ImageMedium.Disk35,
                6 => ImageMedium.Disk8,
                _ => ImageMedium.Unknown
            };
        }

        if (StartFile.Best(path) is not { } best) { return ImageMedium.Unknown; }
        return best.Kind switch
        {
            StartKind.Disk => DiskOf(best.Machine.Id),
            StartKind.HardDisk => ImageMedium.HardDisk,
            StartKind.Tape => ImageMedium.Tape,
            StartKind.Cartridge => ImageMedium.Cartridge,
            _ => ImageMedium.Unknown
        };
    }

    // The disks of the machine that a disk is most likely for, whose size of drive its contents chose it by.
    private static ImageMedium DiskOf(string machine) => machine switch
    {
        "imsai" or "trs80-model2" => ImageMedium.Disk8,
        "apple2gs" or "macplus" or "macsefdhd" or "lisa" or "atarist" or "msx" or "tandy1000" => ImageMedium.Disk35,
        "trs80-model100" or "tandy102" or "cpc6128" or "spectrumplus3" => ImageMedium.Disk35,

        // Its two sizes of disk are told by their length, and this one isn't either's.
        "altair" => ImageMedium.Unknown,
        _ => ImageMedium.Disk525
    };
}
