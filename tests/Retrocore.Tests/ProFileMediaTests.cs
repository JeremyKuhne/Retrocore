// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  A Lisa's ProFile images outside the machine: what they read as, their sectors, their conversion and new ones.
/// </summary>
[TestClass]
public class ProFileMediaTests
{
    private const int Header = DiskCopyImage.HeaderSize;

    /// <summary>
    ///  Raw blocks have no signature, so an Apple drive's size, the hardware emulators' extension or a boot block tells them.
    /// </summary>
    [TestMethod]
    public void RawBlocksAreKnown()
    {
        ReadingOf(new byte[9728 * 532]).Should().Be("ProFile");
        ReadingOf(new byte[19456 * 532], ".bin").Should().Be("ProFile");
        ReadingOf(new byte[19456 * 532], ".hdv").Should().Be("HDV", "it is as many K of a hard disk's blocks too");
        RawDisk.Open(new byte[9728 * 532], ".img").Sectors[0].Size.Should().Be(512);
        ReadingOf(new byte[48 * 532], ".image").Should().Be("ProFile");
        ReadingOf(new byte[48 * 532], ".img").Should().Be("IMG");
        ReadingOf(new byte[9728 * 512], ".image").Should().Be("IMAGE");

        byte[] boots = new byte[48 * 532];
        boots[4] = boots[5] = 0xAA;
        ReadingOf(boots).Should().Be("ProFile");
        ReadingOf([.. boots, 0]).Should().Be("Unknown");
    }

    /// <summary>
    ///  A new disk is as large as was asked for, whole groups of 16 blocks, empty, and in the kind of image its extension says.
    /// </summary>
    [TestMethod]
    public void NewDisksAreEmpty()
    {
        NewImageKind kind = NewImage.Unformatted.Single(kind => kind.Id == "blank-profile");
        byte[] raw = NewImage.Create(kind, ".image");
        raw.Should().HaveCount(9728 * 532).And.OnlyContain(value => value == 0);

        byte[] copy = NewImage.Create(kind, ".dc42", kilobytes: 9728);
        copy.Should().HaveCount(Header + (19456 * 532));
        ReadingOf(copy, ".dc42").Should().Be("ProFile in DiskCopy 4.2");
        TaggedBlockDevice blocks = ProFileImage.Load(copy);
        blocks.BlockCount.Should().Be(19456);

        // One that is not whole groups is rounded up to them.
        NewImage.Create(kind, ".dc42", kilobytes: 5001).Should().HaveCount(Header + (5008 * 2 * 532));

        // Only the Lisa's own disk has the tags.
        ImageFormatter.Kinds(raw, ".image").Should().ContainSingle().Which.Id.Should().Be("lisa-hd");
        ImageFormatter.Kinds(copy, ".dc42").Should().ContainSingle().Which.Id.Should().Be("lisa-hd");
    }

    /// <summary>
    ///  A sector is a block's 20 tag bytes and its data, by the Lisa's number for it in either image. A changed one changes
    ///  nothing else, but for a DiskCopy image's checksums.
    /// </summary>
    [TestMethod]
    public void SectorsHaveTheirTags()
    {
        byte[] raw = Numbered(48);
        byte[] copy = ProFileImage.ToDiskCopyImage(ProFileImage.LoadRaw(raw), "Office System");
        byte[] block = [.. Enumerable.Range(0, 532).Select(value => (byte)(value * 7))];
        foreach ((byte[] image, string extension) in new (byte[], string)[] { (raw, ".image"), (copy, ".dc42") })
        {
            RawDisk disk = RawDisk.Open(image, extension);
            disk.Sectors.Should().HaveCount(48).And.OnlyContain(sector => sector.Size == 532);
            disk.ReadSector(17).Should().Equal(raw[(17 * 532)..(18 * 532)]);

            byte[] changed = disk.WriteSector(17, block);
            changed.Should().HaveSameCount(image);
            byte[] expected = [.. raw];
            block.CopyTo(expected, 17 * 532);
            ProFileImage.ToRawImage(ProFileImage.Load(changed)).Should().Equal(expected);
        }

        // Block 17 is sector 29 there. The name and the format bytes stay, and the image is as if it were made so.
        byte[] written = RawDisk.Open(copy, ".dc42").WriteSector(17, block);
        written.AsSpan(Header + (29 * 512), 512).ToArray().Should().Equal(block[20..]);
        raw = [.. raw];
        block.CopyTo(raw, 17 * 532);
        written.Should().Equal(ProFileImage.ToDiskCopyImage(ProFileImage.LoadRaw(raw), "Office System"));
    }

