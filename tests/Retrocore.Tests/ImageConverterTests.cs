// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media;
using Retrocore.Media.Acorn;
using Retrocore.Media.Atari;
using Retrocore.Media.Commodore;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  A disk image converted to another format holds the same disk, or says what it lost.
/// </summary>
[TestClass]
public sealed class ImageConverterTests
{
    /// <summary>
    ///  Every disk that Retrocore makes, in each format it is made in, reads the same from every format said to hold all
    ///  of it, and converts back to the same bytes.
    /// </summary>
    [TestMethod]
    public void LosslessConversionsConvertBack()
    {
        int converted = 0;
        foreach (NewImageKind kind in NewImage.Kinds)
        {
            foreach (string extension in kind.Extensions)
            {
                MediaReading empty = MediaRecognizer.Read(NewImage.Create(kind, extension, name: null), extension)[0];
                IEditableVolume volume = empty.Volumes[0].Should().BeAssignableTo<IEditableVolume>().Subject;
                byte[] image = volume.Write(volume.FitName("HELLO.TXT"), [1, 2, 3]);
                converted += ConvertsBack(image, extension, $"{kind.Id}{extension}");
            }
        }

        converted.Should().BeGreaterThan(60);
    }

    /// <summary>
    ///  Disks of the other systems convert back too.
    /// </summary>
    [TestMethod]
    public void OtherDisksConvertBack()
    {
        ConvertsBack(NumberedD64(), ".d64", "D64").Should().Be(1);
        ConvertsBack(Numbered(D71Format.Size), ".d71", "D71").Should().Be(1);
        ConvertsBack(AtariDisk.Create().ToAtr(), ".atr", "ATR").Should().Be(1);
        ConvertsBack(AcornDiskImage.Encode(AcornDiskImage.Blank(), doubleSided: false).Bytes, ".ssd", "SSD").Should().BeGreaterThan(1);
    }

    /// <summary>
    ///  A WOZ of a disk of 13 sectors a track lists its files, and takes changes to them and to its sectors.
    /// </summary>
    [TestMethod]
    public void ThirteenSectorRecordingsRead()
    {
        byte[] image = NewImage.Create(Kind("dos32"), ".d13", name: null);
        image = ((IEditableVolume)MediaRecognizer.Read(image, ".d13")[0].Volumes[0]).Write("HELLO", [1, 2, 3]);
        byte[] woz = Convert(image, ".d13", "woz").Image.Bytes;
        MediaReading reading = MediaRecognizer.Read(woz, ".woz").Should().ContainSingle().Subject;
        reading.Notes.Should().BeEmpty();
        IEditableVolume volume = reading.Volumes.Should().ContainSingle().Which.Should().BeAssignableTo<IEditableVolume>().Subject;
        volume.List().Should().ContainSingle().Which.Name.Should().Be("HELLO");
        Convert(woz, ".woz", "d13").Image.Bytes.Should().Equal(image);

        // The same change to both gives the same disk.
        byte[] contents = [.. Enumerable.Range(0, 5000).Select(value => (byte)(value * 7))];
        woz = volume.Write("NUMBERS", contents);
        image = ((IEditableVolume)MediaRecognizer.Read(image, ".d13")[0].Volumes[0]).Write("NUMBERS", contents);
        Convert(woz, ".woz", "d13").Image.Bytes.Should().Equal(image);

        RawDisk disk = RawDisk.Open(woz, ".woz");
        int index = disk.Sectors.Index().Single(each => each.Item is { Track: 20, Number: 5 }).Index;
        woz = disk.WriteSector(index, contents[..256]);
        contents.AsSpan(0, 256).CopyTo(image.AsSpan(((20 * 13) + 5) * 256));
        Convert(woz, ".woz", "d13").Image.Bytes.Should().Equal(image);
    }

