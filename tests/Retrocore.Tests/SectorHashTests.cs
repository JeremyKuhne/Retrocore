// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using Retrocore.Media;
using Retrocore.Media.Floppy;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  The hash of a disk's sectors is the same in every format, and a disk that isn't all sectors has none.
/// </summary>
[TestClass]
public sealed class SectorHashTests
{
    /// <summary>
    ///  Each kind of disk that is made, with a pattern of its own in three sectors, has one hash in every format that it
    ///  converts to.
    /// </summary>
    [TestMethod]
    public void EveryFormatHasOneHash()
    {
        List<string> wrong = [];
        int same = 0;

        // One size of an IBM PC's disk tells what the others would, and one HFE, which takes seconds to lay out and read.
        foreach (NewImageKind kind in NewImage.Kinds.Where(kind => !kind.Id.StartsWith("msdos-", StringComparison.Ordinal)))
        {
            string extension = kind.Extensions[0];
            byte[] image = NewImage.Create(kind, extension);
            if (!IsDisk(image, extension)) { continue; }
            for (int back = 1; back <= 3; back++)
            {
                RawDisk disk = RawDisk.Open(image, extension);
                int index = disk.Sectors.Count - (back * 7);
                image = disk.WriteSector(index, [.. Enumerable.Range(0, disk.Sectors[index].Size).Select(at => (byte)(at + back))]);
            }

            string? hash = SectorHash.Of(image, extension);
            if (hash is null) { wrong.Add($"{kind.Id}{extension} has none"); }
            foreach (ConvertedImage other in Others(image, extension))
            {
                if (other.Image.Losses.Count != 0) { continue; }

                // Nothing in this one says that it isn't a TI-99/4A's, which has the second side's tracks in reverse.
                if (kind.Id == "cpm-model4" && other.Format == "JVC") { continue; }
                if (other.Extension.TrimStart('.') == "hfe" && kind.Id != "msdos") { continue; }
                if (SectorHash.Of(other.Image.Bytes, other.Extension) == hash)
                {
                    same++;
                    continue;
                }

                RawDisk made = RawDisk.Open(other.Image.Bytes, other.Extension);
                wrong.Add($"{kind.Id}{extension} as {other.Format} read as {made.Format}, {made.Sectors.Count} sectors");
            }
        }

        string.Join(", ", wrong).Should().BeEmpty();
        same.Should().BeGreaterThan(50);

        // An Altair's disk, or one of blocks with no file system, has one format.
        static IReadOnlyList<ConvertedImage> Others(byte[] image, string extension)
        {
            try
            {
                return ImageConverter.All(image, extension, MediaRecognizer.Read(image, extension)[0]);
            }
            catch (InvalidDataException)
            {
                return [];
            }
        }

        static bool IsDisk(byte[] image, string extension)
        {
            try
            {
                return RawDisk.Open(image, extension).Sectors.Count != 0;
            }
            catch (InvalidDataException)
            {
                return false;
            }
        }
    }

    /// <summary>
    ///  A plain image in DOS's order has its file's hash, and one in ProDOS's has the same, with a file system or without.
    /// </summary>
    [TestMethod]
    public void APlainImageHasItsFilesHash()
    {
        byte[] game = new byte[143360];
        new Random(1).NextBytes(game);
        foreach (byte[] image in (byte[][])[game, MediaVolumeTests.Dos()])
        {
            string file = Convert.ToHexStringLower(SHA256.HashData(image));
            SectorHash.Of(image, ".dsk").Should().Be(file);
            SectorHash.Of(DosDisk.ToProDosOrder(image), "po").Should().Be(file);
        }
    }

