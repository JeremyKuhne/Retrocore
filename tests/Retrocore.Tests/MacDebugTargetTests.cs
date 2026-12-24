// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.M68000;
using Retrocore.Debug;
using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Chips.Scsi;
using Retrocore.Machines.Macintosh;
using Retrocore.Media;
using System.Buffers.Binary;
using System.Reflection;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The Macintosh 128K, 512K, 512K enhanced and Plus under the debugger: the launch from a folder of ROMs, stopping at the 68000's
///  reset entry, breakpoints and the call stack in the ROM, programs in RAM, the disks, the clock and its parameter
///  RAM. A
///  synthetic ROM stands in for Apple's in most tests; Apple's runs from MAME's sets (see <see cref="MacRoms"/>).
/// </summary>
[TestClass]
public sealed class MacDebugTargetTests
{
    private const uint Entry = 0x40_0008;
    private const uint Call = 0x40_0080;
    private const uint Routine = 0x40_0100;

    // Turns the overlay off, by VIA port A's bit 4, and calls a routine.
    private const string Rom = """
                .cpu M68000
                .org 0
                .dbyt $0000, $8000          ; the stack
                .dbyt $0040, $0008          ; the entry, in the ROM's own addresses
                MOVE.B #$00,[$EFFFFE].L
                MOVE.B #$7F,[$EFE7FE].L
                JMP [$400080].L
                .org $80
                JSR [$400100].L
        Done:   BRA Done
                .org $100
                MOVEQ #1,D0
                RTS
        """;

