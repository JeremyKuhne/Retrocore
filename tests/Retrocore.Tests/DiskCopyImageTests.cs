// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  DiskCopy 4.2 images and the GCR tracks laid out from them.
/// </summary>
[TestClass]
public class DiskCopyImageTests
{
    /// <summary>
    ///  An image written and read back holds the same sectors, with its header's fields where DiskCopy puts them.
    /// </summary>
    [TestMethod]
    public void RoundTrips()
    {
        DiskCopyImage disk = Numbered();
        byte[] image = disk.ToImage();
        image.Length.Should().Be(DiskCopyImage.HeaderSize + 409_600 + 9_600);
        image[0].Should().Be(5);
        BinaryPrimitives.ReadUInt32BigEndian(image.AsSpan(0x40)).Should().Be(409_600);
        BinaryPrimitives.ReadUInt32BigEndian(image.AsSpan(0x44)).Should().Be(9_600);
        image[0x50..0x54].Should().Equal(0x00, 0x02, 0x01, 0x00);

        DiskCopyImage read = DiskCopyImage.Load(image);
        read.Name.Should().Be("Lisa!");
        read.Sides.Should().Be(1);
        read.FormatByte.Should().Be(2);
        read.Data.ToArray().Should().Equal(disk.Data.ToArray());
        read.Tags.ToArray().Should().Equal(disk.Tags.ToArray());
    }

    /// <summary>
    ///  The tag checksum leaves out the first sector's tags, as DiskCopy's does.
    /// </summary>
    [TestMethod]
    public void TagChecksumSkipsTheFirstSector()
    {
        DiskCopyImage disk = Numbered();
        byte[] image = disk.ToImage();
        int tags = DiskCopyImage.HeaderSize + 409_600;
        BinaryPrimitives.ReadUInt32BigEndian(image.AsSpan(0x4C))
            .Should().Be(DiskCopyImage.Checksum(image.AsSpan(tags + DiskCopyImage.TagSize)));

        image[tags] ^= 0xFF;
        _ = DiskCopyImage.Load(image);
        image[tags + DiskCopyImage.TagSize] ^= 0xFF;
        Action changed = () => DiskCopyImage.Load(image);
        changed.Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  A changed data byte fails the data checksum.
    /// </summary>
    [TestMethod]
    public void DataChecksumIsChecked()
    {
        byte[] image = Numbered().ToImage();
        image[DiskCopyImage.HeaderSize + 1000] ^= 1;
        Action changed = () => DiskCopyImage.Load(image);
        changed.Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  The checksum adds big-endian words and rotates right after each.
    /// </summary>
    [TestMethod]
    public void ChecksumRotatesRight()
    {
        DiskCopyImage.Checksum([0x00, 0x01]).Should().Be(0x8000_0000);
        DiskCopyImage.Checksum([0x00, 0x01, 0x00, 0x01]).Should().Be(0xC000_0000);
    }

    /// <summary>
    ///  Sectors are in track order: 12 a track on tracks 0-15, then one fewer each 16 tracks.
    /// </summary>
    [TestMethod]
    public void SectorsAreInTrackOrder()
    {
        DiskCopyImage disk = Numbered();
        Index(disk.SectorData(0, 0, 0)).Should().Be(0);
        Index(disk.SectorData(15, 0, 11)).Should().Be(191);
        Index(disk.SectorData(16, 0, 0)).Should().Be(192);
        Index(disk.SectorData(79, 0, 7)).Should().Be(799);
        Index(disk.SectorTags(16, 0, 0)).Should().Be(192);
        DiskCopyImage.SectorsOnTrack(79).Should().Be(8);
        Action outside = () => disk.SectorData(16, 0, 11);
        outside.Should().Throw<ArgumentOutOfRangeException>();
    }

    /// <summary>
    ///  Only 400K and 800K GCR images load.
    /// </summary>
    [TestMethod]
    public void RejectsOtherImages()
    {
        byte[] image = Numbered().ToImage();
        image[0x50] = 3;
        Action mfm = () => DiskCopyImage.Load(image);
        mfm.Should().Throw<InvalidDataException>();
        Action shortImage = () => DiskCopyImage.Load(Numbered().ToImage().AsSpan(0, 1000));
        shortImage.Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  A track holds its sectors' address fields, each once, with the track, sector, side and format byte and their
    ///  checksum, and its length is what was asked for.
    /// </summary>
    [TestMethod]
    public void TrackHoldsEachSector()
    {
        DiskCopyImage disk = Numbered();
        foreach (int track in (int[])[0, 17, 79])
        {
            int bits = 6_200 * DiskCopyImage.SectorsOnTrack(track);
            byte[] data = SonyGcrTrack.Build(disk, track, side: 0, bits);
            data.Length.Should().Be((bits + 7) / 8);
            List<byte> nibbles = Nibbles(data, bits);
            List<int> sectors = [];
            for (int i = 0; i + 10 < nibbles.Count; i++)
            {
                if (nibbles[i] != 0xD5 || nibbles[i + 1] != 0xAA || nibbles[i + 2] != 0x96)
                {
                    continue;
                }

                int[] fields = [.. nibbles.Skip(i + 3).Take(5).Select(n => SectorDiskConverter.Gcr.IndexOf(n))];
                fields[0].Should().Be(track & 0x3F);
                fields[2].Should().Be(track >> 6);
                fields[3].Should().Be(2);
                fields[4].Should().Be(fields[0] ^ fields[1] ^ fields[2] ^ fields[3]);
                nibbles[i + 8].Should().Be(0xDE);
                nibbles[i + 9].Should().Be(0xAA);
                sectors.Add(fields[1]);
            }

            sectors.Order().Should().Equal(Enumerable.Range(0, DiskCopyImage.SectorsOnTrack(track)));
        }

        Action tooShort = () => SonyGcrTrack.Build(disk, 0, 0, bits: 60_000);
        tooShort.Should().Throw<ArgumentOutOfRangeException>();
    }

    // A disk whose every sector's data and tags start with its index.
    private static DiskCopyImage Numbered()
    {
        byte[] data = new byte[409_600];
        byte[] tags = new byte[9_600];
        for (int sector = 0; sector < 800; sector++)
        {
            BinaryPrimitives.WriteUInt16BigEndian(data.AsSpan(sector * 512), (ushort)sector);
            BinaryPrimitives.WriteUInt16BigEndian(tags.AsSpan(sector * 12), (ushort)sector);
            data[(sector * 512) + 2] = 0xA5;
        }

        return DiskCopyImage.Create("Lisa!", data, tags, formatByte: 2);
    }

    private static int Index(ReadOnlySpan<byte> sector) => BinaryPrimitives.ReadUInt16BigEndian(sector);

    // Reads the bits as the state machine does: a byte is done when its top bit is set.
    private static List<byte> Nibbles(byte[] data, int bits)
    {
        List<byte> nibbles = [];
        int latch = 0;
        for (int i = 0; i < bits; i++)
        {
            latch = (latch << 1) | ((data[i >> 3] >> (7 - (i & 7))) & 1);
            if ((latch & 0x80) != 0)
            {
                nibbles.Add((byte)latch);
                latch = 0;
            }
        }

        return nibbles;
    }
}
