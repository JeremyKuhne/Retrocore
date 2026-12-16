// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  The Lisa 2's floppy disk controller reading real Lisa disks: its 6504 program (341-0290-B) and disk state machine
///  PROM (341-0172-A) from MAME's sets, the disks DiskCopy 4.2 images from the TOSEC Apple Lisa set.
/// </summary>
/// <remarks>
///  <para>
///   The tests are inconclusive without <c>RETROCORE_LISA_ROMS</c> (MAME's <c>lisa2</c> and <c>lisa2fdc</c> sets
///   unzipped, each in its folder) or <c>RETROCORE_LISA_DISKS</c> (the images). MAME can't check this: its controller
///   has no disk data path.
///  </para>
///  <para>
///   Each test does what the 68000 does through the shared RAM, as MAME's notes in <c>lisafdc.cpp</c> give the Lisa 2
///   boot ROM's read: wait for the controller to clear the command byte after start-up, enable its interrupts
///   (<c>$86</c>, <c>$80</c>), then for each sector clear its interrupt status (<c>$85</c>, <c>$FF</c>) and read
///   (<c>$81</c>, function 0, drive <c>$80</c>, side, sector, track, speed 0, confirm <c>$FF</c>, the drive and
///   confirm bytes as the program checks them at <c>$16AC</c> and <c>$16F7</c>), and wait for FDIR. The program
///   leaves the status at <c>$0008</c>, the tags at <c>$01F4</c> and the data at <c>$0200</c>.
///  </para>
/// </remarks>
[TestClass]
public class LisaFloppyDiskTests
{
    private const string BootDisk = "Lisa Office System (1984)(Apple)(Disk 1 of 5).image";

    // The speed bytes the program starts each zone of 16 tracks with ($1139), which it keeps while the drive's
    // tachometer is in its window.
    private static readonly byte[] s_speeds = [0xD5, 0xC0, 0xA7, 0x89, 0x64];

    /// <summary>
    ///  Every sector of the Office System's boot disk, tags and data.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void ReadsEverySectorOfTheBootDisk()
    {
        LisaDiskController controller = LisaDiskController.Start(BootDisk);
        for (int track = 0; track < DiskCopyImage.Tracks; track++)
        {
            for (int sector = 0; sector < DiskCopyImage.SectorsOnTrack(track); sector++)
            {
                controller.ShouldRead(track, sector);
            }

            controller.Bus.Floppy.SpeedCode.Should().Be(s_speeds[track / 16], "the drive turns at the speed asked for");
        }
    }

    /// <summary>
    ///  Sun Remarketing's 800K upgrade: with its program, 341-8003-B, and the double-sided drive, every sector of
    ///  both sides of an 800K disk (MacWorks Plus's installer, a Macintosh disk), tags and data, and a sector written
    ///  on side 1 reads back while side 0 keeps its own.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void ReadsAndWritesBothSidesOfAn800KDisk()
    {
        string folder = Path.Join(LisaDiskController.DiskDirectory(), "..", "macworks", "macworksPlus");
        string image = Path.GetFullPath(Path.Join(folder, "MacWorks Plus Install Disk 1.dc42"));
        if (!File.Exists(image))
        {
            Assert.Inconclusive("Put the MacWorks images in a macworks folder beside RETROCORE_LISA_DISKS.");
        }

        DiskCopyImage disk = DiskCopyImage.Load(File.ReadAllBytes(image));
        disk.Sides.Should().Be(2);
        LisaDiskController controller = LisaDiskController.Start(disk, doubleSided: true);
        for (int track = 0; track < DiskCopyImage.Tracks; track++)
        {
            for (int side = 0; side < 2; side++)
            {
                for (int sector = 0; sector < DiskCopyImage.SectorsOnTrack(track); sector++)
                {
                    controller.ShouldRead(track, sector, side);
                }
            }
        }

        byte[] tags = new byte[DiskCopyImage.TagSize];
        byte[] data = new byte[DiskCopyImage.SectorSize];
        data.AsSpan().Fill(0x6D);
        byte[] other = disk.SectorData(40, 0, 3).ToArray();
        controller.ShouldWrite(40, 3, tags, data, side: 1);
        controller.ShouldRead(40, 2, side: 0);
        disk.SectorData(40, 1, 3).ToArray().Should().Equal(data);
        controller.ShouldRead(40, 3, side: 1);
        disk.SectorData(40, 0, 3).ToArray().Should().Equal(other);
    }

