// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Macintosh;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  The Macintosh SE FDHD: the SWIM in the IWM's place, the 1.4 MB drives and their disks, and Apple's ROM on them.
/// </summary>
[TestClass]
public sealed class MacSEFdhdTests
{
    private const int HighDensitySize = 2880 * 512;

    // The IWM's place on the Macintosh SE, and the bytes from one register to the next.
    private const uint Controller = 0xDF_E1FF;
    private const uint Register = 0x200;

    /// <summary>
    ///  At the IWM's place the SWIM answers as an IWM, until four writes to its mode have it show the ISM; a reset puts
    ///  the IWM back. The other models have an IWM alone.
    /// </summary>
    [TestMethod]
    public void SwimHasTheIwmsPlace()
    {
        MacBus bus = Machine().Bus;
        Swim swim = bus.Swim ?? throw new AssertFailedException("There is no SWIM.");
        bus.Iwm.Should().BeSameAs(swim.Iwm);

        // Q6 on, then the mode through Q7's address, which turns that on.
        MacBusTests.WriteByte(bus, Controller + (13 * Register), value: 0);
        foreach (byte mode in (ReadOnlySpan<byte>)[0x57, 0x17, 0x57, 0x57])
        {
            swim.IsIsm.Should().BeFalse();
            MacBusTests.WriteByte(bus, Controller + (15 * Register), mode);
        }

        swim.IsIsm.Should().BeTrue();
        const uint Setup = 5;
        MacBusTests.WriteByte(bus, Controller + (Setup * Register), value: 0x20);
        swim.Setup.Should().Be((IsmSetups)0x20);
        bus.Reset();
        swim.IsIsm.Should().BeFalse();

        new MacBus(MacModel.MacSE, new byte[MacModel.MacSE.RomSize], ramSize: null, new byte[1024]).Swim.Should().BeNull();
    }

    /// <summary>
    ///  The drives are SuperDrives, which take disks of every size, and say so; the SE's take none of the MFM ones.
    /// </summary>
    [TestMethod]
    public void DrivesTakeEveryDisk()
    {
        MacDrives drives = Machine().Bus.Drives;
        MacFloppyDrive drive = drives.Internal;
        (drives.Upper ?? throw new AssertFailedException("There is no place above.")).Drive.IsSuperDrive.Should().BeTrue();
        drives.External.Drive.IsSuperDrive.Should().BeTrue();
        drive.Info.Controller.Should().Contain("SWIM");
        drives.HardDisks[0].Info.Controller.Should().Contain("SWIM");
        drive.Info.Blanks.Select(blank => blank.Id).Should().Equal("1440K", "800K", "400K");

        foreach (string kind in (ReadOnlySpan<string>)["400K", "800K"])
        {
            drive.Mount(drive.CreateBlank(kind, size: null), kind, "DC42");
            drive.Medium.Should().BeSameAs(drive.Disk).And.NotBeNull();
            drive.MfmDisk.Should().BeNull();
        }

        Disk35Disk disk = (Disk35Disk)drive.CreateBlank("1440K", size: null);
        disk.IsHighDensity.Should().BeTrue();
        int generation = drive.MountGeneration;
        drive.Mount(disk, "big.img", "IMG");
        drive.MountGeneration.Should().NotBe(generation);
        drive.Medium.Should().BeSameAs(disk);
        drive.MfmDisk.Should().BeSameAs(disk);
        drive.Disk.Should().BeNull();
        drive.Media.Should().Be(new MediaState("big.img", "IMG", WriteProtected: false, Changed: false));
        disk.WriteBlock(7, new byte[512]);
        drive.Media?.Changed.Should().BeTrue();
        drive.Saved("other.img", "IMG", whole: true);
        drive.Media.Should().Be(new MediaState("other.img", "IMG", WriteProtected: false, Changed: false));
        drive.SetWriteProtected(writeProtected: true);
        disk.IsWriteProtected.Should().BeTrue();
        drive.Eject().Should().BeSameAs(disk);
        drive.Media.Should().BeNull();

        Action tagless = () => drive.Mount(Disk35Disk.Blank(Disk35Format.Gcr800), "", "");
        tagless.Should().Throw<ArgumentException>();

        MacBus se = new(MacModel.MacSE, new byte[MacModel.MacSE.RomSize], ramSize: null, new byte[1024]);
        MacFloppyDrive small = se.Drives.Internal;
        Action high = () => small.Mount(Disk35Disk.Blank(Disk35Format.Mfm1440), "", "");
        high.Should().Throw<ArgumentException>().WithMessage("Internal drive is an 800K drive, and this is a 1.4 MB disk.*");
        small.Media.Should().BeNull();
    }

    /// <summary>
    ///  A disk that the machine ejects is kept for the host, whichever kind it is.
    /// </summary>
    [TestMethod]
    public void EjectedDiskIsKept()
    {
        MacDrives drives = Machine().Bus.Drives;
        Disk35Disk disk = Disk35Disk.Blank(Disk35Format.Mfm1440);
        drives.Internal.Insert(disk, "big.img", "IMG");
        drives.Select(select: false);
        drives.SetLines(phases: 7, drive: 1);
        drives.SetLines(phases: 7 | 8, drive: 1);
        drives.Internal.Media.Should().BeNull();
        drives.Internal.TakeEjected().Should().Equal(new EjectedMedium(disk, "big.img", "IMG"));
    }

