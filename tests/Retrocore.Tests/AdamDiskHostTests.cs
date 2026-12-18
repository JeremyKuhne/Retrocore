// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

/// <summary>
///  The Adam's disk drives as the hosts work them: a <c>.dsk</c> image goes in and comes out, a changed disk holds back
///  an eject, saves to its image and as another, and a launch's <c>disks</c> puts disks in both drives.
/// </summary>
[TestClass]
public sealed class AdamDiskHostTests
{
    /// <summary>
    ///  The first drive is the machine's device after the Data Pack drives; a disk written to saves through the host.
    /// </summary>
    [TestMethod]
    public void DisksSaveThroughTheHost()
    {
        string folder = AdamDebugTargetTests.RomFolder();
        try
        {
            using AdamDebugTarget target = AdamDebugTarget.Launch(new()
            {
                ["romDirectory"] = folder,
                ["controllers"] = false
            });

            FloppyDrive drive = (FloppyDrive)target.Devices.Installed.Single(device => device.Id == "disk0");
            drive.Kind.Should().Be(DeviceKind.FloppyDrive);
            drive.Info.SaveFormats.Should().Equal("dsk", "imd", "dmk");
            drive.Media.Should().BeNull();

            string path = Path.Join(folder, "blank.dsk");
            byte[] image = new byte[AdamDiskFormat.SingleSidedLength];
            File.WriteAllBytes(path, image);
            target.DeviceAction(drive, "insert", new JsonObject { ["path"] = path });
            drive.Media?.Label.Should().Be(path);
            drive.Media?.Format.Should().Be(AdamDiskFormat.Name);
            drive.Media?.Changed.Should().BeFalse();

            FloppyDisk disk = drive.Disk ?? throw new InvalidOperationException("The drive is empty.");
            FloppySector sector = disk.Track(cylinder: 2, side: 0).Single(sector => sector.Sector == 5);
            byte[] pattern = Enumerable.Repeat((byte)0x5A, AdamDiskFormat.SectorSize).ToArray();
            disk.Write(sector, pattern, dataAddressMark: 0xFB);
            drive.Media?.Changed.Should().BeTrue();
            MediaActions.Device(drive, "eject", Speaking())?.String("outcome").Should().Be("changed");
            drive.Disk.Should().BeSameAs(disk, "a changed disk stays until it is saved or let go");

            MediaActions.Save(drive, Speaking()).String("outcome").Should().Be("saved");
            drive.Media?.Changed.Should().BeFalse();
            int offset = (2 * 4096) + (4 * AdamDiskFormat.SectorSize);
            byte[] saved = File.ReadAllBytes(path).AsSpan(offset, AdamDiskFormat.SectorSize).ToArray();
            saved.Should().Equal(pattern);

            string copy = Path.Join(folder, "copy.dsk");
            JsonObject saveAs = Speaking();
            saveAs["path"] = copy;
            MediaActions.Save(drive, saveAs).String("outcome").Should().Be("saved");
            drive.Media?.Label.Should().Be(copy);
            File.ReadAllBytes(copy).Should().Equal(File.ReadAllBytes(path));

            target.DeviceAction(drive, "writeProtect", new JsonObject { ["writeProtected"] = true });
            drive.Media?.WriteProtected.Should().BeTrue();
            target.DeviceAction(drive, "eject", []);
            drive.Disk.Should().BeNull();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A launch's <c>disks</c> puts its images in the two drives in order; a third image, or a disk without the drives'
    ///  firmware, is refused.
    /// </summary>
    [TestMethod]
    public void ALaunchPutsDisksInTheDrives()
    {
        string folder = AdamDebugTargetTests.RomFolder();
        try
        {
            string path = Path.Join(folder, "boot.dsk");
            string other = Path.Join(folder, "data.dsk");
            File.WriteAllBytes(path, new byte[AdamDiskFormat.SingleSidedLength]);
            File.WriteAllBytes(other, new byte[AdamDiskFormat.SingleSidedLength]);
            using (AdamDebugTarget target = AdamDebugTarget.Launch(new()
            {
                ["romDirectory"] = folder,
                ["controllers"] = false,
                ["disks"] = new JsonArray(path, other)
            }))
            {
                target.Devices.Installed.Single(device => device.Id == "disk0").Media?.Label.Should().Be(path);
                target.Devices.Installed.Single(device => device.Id == "disk1").Media?.Label.Should().Be(other);
                target.Devices.Installed.Single(device => device.Id == "disk1").Info.Name.Should().Be("Disk drive 2");
            }

            Action three = () => AdamDebugTarget.Launch(new()
            {
                ["romDirectory"] = folder,
                ["disks"] = new JsonArray(path, other, path)
            });

            three.Should().Throw<ArgumentException>().WithMessage("*two disk drives*");

            File.Delete(Path.Join(folder, "adam_fdc", "adam disk u10 ad 31 rev a 09-27-84.u10"));
            Action launch = () => AdamDebugTarget.Launch(new()
            {
                ["romDirectory"] = folder,
                ["disks"] = new JsonArray(path)
            });

            launch.Should().Throw<ArgumentException>().WithMessage("*adam_fdc*");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    // Arguments from a host that speaks the media protocol, as the editor does.
    private static JsonObject Speaking() => new() { ["supportsRetrocoreMedia"] = true };
}
