// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  The Lisa's ProFile images: raw 532-byte blocks, and LisaEm's DiskCopy 4.2 images with 20-byte tags.
/// </summary>
[TestClass]
public class ProFileImageTests
{
    /// <summary>
    ///  A raw image is each block's 20 tags then its 512 data bytes, in block order, and reads back the same blocks.
    /// </summary>
    [TestMethod]
    public void RawImageRoundTrips()
    {
        TaggedBlockDevice device = Numbered(40);
        byte[] image = ProFileImage.ToRawImage(device);
        image.Length.Should().Be(40 * 532);
        image.AsSpan(5 * 532, 20).ToArray().Should().Equal(Tags(5));
        image.AsSpan((5 * 532) + 20, 512).ToArray().Should().Equal(Data(5));

        TaggedBlockDevice read = ProFileImage.Load(image);
        SameBlocks(read, device);
        read.IsDirty.Should().BeFalse();
    }

    /// <summary>
    ///  A DiskCopy image keeps the blocks of each group of 16 in a 5:1 interleave, the data before the tags, with
    ///  LisaEm's encoding and format bytes and DiskCopy's checksums, and reads back the same blocks.
    /// </summary>
    [TestMethod]
    public void DiskCopyImageRoundTrips()
    {
        TaggedBlockDevice device = Numbered(48);
        byte[] image = ProFileImage.ToDiskCopyImage(device, "ProFile");
        image.Length.Should().Be(DiskCopyImage.HeaderSize + (48 * 532));
        image[0].Should().Be(7);
        BinaryPrimitives.ReadUInt32BigEndian(image.AsSpan(0x40)).Should().Be(48 * 512);
        BinaryPrimitives.ReadUInt32BigEndian(image.AsSpan(0x44)).Should().Be(48 * 20);
        image[0x50..0x54].Should().Equal(0x03, 0x96, 0x01, 0x00);

        // Block 1 is sector 13, and block 17 sector 29.
        int tags = DiskCopyImage.HeaderSize + (48 * 512);
        image.AsSpan(DiskCopyImage.HeaderSize + (13 * 512), 512).ToArray().Should().Equal(Data(1));
        image.AsSpan(tags + (13 * 20), 20).ToArray().Should().Equal(Tags(1));
        image.AsSpan(DiskCopyImage.HeaderSize + (29 * 512), 512).ToArray().Should().Equal(Data(17));

        TaggedBlockDevice read = ProFileImage.Load(image);
        SameBlocks(read, device);
        read.IsDirty.Should().BeFalse();
    }

    /// <summary>
    ///  The interleave puts each block of a group of 16 in its own sector of the group.
    /// </summary>
    [TestMethod]
    public void InterleaveIsAPermutation()
    {
        int[] sectors = [.. Enumerable.Range(0, 16).Select(ProFileImage.SectorOf)];
        sectors.Should().Equal(0, 13, 10, 7, 4, 1, 14, 11, 8, 5, 2, 15, 12, 9, 6, 3);
        sectors.Distinct().Should().HaveCount(16);
        ProFileImage.SectorOf(9727).Should().Be(9712 + 3);
    }

    /// <summary>
    ///  The checksums are written as DiskCopy's, the tag checksum leaving out the first sector's tags, and not checked
    ///  when the image is read, as LisaEm doesn't.
    /// </summary>
    [TestMethod]
    public void DiskCopyChecksumsAreWrittenNotChecked()
    {
        byte[] image = ProFileImage.ToDiskCopyImage(Numbered(16), "ProFile");
        int tags = DiskCopyImage.HeaderSize + (16 * 512);
        uint data = DiskCopyImage.Checksum(image.AsSpan(DiskCopyImage.HeaderSize, 16 * 512));
        BinaryPrimitives.ReadUInt32BigEndian(image.AsSpan(0x48)).Should().Be(data);
        uint tagSum = DiskCopyImage.Checksum(image.AsSpan(tags + 20, 15 * 20));
        BinaryPrimitives.ReadUInt32BigEndian(image.AsSpan(0x4C)).Should().Be(tagSum);
        tagSum.Should().NotBe(DiskCopyImage.Checksum(image.AsSpan(tags, 16 * 20)));

        image[DiskCopyImage.HeaderSize + 512] ^= 0xFF;
        image[tags + 20] ^= 0xFF;
        TaggedBlockDevice read = ProFileImage.LoadDiskCopy(image);
        byte[] block = new byte[512];
        read.ReadBlock(5, block);
        block[0].Should().Be((byte)(Data(5)[0] ^ 0xFF), "block 5 is sector 1");
    }

