// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Machines.Coleco;
using Retrocore.Machines.Devices;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  The Adam's Data Pack drives as the hosts work them: a <c>.ddp</c> image goes in and comes out, a changed pack holds
///  back an eject, saves to its image and as another, and is kept by the recovery journal.
/// </summary>
[TestClass]
public sealed class AdamDataPackHostTests
{
    /// <summary>
    ///  The drives are the machine's devices; a pack recorded on saves through the host, its changed blocks named.
    /// </summary>
    [TestMethod]
    public void PacksSaveThroughTheHost()
    {
        string folder = AdamDebugTargetTests.RomFolder();
        try
        {
            using AdamDebugTarget target = AdamDebugTarget.Launch(new()
            {
                ["romDirectory"] = folder,
                ["controllers"] = false
            });


            target.Devices.Installed.Select(device => device.Id).Should().Equal("dataPack1", "dataPack2", "disk0", "disk1");
            AdamDataPackDrive drive = (AdamDataPackDrive)target.Devices.Installed[0];
            drive.Kind.Should().Be(DeviceKind.TapeDrive);
            drive.Media.Should().BeNull();

            string path = Path.Join(folder, "blank.ddp");
            File.WriteAllBytes(path, new byte[AdamDataPack.ImageSize]);
            target.DeviceAction(drive, "insert", new JsonObject { ["path"] = path });
            drive.Media?.Label.Should().Be(path);
            drive.Media?.Format.Should().Be("DDP");
            drive.Media?.Changed.Should().BeFalse();
            int generation = drive.MountGeneration;

            AdamDataPack pack = drive.Pack ?? throw new InvalidOperationException("The drive is empty.");
            byte[] data = Filled(0x5A);
            AdamDataPackTests.Record(pack, track: 1, place: 3, data);
            drive.Media?.Changed.Should().BeTrue();
            MediaActions.Device(drive, "eject", Speaking())?.String("outcome").Should().Be("changed");
            drive.Pack.Should().BeSameAs(pack, "a changed pack stays until it is saved or let go");
            MediaActions.Device(drive, "differences", Speaking())?["differences"]?["summary"]?.GetValue<string>()
                .Should().Be("block 67");

            MediaActions.Save(drive, Speaking()).String("outcome").Should().Be("saved");
            drive.Media?.Changed.Should().BeFalse();
            File.ReadAllBytes(path).AsSpan(67 * AdamDataPack.BlockSize, AdamDataPack.BlockSize).ToArray()
                .Should().Equal(data);

            string copy = Path.Join(folder, "copy.ddp");
            JsonObject saveAs = Speaking();
            saveAs["path"] = copy;
            MediaActions.Save(drive, saveAs).String("outcome").Should().Be("saved");
            drive.Media?.Label.Should().Be(copy);
            drive.MountGeneration.Should().Be(generation, "a save is not a new mount");
            File.ReadAllBytes(copy).Should().Equal(File.ReadAllBytes(path));

            target.DeviceAction(drive, "writeProtect", new JsonObject { ["writeProtected"] = true });
            drive.Media?.WriteProtected.Should().BeTrue();
            target.DeviceAction(drive, "eject", []);
            drive.Pack.Should().BeNull();
            drive.MountGeneration.Should().NotBe(generation);

            Action wrong = () => target.DeviceAction(drive, "record", []);
            wrong.Should().Throw<ArgumentException>();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A launch's <c>dataPack1</c> and <c>dataPack2</c> put packs in the drives; without the drive's ROM they are
    ///  refused.
    /// </summary>
    [TestMethod]
    public void ALaunchPutsPacksInTheDrives()
    {
        string folder = AdamDebugTargetTests.RomFolder();
        try
        {
            string first = Path.Join(folder, "first.ddp");
            string second = Path.Join(folder, "second.ddp");
            File.WriteAllBytes(first, new byte[AdamDataPack.ImageSize]);
            File.WriteAllBytes(second, new byte[AdamDataPack.ImageSize]);
            JsonObject args = new()
            {
                ["romDirectory"] = folder,
                ["controllers"] = false,
                ["dataPack1"] = first,
                ["dataPack2"] = second
            };

            using (AdamDebugTarget target = AdamDebugTarget.Launch(args))
            {
                target.Devices.Installed[0].Media?.Label.Should().Be(first);
                target.Devices.Installed[1].Media?.Label.Should().Be(second);
            }

            File.Delete(Path.Join(folder, "adam_ddp", "tape rev a 8865.u24"));
            Action launch = () => AdamDebugTarget.Launch(new()
            {
                ["romDirectory"] = folder,
                ["dataPack1"] = first
            });

            launch.Should().Throw<ArgumentException>().WithMessage("dataPack1 needs MAME's adam_ddp set*");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A changed pack kept as the machine stops goes back in its drive in the next machine, changed against its image.
    /// </summary>
    [TestMethod]
    public void AKeptPackComesBack()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-ddp-").FullName;
        string id = $"test-{Guid.NewGuid():N}";
        try
        {
            string path = Path.Join(folder, "kept.ddp");
            File.WriteAllBytes(path, new byte[AdamDataPack.ImageSize]);
            AdamDataPackDrive drive = new(1);
            AdamDebugTarget.InsertDataPack(drive, path);
            byte[] data = Filled(0x42);
            AdamDataPackTests.Record(drive.Pack ?? throw new InvalidOperationException("The drive is empty."), 0, 5, data);
            RecoveryJournal journal = RecoveryJournal.Open(id, []) ?? throw new InvalidOperationException("Taken.");
            journal.Commit(MediaActions.Journal([drive], journal), close: true);

            AdamDataPackDrive next = new(1);
            AdamDebugTarget.InsertDataPack(next, path);
            RecoveryJournal again = RecoveryJournal.Open(id, []) ?? throw new InvalidOperationException("Taken.");
            again.Kept.Should().HaveCount(1);
            MediaActions.Recover([next], again).Should().BeEmpty();
            next.Media?.Changed.Should().BeTrue("the pack is still changed against its image");
            byte[] image = (next.Pack ?? throw new InvalidOperationException("The drive is empty.")).ToImage();
            image.AsSpan(133 * AdamDataPack.BlockSize, AdamDataPack.BlockSize).ToArray().Should().Equal(data);
            again.Commit(MediaActions.Journal([next], again), close: true);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
            string kept = Path.Join(RecoveryJournal.Root, id);
            if (Directory.Exists(kept)) { Directory.Delete(kept, recursive: true); }
        }
    }

    /// <summary>
    ///  The codec writes a pack's image and refuses another medium's snapshot.
    /// </summary>
    [TestMethod]
    public void TheCodecWritesThePacksImage()
    {
        AdamDataPack pack = new(new byte[AdamDataPack.ImageSize]);
        byte[] data = Filled(0x33);
        AdamDataPackTests.Record(pack, track: 0, place: 0, data);
        MediumSnapshot snapshot = pack.Snapshot();
        snapshot.Kind.Should().Be(AdamDataPack.SnapshotKind);
        byte[] image = new AdamDataPackCodec().Encode(snapshot).Bytes;
        image.AsSpan(128 * AdamDataPack.BlockSize, AdamDataPack.BlockSize).ToArray().Should().Equal(data);

        MediumSnapshot block = new("2mg", 0, WriteProtected: false, new byte[16]);
        Action other = () => new AdamDataPackCodec().Encode(block);
        other.Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  A locked pack records nothing: the firmware's writes go nowhere, and the pack stays as it was.
    /// </summary>
    [TestMethod]
    public void ALockedPackRecordsNothing()
    {
        AdamDataPackDrive drive = new(1);
        AdamDataPack pack = new(new byte[AdamDataPack.ImageSize]) { IsWriteProtected = true };
        pack.IsDirty.Should().BeFalse("a .ddp doesn't hold the lock");
        drive.Insert(pack);
        Transport(drive, stop: false, forward: true, write: true);
        drive.Transport.Mode.Should().Be(TapeMode.Playing);
        for (int cycle = 0; cycle < 1000; cycle++)
        {
            drive.SetHead(1, (cycle & 32) != 0);
            drive.Step();
        }

        Transport(drive, stop: true, forward: false, write: false);
        pack.IsDirty.Should().BeFalse();

        drive.SetWriteProtected(writeProtected: false);
        pack.IsDirty.Should().BeFalse();
        Transport(drive, stop: false, forward: true, write: true);
        drive.Transport.Mode.Should().Be(TapeMode.Recording);
        pack.IsDirty.Should().BeTrue("a pack is changed from the recording's start");
        drive.Activity.Should().Be(DeviceActivity.Writing);
        for (int cycle = 0; cycle < 1000; cycle++)
        {
            drive.SetHead(1, (cycle & 32) != 0);
            drive.Step();
        }

        drive.Saved("saved.ddp", "DDP", whole: true);
        pack.IsDirty.Should().BeTrue("the block being recorded isn't in the save");
        Transport(drive, stop: true, forward: false, write: false);
        pack.IsDirty.Should().BeTrue();
        AdamTapeTrack blank = new AdamDataPack(new byte[AdamDataPack.ImageSize]).Track(1);
        Enumerable.Range(1000, 1000).Should().Contain(
            position => pack.Track(1).IsNegative(position) != blank.IsNegative(position),
            "the recording is on the tape");
    }

    // Sets the transport's lines, with BRAKE, GO REV and SPEED SELECT low.
    private static void Transport(AdamDataPackDrive drive, bool stop, bool forward, bool write) =>
        drive.SetTransport(stop, brake: false, forward, goReverse: false, fast: false, write);

    private static byte[] Filled(byte value)
    {
        byte[] data = new byte[AdamDataPack.BlockSize];
        data.AsSpan().Fill(value);
        return data;
    }

    private static JsonObject Speaking() => new() { ["supportsRetrocoreMedia"] = true };
}