    /// <summary>
    ///  The SE's <c>model</c> makes it the SE FDHD, with the ROM of its own set. A 1.4 MB image, raw or DiskCopy's, saves
    ///  back as it was, with the name in it. The SDK has no source of the ROM yet, which the launch says.
    /// </summary>
    [TestMethod]
    public void LaunchTakesTheModel()
    {
        string folder = MacDebugTargetTests.RomFolder();
        try
        {
            string raw = Path.Join(folder, "raw.dsk"), copy = Path.Join(folder, "copy.image");
            byte[] data = new byte[HighDensitySize];
            for (int i = 0; i < data.Length; i++) { data[i] = (byte)(i * 7); }
            File.WriteAllBytes(raw, data);
            DiskCopyCodec named = new("IMAGE") { Name = "My disk" };
            File.WriteAllBytes(copy, named.Encode(Disk35Disk.Load(data).Snapshot()).Bytes.ToArray());

            JsonObject args = new()
            {
                ["machine"] = "macse",
                ["model"] = "fdhd",
                ["romDirectory"] = folder,
                ["disks"] = new JsonArray(raw, copy)
            };

            MacDebugTarget.MissingRoms("macse", args).Should().Contain("be06e171.rom is missing");
            File.Move(Path.Join(folder, "macse.rom"), Path.Join(folder, "be06e171.rom"));
            MacDebugTarget target = MacDebugTarget.Launch(args);
            target.ContractModel.Should().Be("Macintosh SE FDHD");
            target.MachineState()["machine"]?.GetValue<string>().Should().Be("macse");
            target.Machine.Bus.Swim.Should().NotBeNull();
            target.Hardware()[0].Description.Should().Contain("1989");
            target.Hardware()[1].Description.Should().Contain("macsefd");
            target.Hardware().Single(row => row.Id == "chips").Value.Should().Contain("a SWIM");
            target.Hardware().Single(row => row.Id == "chips").Description.Should().Contain("the SWIM the floppy drives");
            target.Hardware().Single(row => row.Id == "disk").Value.Should().Contain("1.4 MB");

            MacDrives drives = target.Machine.Bus.Drives;
            drives.Internal.Media?.Format.Should().Be("DSK");
            drives.External.Media?.Format.Should().Be("IMAGE");
            data.AsSpan(3 * 512, 512).Clear();
            foreach ((MacFloppyDrive drive, int index) in new[] { (drives.Internal, 0), (drives.External, 1) })
            {
                (drive.MfmDisk ?? throw new AssertFailedException("No disk.")).WriteBlock(3, new byte[512]);
                target.Requests["retro/media"](new() { ["device"] = "disk", ["drive"] = index, ["action"] = "save" });
                JsonObject unlock = new()
                {
                    ["device"] = "disk",
                    ["drive"] = index,
                    ["action"] = "writeProtect",
                    ["writeProtected"] = false
                };

                (target.Requests["retro/media"](unlock)["disks"]?[index]?["mounted"]?.GetValue<bool>()).Should().BeTrue();
                drive.Media?.Changed.Should().BeFalse();
            }

            File.ReadAllBytes(raw).Should().Equal(data);
            byte[] saved = File.ReadAllBytes(copy);
            saved.AsSpan(DiskCopyImage.HeaderSize).ToArray().Should().Equal(data);
            saved.AsSpan(0, 8).ToArray().Should().Equal("\u0007My disk"u8.ToArray());

            args["model"] = "se30";
            Action launch = () => MacDebugTarget.Launch(args);
            launch.Should().Throw<ArgumentException>().WithMessage("*fdhd or left out, not se30.");
            JsonObject sdk = new() { ["machine"] = "macse", ["model"] = "fdhd", ["roms"] = "sdk" };
            MacDebugTarget.MissingRoms("macse", sdk).Should().Contain("no source of the Macintosh SE FDHD's ROM");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Apple's ROM starts the Finder of System 6.0.8 from a 1.4 MB disk, which it reads through the ISM.
    /// </summary>
    [TestMethod]
    public void RomStartsFromAHighDensityDisk()
    {
        MacintoshMachine machine = MacRoms.LoadMachine(MacModel.MacSEFdhd);
        string path = Path.Join(MacRoms.DiskDirectory, "system-6.0.8-1440k.img");
        if (!File.Exists(path)) { Assert.Inconclusive($"{path} is missing."); }
        machine.Bus.Drives.Internal.Insert(Disk35Disk.Load(File.ReadAllBytes(path)));

        // The name of the program that runs, CurApName, once the Finder has started.
        const int ProgramName = 0x910;
        MacDrivesTests.RunUntil(
            machine,
            () => machine.Bus.Ram.Slice(ProgramName, 7).SequenceEqual("\u0006Finder"u8),
            seconds: 60).Should().BeTrue();

        (machine.Bus.Swim ?? throw new AssertFailedException("There is no SWIM.")).IsIsm.Should().BeTrue();
        machine.Bus.Drives.Internal.Drive.IsMfm.Should().BeTrue();
    }

    private static MacintoshMachine Machine() => new(
        MacModel.MacSEFdhd,
        new byte[MacModel.MacSEFdhd.RomSize],
        ramSize: null,
        new byte[1024]);
}