    /// <summary>
    ///  Changed blocks go back in the kind of image they came from, with DiskCopy's name and format bytes as they were.
    /// </summary>
    [TestMethod]
    public void BlocksGoBackInTheirImage()
    {
        byte[] copy = ProFileImage.ToDiskCopyImage(ProFileImage.LoadRaw(Numbered(32)), "Mine");
        copy[0x50] = 0x93;
        copy[0x51] = 0x01;
        TaggedBlockDevice blocks = ProFileImage.Load(copy);
        ProFileImage.Replace(copy, blocks).Should().Equal(copy);
        FluentActions.Invoking(() => ProFileImage.Replace(copy, new TaggedBlockDevice(48, 20))).Should().Throw<ArgumentException>();
        FluentActions.Invoking(() => ProFileImage.Replace(copy, new TaggedBlockDevice(32, 12))).Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  Each kind of image is written as the other, with every tag; a DiskCopy image's own name is not in raw blocks.
    /// </summary>
    [TestMethod]
    public void EachImageConverts()
    {
        byte[] raw = Numbered(48);
        MediaReading reading = MediaRecognizer.Read(raw, ".image")[0];
        ConvertedImage copy = ImageConverter.Convert(raw, ".image", reading, "dc42");
        copy.Extension.Should().Be("dc42");
        copy.Image.Notes.Should().BeEmpty();
        copy.Image.Bytes.Should().Equal(ProFileImage.ToDiskCopyImage(ProFileImage.LoadRaw(raw), ProFileImageCodec.DefaultName));

        reading = MediaRecognizer.Read(copy.Image.Bytes, ".dc42")[0];
        ConvertedImage back = ImageConverter.Convert(copy.Image.Bytes, ".dc42", reading, ".image");
        back.Extension.Should().Be("image");
        back.Image.Bytes.Should().Equal(raw);
        back.Image.Notes.Should().BeEmpty();

        byte[] named = ProFileImage.ToDiskCopyImage(ProFileImage.LoadRaw(raw), "Mine");
        ImageConverter.Convert(named, ".dc42", MediaRecognizer.Read(named)[0], "image").Image.Notes.Should().ContainSingle().Which.Should().Contain("Mine");
        FluentActions.Invoking(() => ImageConverter.Convert(raw, ".image", MediaRecognizer.Read(raw, ".image")[0], "2mg")).Should().Throw<InvalidDataException>();

        // The format's own name is one for it too, in any case, and an image is not written as what it is.
        ImageConverter.Convert(named, ".dc42", MediaRecognizer.Read(named)[0], "profile").Extension.Should().Be("image");
        (byte[], string)[] own = [(raw, "image"), (raw, "ProFile"), (named, "dc42")];
        foreach ((byte[] image, string format) in own)
        {
            MediaReading same = MediaRecognizer.Read(image, ".image")[0];
            FluentActions.Invoking(() => ImageConverter.Convert(image, ".image", same, format))
                .Should().Throw<InvalidDataException>().WithMessage("The image is a ProFile*already.");
        }

        // DiskCopy's interleave is of 16 blocks.
        byte[] odd = Numbered(47);
        FluentActions.Invoking(() => ImageConverter.Convert(odd, ".image", MediaRecognizer.Read(odd, ".image")[0], "dc42"))
            .Should().Throw<InvalidDataException>().WithMessage("*16 blocks*");
    }

    private static string ReadingOf(byte[] image, string? extension = null)
    {
        MediaReading reading = MediaRecognizer.Read(image, extension).Should().ContainSingle().Subject;
        reading.Volumes.Should().BeEmpty();
        return reading.Format;
    }

    private static byte[] Numbered(int blocks)
    {
        byte[] image = new byte[blocks * 532];
        new Random(blocks).NextBytes(image);
        return image;
    }
}
