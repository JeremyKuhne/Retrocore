// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;
using Retrocore.Media.Floppy;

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
