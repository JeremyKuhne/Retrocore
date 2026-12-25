// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  The sectors of every format of disk image are read and written, with a file system or without, and disks are
///  formatted again.
/// </summary>
[TestClass]
public sealed class RawDiskTests
{
    // An HFE takes seconds to lay out and read, and one size of an IBM PC's disk tells what the others would.
    private static IEnumerable<string> Extensions(NewImageKind kind) =>
        kind.Extensions.Where(extension => extension != ".hfe" || !kind.Id.StartsWith("msdos-", StringComparison.Ordinal));

    /// <summary>
    ///  A sector of each format is written, reads back, and is all that changed. The first, one in the middle and the last
    ///  are.
    /// </summary>
    [TestMethod]
    public void EveryFormatsSectorsAreWritten()
    {
        foreach (NewImageKind kind in NewImage.Kinds)
        {
            foreach (string extension in Extensions(kind))
            {
                string which = $"{kind.Id}{extension}";
                byte[] image = NewImage.Create(kind, extension);
                RawDisk disk = RawDisk.Open(image, extension);
                disk.CanWrite.Should().BeTrue(which);
                disk.Sectors.Select(sector => sector.Address).Distinct().Should().HaveCount(disk.Sectors.Count, which);
                foreach (int index in (int[])[0, disk.Sectors.Count / 2, disk.Sectors.Count - 1])
                {
                    byte[] contents = [.. Enumerable.Range(0, disk.Sectors[index].Size).Select(at => (byte)(at * 7))];
                    byte[] changed = disk.WriteSector(index, contents);
                    MediaReading same = new(disk.Format, [], []);
                    RawDisk again = RawDisk.Open(changed, extension, same);
                    again.Sectors.Should().Equal(disk.Sectors, which);
                    disk.Find(disk.Sectors[index].Address).Should().Be(index);
                    int step = Math.Max(1, disk.Sectors.Count / 2000);
                    for (int other = index % step; other < disk.Sectors.Count; other += step)
                    {
                        byte[] expected = other == index ? contents : disk.ReadSector(other);
                        again.ReadSector(other).AsSpan().SequenceEqual(expected).Should().BeTrue($"{which}, {again.NameOf(other)}");
                    }
                }
            }
        }
    }

    /// <summary>
    ///  A sector's address and name have the track, side and number that the disk's own system gives it.
    /// </summary>
    /// <param name="kind">The kind of disk.</param>
    /// <param name="extension">The image's extension.</param>
    /// <param name="last">The last sector's address.</param>
    /// <param name="name">Its name.</param>
    [TestMethod]
    [DataRow("dos33", ".dsk", "34/15", "track 34, sector 15")]
    [DataRow("dos33", ".po", "34/15", "track 34, sector 15")]
    [DataRow("dos33", ".woz", "34/15", "track 34, sector 15")]
    [DataRow("dos32", ".d13", "34/12", "track 34, sector 12")]
    [DataRow("commodore", ".d64", "35/16", "track 35, sector 16")]
    [DataRow("commodore", ".g64", "35/16", "track 35, sector 16")]
    [DataRow("commodore-1571", ".g71", "70/16", "track 70, sector 16")]
    [DataRow("rsdos", ".dsk", "34/18", "track 34, sector 18")]
    [DataRow("cpm-altair", ".dsk", "76/31", "track 76, sector 31")]
    [DataRow("cpm-altair-minidisk", ".dsk", "34/15", "track 34, sector 15")]
    [DataRow("cpm-kaypro4", ".img", "39/1/19", "track 39, side 1, sector 19")]
    [DataRow("acorn", ".dsd", "79/1/9", "track 79, side 1, sector 9")]
    [DataRow("atari-double", ".atr", "720", "sector 720")]
    [DataRow("adam", ".ddp", "255", "block 255")]
    [DataRow("adam", ".dsk", "39/8", "track 39, sector 8")]
    [DataRow("alto", ".dsk", "4871", "page 4871")]
    [DataRow("mac800", ".dc42", "1599", "block 1599")]
    [DataRow("atarist", ".st", "79/1/9", "track 79, side 1, sector 9")]
    public void SectorsHaveTheirSystemsNumbers(string kind, string extension, string last, string name)
    {
        RawDisk disk = RawDisk.Open(NewImage.Create(Kind(kind), extension), extension);
        disk.Sectors[^1].Address.Should().Be(last);
        disk.NameOf(disk.Sectors.Count - 1).Should().Be(name);
        disk.Find("999/9/9").Should().Be(-1);
    }