    /// <summary>
    ///  A locked disk stays locked in a format with a lock, and another says that it has none.
    /// </summary>
    [TestMethod]
    public void LocksAreKeptOrNoted()
    {
        byte[] blocks = NewImage.Create(Kind("prodos"), ".po", "LOCKED");
        byte[] locked = TwoImgContainer.Create((uint)(blocks.Length / 512)).Wrap(blocks, locked: true);
        ConvertedImage woz = Convert(locked, ".2mg", "woz");
        woz.Image.Notes.Should().BeEmpty();
        WozDisk.Load(woz.Image.Bytes, writable: true).IsWriteProtected.Should().BeTrue();
        Convert(woz.Image.Bytes, ".woz", ".2MG").Image.Bytes.Should().Equal(locked);

        ConvertedImage bare = Convert(locked, ".2mg", "po");
        bare.Image.IsLossless.Should().BeTrue();
        bare.Image.Notes.Should().Equal("PO does not keep the disk's lock.");
        bare.Image.Bytes.Should().Equal(blocks);

        byte[] large = NewImage.Create(Kind("prodos"), ".po", "LOCKED", 800);
        byte[] lockedLarge = TwoImgContainer.Create(1600).Wrap(large, locked: true);
        Convert(lockedLarge, ".2mg", "hdv").Image.Notes.Should().Equal("HDV does not keep the disk's lock.");
        Convert(lockedLarge, ".2mg", "image").Format.Should().Be("DC42");
    }

    /// <summary>
    ///  A 3.5-inch disk's tags are a loss, and a sector image cannot hold a disk's volume number.
    /// </summary>
    [TestMethod]
    public void LossesAreSaid()
    {
        byte[] data = new byte[DiskCopyImage.SectorsPerSide * DiskCopyImage.SectorSize];
        byte[] tags = new byte[DiskCopyImage.SectorsPerSide * DiskCopyImage.TagSize];
        tags[5] = 1;
        tags[40] = 1;
        byte[] image = DiskCopyImage.Create("Mac", data, tags, 0x02).ToImage();
        ConvertedImage po = Convert(image, ".dc42", "po");
        po.Image.Losses.Should().Equal("The tags of 2 sectors, which a Macintosh or Lisa keeps beside the data.");
        po.Image.Notes.Should().ContainSingle().Which.Should().Contain("\"Mac\"");

        byte[] woz = SectorDiskConverter.Convert(NewImage.Create(Kind("dos33"), ".dsk", name: null), proDosOrder: false, volume: 7).Export();
        Convert(woz, ".woz", "dsk").Image.Losses.Should().ContainSingle().Which.Should().Contain("volume is 7");
    }

    /// <summary>
    ///  What an image says of itself beside the disk, a comment or a WOZ's metadata, is noted when it is not kept.
    /// </summary>
    [TestMethod]
    public void CommentsAreNoted()
    {
        byte[] imd = NewImage.Create(Kind("ldos"), ".imd", name: null);
        Convert(imd, ".imd", "dmk").Image.Notes.Should().BeEmpty();
        int end = imd.IndexOf((byte)0x1A);
        byte[] commented = [.. imd.AsSpan(0, end), .. "\r\nMy disk"u8, .. imd.AsSpan(end)];
        Convert(commented, ".imd", "dmk").Image.Notes.Should().Equal("The image's comment is not kept.");

        // A VDK's header may name the disk: four letters here, its length in the last fixed byte's bits 3-7.
        byte[] vdk = Convert(NewImage.Create(Kind("rsdos"), ".dsk", name: null), ".dsk", "vdk").Image.Bytes;
        Convert(vdk, ".vdk", "dsk").Image.Notes.Should().BeEmpty();
        byte[] named = [.. vdk.AsSpan(0, 12), .. "GAME"u8, .. vdk.AsSpan(12)];
        named[2] = 16;
        named[11] = 4 << 3;
        Convert(named, ".vdk", "dsk").Image.Notes.Should().Equal("The VDK's name for the disk is not kept.");

        byte[] woz = NewImage.Create(Kind("dos33"), ".woz", name: null);
        Convert(woz, ".woz", "dsk").Image.Notes.Should().BeEmpty();
        byte[] titled = [.. woz, .. "META"u8, 8, 0, 0, 0, .. "title\tX\n"u8];
        titled.AsSpan(8, 4).Clear();
        Refusal(titled, ".woz", "woz").Should().Be("The image is a WOZ already.");
        Convert(titled, ".woz", "dsk").Image.Notes.Should().ContainSingle().Which.Should().Contain("title");
    }

