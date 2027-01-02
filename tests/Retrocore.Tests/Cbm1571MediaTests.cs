// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Commodore;
using Retrocore.Machines.Commodore.Serial;
using Retrocore.Machines.Devices;
using Retrocore.Media;
using Retrocore.Media.Commodore;
using Retrocore.Media.Floppy;
using Retrocore.Media.Volumes;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The 1571's one slot as the host uses it: it takes a Commodore disk or an MFM one of another machine's, gives back
///  whichever it held, and saves each in its own formats.
/// </summary>
[TestClass]
public sealed class Cbm1571MediaTests
{
    private string _root = "";

    /// <summary>
    ///  Makes the test's folder.
    /// </summary>
    [TestInitialize]
    public void Initialize() => _root = Directory.CreateTempSubdirectory("retrocore-1571-media-").FullName;

    /// <summary>
    ///  Removes the test's folder.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_root, recursive: true);

    /// <summary>
    ///  Each kind of disk takes the other's place, and Eject gives back the one that is there.
    /// </summary>
    [TestMethod]
    public void TheSlotHoldsOneDiskOfEitherKind()
    {
        CommodoreFloppyDrive drive = Drive();
        drive.TakesFloppies.Should().BeTrue();
        drive.Media.Should().BeNull();
        string d64 = Save("one.d64", new byte[174848]);
        string imd = Save("two.imd", Kaypro(".imd"));

        Vic20DebugTarget.Insert(drive, d64);
        CommodoreDisk gcr = drive.Disk ?? throw new InvalidOperationException("No disk.");
        drive.Info.SaveFormats.Should().Contain("d64").And.NotContain("imd");
        int mounts = drive.MountGeneration;

        Vic20DebugTarget.Insert(drive, imd);
        drive.Disk.Should().BeNull();
        FloppyDisk mfm = drive.Floppy ?? throw new InvalidOperationException("No disk.");
        drive.MountGeneration.Should().NotBe(mounts);
        drive.Media.Should().Be(new MediaState(imd, "IMD", WriteProtected: false, Changed: false));
        ((IMediumSlot)drive).Medium.Should().BeSameAs(mfm);
        drive.Info.SaveFormats.Should().Contain("imd").And.NotContain("d64");

        drive.Mount(gcr, d64, "D64");
        drive.Floppy.Should().BeNull("a GCR disk takes the MFM disk's place");
        drive.Eject().Should().BeSameAs(gcr);
        drive.Mount(mfm, imd, "IMD");
        drive.SetWriteProtected(writeProtected: true);
        mfm.IsWriteProtected.Should().BeTrue();
        drive.Eject().Should().BeSameAs(mfm);
        drive.Floppy.Should().BeNull();
        drive.Eject().Should().BeNull();
    }

    /// <summary>
    ///  A changed MFM disk saves over its image and as another format, and Undo brings it back after a revert.
    /// </summary>
    /// <param name="extension">The image's extension.</param>
    [TestMethod]
    [DataRow(".imd")]
    [DataRow(".dmk")]
    [DataRow(".img")]
    public void AChangedMfmDiskSavesAndComesBack(string extension)
    {
        CommodoreFloppyDrive drive = Drive();
        byte[] image = Kaypro(extension);
        string path = Save("disk" + extension, image);
        Vic20DebugTarget.Insert(drive, path);
        FloppyDisk disk = drive.Floppy ?? throw new InvalidOperationException("No disk.");
        Change(disk);
        drive.Media?.Changed.Should().BeTrue();
        MediaActions.Device(drive, "save", [])?.String("outcome").Should().Be("saved");
        drive.Media?.Changed.Should().BeFalse();
        File.ReadAllBytes(path).Should().NotEqual(image);

        foreach (string name in (string[])["copy.hfe", "copy.IMG", "copy.ima"])
        {
            string copy = Path.Join(_root, name);
            Vic20DebugTarget.Insert(drive, path);
            MediaActions.Device(drive, "save", new() { ["path"] = copy })?.String("outcome").Should().Be("saved");
            Vic20DebugTarget.Insert(drive, copy);
            FloppyDisk copied = drive.Floppy ?? throw new InvalidOperationException("No disk.");
            KayproFormat.Encode(copied).Bytes.Should().Equal(KayproFormat.Encode(disk).Bytes);
        }

        Vic20DebugTarget.Insert(drive, path);
        disk = drive.Floppy ?? throw new InvalidOperationException("No disk.");
        Change(disk);
        Action<string, JsonObject> machine = (action, args) => Vic20DebugTarget.DriveAction(drive, action, args);
        JsonObject answer = MediaActions.Device(drive, "revert", [], machine) ?? throw new InvalidOperationException("No answer.");
        answer.String("outcome").Should().Be("reverted");
        drive.Floppy.Should().NotBeNull().And.NotBeSameAs(disk);
        JsonObject undo = [];
        undo["medium"] = answer.String("undo");
        MediaActions.Device(drive, "undo", undo)?.String("outcome").Should().Be("undone");
        drive.Floppy.Should().BeSameAs(disk);
        drive.Media?.Changed.Should().BeTrue();
    }