    /// <summary>
    ///  A file system's own sectors have the numbers that its map gives them, with the same bytes.
    /// </summary>
    [TestMethod]
    public void MatchesTheVolumesOwnSectors()
    {
        foreach (string id in (string[])["dos33", "commodore", "rsdos"])
        {
            string extension = Kind(id).Extensions[0];
            byte[] image = NewImage.Create(Kind(id), extension);
            image = ((IEditableVolume)MediaRecognizer.Read(image, extension)[0].Volumes[0]).Write("HELLO", new byte[2000]);
            ISectorVolume volume = (ISectorVolume)MediaRecognizer.Read(image, extension)[0].Volumes[0];
            RawDisk disk = RawDisk.Open(image, extension);
            SectorMap map = volume.Map();
            for (int index = 0; index < map.Sectors.Count; index += 7)
            {
                disk.NameOf(index).Should().Be(map.NameOf(index));
                disk.ReadSector(index).Should().Equal(volume.ReadSector(index));
            }
        }
    }

    /// <summary>
    ///  A disk with sectors of several sizes, two of one number, a bad checksum and a missing track shows as it is, and a
    ///  sector that is written is good again.
    /// </summary>
    [TestMethod]
    public void ShowsAnOddDiskAsItIs()
    {
        FloppyDisk odd = new();
        odd.Add(0, 0, new(0, 0, 9, new byte[128], doubleDensity: true));
        odd.Add(0, 0, new(0, 0, 3, Filled(1024, 1), doubleDensity: true));
        odd.Add(2, 1, new(2, 1, 1, Filled(256, 2), doubleDensity: true));
        odd.Write(odd.Track(2, 1)[0], Filled(256, 3), 0xFB, crcError: true);
        byte[] image = DmkFormat.Write(odd);
        RawDisk disk = RawDisk.Open(image, ".dmk");
        disk.Sectors.Select(sector => (sector.Address, sector.Size, sector.Problem)).Should().Equal(
            ("0/0/3", 1024, null),
            ("0/0/9", 128, null),
            ("2/1/1", 256, "Its checksum is bad."));

        SectorMap map = disk.Map();
        map.Tracks.Should().Be(2);
        map.NameOf(2).Should().Be("track 2, side 1, sector 1");
        map.Sectors.Select(use => use.Kind).Should().OnlyContain(kind => kind == SectorKind.Blank);
        map.Sectors[2].Problem.Should().Be("Its checksum is bad.");

        disk = RawDisk.Open(disk.WriteSector(2, [.. Enumerable.Range(0, 256).Select(value => (byte)value)]), ".dmk");
        disk.Sectors[2].Problem.Should().BeNull();
        disk.Map().Sectors[2].Kind.Should().Be(SectorKind.Written);
        disk.ReadSector(0).Should().Equal(Filled(1024, 1));
        disk.Invoking(whole => whole.WriteSector(0, new byte[256])).Should().Throw<ArgumentException>().WithMessage("*1024 bytes, not 256*");
    }

    /// <summary>
    ///  A sector that an image's error code marks damaged is good once it is written.
    /// </summary>
    [TestMethod]
    public void WritingAMarkedSectorClearsItsCode()
    {
        byte[] codes = new byte[683];
        Array.Fill(codes, (byte)1);
        codes[21] = 5;
        RawDisk disk = RawDisk.Open([.. NewImage.Create(Kind("commodore"), ".d64"), .. codes], ".d64");
        disk.Sectors.Single(sector => sector.Problem is not null).Address.Should().Be("2/0");
        byte[] mended = disk.WriteSector(21, disk.ReadSector(21));
        RawDisk.Open(mended, ".d64").Sectors[21].Problem.Should().BeNull();
        mended.AsSpan(174848).ToArray().Should().OnlyContain(code => code == 1);
    }

