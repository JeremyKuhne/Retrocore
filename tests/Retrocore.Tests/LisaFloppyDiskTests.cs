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
