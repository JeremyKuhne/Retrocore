// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Coco;
using Retrocore.Machines.Devices;
using Retrocore.Media;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;
using System.Runtime.CompilerServices;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Device enumeration follows the installed controller without owning removed cards.
/// </summary>
[TestClass]
public sealed class DeviceTopologyTests
{
    /// <summary>
    ///  A removed secondary card is not owned by the machine's drive cache.
    /// </summary>
    [TestMethod]
    public void AppleRemovedControllersAreCollectible()
    {
        Apple2Machine machine = Apple();
        WeakReference<DiskIIController>[] removed = [RemoveCard(machine), RemoveCard(machine), RemoveCard(machine)];
        machine.Bus.InstallDiskII(5, Firmware());
        Apple2FloppyDrive installed = machine.DrivesIn(5)[0];
        machine.Devices[0].Should().BeSameAs(installed);

        GC.Collect();
        GC.WaitForPendingFinalizers();
        GC.Collect();

        removed.Should().AllSatisfy(reference => reference.TryGetTarget(out _).Should().BeFalse());
        machine.DrivesIn(5)[0].Should().BeSameAs(installed);
        GC.KeepAlive(machine);
    }

    /// <summary>
    ///  Replacing, removing and reinserting a controller changes the current list, not earlier snapshots.
    /// </summary>
    [TestMethod]
    public void CocoDevicesFollowControllerReplacement()
    {
        CocoDiskController original = new(new byte[CocoRoms.BasicSize]);
        CocoMachine machine = Coco(original);
        IReadOnlyList<IDevice> first = machine.Devices;
        IDevice cartridge = first.Single(device => device.Id == CartridgeSlotIds.Cartridge);
        first.Should().Equal([machine.Cassette, .. original.Drives, machine.Bus.SerialPort.Device, cartridge]);
        machine.Devices.Should().BeSameAs(first);

        CocoDiskController replacement = new(new byte[CocoRoms.BasicSize]);
        machine.Bus.DiskController = replacement;
        IReadOnlyList<IDevice> replaced = machine.Devices;
        replaced.Should().Equal([machine.Cassette, .. replacement.Drives, machine.Bus.SerialPort.Device, cartridge]);
        machine.Devices.Should().BeSameAs(replaced);
        IDevice serial = machine.Bus.SerialPort.Device;
        first.Should().Equal([machine.Cassette, .. original.Drives, serial, cartridge], "an earlier list is a snapshot");

        machine.Bus.DiskController = null;
        machine.Devices.Should().Equal(machine.Cassette, machine.Bus.SerialPort.Device, cartridge);
        machine.Bus.DiskController = original;
        machine.Devices.Should().Equal([machine.Cassette, .. original.Drives, machine.Bus.SerialPort.Device, cartridge]);
    }

    /// <summary>
    ///  A caller retaining an old drive keeps its Undo; only slot 6 reuses that drive on reinstall.
    /// </summary>
    /// <param name="slot">The slot to remove and reinstall.</param>
    [TestMethod]
    [DataRow(5)]
    [DataRow(6)]
    public void AppleRetainedDriveKeepsUndo(int slot)
    {
        Apple2Machine machine = Apple();
        machine.Bus.InstallDiskII(slot, Firmware());
        Apple2FloppyDrive drive = machine.DrivesIn(slot)[0];
        WozDisk disk = SectorDiskConverter.Convert(new byte[35 * 4096], proDosOrder: false);
        drive.Insert(disk, "changed.woz", "WOZ");
        disk.MarkChanged();
        MediaActions.Hardware([drive.Id], machine.Devices, "removeCard", Speaking())?.String("outcome").Should().Be("changed");
        drive.Medium.Should().BeSameAs(disk, "asking does not remove the card or disk");

        JsonObject discard = Speaking();
        discard["generation"] = drive.MountGeneration;
        JsonObject mount = new() { ["device"] = drive.Id, ["generation"] = drive.MountGeneration };
        discard["discards"] = new JsonArray(mount);
        string undo = MediaActions.Device(drive, "eject", discard, (_, _) => drive.Eject())?.String("undo")
            ?? throw new AssertFailedException("The disk was not retained.");

        machine.Bus.RemoveDiskII(slot);
        machine.Devices.Should().BeEmpty();
        GC.Collect();
        GC.WaitForPendingFinalizers();
        GC.Collect();
        MediaActions.Undoable(drive)?.Medium.Should().BeSameAs(disk);
        disk.IsDirty.Should().BeTrue();

        machine.Bus.InstallDiskII(slot, Firmware());
        Apple2FloppyDrive current = machine.DrivesIn(slot)[0];
        machine.Devices[0].Should().BeSameAs(current);
        machine.DrivesIn(slot)[0].Should().BeSameAs(current);
        JsonObject args = Speaking();
        args["medium"] = undo;
        if (slot == 6)
        {
            current.Should().BeSameAs(drive);
            MediaActions.Device(current, "undo", args)?.String("outcome").Should().Be("undone");
            current.Medium.Should().BeSameAs(disk);
        }
        else
        {
            current.Should().NotBeSameAs(drive);
            MediaActions.Undoable(current).Should().BeNull();
            Action failed = () => MediaActions.Device(drive, "undo", args);
            failed.Should().Throw<InvalidOperationException>("the old card has no firmware, so Undo cannot mount");
            MediaActions.Undoable(drive)?.Medium.Should().BeSameAs(disk, "a failed Undo must not lose the disk");
        }
    }

