// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;

namespace Retrocore.Tests;

/// <summary>
///  TI-99/4A sector dumps (<see cref="Ti99DiskFormat"/>): the sectors in TI's linear numbering, track 0 sector 0 first,
///  and a second side's outward from its last track (disk peripheral software specification §6; PHP1240 manual).
/// </summary>
[TestClass]
public class Ti99DiskFormatTests
{
    // An image whose sectors each start with their number, high byte first.
    private static byte[] Image(int tracks, int sides)
    {
        byte[] image = new byte[sides * tracks * Ti99DiskFormat.SectorsPerTrack * Ti99DiskFormat.SectorSize];
        for (int sector = 0; sector < image.Length / Ti99DiskFormat.SectorSize; sector++)
        {
            image[sector * Ti99DiskFormat.SectorSize] = (byte)(sector >> 8);
            image[(sector * Ti99DiskFormat.SectorSize) + 1] = (byte)sector;
            image[(sector * Ti99DiskFormat.SectorSize) + 2] = 0x5A;
        }

        return image;
    }

    private static int Number(FloppySector sector) => (sector.Data[0] << 8) | sector.Data[1];

    /// <summary>
    ///  A double-sided image's sectors 0-359 are side 0's from track 0 inward, and 360-719 side 1's from track 39
    ///  outward: sector 360 on side 1's last track and 719 on its first, each ID naming the cylinder, the side and 0-8.
    /// </summary>
    [TestMethod]
    public void SectorsAreInTisNumbering()
    {
        FloppyDisk disk = Ti99DiskFormat.Read(Image(Ti99DiskFormat.Tracks, sides: 2));

        disk.Cylinders.Should().Be(40);
        disk.Sides.Should().Be(2);
        Number(disk.Track(0, 0)[0]).Should().Be(0);
        Number(disk.Track(1, 0)[0]).Should().Be(9);
        Number(disk.Track(39, 0)[8]).Should().Be(359);
        Number(disk.Track(39, 1)[0]).Should().Be(360);
        Number(disk.Track(0, 1)[8]).Should().Be(719);

        FloppySector sector = disk.Track(38, 1)[4];
        Number(sector).Should().Be(360 + 9 + 4);
        sector.Track.Should().Be(38);
        sector.Side.Should().Be(1);
        sector.Sector.Should().Be(4);
        sector.DoubleDensity.Should().BeFalse();
        sector.Data.Length.Should().Be(256);
    }

    /// <summary>
    ///  Each of the four lengths, 35 or 40 tracks on one side or two, reads and writes back unchanged with no losses.
    /// </summary>
    /// <param name="tracks">The tracks a side.</param>
    /// <param name="sides">The sides.</param>
    /// <param name="length">The image's length.</param>
    [TestMethod]
    [DataRow(40, 1, 92_160)]
    [DataRow(40, 2, 184_320)]
    [DataRow(35, 1, 80_640)]
    [DataRow(35, 2, 161_280)]
    public void ImagesRoundTrip(int tracks, int sides, int length)
    {
        byte[] image = Image(tracks, sides);
        image.Length.Should().Be(length);
        Ti99DiskFormat.IsImage(length).Should().BeTrue();

        FloppyDisk disk = Ti99DiskFormat.Read(image);
        disk.Cylinders.Should().Be(tracks);
        disk.Sides.Should().Be(sides);

        EncodedImage encoded = Ti99DiskFormat.Encode(disk);
        encoded.Losses.Should().BeEmpty();
        encoded.Bytes.Should().Equal(image);
    }

    /// <summary>
    ///  Double-density disks and those of 80 tracks read, by the geometry a formatted disk's first sector gives where
    ///  others have their length, and write back unchanged.
    /// </summary>
    /// <param name="sectorsPerTrack">The sectors a track.</param>
    /// <param name="tracks">The tracks a side.</param>
    /// <param name="sides">The sides.</param>
    /// <param name="length">The image's length.</param>
    [TestMethod]
    [DataRow(9, 40, 2, 184_320)]
    [DataRow(18, 40, 1, 184_320)]
    [DataRow(9, 80, 1, 184_320)]
    [DataRow(16, 40, 1, 163_840)]
    [DataRow(16, 40, 2, 327_680)]
    [DataRow(16, 80, 1, 327_680)]
    [DataRow(18, 40, 2, 368_640)]
    [DataRow(18, 80, 1, 368_640)]
    [DataRow(9, 80, 2, 368_640)]
    [DataRow(16, 80, 2, 655_360)]
    [DataRow(18, 80, 2, 737_280)]
    public void FormattedDisksTellTheirGeometry(int sectorsPerTrack, int tracks, int sides, int length)
    {
        int sectors = sectorsPerTrack * tracks * sides;
        byte[] image = new byte[length];
        for (int i = 0; i < image.Length; i++) { image[i] = (byte)((i / Ti99DiskFormat.SectorSize) + i); }
        "VOLUME    "u8.CopyTo(image);
        image[10] = (byte)(sectors >> 8);
        image[11] = (byte)sectors;
        image[12] = (byte)sectorsPerTrack;
        "DSK "u8.CopyTo(image.AsSpan(13));
        image[17] = (byte)tracks;
        image[18] = (byte)sides;
        image[19] = (byte)(sectorsPerTrack == 9 ? 1 : 2);

        FloppyDisk disk = Ti99DiskFormat.Read(image);
        disk.Cylinders.Should().Be(tracks);
        disk.Sides.Should().Be(sides);
        disk.Track(tracks - 1, sides - 1).Should().HaveCount(sectorsPerTrack)
            .And.OnlyContain(sector => sector.DoubleDensity == (sectorsPerTrack != 9));

        EncodedImage encoded = Ti99DiskFormat.Encode(disk);
        encoded.Losses.Should().BeEmpty();
        encoded.Bytes.Should().Equal(image);
    }