    /// <summary>
    ///  A Kaypro disk that an <c>.img</c> cannot hold whole is still a Kaypro's: the save asks about what it would lose.
    /// </summary>
    [TestMethod]
    public void ADamagedKayproDiskSavesAsAKayproImage()
    {
        CommodoreFloppyDrive drive = Drive();
        Vic20DebugTarget.Insert(drive, Save("disk.imd", Kaypro(".imd")));
        FloppyDisk disk = drive.Floppy ?? throw new InvalidOperationException("No disk.");
        disk.Format(5, 0, disk.Track(5, 0).Skip(1));
        string copy = Path.Join(_root, "copy.img");
        JsonObject args = [];
        args["path"] = copy;
        MediaActions.Device(drive, "save", args)?.String("outcome").Should().Be("losses");
        args["acceptLosses"] = true;
        MediaActions.Device(drive, "save", args)?.String("outcome").Should().Be("saved");
        File.ReadAllBytes(copy).Should().Equal(KayproFormat.Encode(disk).Bytes);
    }

    /// <summary>
    ///  A flux capture of an MFM disk goes in as one, and saves only as another file.
    /// </summary>
    [TestMethod]
    public void ACaptureOfAnMfmDiskGoesIn()
    {
        CommodoreFloppyDrive drive = Drive();
        Vic20DebugTarget.Insert(drive, Save("disk.scp", ScpImageTests.MfmImage(0, 1)));
        drive.Floppy?.Track(1, 0).Should().HaveCount(18);
        drive.Media?.Format.Should().Be("SCP");
        string copy = Path.Join(_root, "copy.imd");
        JsonObject args = [];
        args["path"] = copy;
        MediaActions.Device(drive, "save", args)?.String("outcome").Should().Be("saved");
        ImdFormat.Read(File.ReadAllBytes(copy)).Track(1, 0).Should().HaveCount(18);
    }

    /// <summary>
    ///  An IBM PC's disk saves as an <c>.img</c> of its own sectors, not a Kaypro's.
    /// </summary>
    [TestMethod]
    public void APcDiskSavesAsAPcImage()
    {
        byte[] image = NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == "msdos"), ".img");
        CommodoreFloppyDrive drive = Drive();
        Vic20DebugTarget.Insert(drive, Save("pc.img", image));
        string copy = Path.Join(_root, "copy.img");
        MediaActions.Device(drive, "save", new() { ["path"] = copy })?.String("outcome").Should().Be("saved");
        File.ReadAllBytes(copy).Should().Equal(image);
    }

    /// <summary>
    ///  A 1541 takes no MFM disk, and a 1571 none of more tracks than its head reaches; each keeps the disk it has.
    /// </summary>
    [TestMethod]
    public void WhatADriveCannotReadIsRefused()
    {
        string imd = Save("disk.imd", Kaypro(".imd"));
        CommodoreFloppyDrive small = new Cbm1541(new Cbm1541Roms(new byte[8192], new byte[8192], "1541"), new()).Drive;
        small.TakesFloppies.Should().BeFalse();
        FluentActions.Invoking(() => Vic20DebugTarget.Insert(small, imd)).Should().Throw<Exception>();
        FluentActions.Invoking(() => small.Mount(new FloppyDisk(), "disk", "IMD")).Should().Throw<ArgumentException>();
        FluentActions.Invoking(() => small.Insert(new FloppyDisk(), "disk", "IMD")).Should().Throw<ArgumentException>();

        CommodoreFloppyDrive drive = Drive();
        Vic20DebugTarget.Insert(drive, imd);
        FloppyDisk? held = drive.Floppy;
        string large = Save("large.img", new byte[737280]);
        FluentActions.Invoking(() => Vic20DebugTarget.Insert(drive, large)).Should().Throw<InvalidDataException>()
            .WithMessage("The disk has 80 tracks on a side, and a 1571's head reaches 42.");

        string capture = Save("large.scp", ScpImageTests.MfmImage(0, 50));
        FluentActions.Invoking(() => Vic20DebugTarget.Insert(drive, capture)).Should().Throw<InvalidDataException>()
            .WithMessage("The disk has 51 tracks on a side, and a 1571's head reaches 42.");

        FluentActions.Invoking(() => Vic20DebugTarget.Insert(drive, Save("none.bin", new byte[100]))).Should().Throw<InvalidDataException>();
        drive.Floppy.Should().BeSameAs(held);
    }

    private static CommodoreFloppyDrive Drive() => new Cbm1571(Cbm1571Tests.Roms(), new()).Drive;

    private static byte[] Kaypro(string extension) =>
        NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == "cpm-kaypro2"), extension);

    private static void Change(FloppyDisk disk)
    {
        FloppySector sector = disk.Track(39, 0)[^1];
        byte[] data = sector.Data.ToArray();
        data[0] ^= 0xFF;
        disk.Write(sector, data, sector.DataAddressMark);
    }

    private string Save(string name, byte[] image)
    {
        string path = Path.Join(_root, name);
        File.WriteAllBytes(path, image);
        return path;
    }
}