    /// <summary>
    ///  A sector that an image has only the ID of is a loss, and the image's own notes say that it did not read.
    /// </summary>
    [TestMethod]
    public void SectorsWithoutDataAreSaid()
    {
        // Two sectors of 128 bytes, the second with no data.
        byte[] imd = [.. "IMD 1.18"u8, 0x1A, 0, 0, 0, 2, 0, 1, 2, 2, 0xE5, 0];
        const string Said = "Track 0, side 0 has no data for sector 2.";
        MediaRecognizer.Read(imd, ".imd")[0].Notes.Should().Contain(Said);
        Convert(imd, ".imd", "dmk").Image.Losses.Should().Equal(Said);

        // Another copy of the sector has its data, so the disk reads, but it does not convert whole.
        byte[] twice = [.. "IMD 1.18"u8, 0x1A, 0, 0, 0, 2, 0, 2, 2, 2, 0xE5, 0];
        MediaRecognizer.Read(twice, ".imd")[0].Notes.Should().BeEmpty();
        Convert(twice, ".imd", "dmk").Image.Losses.Should().Equal(Said);
    }

    /// <summary>
    ///  Bytes after the disk in its image are noted when they are not kept.
    /// </summary>
    [TestMethod]
    public void BytesAfterTheDiskAreNoted()
    {
        const string Said = "The 256 bytes after the disk's own are not kept.";
        byte[] kaypro = [.. NewImage.Create(Kind("cpm-kaypro2"), ".img", name: null), .. new byte[256]];
        Convert(kaypro, ".img", "dmk").Image.Notes.Should().Equal(Said);
        Convert([.. AtariDisk.Create().ToAtr(), .. new byte[256]], ".atr", "xfd").Image.Notes.Should().Equal(Said);
        Convert([.. NewImage.Create(Kind("ldos"), ".dmk", name: null), .. new byte[256]], ".dmk", "imd").Image.Notes.Should().Equal(Said);
    }

    /// <summary>
    ///  An Acorn disk's missing sectors are said when it reads from an image of sectors.
    /// </summary>
    [TestMethod]
    public void AcornGapsAreSaid()
    {
        FloppyDisk whole = AcornDiskImage.Blank(tracks: 40);
        FloppyDisk disk = new();
        foreach ((int cylinder, int side, IReadOnlyList<FloppySector> sectors) in whole.Tracks())
        {
            foreach (FloppySector sector in sectors.Where(sector => cylinder is not (7 or 39) && (cylinder != 5 || sector.Sector != 3)))
            {
                disk.Add(cylinder, side, sector);
            }
        }

        MediaReading reading = MediaRecognizer.Read(DmkFormat.Encode(disk).Bytes, ".dmk")[0];
        reading.Volumes.Should().ContainSingle().Which.FileSystem.Should().Be("Acorn DFS");
        reading.Notes.Should().Equal(
            "Track 5, side 0 is missing sectors, which read as zeros.",
            "Track 7, side 0 is missing sectors, which read as zeros.",
            "Track 39, side 0 is missing sectors, which read as zeros.");

        Convert(DmkFormat.Encode(disk).Bytes, ".dmk", "ssd").Image.Losses.Should().Contain("The tracks from 39 have no sectors, and are written as zeros.");
    }

    /// <summary>
    ///  A 2MG's DOS volume number goes to a recording, and is a loss to sectors alone.
    /// </summary>
    [TestMethod]
    public void VolumeNumbersAreKept()
    {
        byte[] blocks = NewImage.Create(Kind("prodos"), ".po", "NUMBERED");
        byte[] numbered = TwoImgContainer.Create((uint)(blocks.Length / 512)).Wrap(blocks, locked: false);
        numbered[16] = 7;
        numbered[17] = 1;
        byte[] woz = Convert(numbered, ".2mg", "woz").Image.Bytes;
        SectorDiskReader.Decode(WozDisk.Load(woz), proDosOrder: true).Losses.Should().ContainSingle().Which.Should().Contain("volume is 7");
        Convert(numbered, ".2mg", "po").Image.IsLossless.Should().BeFalse();
    }