    /// <summary>
    ///  The program brings a zone's speed byte back into its window: with tracks 0-15's byte (<c>$0010</c>) moved to
    ///  <c>$F0</c>, too slow, a read on track 0 steps the byte by 5 into the window (<c>$1100</c>, counts 803-835,
    ///  bytes 208-216), and leaves the drive at that byte.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void SpeedComesBackIntoItsWindow()
    {
        LisaDiskController controller = LisaDiskController.Start(BootDisk);
        controller.ShouldRead(track: 40, sector: 0);
        controller.Write(0x10, 0xF0);
        controller.ShouldRead(track: 0, sector: 0);
        byte speed = controller.Read(0x10);
        speed.Should().Be(0xD7, "$F0 less five steps of 5 is the first byte in the window");
        controller.Bus.Floppy.SpeedCode.Should().Be(speed);
        controller.Bus.Floppy.Drive.Speed.Should().Be(speed);
    }

    /// <summary>
    ///  Sectors written through the controller's program land in the image and read back, and the sectors around
    ///  them are untouched.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void WritesSectors()
    {
        LisaDiskController controller = LisaDiskController.Start(BootDisk);
        DiskCopyImage original = DiskCopyImage.Load(controller.Disk.ToImage());
        Random random = new(1983);
        foreach ((int track, int sector) in (ReadOnlySpan<(int, int)>)[(0, 5), (40, 0), (79, 7), (40, 9)])
        {
            byte[] tags = new byte[DiskCopyImage.TagSize];
            byte[] data = new byte[DiskCopyImage.SectorSize];
            random.NextBytes(tags);
            random.NextBytes(data);
            controller.ShouldWrite(track, sector, tags, data);
            controller.Disk.SectorTags(track, side: 0, sector).ToArray().Should().Equal(tags);
            controller.Disk.SectorData(track, side: 0, sector).ToArray().Should().Equal(data);
            controller.ShouldRead(track, sector);
        }

        controller.Disk.IsDirty.Should().BeTrue();
        controller.ShouldRead(track: 40, sector: 1);
        controller.Disk.SectorData(40, side: 0, 1).ToArray().Should().Equal(original.SectorData(40, 0, 1).ToArray());
        controller.Disk.SectorData(0, side: 0, 4).ToArray().Should().Equal(original.SectorData(0, 0, 4).ToArray());

        controller.Disk.IsWriteProtected = true;
        controller.Command(0x85, 0xFF);
        controller.Command(0x81, 0x01, 0x80, 0x00, 0x02, 0x00, 0x00, 0xFF);
        controller.WaitForInterrupt();
        controller.Read(8).Should().NotBe(0, "the disk is write-protected");
        controller.Disk.SectorData(0, side: 0, 2).ToArray().Should().Equal(original.SectorData(0, 0, 2).ToArray());
    }

    /// <summary>
    ///  A sector in each zone of every disk of the set, read out of order.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void ReadsEveryDisk()
    {
        string[] images = Directory.GetFiles(LisaDiskController.DiskDirectory(), "*.image");
        images.Should().HaveCount(30);
        foreach (string image in images)
        {
            LisaDiskController controller = LisaDiskController.Start(Path.GetFileName(image));
            controller.ShouldRead(track: 79, sector: 7);
            controller.ShouldRead(track: 40, sector: 9);
            controller.ShouldRead(track: 3, sector: 11);
            controller.ShouldRead(track: 20, sector: 0);
            controller.ShouldRead(track: 63, sector: 4);
        }
    }
}