    /// <summary>
    ///  Zeros are written on a sector that did not read, though it has none to compare them with.
    /// </summary>
    /// <param name="id">The kind of disk.</param>
    /// <param name="extension">The image's extension.</param>
    [TestMethod]
    [DataRow("dos33", ".woz")]
    [DataRow("commodore", ".g64")]
    [DataRow("commodore-1571", ".g71")]
    public void WritesZerosOnASectorThatDoesNotRead(string id, string extension)
    {
        byte[] image = NewImage.Create(Kind(id), extension);
        RawDisk whole = RawDisk.Open(image, extension);

        // A changed sector tells where its data is on the track. One wrong bit there spoils it.
        byte[] other = whole.WriteSector(3, Filled(256, 0x55));
        int at = Enumerable.Range(0x100, image.Length - 0x100).First(place => image[place] != other[place]);
        image[at + 100] ^= 0x10;

        // A WOZ with a checksum of zero has none to check.
        if (extension == ".woz") { image.AsSpan(8, 4).Clear(); }
        RawDisk bad = RawDisk.Open(image, extension);
        bad.Sectors[3].HasData.Should().BeFalse();
        RawDisk mended = RawDisk.Open(bad.WriteSector(3, new byte[256]), extension);
        mended.Sectors[3].HasData.Should().BeTrue();
        mended.ReadSector(3).Should().Equal(new byte[256]);
    }

    /// <summary>
    ///  A disk with a track that does not read is still a disk of its size, and formatting mends it.
    /// </summary>
    [TestMethod]
    public void FormatsADiskWithALostTrack()
    {
        byte[] woz = NewImage.Create(Kind("dos33"), ".woz");
        woz.AsSpan(8, 4).Clear();

        // Track 3 and the quarter tracks beside it, in the map at 88.
        woz.AsSpan(88 + 11, 3).Fill(0xFF);
        RawDisk.Open(woz, ".woz").Sectors.Should().HaveCount(34 * 16);
        RawDisk.Open(ImageFormatter.Format(woz, ".woz", Kind("prodos")), ".woz").Sectors.Should().HaveCount(560);

        // Noise past the last track makes the disk no larger.
        woz[88 + 140] = woz[88];
        ImageFormatter.Kinds(woz, ".woz").Should().Contain(Kind("dos33"));

        FloppyDisk floppy = FloppyChanges.Read(NewImage.Create(Kind("lsdos"), ".dmk"), "DMK");
        FloppyDisk holed = new();
        foreach ((int cylinder, int side, IReadOnlyList<FloppySector> track) in floppy.Tracks().Where(track => track.Cylinder is not (9 or 39)))
        {
            foreach (FloppySector sector in track) { holed.Add(cylinder, side, sector); }
        }

        ImageFormatter.Kinds(DmkFormat.Write(holed), ".dmk").Should().Contain(Kind("lsdos"));
    }

    /// <summary>
    ///  An <c>.hdv</c> image of a 5.25-inch disk is in ProDOS's order, also with no file system.
    /// </summary>
    [TestMethod]
    public void ReadsAnHdvInProDosOrder()
    {
        byte[] image = new byte[143360];
        image[256] = 1;
        RawDisk disk = RawDisk.Open(image, ".hdv");
        disk.ReadSector(disk.Find("0/14"))[0].Should().Be(1);
    }

    /// <summary>
    ///  Images in formats that no kind of disk is made in are not formatted.
    /// </summary>
    [TestMethod]
    public void DoesNotFormatWhatItDoesNotMake()
    {
        // 35 tracks on both sides.
        byte[] disk = [.. NewImage.Create(Kind("rsdos"), ".dsk"), .. new byte[35 * 18 * 256]];
        byte[] vdk = [.. "dk"u8, 12, 0, 0x10, 0x10, 0, 0, 35, 2, 0, 0, .. disk];
        ImageFormatter.Kinds(vdk, ".vdk").Should().BeEmpty();
    }

    /// <summary>
    ///  Writing all of a sector with a bad checksum makes it a good one, in each format that keeps such sectors.
    /// </summary>
    /// <param name="extension">The image's extension.</param>
    [TestMethod]
    [DataRow(".dmk")]
    [DataRow(".jv3")]
    [DataRow(".imd")]
    public void WritingABadSectorMendsIt(string extension)
    {
        byte[] whole = NewImage.Create(Kind("lsdos"), extension);
        FloppyDisk disk = FloppyChanges.Read(whole, extension[1..].ToUpperInvariant());
        disk.Write(disk.Track(5, 0)[3], new byte[256], 0xFB, crcError: true);
        byte[] image = extension switch
        {
            ".dmk" => DmkFormat.Write(disk),
            ".jv3" => Jv3Format.Write(disk),
            _ => ImdFormat.Encode(disk).Bytes
        };

        RawDisk bad = RawDisk.Open(image, extension);
        int index = Enumerable.Range(0, bad.Sectors.Count).Single(sector => bad.Sectors[sector].Problem is not null);

        // The same bytes mend it too: it is their checksum that is wrong.
        RawDisk mended = RawDisk.Open(bad.WriteSector(index, bad.ReadSector(index)), extension);
        mended.Sectors.Select(sector => sector.Problem).Should().OnlyContain(problem => string.IsNullOrEmpty(problem));
        mended.ReadSector(index).Should().Equal(bad.ReadSector(index));
    }