    /// <summary>
    ///  A Macintosh's disk has its own name and kind in a DiskCopy image.
    /// </summary>
    [TestMethod]
    public void MacintoshDisksKeepTheirNames()
    {
        byte[] blocks = new byte[DiskCopyImage.SectorsPerSide * DiskCopyImage.SectorSize * 2];
        ReadOnlySpan<byte> directory = [0x42, 0x44];
        directory.CopyTo(blocks.AsSpan(1024));
        blocks[1024 + 36] = 5;
        "Tools"u8.CopyTo(blocks.AsSpan(1024 + 37));
        DiskCopyImage made = DiskCopyImage.Load(Convert(blocks, ".po", "dc42").Image.Bytes);
        made.Name.Should().Be("Tools");
        made.FormatByte.Should().Be(0x22);
        Convert(made.ToImage(), ".dc42", "po").Image.Notes.Should().BeEmpty();
    }

    /// <summary>
    ///  A DOS 3.2 recording with a 36th track, and a sector on every track that does not read, is still one.
    /// </summary>
    [TestMethod]
    public void LongerThirteenSectorDisksRead()
    {
        byte[] image = NewImage.Create(Kind("dos32"), ".d13", name: null);
        byte[] longer = [.. image, .. new byte[13 * 256]];
        MediaRecognizer.Read(longer, ".d13")[0].Volumes.Should().ContainSingle();
        byte[] woz = Convert(longer, ".d13", "woz").Image.Bytes;
        MediaRecognizer.Read(woz, ".woz")[0].Volumes.Should().ContainSingle();
        Convert(woz, ".woz", "d13").Image.Bytes.Should().Equal(longer);

        // A WOZ 2's list of tracks starts at 256: the block each starts at, how many there are, and the count of bits.
        // This is within the data of each track's first sector.
        for (int entry = 256; woz[entry] != 0 && entry < 1536; entry += 8)
        {
            woz[(BinaryPrimitives.ReadUInt16LittleEndian(woz.AsSpan(entry)) * 512) + 200] ^= 0x10;
        }

        woz.AsSpan(8, 4).Clear();
        Convert(woz, ".woz", "d13").Image.Losses.Should().HaveCount(36);
    }

    /// <summary>
    ///  A Commodore disk becomes an image of the DOS that formatted it, which its sectors tell.
    /// </summary>
    [TestMethod]
    public void CommodoreLayoutsAreNotMixed()
    {
        byte[] recording = Convert(NumberedD64(), ".d64", "g64").Image.Bytes;
        Convert(recording, ".g64", "d64").Image.IsLossless.Should().BeTrue();
        Refusal(recording, ".g64", "d67").Should().Contain("not written as D67").And.Contain("D64");
        byte[] first = new CommodoreDiskCodec("G64").Encode(D67Format.Read(Numbered(D67Format.Size)).Snapshot()).Bytes;
        Convert(first, ".g64", "d67").Image.IsLossless.Should().BeTrue();
        Refusal(NumberedD64(), ".d64", "d67").Should().Contain("not written as D67").And.Contain("G64");
    }

    /// <summary>
    ///  The extension <c>dsk</c> is JVC for a disk of sectors, with a format's own name for another.
    /// </summary>
    [TestMethod]
    public void DskIsJvcForAFloppy()
    {
        byte[] disk = NewImage.Create(Kind("rsdos"), ".dmk", name: null);
        ConvertedImage jvc = Convert(disk, ".dmk", ".dsk");
        jvc.Format.Should().Be("JVC");
        jvc.Image.Bytes.Should().Equal(NewImage.Create(Kind("rsdos"), ".dsk", name: null));
    }

    /// <summary>
    ///  The extension <c>dsk</c> is the sectors alone for an MSX's disk, as its drives take it.
    /// </summary>
    [TestMethod]
    public void DskIsTheSectorsForAnMsx()
    {
        byte[] disk = NewImage.Create(Kind("msx"), ".dmk", name: null);
        ConvertedImage sectors = Convert(disk, ".dmk", ".dsk");
        sectors.Extension.Should().Be("dsk");
        sectors.Image.Bytes.Should().Equal(NewImage.Create(Kind("msx"), ".dsk", name: null));
        Trs80DiskImage.ReadMsx(sectors.Image.Bytes, ".dsk").Format.Should().Be("ST");
    }

