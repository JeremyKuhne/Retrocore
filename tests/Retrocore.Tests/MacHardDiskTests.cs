// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Machines.Chips.Scsi;
using Retrocore.Machines.Macintosh;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  The Macintosh Plus's places for SCSI hard disks, as a host sees them.
/// </summary>
[TestClass]
public sealed class MacHardDiskTests
{
    /// <summary>
    ///  The Plus has one place at first and takes seven, each at its number's SCSI ID; the 512K has none.
    /// </summary>
    [TestMethod]
    public void PlacesHaveTheirScsiIds()
    {
        MacBus bus = new(MacModel.MacPlus, new byte[MacModel.MacPlus.RomSize]);
        bus.HardDisks.Should().ContainSingle();
        ScsiHardDiskSlot first = bus.HardDisks[0];
        bus.SetHardDiskCount(MacBus.MostHardDisks);
        bus.HardDisks[0].Should().BeSameAs(first);
        bus.HardDisks.Select(disk => disk.Drive.Id).Should().Equal(0, 1, 2, 3, 4, 5, 6);
        bus.ScsiBus?.Devices.OfType<Machines.Chips.Scsi.ScsiHardDisk>().Should().HaveCount(7);
        bus.SetHardDiskCount(2);
        bus.ScsiBus?.Devices.OfType<Machines.Chips.Scsi.ScsiHardDisk>().Select(disk => disk.Id).Should().Equal(0, 1);
        ((Action)(() => bus.SetHardDiskCount(8))).Should().Throw<ArgumentOutOfRangeException>();

        MacBus small = new(MacModel.Mac512K, new byte[MacModel.Mac512K.RomSize]);
        small.HardDisks.Should().BeEmpty();
        ((Action)(() => small.SetHardDiskCount(1))).Should().Throw<ArgumentOutOfRangeException>();
    }

    /// <summary>
    ///  A blank disk has the size it is asked for, and a disk's place tells of its image and its lock.
    /// </summary>
    [TestMethod]
    public void BlankDisksGoInAndComeOut()
    {
        ScsiHardDiskSlot place = new MacBus(MacModel.MacPlus, new byte[MacModel.MacPlus.RomSize]).HardDisks[0];
        place.CreateBlank("20MB", size: null).Should().BeOfType<MemoryBlockDevice>().Which.BlockCount.Should().Be(40_960);
        IMedium blank = place.CreateBlank("MB", 3);
        ((Action)(() => place.CreateBlank("MB", 257))).Should().Throw<ArgumentException>();
        ((Action)(() => place.CreateBlank("400K", size: null))).Should().Throw<ArgumentException>();
        ((Action)(() => place.SetWriteProtected(writeProtected: true))).Should().Throw<InvalidOperationException>();

        int generation = place.MountGeneration;
        place.Mount(blank, "disk.hda", "HDA");
        place.BlockCount.Should().Be(3 * 2048);
        place.Media.Should().Be(new MediaState("disk.hda", "HDA", WriteProtected: false, Changed: false));
        place.MountGeneration.Should().NotBe(generation);
        place.Activity.Should().Be(DeviceActivity.Idle);
        place.SetWriteProtected(writeProtected: true);
        place.Disk?.IsWriteProtected.Should().BeTrue();
        place.Unmount().Should().BeSameAs(blank);
        place.Media.Should().BeNull();
    }
}