    /// <summary>
    ///  A disk with a sector that is damaged, missing, there twice or different each time has no hash.
    /// </summary>
    [TestMethod]
    public void ADiskThatIsNotAllSectorsHasNone()
    {
        FloppySector good = Sector(1);
        Hash([good, Sector(2)]).Should().NotBeNull();
        Hash([good]).Should().BeNull("a sector is missing from a track");
        Hash([good, Sector(3)]).Should().BeNull("a sector is missing between others");
        Hash([good, Sector(1)]).Should().BeNull("it is there twice");
        Hash([good, new(0, 0, 2, new byte[256], doubleDensity: true) { CrcError = true }]).Should().BeNull();
        byte[] imd = [.. "IMD 1.18\r\n\u001A"u8, 5, 0, 0, 2, 1, 1, 2, 2, 0, 2, 0];
        SectorHash.Of(imd, ".imd").Should().NotBeNull();
        imd[^2] = 0;
        SectorHash.Of(imd[..^1], ".imd").Should().BeNull("a sector has no data");
        Hash([good, Sector(2)], cylinder: 3).Should().BeNull("tracks are missing between");

        byte[] d64 = new byte[174848 + 683];
        d64.AsSpan(174848).Fill(1);
        SectorHash.Of(d64, "d64").Should().NotBeNull();
        d64[^1] = 5;
        SectorHash.Of(d64, "d64").Should().BeNull();

        byte[] woz = ImageConverter.Convert(MediaVolumeTests.Dos(), ".dsk", MediaRecognizer.Read(MediaVolumeTests.Dos(), ".dsk")[0], "WOZ").Image.Bytes;
        SectorHash.Of(woz, "woz").Should().NotBeNull();
        SectorHash.Of(LibraryTests.Woz(1, 48, meta: null), "woz").Should().BeNull("it has no tracks");

        // The TMAP chunk's data is at 88, a byte for each quarter track. The checksum at 8 isn't checked when it is 0.
        woz.AsSpan(8, 4).Clear();

        // A copy of track 20 at 20.5 is only what the head reads there, and track 10's data there is another track.
        byte[] half = [.. woz];
        half[88 + (20 * 4) + 2] = half[88 + (20 * 4)];
        SectorHash.Of(half, "woz").Should().NotBeNull();
        half[88 + (20 * 4) + 2] = half[88 + (10 * 4)];
        SectorHash.Of(half, "woz").Should().BeNull("a half track has data of its own");

        woz.AsSpan(88 + (20 * 4) - 1, 3).Fill(0xFF);
        SectorHash.Of(woz, "woz").Should().BeNull("track 20 has no sectors");

        byte[] atr = NewImage.Create(NewImage.Kinds.First(kind => kind.Extensions.Contains(".atr")), ".atr");
        SectorHash.Of(atr, "atr").Should().NotBeNull();
        SectorHash.Of(atr[..^1280], "atr").Should().BeNull("it is cut short");

        static FloppySector Sector(byte number) => new(0, 0, number, new byte[256], doubleDensity: true);

        static string? Hash(FloppySector[] second, int cylinder = 1)
        {
            FloppyDisk disk = new();
            disk.Add(0, 0, Sector(1));
            disk.Add(0, 0, Sector(2));
            foreach (FloppySector sector in second) { disk.Add(cylinder, 0, sector); }
            return SectorHash.Of(ImdFormat.Encode(disk).Bytes, ".imd");
        }
    }

    /// <summary>
    ///  An Acorn image that ends after its last file is the same disk as the whole one.
    /// </summary>
    /// <param name="extension">The image's extension.</param>
    [TestMethod]
    [DataRow(".ssd")]
    [DataRow(".dsd")]
    public void ATrimmedAcornImageIsTheWholeDisk(string extension)
    {
        byte[] whole = NewImage.Create(NewImage.Kinds.First(kind => kind.Extensions.Contains(extension)), extension);

        // A new one is filled with what the drive formats with.
        whole.AsSpan(8192).Clear();
        SectorHash.Of(whole, extension).Should().Be(Convert.ToHexStringLower(SHA256.HashData(whole)));
        SectorHash.Of(whole[..8192], extension).Should().Be(SectorHash.Of(whole, extension));
    }

    /// <summary>
    ///  What is no disk has none, whatever its length.
    /// </summary>
    /// <param name="extension">The file's extension.</param>
    [TestMethod]
    [DataRow(".rom")]
    [DataRow(".bin")]
    [DataRow(".cas")]
    [DataRow(".wav")]
    [DataRow(".raw")]
    [DataRow("")]
    public void WhatIsNoDiskHasNone(string extension)
    {
        SectorHash.Of(new byte[16384], extension).Should().BeNull();
        SectorHash.Of([], ".dsk").Should().BeNull();
    }
}