    /// <summary>
    ///  Saving a disk whose first sector doesn't tell a geometry another disk of its length has warns of it, as it would
    ///  read back as the other.
    /// </summary>
    [TestMethod]
    public void AGeometryTheImageDoesNotTellIsLost()
    {
        FloppyDisk disk = new();
        for (int cylinder = 0; cylinder < Ti99DiskFormat.Tracks; cylinder++)
        {
            for (int sector = 0; sector < Ti99DiskFormat.DoubleDensitySectorsPerTrack; sector++)
            {
                disk.Add(cylinder, 0, new((byte)cylinder, 0, (byte)sector, new byte[256], doubleDensity: true));
            }
        }

        EncodedImage encoded = Ti99DiskFormat.Encode(disk);

        encoded.Bytes.Length.Should().Be(184_320);
        encoded.Losses.Should().ContainSingle().Which.Should().Contain("first sector");
    }

    /// <summary>
    ///  A TI drive reads a <c>.dsk</c> file as a sector dump and a DMK image by its extension or header, and saves a
    ///  <c>.dsk</c> as a sector dump (<see cref="FloppyImageCodec.For"/> with the drive's <c>TI99</c>), as the
    ///  recovery journal's format name does.
    /// </summary>
    [TestMethod]
    public void TiDrivesReadAndSaveSectorDumps()
    {
        byte[] image = Image(Ti99DiskFormat.Tracks, sides: 1);
        (FloppyDisk disk, string format) = Trs80DiskImage.ReadTi99(image, ".dsk");
        format.Should().Be(Ti99DiskFormat.Name);

        byte[] dmk = DmkFormat.Encode(disk).Bytes;
        Trs80DiskImage.ReadTi99(dmk, ".dsk").Format.Should().Be("DMK", "its header makes it DMK");
        Trs80DiskImage.ReadTi99(dmk, ".dmk").Format.Should().Be("DMK");

        (FloppyImageCodec.For(".dsk", ["dsk", "dmk"], Ti99DiskFormat.Name)?.Format).Should().Be(Ti99DiskFormat.Name);
        (FloppyImageCodec.For(".dmk", ["dsk", "dmk"], Ti99DiskFormat.Name)?.Format).Should().Be("DMK");
        FloppyImageCodec journal = FloppyImageCodec.For(Ti99DiskFormat.Name, [Ti99DiskFormat.Name])
            ?? throw new AssertFailedException("The journal's format name has no codec.");

        journal.Format.Should().Be(Ti99DiskFormat.Name);
        journal.Encode(disk.Snapshot()).Bytes.Should().Equal(image);
    }

    /// <summary>
    ///  Any other length is not a TI disk.
    /// </summary>
    [TestMethod]
    public void OtherLengthsAreRefused()
    {
        Ti99DiskFormat.IsImage(92_161).Should().BeFalse();
        Ti99DiskFormat.IsImage(0).Should().BeFalse();
        Action read = () => Ti99DiskFormat.Read(new byte[92_161]);
        read.Should().Throw<InvalidDataException>().WithMessage("*92,160*");
    }

    /// <summary>
    ///  Something on a track past the last a 40-track disk has is lost, and the rest saves as a 40-track image.
    /// </summary>
    [TestMethod]
    public void ASpareTrackIsLost()
    {
        byte[] image = Image(Ti99DiskFormat.Tracks, sides: 2);
        FloppyDisk disk = Ti99DiskFormat.Read(image);
        disk.Add(40, 0, new FloppySector(40, 0, 0, new byte[256], doubleDensity: false));

        EncodedImage encoded = Ti99DiskFormat.Encode(disk);

        encoded.Bytes.Should().Equal(image);
        encoded.Losses.Should().ContainSingle().Which.Should().Contain("past 39");

        disk.Add(41, 0, new FloppySector(41, 0, 0, new byte[256], doubleDensity: false));
        disk.Add(42, 0, new FloppySector(42, 0, 0, new byte[256], doubleDensity: false));
        Ti99DiskFormat.Encode(disk).Losses.Should().ContainSingle().Which.Should().Contain("40-42");

        disk.Add(43, 0, new FloppySector(43, 0, 0, new byte[256], doubleDensity: false));
        encoded = Ti99DiskFormat.Encode(disk);
        encoded.Bytes.Length.Should().Be(2 * image.Length, "a disk with more is one of 80 tracks");
        encoded.Losses.Should().Contain(loss => loss.Contains("first sector"), "nothing in it tells the 80 tracks");
    }

    /// <summary>
    ///  A track the image can't hold as it is (a double-density sector, a missing one) is listed as lost.
    /// </summary>
    [TestMethod]
    public void WhatTheImageCannotHoldIsLost()
    {
        FloppyDisk disk = Ti99DiskFormat.Read(Image(Ti99DiskFormat.Tracks, sides: 1));
        disk.Format(3, 0, [new FloppySector(3, 0, 0, new byte[256], doubleDensity: true)]);

        EncodedImage encoded = Ti99DiskFormat.Encode(disk);

        encoded.Losses.Should().HaveCount(2);
        encoded.Bytes.Length.Should().Be(92_160);
    }
}