    /// <summary>
    ///  What cannot be converted is refused with the reason.
    /// </summary>
    [TestMethod]
    public void RefusalsSayWhy()
    {
        Refusal(NewImage.Create(Kind("dos33"), ".dsk", name: null), ".dsk", "d64").Should().Contain("is written as WOZ, DSK, DO, PO, 2MG");
        Refusal(new byte[1000], ".dsk", "woz").Should().Contain("cannot tell what kind of disk");
        Refusal(Numbered(163_840), ".dsk", "woz").Should().Contain("cannot tell what kind of disk");
        Refusal(new byte[1000], ".po", "woz").Should().Contain("does not read as a PO image");
        Refusal(NewImage.Create(Kind("ldos"), ".dmk", name: null)[..^3000], ".dmk", "imd").Should().Contain("does not read as a DMK image");
        Refusal(new byte[1000], ".dc42", "po").Should().Be("This is not a DiskCopy 4.2 image.");
        Refusal([.. "RIFF"u8, .. new byte[100]], ".wav", "woz").Should().Contain("finds no tape in this recording");
        Refusal(AtariDisk.Create(sectorSize: 256).ToAtr(), ".atr", "xfd").Should().Contain("XFD cannot hold this image");
        ImageConverter.All(AtariDisk.Create(sectorSize: 256).ToAtr(), ".atr", MediaRecognizer.Read(AtariDisk.Create(sectorSize: 256).ToAtr(), ".atr")[0])
            .Should().BeEmpty();
    }

    /// <summary>
    ///  A disk whose files Retrocore cannot read, such as a game's, converts by its size and extension.
    /// </summary>
    [TestMethod]
    public void UnreadDisksConvert()
    {
        byte[] game = Numbered(143_360);
        MediaRecognizer.Read(game, ".dsk")[0].Volumes.Should().BeEmpty();
        ConvertsBack(game, ".dsk", "a game").Should().BeGreaterThan(2);
        byte[] disk = Numbered(819_200);
        ConvertsBack(disk, ".po", "a 3.5-inch disk").Should().Be(4);
    }

    // Converts to each lossless format and back; the count of them.
    private static int ConvertsBack(byte[] image, string extension, string what)
    {
        MediaReading reading = MediaRecognizer.Read(image, extension)[0];
        int count = 0;
        foreach (ConvertedImage converted in ImageConverter.All(image, extension, reading).Where(converted => converted.Image.IsLossless))
        {
            string because = $"{what} is lossless as {converted.Format}";
            string to = $".{converted.Extension}";
            MediaReading again = MediaRecognizer.Read(converted.Image.Bytes, to)[0];
            again.Volumes.Select(volume => volume.FileSystem).Should().Equal(reading.Volumes.Select(volume => volume.FileSystem), because);
            Files(again).Should().Equal(Files(reading), because);
            string back = reading.Format switch
            {
                "DOS order" => "DO",
                "ProDOS order" or "ProDOS blocks" or "Macintosh blocks" => "PO",
                "DiskCopy 4.2" => "DC42",
                "Kaypro sectors" or "8-inch sectors" => "IMG",
                string format => format
            };

            byte[] returned = ImageConverter.Convert(converted.Image.Bytes, to, again, back).Image.Bytes;
            Undated(returned).SequenceEqual(Undated(image)).Should().BeTrue($"{because} and {back} again");
            count++;
        }

        return count;
    }

    // An IMD starts with the time it was made, up to a $1A.
    private static ReadOnlySpan<byte> Undated(byte[] image) =>
        ImdFormat.IsImd(image) ? image.AsSpan(image.IndexOf((byte)0x1A)) : image;

    private static IEnumerable<string> Files(MediaReading reading) =>
        reading.Volumes.SelectMany(volume => volume.List().Select(file => $"{file.Path} {file.Length}"));

    private static ConvertedImage Convert(byte[] image, string extension, string format) =>
        ImageConverter.Convert(image, extension, MediaRecognizer.Read(image, extension)[0], format);

    private static string Refusal(byte[] image, string extension, string format)
    {
        Action convert = () => Convert(image, extension, format);
        return convert.Should().Throw<InvalidDataException>().Which.Message;
    }

    private static NewImageKind Kind(string id) => NewImage.Kinds.Single(kind => kind.Id == id);

    private static byte[] NumberedD64() => Numbered(D64Format.Size);

    private static byte[] Numbered(int length) => [.. Enumerable.Range(0, length).Select(index => (byte)((index / 256) + index))];
}