    /// <summary>
    ///  Card removal ejects but never acknowledges dirty media; an old answer cannot release a replacement mount.
    /// </summary>
    /// <param name="slot">The slot to replace.</param>
    [TestMethod]
    [DataRow(5)]
    [DataRow(6)]
    public void AppleReplacementRejectsStaleConfirmation(int slot)
    {
        Apple2Machine machine = Apple();
        DiskIIController original = machine.Bus.InstallDiskII(slot, Firmware());
        Apple2FloppyDrive drive = machine.DrivesIn(slot)[0];
        WozDisk disk = SectorDiskConverter.Convert(new byte[35 * 4096], proDosOrder: false);
        drive.Insert(disk, "original.woz", "WOZ");
        disk.MarkChanged();
        int generation = drive.MountGeneration;
        JsonObject stale = Speaking();
        stale["generation"] = generation;
        JsonObject mount = new() { ["device"] = drive.Id, ["generation"] = generation };
        stale["discards"] = new JsonArray(mount);
        MediaActions.Hardware([drive.Id], machine.Devices, "removeCard", stale).Should().BeNull();
        machine.Bus.RemoveDiskII(slot);
        original.MediaIn(1).Should().BeNull();
        disk.IsDirty.Should().BeTrue("card removal must not save or acknowledge the caller's disk");
        machine.Devices.Should().BeEmpty();

        machine.Bus.InstallDiskII(slot, Firmware());
        Apple2FloppyDrive current = machine.DrivesIn(slot)[0];
        WozDisk next = SectorDiskConverter.Convert(new byte[35 * 4096], proDosOrder: false);
        current.Insert(next, "replacement.woz", "WOZ");
        next.MarkChanged();
        machine.Devices[0].Should().BeSameAs(current);
        MediaActions.Hardware([current.Id], machine.Devices, "removeCard", stale)?.String("outcome").Should().Be("changed");
        bool acted = false;
        Action eject = () => MediaActions.Device(current, "eject", stale, (_, _) => acted = true);
        eject.Should().Throw<InvalidOperationException>().WithMessage("*since you were asked*");
        acted.Should().BeFalse();
        current.Medium.Should().BeSameAs(next);
        next.IsDirty.Should().BeTrue();
    }

    /// <summary>
    ///  A replaced controller retains its dirty disk and Undo; an old mount confirmation cannot eject the new disk.
    /// </summary>
    [TestMethod]
    public void CocoReplacementPreservesMediaAndRejectsStaleConfirmation()
    {
        CocoDiskController original = new(new byte[CocoRoms.BasicSize]);
        CocoMachine machine = Coco(original);
        FloppyDisk disk = DirtyFloppy(0x42);
        original.Drives[0].Insert(disk, "original.dmk", "DMK");
        IDevice old = machine.Devices[1];
        int generation = original.Drives[0].MountGeneration;
        CocoDiskController replacement = new(new byte[CocoRoms.BasicSize]);
        FloppyDisk nextDisk = DirtyFloppy(0x77);
        replacement.Drives[0].Insert(nextDisk, "replacement.dmk", "DMK");
        machine.Bus.DiskController = replacement;
        IDevice current = machine.Devices[1];
        current.Should().BeSameAs(replacement.Drives[0]);
        original.Drives[0].Disk.Should().BeSameAs(disk);
        disk.IsDirty.Should().BeTrue();

        JsonObject stale = Speaking();
        stale["generation"] = generation;
        JsonObject mount = new() { ["device"] = old.Id, ["generation"] = generation };
        stale["discards"] = new JsonArray(mount);
        bool acted = false;
        Action eject = () => MediaActions.Device(current, "eject", stale, (_, _) => acted = true);
        eject.Should().Throw<InvalidOperationException>().WithMessage("*since you were asked*");
        acted.Should().BeFalse();
        replacement.Drives[0].Disk.Should().BeSameAs(nextDisk);
        MediaActions.Hardware([current.Id], machine.Devices, "removeCard", stale)?.String("outcome").Should().Be("changed");

        string undo = MediaActions.Device(old, "eject", stale, (_, _) => original.Drives[0].Eject())?.String("undo")
            ?? throw new AssertFailedException("The old mount's disk was not retained.");

        MediaActions.Undoable(current).Should().BeNull();
        MediaActions.Undoable(old)?.Medium.Should().BeSameAs(disk);
        machine.Bus.DiskController = null;
        machine.Devices.Should().Equal(machine.Cassette, machine.Bus.SerialPort.Device,
            machine.Devices.Single(device => device.Id == CartridgeSlotIds.Cartridge));

        machine.Bus.DiskController = original;
        machine.Devices[1].Should().BeSameAs(old);
        JsonObject args = Speaking();
        args["medium"] = undo;
        MediaActions.Device(machine.Devices[1], "undo", args)?.String("outcome").Should().Be("undone");
        original.Drives[0].Disk.Should().BeSameAs(disk);
        disk.Track(0, 0)[0].Data[0].Should().Be(0x42);
        replacement.Drives[0].Disk.Should().BeSameAs(nextDisk);
        nextDisk.IsDirty.Should().BeTrue();
    }

