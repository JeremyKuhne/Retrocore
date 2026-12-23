// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Apple3;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Trs80;
using Retrocore.Media;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;

namespace Retrocore.Tests;

/// <summary>
///  Each machine lists its installed devices, with metadata and live state.
/// </summary>
[TestClass]
public class DeviceModelTests
{
    private const ushort Command = 0x37EC;
    private const ushort SectorRegister = 0x37EE;
    private const ushort DataRegister = 0x37EF;

    /// <summary>
    ///  A Model I lists its cassette and, with the disk controller, four drives, then the Expansion Interface's
    ///  printer.
    /// </summary>
    [TestMethod]
    public void ModelIListsItsDevices()
    {
        Trs80Machine machine = Trs80MachineTests.Create(new() { Doubler = Trs80Doubler.Tandy });
        machine.Devices.Select(device => device.Id).Should().Equal(
            "cassette",
            "disk0",
            "disk1",
            "disk2",
            "disk3",
            "printer");

        machine.Devices.Select(device => device.Kind).Should().Equal(
            DeviceKind.TapeDrive,
            DeviceKind.FloppyDrive,
            DeviceKind.FloppyDrive,
            DeviceKind.FloppyDrive,
            DeviceKind.FloppyDrive,
            DeviceKind.Printer);

        DeviceInfo drive = machine.Drives[0].Info;
        drive.Name.Should().Be("Drive 0");
        drive.Controller.Should().Contain("Radio Shack");
        drive.Formats.Should().Contain("jv3");
        drive.Operations.Should().HaveFlag(MediaOperations.WriteProtect);
        drive.Sides.Should().Be(2);
        machine.Drives[3].Info.Sides.Should().Be(1, "drive 3's select is the other drives' side select");
        machine.Cassette.Info.Operations.Should().HaveFlag(MediaOperations.Record);
        machine.Drives.Should().AllSatisfy(candidate => candidate.Media.Should().BeNull());

        Trs80Machine bare = Trs80MachineTests.Create(new() { DiskController = false });
        bare.Devices.Select(device => device.Id).Should().Equal("cassette", "printer");
        Trs80Machine keyboardOnly = Trs80MachineTests.Create(new() { ExpansionInterface = false, RamKilobytes = 16 });
        keyboardOnly.Devices.Select(device => device.Id).Should().Equal("cassette");
    }

    /// <summary>
    ///  A drive reports its media, its head and what the controller does with it: seeking, reading, then a
    ///  write that marks the disk changed.
    /// </summary>
    [TestMethod]
    public void ModelIDriveReportsItsState()
    {
        Trs80Machine machine = Trs80MachineTests.Create(new());
        Trs80Bus bus = machine.Bus;
        MediaSpeedPolicy speed = new(new Trs80DebugTarget(machine, revision: null));
        speed.Accelerated.Should().BeFalse();
        FloppyDisk disk = new();
        for (int track = 0; track < 3; track++)
        {
            for (byte sector = 0; sector < 10; sector++)
            {
                disk.Add(track, 0, new((byte)track, 0, sector, new byte[256], doubleDensity: false));
            }
        }

        FloppyDrive drive = machine.Drives[0];
        drive.Insert(disk, "games.dsk", "JV1");
        drive.Media.Should().Be(new MediaState("games.dsk", "JV1", WriteProtected: false, Changed: false));
        drive.Head.Motor.Should().BeFalse();

        bus.Write(0x37E1, 0x01);
        drive.Head.Should().Be(new DiskHead(Motor: true, Selected: true, Track: 0, Side: 0, Sector: null));
        machine.Drives[1].Head.Selected.Should().BeFalse();

        // Seek to track 2: the head steps, then rests.
        bus.Write(DataRegister, 2);
        bus.Write(Command, 0x10);
        bus.Tick();
        drive.Activity.Should().Be(DeviceActivity.Seeking);
        Run(bus);
        drive.Activity.Should().Be(DeviceActivity.Idle);
        drive.Head.Track.Should().Be(2);

        // Read sector 4: the controller shows the sector while it reads.
        bus.Write(SectorRegister, 4);
        bus.Write(Command, 0x88);
        bus.Tick();
        drive.Activity.Should().Be(DeviceActivity.Reading);
        speed.Active(tape: false).Should().BeSameAs(drive);
        speed.Accelerated.Should().BeTrue();
        speed.Set(tape: false, MediaSpeed.Normal);
        speed.Accelerated.Should().BeFalse();
        speed.Set(tape: false, MediaSpeed.Skip);
        speed.Accelerated.Should().BeTrue();
        drive.Head.Sector.Should().Be(4);
        Run(bus);
        speed.Accelerated.Should().BeFalse();

        // Write sector 5: the disk has changed.
        bus.Write(SectorRegister, 5);
        bus.Write(Command, 0xA8);
        bus.Tick();
        drive.Activity.Should().Be(DeviceActivity.Writing);
        Run(bus);
        drive.Media?.Changed.Should().BeTrue();

        drive.SetWriteProtected(writeProtected: true);
        disk.IsWriteProtected.Should().BeTrue();
        drive.Media?.WriteProtected.Should().BeTrue();

        bus.Write(0x37E1, 0x09);
        drive.Head.Side.Should().Be(1, "bit 3 with drive 0 selects side 1");
        drive.Eject().Should().BeSameAs(disk);
        drive.Media.Should().BeNull();
    }