    /// <summary>
    ///  A WOZ image of 13 sectors a track takes changes, but not when it is write-protected.
    /// </summary>
    [TestMethod]
    public void ThirteenSectorWozIsWritten()
    {
        byte[] sectors = NewImage.Create(Kind("dos32"), ".d13");
        byte[] image = ImageConverter.Convert(sectors, ".d13", MediaRecognizer.Read(sectors, ".d13")[0], "woz").Image.Bytes;
        RawDisk disk = RawDisk.Open(image, ".woz");
        disk.Sectors[^1].Address.Should().Be("34/12");
        byte[] contents = [.. Enumerable.Range(0, 256).Select(value => (byte)~value)];
        byte[] written = disk.WriteSector(disk.Sectors.Count - 1, contents);
        written.Should().HaveCount(image.Length);
        RawDisk.Open(written, ".woz").ReadSector(disk.Sectors.Count - 1).Should().Equal(contents);
        RawDisk.Open(written, ".woz").ReadSector(0).Should().Equal(disk.ReadSector(0));

        // The byte of the INFO chunk that says the disk is write-protected, in a file without a checksum.
        image[22] = 1;
        image.AsSpan(8, 4).Clear();
        RawDisk protectedDisk = RawDisk.Open(image, ".woz");
        protectedDisk.Invoking(whole => whole.WriteSector(0, contents)).Should().Throw<IOException>().WithMessage("*write-protected*");
    }

    /// <summary>
    ///  An image that no file system reads in shows by its extension and size; one that is no whole number of sectors, or
    ///  a tape, is refused.
    /// </summary>
    /// <param name="extension">The image's extension.</param>
    /// <param name="length">Its length.</param>
    /// <param name="format">The format it is taken as.</param>
    /// <param name="last">Its last sector.</param>
    [TestMethod]
    [DataRow(".dsk", 143360, "DOS order", "34/15")]
    [DataRow(".po", 143360, "ProDOS order", "34/15")]
    [DataRow(".d71", 349696, "D71", "70/16")]
    [DataRow(".d67", 176640, "D67", "35/16")]
    [DataRow(".ssd", 102400, "SSD", "39/9")]
    [DataRow(".xfd", 92160, "XFD", "720")]
    [DataRow(".hda", 1024 * 1024, "Sectors", "2047")]
    public void AnImageWithNoFileSystemHasSectors(string extension, int length, string format, string last)
    {
        RawDisk disk = RawDisk.Open(new byte[length], extension);
        disk.Format.Should().Be(format);
        disk.Sectors[^1].Address.Should().Be(last);
        disk.Capacity.Should().Be(length);
    }

    /// <summary>
    ///  What has no sectors is refused, with the reason.
    /// </summary>
    [TestMethod]
    public void RefusesWhatHasNoSectors()
    {
        FluentActions.Invoking(() => RawDisk.Open(new byte[1000], ".dsk")).Should().Throw<InvalidDataException>().WithMessage("*not whole sectors*");
        FluentActions.Invoking(() => RawDisk.Open(new byte[1000], ".cas")).Should().Throw<InvalidDataException>().WithMessage("*tape*");
    }