    /// <summary>
    ///  Each model's launch stops at the ROM's reset entry with its own memory, one floppy drive and the speaker on,
    ///  and lists its hardware and devices; the sound request turns the sound off.
    /// </summary>
    /// <param name="id">The machine.</param>
    /// <param name="name">Its name.</param>
    /// <param name="kilobytes">Its RAM.</param>
    [TestMethod]
    [DataRow("mac128k", "Macintosh 128K", 128)]
    [DataRow("mac512k", "Macintosh 512K", 512)]
    [DataRow("macplus", "Macintosh Plus", 1024)]
    [DataRow("macse", "Macintosh SE", 1024)]
    public void LaunchStopsAtTheResetEntry(string id, string name, int kilobytes)
    {
        string folder = RomFolder();
        try
        {
            MacDebugTarget target = MacDebugTarget.Launch(new() { ["machine"] = id, ["romDirectory"] = folder });
            target.IsInstructionBoundary.Should().BeTrue();
            target.ProgramCounter.Should().Be(Entry);
            target.Frame.StackPointer.Should().Be(0x8000);
            target.Peek(Entry).Should().Be(0x13, "MOVE.B's opcode, from the ROM");
            bool isSE = id == "macse";
            target.Machine.Bus.IsOverlaid.Should().Be(!isSE, "the SE's ends at the ROM's address");
            target.Peek(0x05).Should().Be((byte)(isSE ? 0 : 0x40), "the overlay has the ROM at 0, where RAM is without it");
            target.CallStack.Depth().Should().Be(0);
            target.ContractModel.Should().Be(name);
            target.Machine.Bus.Ram.Length.Should().Be(kilobytes * 1024);
            bool hasScsi = id is "macplus" or "macse";
            string[] hardDisks = hasScsi ? ["hardDisk", "hd20Disk"] : id == "mac512k" ? ["hd20Disk"] : [];
            string[] rows =
            [
                "model", "rom", "memory", "chips", "sound", "disk", .. hardDisks, "serial", "printer", "localTalk",
                "parameterMemory"
            ];

            target.Hardware().Select(row => row.Id).Should().Equal(rows);
            target.Hardware()[2].Value.Should().Be($"{kilobytes} KB");
            target.Devices.Installed.Should().HaveCount(
                3 + hardDisks.Length,
                "the internal drive, the two ports, and a place for a hard disk on each port that takes them");

            target.MachineState().String("machine").Should().Be(id);
            ((string?)target.DisplayState(running: false)["sound"]).Should().Be("speaker");
            target.Requests["retro/sound"](new() { ["mode"] = "off" }).String("mode").Should().Be("off");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  MAME's two sets unzipped side by side give each model its own ROM, and a chip of the wrong size is refused.
    /// </summary>
    [TestMethod]
    public void EachModelTakesItsSetsRom()
    {
        string folder = RomFolder();
        try
        {
            foreach ((string id, char revision) in new[] { ("mac128k", 'a'), ("mac512k", 'b') })
            {
                Directory.CreateDirectory(Path.Join(folder, id));
                foreach (string chip in new[] { $"342-0220-{revision}.u6d", $"342-0221-{revision}.u8d" })
                {
                    File.Move(Path.Join(folder, chip), Path.Join(folder, id, chip));
                }
            }

            string high = Path.Join(folder, "mac512k", "342-0220-b.u6d");
            byte[] bytes = File.ReadAllBytes(high);
            bytes[0x1000] = 0x5A;
            File.WriteAllBytes(high, bytes);
            Launch("mac128k").Peek(0x40_2000).Should().Be(0);
            Launch("mac512k").Peek(0x40_2000).Should().Be(0x5A);

            File.WriteAllBytes(high, new byte[16]);
            Action launch = () => Launch("mac512k");
            launch.Should().Throw<ArgumentException>().WithMessage("*342-0220-b.u6d has 16 bytes, not 32768*");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        MacDebugTarget Launch(string id) =>
            MacDebugTarget.Launch(new() { ["machine"] = id, ["romDirectory"] = folder });
    }

    /// <summary>
    ///  The 512K's <c>model</c> makes it the enhanced one, with the 128K ROM of its own set, 800K drives and no SCSI
    ///  port; another model is refused.
    /// </summary>
    [TestMethod]
    public void ModelMakesThe512KEnhanced()
    {
        string folder = RomFolder();
        try
        {
            JsonObject args = new() { ["machine"] = "mac512k", ["model"] = "512ke", ["romDirectory"] = folder };
            MacDebugTarget target = MacDebugTarget.Launch(args);
            target.ContractModel.Should().Be("Macintosh 512K enhanced");
            target.MachineState()["machine"]?.GetValue<string>().Should().Be("mac512k");
            target.Machine.Bus.Ram.Length.Should().Be(0x8_0000);
            target.Machine.Bus.Scsi.Should().BeNull();
            target.Machine.Bus.Keyboard.HasBuiltInKeypad.Should().BeFalse();
            target.Hardware()[0].Description.Should().Contain("1986");
            target.Hardware()[1].Description.Should().Contain("mac512ke");
            target.Hardware().Select(row => row.Id).Should().NotContain("hardDisk");

            Directory.CreateDirectory(Path.Join(folder, "mac512ke"));
            string chip = Path.Join(folder, "mac512ke", "342-0341-c.u6d");
            File.Move(Path.Join(folder, "342-0341-c.u6d"), chip);
            MacDebugTarget.MissingRoms("mac512k", args).Should().BeNull();
            File.Delete(chip);
            MacDebugTarget.MissingRoms("mac512k", args).Should().Contain("342-0341-c.u6d is missing");

            args["model"] = "512k";
            MacDebugTarget.Launch(args).ContractModel.Should().Be("Macintosh 512K");
            args["model"] = "plus";
            Action launch = () => MacDebugTarget.Launch(args);
            launch.Should().Throw<ArgumentException>().WithMessage("*512k or 512ke, not plus.");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A launch that asks for the dumps, and doesn't have them, says what it needs.
    /// </summary>
    /// <param name="machine">The launch's machine.</param>
    /// <param name="roms">The launch's <c>roms</c>.</param>
    [TestMethod]
    [DataRow("mac128k", "dumps")]
    [DataRow("macse", "dumps")]
    public void LaunchNeedsTheDumps(string machine, string roms)
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-mac-").FullName;
        try
        {
            JsonObject args = new() { ["machine"] = machine, ["roms"] = roms, ["romDirectory"] = folder };
            Action launch = () => MacDebugTarget.Launch(args);
            launch.Should().Throw<ArgumentException>().WithMessage($"*{machine}*");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Every ROM can be the SDK's own build, which the debugger shows. A folder of sources without it is a
    ///  fault.
    /// </summary>
    /// <param name="machine">The launch's machine.</param>
    /// <param name="model">The launch's model, or null.</param>
    /// <param name="source">The ROM's source.</param>
    [TestMethod]
    [DataRow("macplus", null, "PlusRom.asm")]
    [DataRow("mac512k", "512ke", "PlusRom.asm")]
    [DataRow("mac512k", null, "Rom64K.asm")]
    [DataRow("mac128k", null, "Rom64K.asm")]
    [DataRow("macse", null, "SeRom.asm")]
    [DataRow("macse", "fdhd", "SeRom.asm")]
    [DataRow("macse", "classic", "SeRom.asm")]
    public void LaunchBuildsTheRom(string machine, string? model, string source)
    {
        JsonObject args = new() { ["machine"] = machine, ["model"] = model, ["roms"] = "sdk" };
        MacDebugTarget.MissingRoms(machine, args).Should().BeNull();
        MacDebugTarget target = MacDebugTarget.Launch(args);
        DebugInfo debug = new();
        target.AddSdkModules(debug, directory: null);
        target.Hardware()[1].Description.Should().Contain("SDK's build");
        debug.Resolve("FindStartupDisk").Should().BeInRange(0x40_0000, 0x43_FFFF);

        string folder = Directory.CreateTempSubdirectory("retrocore-mac-").FullName;
        try
        {
            args["sdkRoms"] = folder;
            Action launch = () => MacDebugTarget.Launch(args);
            launch.Should().Throw<ArgumentException>().WithMessage($"*{source} is missing*");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  <c>retrocore test</c> asks after each model's own chips: they are missing where the folder lacks them, and not
    ///  where it has them; a chip of the wrong size is a fault.
    /// </summary>
    [TestMethod]
    public void MissingRomsAreTheModels()
    {
        string folder = RomFolder();
        try
        {
            JsonObject args = new() { ["romDirectory"] = folder };
            MacDebugTarget.MissingRoms("mac128k", args).Should().BeNull();
            MacDebugTarget.MissingRoms("mac512k", args).Should().BeNull();
            File.Delete(Path.Join(folder, "342-0221-b.u8d"));
            MacDebugTarget.MissingRoms("mac128k", args).Should().BeNull();
            MacDebugTarget.MissingRoms("mac512k", args).Should().Contain("342-0221-b.u8d is missing").And.NotEndWith(".");
            File.Delete(Path.Join(folder, "342-0341-c.u6d"));
            MacDebugTarget.MissingRoms("macplus", args).Should().Contain("342-0341-c.u6d is missing");
            MacDebugTarget.MissingRoms("macse", args).Should().BeNull();
            File.Delete(Path.Join(folder, "342s0440-b.bin"));
            MacDebugTarget.MissingRoms("macse", args).Should().Contain("342s0440-b.bin is missing");
            args["roms"] = "sdk";
            MacDebugTarget.MissingRoms("mac128k", args).Should().BeNull();
            MacDebugTarget.MissingRoms("macse", args).Should().BeNull("the SDK builds it");

            args["roms"] = "auto";
            File.WriteAllBytes(Path.Join(folder, "342-0221-a.u8d"), [0]);
            Action wrong = () => MacDebugTarget.MissingRoms("mac128k", args);
            wrong.Should().Throw<ArgumentException>().WithMessage("*has 1 bytes*");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  The clock is set to the launch's <c>time</c>, in seconds from the start of 1904; one that isn't a time is
    ///  refused.
    /// </summary>
    [TestMethod]
    public void LaunchSetsTheClock()
    {
        string folder = RomFolder();
        try
        {
            JsonObject args = new() { ["romDirectory"] = folder, ["time"] = "1904-01-02T00:00:05" };
            MacDebugTarget.Launch(args).Machine.Bus.RealTimeClock.Seconds.Should().Be(86_405);
            args["time"] = "noon";
            Action wrong = () => MacDebugTarget.Launch(args);
            wrong.Should().Throw<ArgumentException>().WithMessage("time must be a date and time*");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  The <c>parameterMemory</c> file keeps the clock chip's RAM between sessions: it is written as a session ends,
    ///  loaded by the next launch, checkpointed only once the RAM has changed, and refused at the wrong size.
    /// </summary>
    [TestMethod]
    public void ParameterMemoryIsKeptBetweenSessions()
    {
        string folder = RomFolder();
        string path = Path.Join(folder, "mac.pram");
        try
        {
            JsonObject args = new() { ["romDirectory"] = folder, ["parameterMemory"] = path };
            MacDebugTarget first = MacDebugTarget.Launch(args);
            File.Exists(path).Should().BeFalse("the file is written as the session ends");
            first.Machine.Bus.RealTimeClock.Ram[3] = 0x5A;
            first.SaveRecordings();
            File.ReadAllBytes(path).Should().HaveCount(20);

            MacDebugTarget second = MacDebugTarget.Launch(args);
            second.Machine.Bus.RealTimeClock.Ram[3].Should().Be(0x5A);
            File.Delete(path);
            second.CheckpointRecordings();
            File.Exists(path).Should().BeFalse("the RAM is as the launch loaded it");
            second.Machine.Bus.RealTimeClock.Ram[4] = 0xA5;
            second.CheckpointRecordings();
            File.ReadAllBytes(path)[3..5].Should().Equal(0x5A, 0xA5);

            File.WriteAllBytes(path, new byte[16]);
            Action wrong = () => MacDebugTarget.Launch(args);
            wrong.Should().Throw<ArgumentException>().WithMessage("*has 16 bytes; the clock chip's RAM has 20.");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  <c>disks</c> fills the internal drive, then the external one, which the second disk or <c>externalDrive</c>
    ///  plugs in; the media request ejects and inserts by drive number, and names no drive that isn't there.
    /// </summary>
    [TestMethod]
    public void DisksGoInTheDrives()
    {
        string folder = RomFolder();
        string disk = Path.Join(folder, "first.dc42"), other = Path.Join(folder, "second.image");
        try
        {
            MacintoshMachine machine = new(MacModel.Mac128K, new byte[MacModel.Mac128K.RomSize]);
            MacFloppyDrive drive = machine.Bus.Drives.Internal;
            IMedium blank = drive.CreateBlank("400K", size: null);
            File.WriteAllBytes(disk, new DiskCopyCodec("DC42").Encode(blank.Snapshot()).Bytes.ToArray());
            File.Copy(disk, other);

            JsonObject one = new() { ["romDirectory"] = folder, ["disks"] = new JsonArray(disk) };
            MacDebugTarget target = MacDebugTarget.Launch(one);
            target.Machine.Bus.Drives.HasExternal.Should().BeFalse();
            JsonObject eject = new() { ["device"] = "disk", ["drive"] = 0, ["action"] = "eject" };
            Disks(target.Requests["retro/media"](eject))[0].Bool("mounted").Should().BeFalse();
            JsonObject insert = new() { ["device"] = "disk", ["drive"] = 0, ["action"] = "insert", ["path"] = other };
            Disks(target.Requests["retro/media"](insert))[0].String("path").Should().EndWith("second.image");
            insert["drive"] = 1;
            Action absent = () => target.Requests["retro/media"](insert);
            absent.Should().Throw<ArgumentException>().WithMessage("There is no drive 1.");

            JsonObject two = new() { ["romDirectory"] = folder, ["disks"] = new JsonArray(disk, other) };
            target = MacDebugTarget.Launch(two);
            target.Machine.Bus.Drives.HasExternal.Should().BeTrue();
            Disks(target.DeviceState()["media"]).Select(item => item.Bool("mounted")).Should().Equal(true, true);
            target.Devices.Installed.Should().HaveCount(4);

            JsonObject gone = new() { ["romDirectory"] = folder, ["disks"] = new JsonArray(disk, null) };
            target = MacDebugTarget.Launch(gone);
            Disks(target.DeviceState()["media"]).Select(item => item.Bool("mounted")).Should().Equal([true, false], "an "
                + "entry left empty keeps its drive");

            two["externalDrive"] = false;
            Action nowhere = () => MacDebugTarget.Launch(two);
            nowhere.Should().Throw<ArgumentException>().WithMessage("The second disk goes in the external drive*");
            one["externalDrive"] = true;
            Disks(MacDebugTarget.Launch(one).DeviceState()["media"])
                .Select(item => item.Bool("mounted")).Should().Equal(true, false);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        static JsonNode?[] Disks(JsonNode? media) => [.. media.Array("disks") ?? []];
    }

    /// <summary>
    ///  The launch's <c>printer</c> connects an ImageWriter, which is a device beside its port. The older
    ///  <c>imageWriter</c> does too, and no other printer goes there.
    /// </summary>
    [TestMethod]
    public void ImageWriterIsOnThePrinterPort()
    {
        string folder = RomFolder();
        try
        {
            JsonObject args = new() { ["machine"] = "macplus", ["romDirectory"] = folder };
            MacDebugTarget target = MacDebugTarget.Launch(args);
            Row(target).Value.Should().Be("none");
            args["printer"] = "fx80";
            ((Action)(() => MacDebugTarget.Launch(args))).Should().Throw<ArgumentException>()
                .WithMessage("printer must be none, imagewriter or imagewriter2.");

            args["printer"] = "imagewriter2";
            args["printerSpeed"] = "full";
            target = MacDebugTarget.Launch(args);
            Row(target).Value.Should().Be("ImageWriter II");
            target.Machine.Bus.Printer.Should().BeOfType<Machines.Chips.ImageWriter>().Which.IsInstant.Should().BeTrue();
            args.Remove("printer");
            args["imageWriter"] = true;
            target = MacDebugTarget.Launch(args);
            Row(target).Value.Should().Be("ImageWriter");
            Row(target).Devices.Should().Equal("printer");
            ((IMachine)target.Machine).Devices.Select(device => device.Id).Should()
                .EndWith(["serialA", "serialB", "printer"]);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        static HardwareRow Row(MacDebugTarget target) => target.Hardware().Single(row => row.Id == "printer");
    }

    /// <summary>
    ///  The Macintosh SE's third disk, or <c>upperDrive</c>, puts in its second internal drive, which is drive 2
    ///  whether or not the external one is there; the other models have no place for it.
    /// </summary>
    [TestMethod]
    public void UpperDriveIsTheMacintoshSEs()
    {
        string folder = RomFolder();
        string disk = Path.Join(folder, "upper.dc42");
        try
        {
            MacintoshMachine machine = new(MacModel.MacPlus, new byte[MacModel.MacPlus.RomSize]);
            IMedium blank = machine.Bus.Drives.Internal.CreateBlank("800K", size: null);
            File.WriteAllBytes(disk, new DiskCopyCodec("DC42").Encode(blank.Snapshot()).Bytes.ToArray());

            JsonObject args = new()
            {
                ["machine"] = "macse",
                ["romDirectory"] = folder,
                ["disks"] = new JsonArray(null, null, disk)
            };

            MacDebugTarget target = MacDebugTarget.Launch(args);
            Drives(target).Should().Equal((0, false), (1, false), (2, true));
            Row(target).Value.Should().Be("Two internal and an external, 800K");
            Row(target).Devices.Should().Equal("disk1", "disk2", "disk3");

            args["externalDrive"] = false;
            target = MacDebugTarget.Launch(args);
            Drives(target).Should().Equal((0, false), (2, true));
            Row(target).Value.Should().Be("Two internal, 800K");
            JsonObject eject = new() { ["device"] = "disk", ["drive"] = 2, ["action"] = "eject" };
            target.Requests["retro/media"](eject);
            Drives(target).Should().Equal((0, false), (2, false));
            eject["drive"] = 1;
            Action absent = () => target.Requests["retro/media"](eject);
            absent.Should().Throw<ArgumentException>().WithMessage("There is no drive 1.");

            args["upperDrive"] = false;
            Action launch = () => MacDebugTarget.Launch(args);
            launch.Should().Throw<ArgumentException>().WithMessage("The third disk goes in the upper drive*");
            args.Remove("disks");
            Drives(MacDebugTarget.Launch(args)).Should().Equal((0, false));
            args["upperDrive"] = true;
            Drives(MacDebugTarget.Launch(args)).Should().Equal((0, false), (2, false));

            args["machine"] = "macplus";
            launch.Should().Throw<ArgumentException>().WithMessage("The Macintosh Plus has no place for upperDrive*");
            args["upperDrive"] = false;
            Drives(MacDebugTarget.Launch(args)).Should().Equal((0, false));
            args["disks"] = new JsonArray(null, null, disk);
            launch.Should().Throw<ArgumentException>().WithMessage("The Macintosh Plus has two floppy drives.");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        static HardwareRow Row(MacDebugTarget target) => target.Hardware().Single(row => row.Id == "disk");

        static (int?, bool?)[] Drives(MacDebugTarget target) =>
        [
            .. (target.DeviceState()["media"].Array("disks") ?? [])
                .Select(item => (item.Int("drive"), item.Bool("mounted")))
        ];
    }

    /// <summary>
    ///  The Plus takes 1, 2, 2.5 or 4 MB of memory, and the 512K only its own.
    /// </summary>
    [TestMethod]
    public void PlusTakesItsMemorySizes()
    {
        string folder = RomFolder();
        try
        {
            JsonObject args = new() { ["machine"] = "macplus", ["romDirectory"] = folder, ["ramKilobytes"] = 4096 };
            MacDebugTarget target = MacDebugTarget.Launch(args);
            target.Machine.Bus.Ram.Length.Should().Be(4096 * 1024);
            target.Hardware()[2].Value.Should().Be("4096 KB");

            Action launch = () => MacDebugTarget.Launch(args);
            args["ramKilobytes"] = 512;
            launch.Should().Throw<ArgumentException>()
                .WithMessage("The Macintosh Plus's ramKilobytes is 1024, 2048, 2560, 4096, not 512.");

            args["machine"] = "mac512k";
            args["ramKilobytes"] = 1024;
            launch.Should().Throw<ArgumentException>().WithMessage("*is 512, not 1024.");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  <c>hardDisks</c> connects the Plus's hard disks by their SCSI IDs, an empty entry keeping its place; the media
    ///  request ejects, inserts, locks and saves them by ID, and a file that is no disk's image is refused, as every
    ///  hard disk is on a model without the port.
    /// </summary>
    [TestMethod]
    public void HardDisksGoOnTheScsiPort()
    {
        string folder = RomFolder();
        string first = Path.Join(folder, "first.hda"), second = Path.Join(folder, "second.img");
        try
        {
            File.WriteAllBytes(first, new byte[8 * 512]);
            File.WriteAllBytes(second, new byte[16 * 512]);
            JsonObject args = new()
            {
                ["machine"] = "macplus",
                ["romDirectory"] = folder,
                ["hardDisks"] = new JsonArray(null, first)
            };

            MacDebugTarget target = MacDebugTarget.Launch(args);
            IReadOnlyList<ScsiHardDiskSlot> places = target.Machine.Bus.HardDisks;
            places.Select(place => place.Id).Should().Equal("scsi0", "scsi1");
            places.Select(place => place.BlockCount).Should().Equal(0, 8);
            Disks(target.DeviceState()["media"]).Select(item => item.Bool("mounted")).Should().Equal(false, true);

            JsonObject Request(string action, int drive, string? path = null, bool? writeProtected = null)
            {
                JsonObject request = new() { ["device"] = "hardDisk", ["drive"] = drive, ["action"] = action };
                if (path is not null) { request["path"] = path; }
                if (writeProtected is { } isLocked) { request["writeProtected"] = isLocked; }
                return target.Requests["retro/media"](request);
            }

            Disks(Request("insert", drive: 0, second))[0].String("path").Should().EndWith("second.img");
            places[0].Disk?.WriteBlock(3, [.. Enumerable.Repeat((byte)0x5A, 512)]);
            Request("save", drive: 0);
            File.ReadAllBytes(second)[(3 * 512)..(4 * 512)].Should().OnlyContain(value => value == 0x5A);
            Request("writeProtect", drive: 0, writeProtected: true);
            places[0].Disk?.IsWriteProtected.Should().BeTrue();
            Request("eject", drive: 0);
            places[0].Media.Should().BeNull();
            ((Action)(() => Request("eject", drive: 2))).Should().Throw<ArgumentException>()
                .WithMessage("There is no drive 2.");

            Action launch = () => MacDebugTarget.Launch(args);
            File.WriteAllBytes(first, new byte[700]);
            launch.Should().Throw<InvalidDataException>().WithMessage("first.hda is not a hard disk's image*");
            args["machine"] = "mac512k";
            launch.Should().Throw<ArgumentException>().WithMessage("Only the Macintosh Plus and the*");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        static JsonNode?[] Disks(JsonNode? media) => [.. media.Array("hardDisks") ?? []];
    }

    /// <summary>
    ///  <c>hd20Disks</c> connects Hard Disk 20s to the external drive port, in their order there; the media request takes
    ///  them by it, and a model takes no more than its driver looks for.
    /// </summary>
    [TestMethod]
    public void Hd20DisksGoOnTheDrivePort()
    {
        string folder = RomFolder();
        string first = Path.Join(folder, "first.img"), second = Path.Join(folder, "second.hda");
        try
        {
            File.WriteAllBytes(first, new byte[8 * 512]);
            File.WriteAllBytes(second, new byte[16 * 512]);
            JsonObject args = new()
            {
                ["machine"] = "mac512k",
                ["romDirectory"] = folder,
                ["hd20Disks"] = new JsonArray(null, first, null)
            };

            MacDebugTarget target = MacDebugTarget.Launch(args);
            IReadOnlyList<MacHardDisk20Slot> places = target.Machine.Bus.Drives.HardDisks;
            places.Select(place => place.BlockCount).Should().Equal(0, 8, 0);
            target.InstalledDevices.Select(device => device.Id).Should().ContainInOrder("hd20-0", "hd20-1", "hd20-2");
            HardwareRow row = target.Hardware().Single(row => row.Id == "hd20Disk");
            row.Value.Should().Be("1");
            row.Devices.Should().Equal("hd20-0", "hd20-1", "hd20-2");

            JsonObject insert = new()
            {
                ["device"] = "hd20Disk",
                ["drive"] = 2,
                ["action"] = "insert",
                ["path"] = second
            };

            JsonNode?[] states = [.. target.Requests["retro/media"](insert).Array("hd20Disks") ?? []];
            states.Select(state => state.Bool("mounted")).Should().Equal(false, true, true);
            places[2].BlockCount.Should().Be(16);

            Action launch = () => MacDebugTarget.Launch(args);
            args["machine"] = "macse";
            launch.Should().Throw<ArgumentException>().WithMessage("*takes 2 Hard Disk 20s.");
            args["machine"] = "mac128k";
            launch.Should().Throw<ArgumentException>().WithMessage("The Macintosh 128K takes no Hard Disk 20*");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A launch has the places on the SCSI port that its saved machine's media go in, whatever its own option gives.
    /// </summary>
    [TestMethod]
    public void SavedHardDisksHaveTheirPlaces()
    {
        JsonObject saved = new()
        {
            ["media"] = new JsonObject { ["scsi0"] = null, ["scsi2"] = new JsonObject { ["path"] = "/disk.img" } }
        };

        JsonObject bare = new() { ["machine"] = "macplus" };
        LaunchMedia.WithSaved(bare, saved)["hardDisks"]?.ToJsonString().Should().Be("[null,null,null]");
        JsonObject se = new() { ["machine"] = "macse" };
        LaunchMedia.WithSaved(se, saved)["hardDisks"]?.ToJsonString().Should().Be("[null,null,null]");
        JsonObject one = new() { ["machine"] = "macplus", ["hardDisks"] = new JsonArray("a.img") };
        LaunchMedia.WithSaved(one, saved)["hardDisks"]?.ToJsonString().Should().Be("[\"a.img\",null,null]");
        saved["media"]?.AsObject().Remove("scsi2");
        LaunchMedia.WithSaved(bare, saved).Should().BeSameAs(bare);

        // The Hard Disk 20s' places are in an option of their own.
        saved["media"]?["hd20-1"] = new JsonObject { ["path"] = "/disk.img" };
        JsonObject both = LaunchMedia.WithSaved(one, saved);
        both["hd20Disks"]?.ToJsonString().Should().Be("[null,null]");
        both["hardDisks"]?.ToJsonString().Should().Be("[\"a.img\"]");
        JsonObject small = new() { ["machine"] = "mac512k" };
        LaunchMedia.WithSaved(small, saved)["hd20Disks"]?.ToJsonString().Should().Be("[null,null]");
    }

    /// <summary>
    ///  A floppy disk's data alone, 400K or 800K, is a disk whatever its file's name, and saves back as it was; a
    ///  DiskCopy image named <c>.img</c> saves back as DiskCopy.
    /// </summary>
    [TestMethod]
    public void RawFloppyImagesSaveBackRaw()
    {
        string folder = RomFolder();
        string single = Path.Join(folder, "single.img"), both = Path.Join(folder, "both.dsk");
        string diskCopy = Path.Join(folder, "copy.img");
        try
        {
            byte[] data = new byte[800 * DiskCopyImage.SectorSize];
            for (int i = 0; i < data.Length; i++) { data[i] = (byte)(i * 7); }
            File.WriteAllBytes(single, data);
            File.WriteAllBytes(both, new byte[2 * data.Length]);
            File.WriteAllBytes(
                diskCopy,
                new DiskCopyCodec("DC42").Encode(DiskCopyImage.Create("", data, [], 0x02).Snapshot()).Bytes.ToArray());

            MacDebugTarget target = MacDebugTarget.Launch(new()
            {
                ["machine"] = "macplus",
                ["romDirectory"] = folder,
                ["disks"] = new JsonArray(single, both)
            });

            MacDrives drives = target.Machine.Bus.Drives;
            drives.Internal.Media?.Format.Should().Be("IMG");
            drives.External.Media?.Format.Should().Be("DSK");
            DiskCopyImage disk = Disk(drives.Internal);
            disk.Data.ToArray().Should().Equal(data);
            disk.WriteSector(0, 0, 5, new byte[DiskCopyImage.TagSize], new byte[DiskCopyImage.SectorSize]);
            JsonObject save = new() { ["device"] = "disk", ["drive"] = 0, ["action"] = "save" };
            target.Requests["retro/media"](save);
            data.AsSpan(5 * DiskCopyImage.SectorSize, DiskCopyImage.SectorSize).Clear();
            File.ReadAllBytes(single).Should().Equal(data);

            target.Requests["retro/media"](new()
            {
                ["device"] = "disk",
                ["drive"] = 0,
                ["action"] = "insert",
                ["path"] = diskCopy
            });

            Disk(drives.Internal).WriteSector(0, 0, 5, new byte[DiskCopyImage.TagSize], new byte[DiskCopyImage.SectorSize]);
            target.Requests["retro/media"](save);
            DiskCopyImage.Load(File.ReadAllBytes(diskCopy)).Data.ToArray().Should().Equal(data);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        static DiskCopyImage Disk(MacFloppyDrive drive) =>
            drive.Medium as DiskCopyImage ?? throw new AssertFailedException("No disk.");
    }

    /// <summary>
    ///  Under the debug adapter, a breakpoint in the ROM stops inside a call the call stack follows back to its caller,
    ///  the video request gives the whole screen, and the mouse request moves the mouse.
    /// </summary>
    [TestMethod]
    public void BreakpointCallStackVideoAndMouse()
    {
        string folder = RomFolder();
        try
        {
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "mac128k",
                ["romDirectory"] = folder,
                ["stopOnEntry"] = true
            });

            client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = $"0x{Routine:X6}" })
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            client.Request("continue", new() { ["threadId"] = 1 });
            client.Event("stopped").String("reason").Should().Be("instruction breakpoint");
            Target(client).ProgramCounter.Should().Be(Routine);

            JsonArray frames = client.Request("stackTrace", new() { ["threadId"] = 1 }).Array("stackFrames") ?? [];
            frames.Should().HaveCount(2, "the routine, and its caller");
            frames[1].String("instructionPointerReference").Should().Be($"0x{Call:X6}");

            JsonObject video = client.Request("retro/video", []);
            video.Int("width").Should().Be(512);
            video.Int("height").Should().Be(342);
            Convert.FromBase64String(video.String("pixels") ?? "").Length.Should().Be(512 * 342 * 4);

            client.Request("mac/key", new() { ["code"] = 0x37, ["pressed"] = true });
            client.Request("mac/key", new() { ["code"] = 0x0C, ["pressed"] = true });
            MacKeyboard keyboard = Target(client).Machine.Bus.Keyboard;
            keyboard.IsDown(MacKey.Command).Should().BeTrue();
            client.Request("mac/key", new() { ["code"] = 0x0C, ["pressed"] = false });
            (keyboard.IsDown(MacKey.Q), keyboard.IsDown(MacKey.Command)).Should().Be((false, true));
            client.Request("mac/key", new() { ["releaseAll"] = true });
            keyboard.IsDown(MacKey.Command).Should().BeFalse();

            client.Request("mac/mouse", new() { ["dx"] = 3, ["dy"] = -2, ["pressed"] = true });
            MacMouse mouse = Target(client).Machine.Bus.Mouse;
            (mouse.PendingRight, mouse.PendingDown, mouse.ButtonPressed).Should().Be((3L, -2L, true));
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  With Apple's ROM, a launch's program loads into RAM once the ROM has tested memory, turned the overlay off and
    ///  looked for a disk, and runs from there.
    /// </summary>
    /// <param name="id">The machine.</param>
    /// <param name="kilobytes">Its memory, or null for the model's own.</param>
    /// <param name="variant">The launch's <c>model</c>, or null for none.</param>
    [TestMethod]
    [DataRow("mac128k")]
    [DataRow("mac512k")]
    [DataRow("macplus")]
    [DataRow("macplus", 2560)]
    [DataRow("macplus", 4096)]
    [DataRow("macse")]
    [DataRow("macse", 2560)]
    [DataRow("macse", 4096)]
    [DataRow("mac512k", null, "512ke")]
    public void ProgramRunsOnceTheRomIsReady(string id, int? kilobytes = null, string? variant = null)
    {
        MacModel model = variant is null ? Model(id) : MacModel.Mac512KEnhanced;
        string roms = MacRoms.LaunchRoms(model);
        string folder = Directory.CreateTempSubdirectory("retrocore-mac-").FullName;
        try
        {
            string source = Path.Join(folder, "program.s");
            File.WriteAllText(source, """
                .cpu M68000
                        MOVE.W #$1234,[$018000].L
                        MOVEQ #1,D0
                """);

            using DapTestClient client = new();
            client.Request("initialize", []);
            JsonObject launch = new()
            {
                ["machine"] = id,
                ["roms"] = roms,
                ["romDirectory"] = MacRoms.Directory,
                ["source"] = source,
                ["stopOnEntry"] = true
            };

            if (kilobytes is { } size) { launch["ramKilobytes"] = size; }
            if (variant is not null) { launch["model"] = variant; }
            client.Request("launch", launch);

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            MacDebugTarget target = Target(client);
            target.ProgramCounter.Should().Be(0x01_0000);
            target.Machine.Bus.IsOverlaid.Should().BeFalse();
            Span<byte> ram = target.Machine.Bus.Ram;
            BinaryPrimitives.ReadUInt32BigEndian(ram[0x108..]).Should().Be((uint)ram.Length, "MemTop");
            ram.Length.Should().Be((kilobytes * 1024) ?? model.RamSize);
            if (model.IsSE)
            {
                BinaryPrimitives.ReadUInt32BigEndian(ram[0x30A..])
                    .Should().BeInRange(1, 0xFFFF, "the ROM has its drives, and waits for a hard disk");
            }
            else
            {
                BinaryPrimitives.ReadUInt16BigEndian(ram[0x210..])
                    .Should().BeInRange(1, 2, "the drive the ROM looks in");
            }

            client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = "0x010008" })
            });

            client.Request("continue", new() { ["threadId"] = 1 });
            client.Event("stopped").String("reason").Should().Be("instruction breakpoint");
            target.ProgramCounter.Should().Be(0x01_0008);
            target.Machine.Bus.Ram[0x1_8000..0x1_8002].ToArray().Should().Equal(0x12, 0x34);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  With Apple's ROM, the disassembly writes trap words as their macros, a routine one reached is named with it in
    ///  the call stack, a step out returns after the word, and a step over runs the call.
    /// </summary>
    /// <param name="id">The machine.</param>
    [TestMethod]
    [DataRow("mac128k")]
    [DataRow("mac512k")]
    [DataRow("macplus")]
    [DataRow("macse")]
    public void TrapsAreCallsByName(string id)
    {
        bool isLarge = id is "macplus" or "macse";
        string roms = MacRoms.LaunchRoms(Model(id));
        string folder = Directory.CreateTempSubdirectory("retrocore-mac-").FullName;
        try
        {
            string source = Path.Join(folder, "program.s");
            File.WriteAllText(source, """
                .cpu M68000
                        SUBQ.W #4,A7
                        .dbyt $A975                 ; TickCount
                        MOVE.L [A7]+,D3
                        MOVEQ #16,D0
                        .dbyt $A71E                 ; NewPtr ,SYS,CLEAR
                        MOVE.L A0,D4
                        CLR.L -[A7]
                        PEA [$5678].W
                        PEA [$1234].W
                        .dbyt $A858                 ; BitAnd, which pulls its return address first
                        MOVE.L [A7]+,D5
                        .dbyt $A0FF
                Done:   BRA Done
                """);

            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = id,
                ["roms"] = roms,
                ["romDirectory"] = MacRoms.Directory,
                ["source"] = source,
                ["stopOnEntry"] = true
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            MacDebugTarget target = Target(client);
            JsonArray listing = client.Request("disassemble", new()
            {
                ["memoryReference"] = "0x010000",
                ["instructionCount"] = 12
            }).Array("instructions") ?? [];

            listing.Select(row => row?["instruction"]?.GetValue<string>()).Should().ContainInOrder(
                "_TickCount", "_NewPtr ,SYS,CLEAR", "_BitAnd", ".dbyt $A0FF");

            // The 64K ROM's dispatch table has words, half offsets from the ROM's base, which the dispatcher adds at
            // $2AE; the later ROMs' for the Toolbox has addresses.
            Span<byte> ram = target.Machine.Bus.Ram;
            BinaryPrimitives.ReadUInt32BigEndian(ram[0x2A6..])
                .Should().Be(id == "macse" ? 0x1600u : isLarge ? 0x1400u : 0xB00u, "the system heap's start");

            (target.Regions[1].Start + target.Regions[1].Length)
                .Should().Be((int)BinaryPrimitives.ReadUInt32BigEndian(ram[0x2A6..]), "the named globals end there");

            uint routine = isLarge
                ? BinaryPrimitives.ReadUInt32BigEndian(ram[((id == "macse" ? 0xE00 : 0xC00) + (4 * 0x175))..])
                : BinaryPrimitives.ReadUInt32BigEndian(ram[0x2AE..])
                    + (2u * BinaryPrimitives.ReadUInt16BigEndian(ram[(0x400 + (2 * 0x175))..]));

            client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = $"0x{routine:X6}" })
            });

            client.Request("continue", new() { ["threadId"] = 1 });
            client.Event("stopped").String("reason").Should().Be("instruction breakpoint");
            target.ProgramCounter.Should().Be(routine);
            JsonArray frames = client.Request("stackTrace", new() { ["threadId"] = 1 }).Array("stackFrames") ?? [];
            frames.Should().HaveCount(2);
            frames[0].String("name").Should().EndWith("(_TickCount)");
            frames[1].String("instructionPointerReference").Should().Be("0x010002");

            client.Request("stepOut", new() { ["threadId"] = 1 });
            client.Event("stopped").String("reason").Should().Be("step");
            target.ProgramCounter.Should().Be(0x01_0004, "the call returns after its word");
            for (int step = 0; step < 3; step++)
            {
                client.Request("next", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
            }

            target.ProgramCounter.Should().Be(0x01_000A, "a step over runs the call");
            for (int step = 0; step < 6; step++)
            {
                client.Request("next", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
            }

            target.ProgramCounter.Should().Be(0x01_001A, "the routine returns through a register");
            target.Machine.Processor.Registers.D5.Should().Be(0x1230);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  With Apple's ROM, a function breakpoint stops at a trap by its name, and with a log message writes its
    ///  parameters.
    /// </summary>
    [TestMethod]
    public void BreakpointsNameTraps()
    {
        string roms = MacRoms.LaunchRoms(Model("macplus"));
        string folder = Directory.CreateTempSubdirectory("retrocore-mac-").FullName;
        try
        {
            string source = Path.Join(folder, "program.s");
            File.WriteAllText(source, """
                .cpu M68000
                        MOVEQ #16,D0
                        .dbyt $A71E                 ; NewPtr ,SYS,CLEAR
                        SUBQ.W #4,A7
                        .dbyt $A975                 ; TickCount
                        MOVE.L [A7]+,D3
                Done:   BRA Done
                """);

            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "macplus",
                ["roms"] = roms,
                ["romDirectory"] = MacRoms.Directory,
                ["source"] = source,
                ["stopOnEntry"] = true
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            client.Request("setFunctionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(
                    new JsonObject { ["name"] = "trap TickCount" },
                    new JsonObject { ["name"] = "trap $A11E", ["logMessage"] = "{trap} from {PC}" },
                    new JsonObject { ["name"] = "trap nothing" },
                    new JsonObject { ["name"] = "sos OPEN" })
            }).Array("breakpoints")?.OfType<JsonObject>().Select(breakpoint => breakpoint.Bool("verified"))
                .Should().Equal(true, true, false, false);

            client.Request("continue", new() { ["threadId"] = 1 });
            client.Event("output").String("output").Should().Contain("NewPtr 16 bytes from $10002");
            client.Event("stopped").String("description").Should().Be("Macintosh call TickCount ($A975) at $010006.");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  The system's low-memory globals have their names in the Memory view and its listing once the ROM turns the
    ///  overlay off: until then the ROM is there.
    /// </summary>
    [TestMethod]
    public void LowMemoryGlobalsAreNamed()
    {
        string folder = RomFolder();
        try
        {
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "mac128k",
                ["romDirectory"] = folder,
                ["stopOnEntry"] = true
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            JsonArray Labels() => client.Request("retro/memory/labels", new()
            {
                ["memoryReference"] = "0x000000"
            }).Array("labels") ?? [];

            Labels().Should().NotContain(label => label.String("name") == "Ticks", "the ROM is at 0");

            client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = "0x400100" })
            });

            client.Request("continue", new() { ["threadId"] = 1 });
            client.Event("stopped").String("reason").Should().Be("instruction breakpoint");
            JsonArray labels = Labels();
            labels.Should().Contain(label => label.String("name") == "Ticks" && label.Int("address") == 0x016A);
            labels.Should().Contain(label => label.String("name") == "ResErr" && label.Int("address") == 0x0A60);

            // MOVE.L [Ticks].W,D0
            MacDebugTarget target = Target(client);
            new byte[] { 0x20, 0x38, 0x01, 0x6A }.CopyTo(target.Machine.Bus.Ram[0x1_0000..]);
            JsonObject listing = client.Request("retro/memory/listing", new()
            {
                ["memoryReference"] = "0x010000",
                ["address"] = 0,
                ["count"] = 1
            });

            listing.Array("lines")?[0].String("text").Should().Contain("Ticks");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Each of the SDK's equates of low memory has an address of its own there, and a description.
    /// </summary>
    /// <param name="name">The source.</param>
    /// <param name="count">How many it has.</param>
    /// <param name="start">Where they start.</param>
    /// <param name="end">The address after them.</param>
    /// <param name="alias">A name of one, historical where it has one.</param>
    /// <param name="address">Its address.</param>
    [TestMethod]
    [DataRow("LowMemory.asm", 142, 0x100, 0xB00, "SysParam", 0x1F8)]
    [DataRow("LowMemory128KRom.asm", 13, 0x100, 0x1400, "WidthPtr", 0xB10)]
    [DataRow("LowMemory256KRom.asm", 3, 0x100, 0x1600, "TimeDBRA", 0xD00)]
    public void LowMemoryEquatesAreDocumented(string name, int count, int start, int end, string alias, int address)
    {
        string source = Path.Join(AppContext.BaseDirectory, "Sdk", "Roms", "Macintosh", name);
        AssemblyResult result = MacDebugTarget.AssembleLowMemory(source);
        result.Success.Should().BeTrue();
        AssemblySymbol[] symbols = [.. result.SymbolDefinitions];
        symbols.Should().HaveCount(count);
        symbols.Select(symbol => symbol.Value).Should().OnlyHaveUniqueItems().And.BeInAscendingOrder();
        symbols.Should().OnlyContain(symbol => symbol.IsConstant && symbol.Value >= start && symbol.Value < end);
        SourceMapModule module = new(result, area: null, equates: M68000Isa.Description);
        module.AddressConstants.Should().HaveCount(symbols.Length);
        symbols.Where(symbol => string.IsNullOrEmpty(module.Documentation.Find(symbol.Name)?.Summary))
            .Should().BeEmpty();

        module.TryResolve(alias, out long value).Should().BeTrue();
        value.Should().Be(address);
    }

    /// <summary>
    ///  The 128K ROM's own globals have their names on the Plus, the 512K enhanced and the SE, and not on the 512K,
    ///  where the 64K ROM has its heap; the SE's own have theirs there alone.
    /// </summary>
    /// <param name="id">The machine.</param>
    /// <param name="variant">The launch's <c>model</c>.</param>
    [TestMethod]
    [DataRow("mac512k", "")]
    [DataRow("mac512k", "512ke")]
    [DataRow("macplus", "")]
    [DataRow("macse", "")]
    public void LargeRomsGlobalsHaveNames(string id, string variant)
    {
        string folder = RomFolder();
        try
        {
            bool isSE = id == "macse";
            bool isLarge = isSE || id == "macplus" || variant == "512ke";
            JsonObject args = new() { ["machine"] = id, ["model"] = variant, ["romDirectory"] = folder };
            MacDebugTarget target = MacDebugTarget.Launch(args);
            DebugInfo debug = new();
            target.AddSdkModules(debug, directory: null);
            debug.Resolve("Ticks").Should().Be(0x16A);
            Func<long> font = () => debug.Resolve("SysFontFam");
            if (isLarge) { font().Should().Be(0xBA6); }
            else { font.Should().Throw<FormatException>(); }

            Func<long> speed = () => debug.Resolve("TimeDBRA");
            if (isSE) { speed().Should().Be(0xD00); }
            else { speed.Should().Throw<FormatException>(); }

            target.Regions[1].Length.Should().Be(isSE ? 0x1500 : isLarge ? 0x1300 : 0xA00);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  <c>localTalk</c> puts the box on the printer port, which has no place for an ImageWriter too, and a machine
    ///  that is off has it without a cable.
    /// </summary>
    [TestMethod]
    public void LaunchConnectsLocalTalk()
    {
        JsonObject args = new() { ["machine"] = "macplus", ["roms"] = "sdk" };
        using (MacDebugTarget none = MacDebugTarget.Launch(args)) { Value(none).Should().Be("None"); }

        args["localTalk"] = "computer";
        using (MacDebugTarget target = MacDebugTarget.Launch(args))
        {
            Value(target).Should().Be("This computer");
            target.Machine.Bus.LocalTalk.Should().NotBeNull();
        }

        using (MacDebugTarget off = MacDebugTarget.Launch(args, connects: false))
        {
            Value(off).Should().Be("This computer");
            off.Machine.Bus.LocalTalk.Should().BeNull();
        }

        Action launch = () => MacDebugTarget.Launch(args);
        args["imageWriter"] = true;
        launch.Should().Throw<ArgumentException>().WithMessage("*both go on the printer port*");
        args["localTalk"] = "none";
        launch.Should().NotThrow();
        args["localTalk"] = "town";
        launch.Should().Throw<ArgumentException>().WithMessage("localTalk is *not \"town\".");

        static string Value(MacDebugTarget target) => target.Hardware().Single(row => row.Id == "localTalk").Value;
    }

    private static MacModel Model(string id) => id switch
    {
        "macse" => MacModel.MacSE,
        "macplus" => MacModel.MacPlus,
        "mac512k" => MacModel.Mac512K,
        _ => MacModel.Mac128K
    };

    private static MacDebugTarget Target(DapTestClient client) => (MacDebugTarget)(typeof(DebugSession)
        .GetField("_target", BindingFlags.Instance | BindingFlags.NonPublic)
        ?.GetValue(client.Session) ?? throw new AssertFailedException("No target field."));

    /// <summary>
    ///  Writes the synthetic ROM as each model's chips, in one folder.
    /// </summary>
    /// <returns>The folder, which the caller deletes.</returns>
    internal static string RomFolder()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-mac-").FullName;
        byte[] rom = LisaBusTests.Rom(Rom);
        byte[] high = new byte[MacModel.Mac128K.RomSize / 2], low = new byte[high.Length];
        for (int index = 0; index < rom.Length / 2; index++)
        {
            high[index] = rom[2 * index];
            low[index] = rom[(2 * index) + 1];
        }

        foreach (char revision in "ab")
        {
            File.WriteAllBytes(Path.Join(folder, $"342-0220-{revision}.u6d"), high);
            File.WriteAllBytes(Path.Join(folder, $"342-0221-{revision}.u8d"), low);
        }

        Array.Resize(ref high, MacModel.MacPlus.RomSize / 2);
        Array.Resize(ref low, high.Length);
        File.WriteAllBytes(Path.Join(folder, "342-0341-c.u6d"), high);
        File.WriteAllBytes(Path.Join(folder, "342-0342-b.u8d"), low);
        Array.Resize(ref rom, MacModel.MacSE.RomSize);
        File.WriteAllBytes(Path.Join(folder, "macse.rom"), rom);
        File.WriteAllBytes(Path.Join(folder, "342s0440-b.bin"), new byte[AdbTransceiver.FirmwareSize]);

        return folder;
    }

    /// <summary>
    ///  Makes the Macintosh SE's stand-in ROM in a folder that of a later model with its board: its size and name.
    /// </summary>
    /// <param name="folder">The folder, from <see cref="RomFolder"/>.</param>
    /// <param name="model">The model.</param>
    internal static void RenameSeRom(string folder, MacModel model)
    {
        string path = Path.Join(folder, "macse.rom");
        byte[] rom = File.ReadAllBytes(path);
        Array.Resize(ref rom, model.RomSize);
        File.WriteAllBytes(path, rom);
        File.Move(path, Path.Join(folder, MacDebugTarget.RomChips(model).First));
    }
}