    /// <summary>
    ///  The cassette reports its tape and transport, and reads while the motor runs.
    /// </summary>
    [TestMethod]
    public void ModelICassetteReportsItsTransport()
    {
        Trs80Machine machine = Trs80MachineTests.Create(new());
        Trs80CassetteDrive cassette = machine.Cassette;
        MediaSpeedPolicy speed = new(new Trs80DebugTarget(machine, revision: null));
        cassette.Media.Should().BeNull();
        cassette.Transport.Mode.Should().Be(TapeMode.Stopped);

        cassette.Play(new CassetteImage([0x00, 0x00, 0xA5, 0x55]), "program.cas");
        cassette.Media.Should().Be(new MediaState("program.cas", "CAS", WriteProtected: true, Changed: false));
        cassette.Transport.Should().Be(new TapeTransport(Motor: false, TapeMode.Playing, Position: 0, Length: 4));
        cassette.Activity.Should().Be(DeviceActivity.Idle);

        machine.Bus.Out(0xFF, 0x04);
        cassette.Activity.Should().Be(DeviceActivity.Reading);
        speed.Active(tape: true).Should().BeSameAs(cassette);
        speed.Accelerated.Should().BeTrue();
        speed.Set(tape: true, MediaSpeed.Normal);
        speed.Accelerated.Should().BeFalse();
        speed.Set(tape: true, MediaSpeed.Skip);
        speed.Accelerated.Should().BeTrue();

        // Each pulse waits until the program clears the latch, as the ROM does by writing the port.
        for (int cycle = 0; cycle < machine.Bus.Cassette.CellCycles * 8 * 2; cycle++)
        {
            machine.Bus.Tick();
            if ((machine.Bus.In(0xFF) & 0x80) != 0) { machine.Bus.Out(0xFF, 0x04); }
        }

        cassette.Transport.Position.Should().BeGreaterThan(0);

        cassette.Record(new CassetteImage(), "out.cas");
        cassette.Activity.Should().Be(DeviceActivity.Writing);
        cassette.Media?.WriteProtected.Should().BeFalse();
        cassette.Eject().Should().NotBeNull();
        cassette.Media.Should().BeNull();
    }

    /// <summary>
    ///  An Apple disk's write protection can be taken off, so the machine's writes reach it, and put back.
    /// </summary>
    [TestMethod]
    public void AppleDiskWriteProtectionChanges()
    {
        DiskIIController controller = new();
        controller.SetFirmware(new DiskIIFirmware(new byte[256], new byte[256]));
        Apple2FloppyDrive drive = new(controller, drive: 1, "disk1", "Drive 1", "D1", "drive", "controller");
        drive.Info.Operations.Should().HaveFlag(MediaOperations.WriteProtect);
        Action empty = () => drive.SetWriteProtected(writeProtected: false);
        empty.Should().Throw<InvalidOperationException>();

        drive.Insert(SectorDiskConverter.Convert(new byte[35 * 4096], proDosOrder: false), "blank.dsk", "DSK");
        drive.Media?.WriteProtected.Should().BeTrue("a sector image loads protected");
        drive.SetWriteProtected(writeProtected: false);
        drive.Media?.WriteProtected.Should().BeFalse();
        drive.Disk?.IsWriteProtected.Should().BeFalse();
        drive.SetWriteProtected(writeProtected: true);
        drive.Media?.WriteProtected.Should().BeTrue();
    }

    /// <summary>
    ///  A Disk II drive's mount generation changes whenever a disk goes in or comes out, through the drive or straight
    ///  through its controller, so the same disk put back is not the same mount.
    /// </summary>
    [TestMethod]
    public void DiskMountGenerationCountsEveryMount()
    {
        DiskIIController controller = new();
        controller.SetFirmware(new DiskIIFirmware(new byte[256], new byte[256]));
        Apple2FloppyDrive drive = new(controller, drive: 1, "disk1", "Drive 1", "D1", "drive", "controller");
        WozDisk disk = SectorDiskConverter.Convert(new byte[35 * 4096], proDosOrder: false);
        int empty = drive.MountGeneration;

        drive.Insert(disk, "blank.dsk", "DSK");
        int first = drive.MountGeneration;
        first.Should().NotBe(empty);
        drive.Medium.Should().BeSameAs(disk);

        controller.Eject(1);
        controller.Mount(1, disk);
        drive.MountGeneration.Should().NotBe(first, "the same disk put back is another mount");

        int again = drive.MountGeneration;
        controller.RemoveFirmware();
        drive.MountGeneration.Should().NotBe(again);
        drive.Medium.Should().BeNull();
    }

