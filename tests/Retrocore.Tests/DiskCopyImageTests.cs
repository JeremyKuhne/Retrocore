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

    /// <summary>
    ///  A track's sectors read back from its bits match the disk's, wherever the track's start falls, and a damaged
    ///  sector is left out.
    /// </summary>
    [TestMethod]
    public void TrackReadsBackItsSectors()
    {
        Random random = new(1984);
        byte[] data = new byte[409_600];
        byte[] tags = new byte[9_600];
        random.NextBytes(data);
        random.NextBytes(tags);
        DiskCopyImage disk = DiskCopyImage.Create("source", data, tags, formatByte: 2);
        foreach (int track in (int[])[0, 17, 66, 79])
        {
            int bits = 6_200 * DiskCopyImage.SectorsOnTrack(track);
            byte[] built = SonyGcrTrack.Build(disk, track, side: 0, bits);

            // Turn the track so that its start falls inside a sector.
            byte[] turned = new byte[built.Length];
            int shift = 3_001 + (track * 7);
            for (int bit = 0; bit < bits; bit++)
            {
                int from = (bit + shift) % bits;
                if ((built[from >> 3] & (0x80 >> (from & 7))) != 0)
                {
                    turned[bit >> 3] |= (byte)(0x80 >> (bit & 7));
                }
            }

            DiskCopyImage copy = DiskCopyImage.Create("copy", new byte[409_600], [], formatByte: 2);
            SonyGcrTrack.ReadSectors(turned, bits, copy, track, side: 0).Should().Be(DiskCopyImage.SectorsOnTrack(track));
            copy.IsDirty.Should().BeTrue();
            for (int sector = 0; sector < DiskCopyImage.SectorsOnTrack(track); sector++)
            {
                copy.SectorData(track, 0, sector).ToArray().Should().Equal(disk.SectorData(track, 0, sector).ToArray());
                copy.SectorTags(track, 0, sector).ToArray().Should().Equal(disk.SectorTags(track, 0, sector).ToArray());
            }

            SonyGcrTrack.ReadSectors(turned, bits, copy, track + (track == 79 ? -1 : 1), side: 0)
                .Should().Be(0, "the address fields name another track");
        }

        // Flip a bit in the middle of the first sector's data field: its checksum no longer matches.
        int length = 6_200 * 12;
        byte[] damaged = SonyGcrTrack.Build(disk, 0, side: 0, length);
        int gap = length - (12 * 6_024);
        int middle = gap + 200 + 500 + 3_000;
        damaged[middle >> 3] ^= (byte)(0x80 >> (middle & 7));
        DiskCopyImage blank = DiskCopyImage.Create("blank", new byte[409_600], [], formatByte: 2);
        SonyGcrTrack.ReadSectors(damaged, length, blank, 0, side: 0).Should().Be(11);
        blank.SectorData(0, 0, 0).ToArray().Should().OnlyContain(b => b == 0, "the damaged sector isn't read");
    }

    /// <summary>
    ///  Writing a sector changes the disk only when its bytes change.
    /// </summary>
    [TestMethod]
    public void WriteSectorMarksTheDiskDirty()
    {
        DiskCopyImage disk = Numbered();
        disk.WriteSector(3, 0, 5, disk.SectorTags(3, 0, 5).ToArray(), disk.SectorData(3, 0, 5).ToArray());
        disk.IsDirty.Should().BeFalse("nothing changed");

        byte[] data = new byte[512];
        data[0] = 0x5A;
        disk.WriteSector(3, 0, 5, new byte[12], data);
        disk.IsDirty.Should().BeTrue();
        disk.SectorData(3, 0, 5).ToArray().Should().Equal(data);
        DiskCopyImage.Load(disk.ToImage()).SectorData(3, 0, 5).ToArray().Should().Equal(data);

        Action wrongSize = () => disk.WriteSector(3, 0, 5, new byte[12], new byte[511]);
        wrongSize.Should().Throw<ArgumentOutOfRangeException>();
    }

    /// <summary>
    ///  A disk is a medium: a changed sector or lock moves its version, its snapshot is its DiskCopy 4.2 image, and
    ///  saving clears its changes.
    /// </summary>
    [TestMethod]
    public void IsAMedium()
    {
        DiskCopyImage disk = Numbered();
        disk.Version.Should().Be(0);
        disk.WriteSector(0, 0, 0, disk.SectorTags(0, 0, 0), disk.SectorData(0, 0, 0));
        disk.Version.Should().Be(0, "writing the same bytes changes nothing");
        disk.IsWriteProtected = true;
        disk.Version.Should().Be(1);
        disk.IsDirty.Should().BeFalse("the image doesn't hold the lock");
        disk.IsWriteProtected = true;
        disk.Version.Should().Be(1);
        disk.WriteSector(3, 0, 5, new byte[12], new byte[512]);
        disk.Version.Should().Be(2);

        MediumSnapshot snapshot = disk.Snapshot();
        snapshot.Kind.Should().Be(DiskCopyImage.SnapshotKind);
        snapshot.Version.Should().Be(2);
        snapshot.WriteProtected.Should().BeTrue();
        snapshot.Image.ToArray().Should().Equal(disk.ToImage());
        DiskCopyImage.Load(snapshot.Image.Span).SectorData(3, 0, 5).ToArray().Should().Equal(new byte[512]);

        disk.MarkSaved();
        disk.IsDirty.Should().BeFalse();
        disk.MarkChanged();
        disk.IsDirty.Should().BeTrue();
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

    /// <summary>
    ///  A 720K or 1440K disk's DiskCopy image has its own encoding and no tags, and reads back; a wrong checksum or
    ///  another size is refused.
    /// </summary>
    /// <param name="format">The kind of disk.</param>
    /// <param name="encoding">The encoding in the image.</param>
    [TestMethod]
    [DataRow(Disk35Format.Mfm720, 2)]
    [DataRow(Disk35Format.Mfm1440, 3)]
    public void MfmDisksHaveImagesToo(Disk35Format format, int encoding)
    {
        Disk35Disk disk = Disk35Disk.Blank(format);
        disk.WriteBlock(9, [.. Enumerable.Range(0, 512).Select(i => (byte)i)]);
        byte[] image = new DiskCopyCodec("DC42") { Name = "Name" }.Encode(disk.Snapshot()).Bytes.ToArray();
        image.Length.Should().Be(DiskCopyImage.HeaderSize + ((int)disk.BlockCount * 512));
        image[0x50].Should().Be((byte)encoding);
        (IMedium read, DiskCopyCodec codec) = DiskCopyCodec.LoadMacintosh(image, ".dc42");
        ((Disk35Disk)read).Format.Should().Be(format);
        ((Disk35Disk)read).ToImage().Should().Equal(disk.ToImage());
        codec.Encode(read.Snapshot()).Bytes.ToArray().Should().Equal(image);

        (read, codec) = DiskCopyCodec.LoadMacintosh(disk.ToImage(), ".img");
        ((Disk35Disk)read).Format.Should().Be(format);
        codec.Encode(read.Snapshot()).Bytes.ToArray().Should().Equal(disk.ToImage());

        image[^1] ^= 1;
        Action load = () => DiskCopyCodec.LoadMacintosh(image, ".dc42");
        load.Should().Throw<InvalidDataException>().WithMessage("*checksums*");
        load = () => DiskCopyCodec.LoadMacintosh(image.AsSpan(..^2), ".dc42");
        load.Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  Laid out as on a formatted disk, side 1 of a track starts 3 sectors after side 0, and side 0 of the next track
    ///  5 after that, which is within half a sector of the steps that the Apple IIgs's ROM leaves.
    /// </summary>
    /// <param name="track">The track.</param>
    /// <param name="side">The side.</param>
    /// <param name="slot">How many sectors after the index the first one is.</param>
    [TestMethod]
    [DataRow(0, 0, 0)]
    [DataRow(0, 1, 3)]
    [DataRow(1, 0, 8)]
    [DataRow(1, 1, 11)]
    [DataRow(20, 1, 9)]
    public void FormattedTracksStartAtTheirOwnAngles(int track, int side, int slot)
    {
        DiskCopyImage disk = DiskCopyImage.Create("", new byte[819_200], [], formatByte: 0x22);
        int sectors = DiskCopyImage.SectorsOnTrack(track);
        int bits = 6_340 * sectors;
        byte[] data = SonyGcrTrack.Build(disk, track, side, bits, spread: true);

        // The address field's mark, the track and sector 0, whose GCR byte is $96.
        int position = 0;
        uint last = 0;
        while ((last & 0xFFFF_FF00) != 0xD5AA_9600 || Byte(position + 8) != 0x96)
        {
            position.Should().BeLessThan(bits - 16, "sector 0 is on the track");
            last = (last << 1) | (uint)Bit(position++);
        }

        (position * sectors / bits).Should().Be(slot);

        int Bit(int index) => (data[index >> 3] >> (7 - (index & 7))) & 1;
        int Byte(int end) => Enumerable.Range(end - 8, 8).Aggregate(0, (value, index) => (value << 1) | Bit(index));
    }
}