    /// <summary>
    ///  An image that is neither kind is refused, as are blocks without 20 tag bytes, and a DiskCopy image of blocks
    ///  that are not whole groups of 16.
    /// </summary>
    [TestMethod]
    public void RefusesOtherImages()
    {
        Action load = () => ProFileImage.Load(new byte[532 * 2 + 1]);
        load.Should().Throw<InvalidDataException>();
        Action empty = () => ProFileImage.Load([]);
        empty.Should().Throw<InvalidDataException>();
        byte[] floppyImage = DiskCopyImage.Create("Lisa", new byte[409_600], [], 2).ToImage();
        Action floppy = () => ProFileImage.LoadDiskCopy(floppyImage);
        floppy.Should().Throw<InvalidDataException>();
        Action tags = () => ProFileImage.ToRawImage(new TaggedBlockDevice(2, 12));
        tags.Should().Throw<ArgumentException>();
        Action partial = () => ProFileImage.ToDiskCopyImage(Numbered(40), "ProFile");
        partial.Should().Throw<ArgumentException>();

        // A DiskCopy image of 8 blocks: the header's sizes match, but not a whole group of 16.
        byte[] eight = new byte[DiskCopyImage.HeaderSize + (8 * 532)];
        BinaryPrimitives.WriteUInt32BigEndian(eight.AsSpan(0x40), 8 * 512);
        BinaryPrimitives.WriteUInt32BigEndian(eight.AsSpan(0x44), 8 * 20);
        eight[0x52] = 1;
        Action partialLoad = () => ProFileImage.LoadDiskCopy(eight);
        partialLoad.Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  Blocks made from their data and tags are not yet written, and writing one marks them.
    /// </summary>
    [TestMethod]
    public void LoadedBlocksAreCleanUntilWritten()
    {
        TaggedBlockDevice device = new(new byte[1024], new byte[40], 20);
        device.BlockCount.Should().Be(2);
        device.IsDirty.Should().BeFalse();
        device.WriteTags(1, new byte[20]);
        device.IsDirty.Should().BeTrue();

        Action partial = () => _ = new TaggedBlockDevice(new byte[1000], new byte[40], 20);
        partial.Should().Throw<ArgumentException>();
        Action mismatched = () => _ = new TaggedBlockDevice(new byte[1024], new byte[20], 20);
        mismatched.Should().Throw<ArgumentException>();
    }

    private static TaggedBlockDevice Numbered(uint blocks)
    {
        TaggedBlockDevice device = new(blocks, 20);
        for (uint block = 0; block < blocks; block++)
        {
            device.WriteBlock(block, Data((int)block));
            device.WriteTags(block, Tags((int)block));
        }

        return device;
    }

    private static byte[] Data(int block) => [.. Enumerable.Range(0, 512).Select(i => (byte)(block + (i * 7)))];

    private static byte[] Tags(int block) => [.. Enumerable.Range(0, 20).Select(i => (byte)((block * 3) + i + 0x80))];

    private static void SameBlocks(TaggedBlockDevice read, TaggedBlockDevice expected)
    {
        read.BlockCount.Should().Be(expected.BlockCount);
        byte[] data = new byte[512];
        byte[] tags = new byte[20];
        for (uint block = 0; block < expected.BlockCount; block++)
        {
            read.ReadBlock(block, data);
            data.Should().Equal(Data((int)block));
            read.ReadTags(block, tags);
            tags.Should().Equal(Tags((int)block));
        }
    }

    /// <summary>
    ///  Tagged blocks are a medium: a write or lock change moves the version, a locked device refuses writes, and the
    ///  snapshot reads back as the same blocks and tags, with its lock.
    /// </summary>
    [TestMethod]
    public void TaggedBlocksAreAMedium()
    {
        TaggedBlockDevice device = new(blockCount: 3, tagSize: 20);
        device.WriteBlock(1, Enumerable.Repeat((byte)0x11, 512).ToArray());
        device.WriteTags(2, Enumerable.Repeat((byte)0x22, 20).ToArray());
        device.Version.Should().Be(2);
        device.IsWriteProtected = true;
        device.Version.Should().Be(3);
        device.IsReadOnly.Should().BeTrue();
        Action write = () => device.WriteBlock(0, new byte[512]);
        write.Should().Throw<InvalidOperationException>();

        MediumSnapshot snapshot = device.Snapshot();
        snapshot.Kind.Should().Be(TaggedBlockDevice.SnapshotKind);
        snapshot.Version.Should().Be(3);
        snapshot.WriteProtected.Should().BeTrue();
        TaggedBlockDevice read = TaggedBlockDevice.FromSnapshot(snapshot.Image.Span, snapshot.WriteProtected);
        read.BlockCount.Should().Be(3);
        read.TagSize.Should().Be(20);
        read.IsWriteProtected.Should().BeTrue();
        read.IsDirty.Should().BeFalse();
        byte[] block = new byte[512];
        read.ReadBlock(1, block);
        block.Should().AllBeEquivalentTo((byte)0x11);
        byte[] tags = new byte[20];
        read.ReadTags(2, tags);
        tags.Should().AllBeEquivalentTo((byte)0x22);

        device.MarkSaved();
        device.IsDirty.Should().BeFalse();
        device.MarkChanged();
        device.IsDirty.Should().BeTrue();

        Action bad = () => TaggedBlockDevice.FromSnapshot(new byte[3], writeProtected: false);
        bad.Should().Throw<InvalidDataException>();
        Action ragged = () => TaggedBlockDevice.FromSnapshot(snapshot.Image.Span[..^1], writeProtected: false);
        ragged.Should().Throw<InvalidDataException>();
    }
}