    /// <summary>
    ///  A save to an image that cannot hold all of a disk leaves it changed, even a disk the machine had not written.
    /// </summary>
    [TestMethod]
    public void LossySaveLeavesTheDiskChanged()
    {
        DiskIIController controller = new();
        controller.SetFirmware(new DiskIIFirmware(new byte[256], new byte[256]));
        Apple2FloppyDrive drive = new(controller, drive: 1, "disk1", "Drive 1", "D1", "drive", "controller");
        drive.Insert(SectorDiskConverter.Convert(new byte[35 * 4096], proDosOrder: false, volume: 7), "seven.woz", "WOZ");
        drive.Media?.Changed.Should().BeFalse();

        drive.Saved("seven.dsk", "DSK", whole: false);
        drive.Media?.Changed.Should().BeTrue();
        drive.Saved("seven.woz", "WOZ");
        drive.Media?.Changed.Should().BeFalse();
    }

    /// <summary>
    ///  A IIe lists its Retrocore Block Controller, and the Disk II drives once the card's firmware is installed.
    /// </summary>
    [TestMethod]
    public void IIeListsItsDevices()
    {
        byte[] system = new byte[16384];
        Array.Fill(system, (byte)0xAA);
        MemoryBlockDevice image = new(new byte[280 * 512], isReadOnly: false);
        Apple2Machine machine = new(Apple2Model.IIeEnhanced, new(system, new byte[4096]), image);
        machine.Devices.Select(device => device.Id).Should().Equal("blockController");
        RetrocoreBlockController storage = machine.BlockController ?? throw new AssertFailedException("slot 7 is empty");
        MediaSpeedPolicy speed = new(new Apple2DebugTarget(machine, Apple2Model.IIeEnhanced));
        storage.Label = "boot.po";
        storage.Media.Should().Be(new MediaState("boot.po", "PO", WriteProtected: false, Changed: false));
        storage.BlockCount.Should().Be(280);
        storage.LastBlock.Should().BeNull();
        storage.Activity.Should().Be(DeviceActivity.Idle);
        speed.Accelerated.Should().BeFalse();
        storage.Info.Operations.Should().Be(
            MediaOperations.Insert | MediaOperations.Eject | MediaOperations.WriteProtect | MediaOperations.Save,
            "its disk goes in and out, and saves");

        machine.Bus.SetRam(auxiliary: false, address: 0x42, value: 1);
        machine.Bus.SetRam(auxiliary: false, address: 0x45, value: 8);
        machine.Bus.Read(0xC0F0).Should().Be(0);
        speed.Active(tape: false).Should().BeSameAs(storage);
        speed.Accelerated.Should().BeTrue();
        speed.Set(tape: false, MediaSpeed.Normal);
        speed.Accelerated.Should().BeFalse();
        speed.Set(tape: false, MediaSpeed.Skip);
        speed.Accelerated.Should().BeTrue();
        machine.Run(40_000);
        speed.Accelerated.Should().BeFalse();

        machine.Drives.Select(drive => drive.Info.Name).Should().Equal("Drive 1", "Drive 2");
        machine.Drives[0].Media.Should().BeNull();
        new Apple2Machine(Apple2Model.IIeEnhanced, new(system, new byte[4096])).Devices.Should().BeEmpty();
    }

    /// <summary>
    ///  Each Apple III disk drive unpaces while selected and reading, including the three external drives.
    /// </summary>
    /// <param name="drive">The drive, from one.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(2)]
    [DataRow(3)]
    [DataRow(4)]
    public void Apple3MediaSpeedTracksEachDrive(int drive)
    {
        Apple3Machine machine = new(new Apple3Roms(new byte[4096], new byte[256]));
        MediaSpeedPolicy speed = new(new Apple3DebugTarget(machine));
        speed.Apply((MediaSpeed.Fast, MediaSpeed.Fast));
        speed.HasDisk.Should().BeTrue();
        speed.Accelerated.Should().BeFalse();
        Apple2FloppyDrive selected = machine.Drives[drive - 1];
        selected.Insert(SectorDiskConverter.Convert(new byte[35 * 4096], proDosOrder: false), "test", "DSK");
        machine.Bus.Disk.SelectDrive(drive);
        machine.Bus.Disk.Read(9, 0);
        speed.Active(tape: false).Should().BeSameAs(selected);
        speed.Accelerated.Should().BeTrue();
        speed.Set(tape: false, MediaSpeed.Normal);
        speed.Accelerated.Should().BeFalse();
        speed.Set(tape: false, MediaSpeed.Skip);
        speed.Accelerated.Should().BeTrue();
        machine.Bus.Disk.Reset();
        speed.Active(tape: false).Should().BeNull();
        speed.Accelerated.Should().BeFalse();
    }

    // Runs until the controller finishes, moving data on each request as a DOS does.
    private static void Run(Trs80Bus bus)
    {
        for (int cycle = 0; cycle < 10 * Trs80Timing.ClockHertz && bus.Disks.IsBusy; cycle++)
        {
            bus.Tick();
            if ((bus.Disks.Peek(0) & 0x02) == 0) { continue; }
            if ((bus.Disks.LastCommand & 0xE0) == 0xA0) { bus.Write(DataRegister, 0x5A); }
            else { bus.Read(DataRegister); }
        }

        bus.Disks.IsBusy.Should().BeFalse();
    }
}
