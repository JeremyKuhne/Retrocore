// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using Retrocore.Media.Acorn;
using Retrocore.Media.Commodore;
using Retrocore.Media.Floppy;

namespace Retrocore.Media.Volumes;

/// <summary>
///  The SHA-256 of a disk's sectors, by which the same disk is known in any format: a WOZ, a <c>.dsk</c> in DOS's order and a
///  <c>.po</c> in ProDOS's have one hash.
/// </summary>
/// <remarks>
///  <para>
///   It is of the sectors' contents alone, one after another in the order that <see cref="RawDisk"/> has them: by track, side
///   and number, an Apple's by DOS's numbers, and a disk of blocks by theirs. So a plain image of a whole disk in that order has
///   the hash of its file. What else an image keeps isn't in it, such as a title, the gaps between the sectors or a Macintosh sector's tags.
///  </para>
///  <para>
///   A disk with a sector that is damaged or missing, that reads differently each time or that is twice on a track has none, nor
///   does one with a track that has none: the sectors aren't all of such a disk, as often on one with copy protection.
///  </para>
///  <para>
///   An Atari's double-density disk has another hash as an ATR than as an ATX or a flux image: its first three sectors have
///   128 bytes in the ATR, as the drive sends them, and can have 256 on the disk.
///  </para>
/// </remarks>
public static class SectorHash
{
    // The extensions of disks. An image that no file system reads in is a disk only by its extension.
    private static readonly HashSet<string> s_disks =
    [
        "2MG", "A2R", "ADF", "ADL", "ATR", "ATX", "BXY", "CHD", "D13", "D64", "D67", "D71", "D80", "D81", "D82", "DC42", "DMK", "DO",
        "DSD", "DSK", "DSK300", "DSK44", "DSK80", "G64", "G71", "HDA", "HDV", "HFE", "IMA", "IMAGE", "IMD", "IMG", "IPF", "JV1", "JV3",
        "JVC", "MOOF", "MSA", "NBZ", "NIB", "NSI", "OS9", "PDD1", "PDD2", "PO", "SCP", "SDK", "SHK", "SSD", "ST", "STX", "TD0", "VDK",
        "WOZ", "XFD"
    ];

    /// <summary>
    ///  Gets the hash of a disk's sectors.
    /// </summary>
    /// <param name="image">The image's bytes, which are not changed.</param>
    /// <param name="extension">Its file's extension, with or without the dot, or null.</param>
    /// <returns>
    ///  The hash, in lower-case hexadecimal; or null for a disk whose sectors aren't all of it, a tape, a cartridge, a
    ///  <c>.raw</c> file, which has one track of a KryoFlux capture, or an image that doesn't read.
    /// </returns>
    public static string? Of(byte[] image, string? extension)
    {
        ArgumentNullException.ThrowIfNull(image);
        string kind = (extension ?? "").TrimStart('.').ToUpperInvariant();
        if (kind == "RAW" || image.Length == 0) { return null; }
        try
        {
            MediaReading reading = MediaRecognizer.Read(image, extension)[0];
            bool isNamed = reading.Volumes.Count == 0 && (reading.Format == kind || kind.Length == 0);
            if (reading.Format == "DDP") { return null; }
            if (isNamed && !s_disks.Contains(kind)) { return null; }
            RawDisk disk = RawDisk.Open(image, extension, reading);
            if (disk.LeavesOut || !IsWhole(disk.Sectors)) { return null; }

            // A D81 has the 256-byte halves of its disk's sectors in the order that the 1581 numbers them, with the second side first.
            // The other formats have the sectors.
            // An SSD or DSD can end before the disk does, where the rest is zeros in the others.
            FloppyDisk? whole = disk.Format switch
            {
                D81Format.Name => D81Format.Read(image),
                "SSD" or "DSD" => AcornDiskImage.Read(image, disk.Format == "DSD"),
                _ => null
            };

            return Hash(whole is null ? disk : RawDisk.Open(ImdFormat.Encode(whole).Bytes, "IMD"));
        }
        catch (Exception exception) when (exception is InvalidDataException or NotSupportedException or ArgumentException or IndexOutOfRangeException)
        {
            return null;
        }
    }

    // Whether every sector reads, once and the same each time.
    private static bool IsWhole(IReadOnlyList<RawSector> sectors)
    {
        foreach (RawSector sector in sectors)
        {
            if (sector.Problem is not null || !sector.HasData || sector.IsWeak || sector.Copy != 1) { return false; }
        }

        return sectors.Count != 0;
    }

    private static string Hash(RawDisk disk)
    {
        using IncrementalHash hash = IncrementalHash.CreateHash(HashAlgorithmName.SHA256);
        for (int index = 0; index < disk.Sectors.Count; index++) { hash.AppendData(disk.ReadSector(index)); }
        return Convert.ToHexStringLower(hash.GetHashAndReset());
    }
}