    /// <summary>
    ///  A disk with nothing written on it has no sectors, and is formatted as any kind that its format has.
    /// </summary>
    [TestMethod]
    public void UnformattedDisksAreFormatted()
    {
        foreach (NewImageKind blank in NewImage.Unformatted.Where(kind => kind.Id is not ("blank-blocks" or "blank-profile")))
        {
            string extension = blank.Extensions[0];
            byte[] image = NewImage.Create(blank, extension);
            RawDisk.Open(image, extension).Sectors.Should().BeEmpty();
            IReadOnlyList<NewImageKind> kinds = ImageFormatter.Kinds(image, extension);
            kinds.Should().NotBeEmpty(blank.Id);
            foreach (NewImageKind kind in kinds)
            {
                byte[] formatted = ImageFormatter.Format(image, extension, kind);
                MediaRecognizer.Read(formatted, extension)[0].Volumes.Should().NotBeEmpty($"{blank.Id} as {kind.Id}");
            }

            FluentActions.Invoking(() => ImageFormatter.Format(image, extension)).Should().Throw<ArgumentException>().WithMessage("*Say what kind*");
        }
    }

    /// <summary>
    ///  A disk of any kind is formatted as what it is, in its own format, and its files are gone.
    /// </summary>
    [TestMethod]
    public void EveryKindIsFormattedAsItself()
    {
        foreach (NewImageKind kind in NewImage.Kinds.Where(kind => kind.Id != "alto"))
        {
            foreach (string extension in Extensions(kind))
            {
                string which = $"{kind.Id}{extension}";
                byte[] image = NewImage.Create(kind, extension, kind.LongestName == 0 ? null : "WORK");
                IEditableVolume volume = (IEditableVolume)MediaRecognizer.Read(image, extension)[0].Volumes[0];
                byte[] used = volume.Write(volume.FitName("HELLO"), new byte[1000]);
                byte[] formatted = ImageFormatter.Format(used, extension);
                IMediaVolume empty = MediaRecognizer.Read(formatted, extension)[0].Volumes[0];
                (empty.FileSystem, empty.Space).Should().Be((volume.FileSystem, volume.Space), which);
                if (kind.LongestName != 0) { empty.Name.Should().Be("WORK", which); }
                long capacity = RawDisk.Open(image, extension).Capacity;
                RawDisk.Open(formatted, extension).Capacity.Should().Be(capacity, $"{kind.Id}{extension}");
            }
        }
    }

    /// <summary>
    ///  A disk is formatted for another system of its size, and refused for one of another size or when it is locked.
    /// </summary>
    [TestMethod]
    public void FormatsForAnotherSystem()
    {
        byte[] image = NewImage.Create(Kind("dos33"), ".po");
        byte[] formatted = ImageFormatter.Format(image, ".po", Kind("prodos"), "NEW");
        MediaRecognizer.Read(formatted, ".po")[0].Volumes[0].Should().Match<IMediaVolume>(volume => volume.FileSystem == "ProDOS" && volume.Name == "NEW");
        ImageFormatter.Kinds(image, ".po").Select(kind => kind.Id).Should().Equal("dos33", "prodos", "pascal", "cpm-softcard");

        // One that has the size but not the image's extension does not fit.
        ImageFormatter.Kinds(NewImage.Create(Kind("atarist"), ".st"), ".st").Should().Equal(Kind("atarist"));
        FluentActions.Invoking(() => ImageFormatter.Format(image, ".po", Kind("ldos"))).Should().Throw<ArgumentException>().WithMessage("*does not have this image's format*");

        byte[] locked = NewImage.Create(Kind("prodos"), ".2mg");
        locked[0x13] |= 0x80;
        FluentActions.Invoking(() => ImageFormatter.Format(locked, ".2mg")).Should().Throw<IOException>().WithMessage("*locked*");
    }

    /// <summary>
    ///  A hard disk of empty blocks keeps its size as it is formatted.
    /// </summary>
    [TestMethod]
    public void HardDisksKeepTheirSize()
    {
        byte[] image = NewImage.Create(NewImage.Unformatted.Single(kind => kind.Id == "blank-blocks"), ".hdv", kilobytes: 5000);
        image.Should().HaveCount(5000 * 1024).And.OnlyContain(value => value == 0);
        byte[] formatted = ImageFormatter.Format(image, ".hdv", Kind("prodos"), "HARD");
        MediaRecognizer.Read(formatted, ".hdv")[0].Volumes[0].Space?.Total.Should().Be(10_000);
        ImageFormatter.Format(formatted, ".hdv").Should().HaveCount(image.Length);
    }

    private static byte[] Filled(int length, byte value)
    {
        byte[] bytes = new byte[length];
        bytes.AsSpan().Fill(value);
        return bytes;
    }

    private static NewImageKind Kind(string id) => NewImage.Kinds.Single(kind => kind.Id == id);
}