    /// <summary>
    ///  The new enumerated CoCo drive journals its dirty bytes, recovers them and saves them, without using the old one.
    /// </summary>
    [TestMethod]
    public void CocoReplacementDriveSavesAndRecovers()
    {
        string folder = Path.Join(Path.GetTempPath(), $"retrocore-topology-{Guid.NewGuid():N}");
        string id = $"test-topology-{Guid.NewGuid():N}";
        Directory.CreateDirectory(folder);
        RecoveryJournal? journal = null;
        try
        {
            string image = Path.Join(folder, "disk.dmk");
            FloppyDisk disk = DirtyFloppy(0x42);
            byte[] baseline = DmkFormat.Write(disk);
            File.WriteAllBytes(image, baseline);
            MediaActions.Register(disk, image, FloppyImageCodec.ForImage("DMK", baseline), baseline);
            disk.Write(disk.Track(0, 0)[0], new byte[256], 0xFB);
            CocoMachine machine = Coco(new(new byte[CocoRoms.BasicSize]));
            CocoDiskController replacement = new(new byte[CocoRoms.BasicSize]);
            replacement.Drives[0].Insert(disk, image, "DMK");
            machine.Bus.DiskController = replacement;
            journal = OpenJournal(id);
            journal.Commit(MediaActions.Journal(machine.Devices, journal), close: true);
            journal.Failure.Should().BeNull();
            journal = null;

            CocoMachine recovered = Coco();
            recovered.Devices.Should().Equal(recovered.Cassette, recovered.Bus.SerialPort.Device,
                recovered.Devices.Single(device => device.Id == CartridgeSlotIds.Cartridge));

            recovered.Bus.DiskController = new(new byte[CocoRoms.BasicSize]);
            journal = OpenJournal(id);
            journal.Kept.Should().HaveCount(1);
            MediaActions.Recover(recovered.Devices, journal).Should().BeEmpty();
            FloppyDisk restored = recovered.Bus.DiskController.Drives[0].Disk
                ?? throw new AssertFailedException("The disk was not recovered.");

            restored.IsDirty.Should().BeTrue();
            restored.Track(0, 0)[0].Data.ToArray().Should().Equal(new byte[256]);
            MediaActions.Device(recovered.Devices[1], "save", Speaking())?.String("outcome").Should().Be("saved");
            restored.IsDirty.Should().BeFalse();
            DmkFormat.Read(File.ReadAllBytes(image)).Track(0, 0)[0].Data.ToArray().Should().Equal(new byte[256]);
            journal.Commit(MediaActions.Journal(recovered.Devices, journal), close: true);
            journal.Failure.Should().BeNull();
            journal = null;
        }
        finally
        {
            journal?.Release();
            Directory.Delete(folder, recursive: true);
            Directory.Delete(Path.Join(RecoveryJournal.Root, id), recursive: true);
        }
    }

    [MethodImpl(MethodImplOptions.NoInlining)]
    private static WeakReference<DiskIIController> RemoveCard(Apple2Machine machine)
    {
        DiskIIController card = machine.Bus.InstallDiskII(5, Firmware());
        machine.Devices.Should().HaveCount(2);
        machine.Bus.RemoveDiskII(5);
        machine.Devices.Should().BeEmpty();
        return new(card);
    }

    private static Apple2Machine Apple() => new(Apple2Model.IIeEnhanced, new(new byte[16384], new byte[4096]));

    private static DiskIIFirmware Firmware() => new(new byte[256], new byte[256]);

    private static JsonObject Speaking() => new() { ["supportsRetrocoreMedia"] = true };

    private static RecoveryJournal OpenJournal(string id) =>
        RecoveryJournal.Open(id, []) ?? throw new AssertFailedException("The test's journal is taken.");

    private static FloppyDisk DirtyFloppy(byte value)
    {
        FloppyDisk disk = new();
        FloppySector sector = new(0, 0, 1, new byte[256], doubleDensity: true);
        disk.Add(0, 0, sector);
        byte[] bytes = new byte[256];
        Array.Fill(bytes, value);
        disk.Write(sector, bytes, 0xFB);
        return disk;
    }

    private static CocoMachine Coco(CocoDiskController? controller = null)
    {
        CocoConfiguration configuration = new() { Model = CocoModel.Coco2, RamKilobytes = 64 };
        return new(configuration, CocoRoms.ForCoco12(new byte[CocoRoms.BasicSize], []), controller);
    }
}
