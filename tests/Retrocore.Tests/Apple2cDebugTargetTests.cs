// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Devices;
using Retrocore.Media;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The Apple IIc under the debugger: its launch, ROM versions, disks, mouse, hardware list and AppleSoft. Synthetic ROMs
///  stand in for Apple's but where a test runs the firmware, which has the dumps or the SDK's build.
/// </summary>
[TestClass]
public sealed class Apple2cDebugTargetTests
{
    private const int BasicThread = 2;
    private const ushort Entry = 0xFA62;

    /// <summary>
    ///  Makes a folder of synthetic IIc ROMs, in MAME's sets' folders, whose reset handler is a loop at $FA62.
    /// </summary>
    /// <returns>The folder, for the caller to delete.</returns>
    internal static string RomFolder()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-iic-").FullName;
        Write("apple2c", "a2c.128", version: 0xFF, banks: 1);
        Write("apple2c0", "3420033a.256", version: 0, banks: 2);
        Write("apple2c4", "3410445b.256", version: 4, banks: 2);
        Write("apple2cp", "341-0625-a.256", version: 5, banks: 2);
        return folder;

        void Write(string set, string name, byte version, int banks)
        {
            byte[] rom = new byte[banks * 0x4000];
            byte[] loop = [0x4C, unchecked((byte)Entry), Entry >> 8];
            loop.CopyTo(rom, Entry - 0xC000);
            loop[1..].CopyTo(rom, 0x3FFC);
            rom[0xFBBF - 0xC000] = version;
            if (banks == 2) { rom[^1] = 0xA5; }
            Directory.CreateDirectory(Path.Join(folder, set));
            File.WriteAllBytes(Path.Join(folder, set, name), rom);
            File.WriteAllBytes(Path.Join(folder, set, "341-0265-a.chr"), new byte[4096]);
        }
    }

    private static void WithRoms(Action<JsonObject, string> test)
    {
        string folder = RomFolder();
        try
        {
            test(new JsonObject { ["model"] = "iic", ["romDirectory"] = folder, ["controllers"] = false }, folder);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    private static HardwareRow Row(Apple2DebugTarget target, string id) => target.Hardware().Single(row => row.Id == id);

    /// <summary>
    ///  The launch takes the newest ROM there is unless it names one, and lists the machine's ports, with no slots.
    /// </summary>
    [TestMethod]
    public void LaunchTakesTheNewestRom() => WithRoms((args, folder) =>
    {
        using (Apple2DebugTarget target = Apple2DebugTarget.Launch(args))
        {
            target.IsInstructionBoundary.Should().BeTrue();
            target.ProgramCounter.Should().Be(Entry);
            target.ThreadName.Should().Be("IIc CPU");
            Row(target, "rom").Value.Should().StartWith("version 4,");
            target.Regions.Should().NotContain(region => region.Name.Contains("Slot", StringComparison.Ordinal));
            target.Regions.Single(region => region.Start == 0xC100).Length.Should().Be(0xF00);
            string[] rows = ["model", "rom", "memory", "memoryCard", "builtIn", "gamePort", "disk", "serial", "printer"];
            target.Hardware().Select(row => row.Id).Should().Equal(rows);
            target.Cards().Should().BeNull();
            target.Screens.Should().Contain("rgb");
            string[] banks = ["main", "aux", "bank1", "auxbank1", "rom", "rom2"];
            target.Banks.Select(bank => bank.Name).Should().Equal(banks);
            target.Banks.Single(bank => bank.Name == "rom").Peek(0xFFFF).Should().NotBe(0xA5);
            target.Banks.Single(bank => bank.Name == "rom2").Peek(0xFFFF).Should().Be(0xA5);
            Action add = () => target.HardwareAction("slot4", "addMouse", []);
            add.Should().Throw<ArgumentException>().WithMessage("The Apple IIc has no slots*");
        }

        args["romVersion"] = "255";
        using (Apple2DebugTarget target = Apple2DebugTarget.Launch(args))
        {
            Row(target, "rom").Value.Should().StartWith("version 255,");
            target.Banks.Select(bank => bank.Name).Should().NotContain("rom2");
        }

        args["romVersion"] = "0";
        args["romDirectory"] = Path.Join(folder, "apple2c0");
        using (Apple2DebugTarget target = Apple2DebugTarget.Launch(args))
        {
            Row(target, "rom").Value.Should().StartWith("version 0,");
        }
    });

    /// <summary>
    ///  A wrong option, or one for a slot, is refused with what it takes.
    /// </summary>
    /// <param name="option">The option.</param>
    /// <param name="value">Its value, as JSON.</param>
    /// <param name="message">What the message starts with.</param>
    [TestMethod]
    [DataRow("romVersion", "\"5\"", "romVersion must be auto, 255, 0, 3 or 4.")]
    [DataRow("romVersion", "\"3\"", "342-0445-a.256 is missing")]
    [DataRow("memoryCard", "128", "memoryCard must be 256, 512, 768 or 1024, or 0 for none.")]
    [DataRow("uniDisks", "4", "uniDisks must be 0 to 3.")]
    [DataRow("mouse", "4", "mouse is not the Apple IIc's, which has no slots.")]
    [DataRow("mockingboard", "true", "mockingboard is not the Apple IIc's, which has no slots.")]
    [DataRow("diskController", "\"blockController\"", "diskController is not the Apple IIc's, which has no slots.")]
    [DataRow("sound", "\"mockingboard\"", "The Apple IIc's sound is off or speaker.")]
    [DataRow("dos", "\"3.2\"", "The Apple IIc starts disks of 16 sectors: dos must be 3.3.")]
    [DataRow("dos", "\"3.4\"", "The Apple IIc starts disks of 16 sectors: dos must be 3.3.")]
    [DataRow("monitor", "\"original\"", "monitor is the II's: original or autostart.")]
    [DataRow("programmersAid", "true", "programmersAid is the II's*")]
    [DataRow("boardRevision", "0", "boardRevision is the II's: 0 or 1.")]
    [DataRow("diskSectors", "13", "diskSectors is not the Apple IIc's, which has no slots.")]
    [DataRow("ramKilobytes", "16", "ramKilobytes is the II's and II Plus's.")]
    [DataRow("controllerType", "\"paddles\"", "An Apple IIc's controllerType must be mouse, joystick or koalaPad.")]
    [DataRow("disks", "[\"a.dsk\",\"b.dsk\",\"c.dsk\"]", "disks names at most 2 disks")]
    public void WrongOptionsAreRefused(string option, string value, string message) => WithRoms((args, _) =>
    {
        args[option] = JsonNode.Parse(value);
        Action launch = () => Apple2DebugTarget.Launch(args);
        launch.Should().Throw<ArgumentException>().WithMessage($"{message}*");
    });

    /// <summary>
    ///  The IIc's own options are refused by the models with slots.
    /// </summary>
    /// <param name="option">The option.</param>
    /// <param name="value">Its value, as JSON.</param>
    [TestMethod]
    [DataRow("romVersion", "\"0\"")]
    [DataRow("memoryCard", "256")]
    [DataRow("uniDisks", "1")]
    [DataRow("uniDiskImages", "[\"a.po\"]")]
    [DataRow("disks", "[\"a.dsk\"]")]
    [DataRow("controllerType", "\"mouse\"")]
    public void OtherModelsRefuseItsOptions(string option, string value)
    {
        JsonObject args = new() { ["roms"] = "sdk", ["sdkRoms"] = BasicNames.Inputs, [option] = JsonNode.Parse(value) };
        Action launch = () => Apple2DebugTarget.Launch(args);
        launch.Should().Throw<ArgumentException>().WithMessage($"{option}*the Apple IIc's*");
    }

    /// <summary>
    ///  <c>retrocore test</c> asks after the ROMs, which are missing where the folder lacks them.
    /// </summary>
    [TestMethod]
    public void MissingRomsAreFound() => WithRoms((args, folder) =>
    {
        Apple2DebugTarget.MissingRoms(args).Should().BeNull();
        args.Remove("romDirectory");
        args["roms"] = "sdk";
        args["sdkRoms"] = BasicNames.Inputs;
        Apple2DebugTarget.MissingRoms(args).Should().BeNull("the SDK builds them");
        args.Remove("roms");
        args["romDirectory"] = Path.Join(folder, "none");
        Apple2DebugTarget.MissingRoms(args).Should().Contain("3410445b.256");
    });

    private static string SetOf(string romVersion) => romVersion switch
    {
        "255" => "apple2c",
        "5" => "apple2cp",
        _ => $"apple2c{romVersion}"
    };

    /// <summary>
    ///  Without dumps the launch runs the SDK's build of the version that it names, or else of the newest, and the debugger
    ///  finds its source in each bank, also where the two have the same bytes.
    /// </summary>
    /// <param name="version">The ROM's version, 5 being the IIc Plus's.</param>
    [TestMethod]
    [DataRow("255")]
    [DataRow("0")]
    [DataRow("3")]
    [DataRow("auto")]
    [DataRow("5")]
    public void RunsTheSdksBuildWithItsSource(string version)
    {
        // Where both banks have ReturnToOtherBank and the jumps around it.
        const uint BankCalls = 0xC784;
        const uint AppleSoft = 0xD000;
        const uint Monitor = 0xF800;

        // Where the IIc Plus's second bank has a routine for its 3.5-inch drives.
        const uint Disk35 = 0xE000;
        JsonObject args = new()
        {
            ["model"] = version == "5" ? "iic-plus" : "iic",
            ["roms"] = "sdk",
            ["sdkRoms"] = BasicNames.Inputs,
            ["controllers"] = false
        };

        if (version != "5") { args["romVersion"] = version; }
        using Apple2DebugTarget target = Apple2DebugTarget.Launch(args);
        Row(target, "rom").Value.Should().StartWith($"version {(version == "auto" ? "4" : version)},");
        DebugInfo debug = new();
        target.AddSdkModules(debug, BasicNames.Inputs);
        FileAt(0xC100).Should().NotBeNull();
        FileAt(AppleSoft).Should().NotBeNull();
        FileAt(Monitor).Should().NotBeNull();
        if (version == "255") { return; }

        FolderAt(BankCalls).Should().Be("Apple2cFirmware");
        target.Machine.Bus.Read(0xC028);
        target.Machine.Bus.IsSecondRomBank.Should().BeTrue();
        FolderAt(BankCalls).Should().Be("Apple2cSecondBank");
        FileAt(0xC100).Should().Be("Interrupts.asm");
        FolderAt(AppleSoft).Should().Be("Apple2cSecondBank");
        FolderAt(Disk35).Should().Be(version == "5" ? "Apple2cPlus" : "System", "the other ROMs have nothing there");

        string? PathAt(uint address) => debug.Position(target, address)?.Chain[^1].Path;
        string? FileAt(uint address) => Path.GetFileName(PathAt(address));
        string? FolderAt(uint address) => Path.GetFileName(Path.GetDirectoryName(PathAt(address)));
    }

    /// <summary>
    ///  Disks go in the disk port's drives at launch and while the machine runs, and a 3.5-inch one is refused.
    /// </summary>
    [TestMethod]
    public void DisksGoInThePortsDrives() => WithRoms((args, folder) =>
    {
        string first = Path.Join(folder, "first.dsk");
        string big = Path.Join(folder, "big.po");
        File.WriteAllBytes(first, new byte[35 * 16 * 256]);
        File.WriteAllBytes(big, new byte[1600 * 512]);
        args["disks"] = new JsonArray(null, first);
        using Apple2DebugTarget target = Apple2DebugTarget.Launch(args);
        IDevice[] drives = [.. target.InstalledDevices.Where(device => device.Kind == DeviceKind.FloppyDrive)];
        drives.Select(drive => ((IMediumSlot)drive).Medium is not null).Should().Equal(false, true);
        target.BootDrive.Should().BeSameAs(drives[0]);
        Row(target, "disk").Devices.Should().Equal(drives.Select(drive => drive.Id));

        target.DeviceAction(drives[0], "insert", new() { ["path"] = first });
        drives[0].Media?.Label.Should().Contain("first");
        args["dos"] = "3.3";
        args["diskImage"] = first;
        Action both = () => Apple2DebugTarget.Launch(args);
        both.Should().Throw<ArgumentException>().WithMessage("Give dos or diskImage, not both.");
        target.DeviceAction(drives[0], "writeProtect", new() { ["writeProtected"] = true });
        drives[0].Media?.WriteProtected.Should().BeTrue();
        Action wrong = () => target.DeviceAction(drives[1], "insert", new() { ["path"] = big });
        wrong.Should().Throw<ArgumentException>().WithMessage("big.po is not a 5.25-inch disk*");
        ((IMediumSlot)drives[1]).Medium.Should().NotBeNull("the disk stays");
        target.DeviceAction(drives[1], "eject", []);
        ((IMediumSlot)drives[1]).Medium.Should().BeNull();
        target.Accelerated.Should().BeFalse("no motor turns");
    });

    /// <summary>
    ///  The launch's memory expansion card is among the hardware, with a memory view of its RAM, and needs a ROM that knows
    ///  it.
    /// </summary>
    [TestMethod]
    public void TheMemoryCardIsHardware() => WithRoms((args, _) =>
    {
        args["memoryCard"] = 256;
        using (Apple2DebugTarget target = Apple2DebugTarget.Launch(args))
        {
            Row(target, "memoryCard").Value.Should().Be("256 KB");
            WideBankBytes? wide = target.Banks.Single(bank => bank.Name == "card").Wide;
            WideBankBytes card = wide ?? throw new AssertFailedException("The card's bank is narrow.");
            card.Poke(0x3FFFF, 0x5A).Should().BeTrue();
            card.Peek(0x3FFFF).Should().Be(0x5A);
            card.CanPoke(0x40000).Should().BeFalse();
            target.Peek(0xC0C2).Should().Be(0xF0);
        }

        args["memoryCard"] = 0;
        using (Apple2DebugTarget target = Apple2DebugTarget.Launch(args))
        {
            Row(target, "memoryCard").Value.Should().Be("none");
            target.Banks.Select(bank => bank.Name).Should().NotContain("card");
        }

        args["memoryCard"] = 256;
        args["romVersion"] = "0";
        Action early = () => Apple2DebugTarget.Launch(args);
        early.Should().Throw<ArgumentException>().WithMessage("memoryCard needs a ROM of version 3 or 4, not 0.");
    });

    /// <summary>
    ///  The launch's UniDisk 3.5 drives are on the disk port, as many as it says or as it has disks for, take only Apple's
    ///  disks, and need a ROM that knows them.
    /// </summary>
    [TestMethod]
    public void UniDisksAreOnTheDiskPort() => WithRoms((args, folder) =>
    {
        string image = Path.Join(folder, "disk.po");
        string other = Path.Join(folder, "pc.img");
        File.WriteAllBytes(image, new byte[800 * 1024]);
        File.WriteAllBytes(other, new byte[1440 * 1024]);
        args["uniDiskImages"] = new JsonArray(image);
        using (Apple2DebugTarget target = Apple2DebugTarget.Launch(args))
        {
            Row(target, "disk").Devices.Should().Equal("disk1", "disk2", "unidisk1");
            Row(target, "disk").Value.Should().EndWith("and a UniDisk 3.5");
            UniDisk35Drive drive = target.Devices.Installed.OfType<UniDisk35Drive>().Single();
            drive.Media.Should().Be(new MediaState(image, "PO", WriteProtected: false, Changed: false));
            Action insert = () => target.DeviceAction(drive, "insert", new JsonObject { ["path"] = other });
            insert.Should().Throw<ArgumentException>().WithMessage("UniDisk 3.5 1 reads Apple's*");
            drive.Disk.Should().NotBeNull("the disk stays in");
            target.DeviceAction(drive, "eject", []);
            drive.Media.Should().BeNull();
        }

        args["uniDisks"] = 3;
        using (Apple2DebugTarget target = Apple2DebugTarget.Launch(args))
        {
            Row(target, "disk").Value.Should().EndWith("and 3 UniDisk 3.5 drives");
        }

        args["uniDisks"] = 0;
        Action fewer = () => Apple2DebugTarget.Launch(args);
        fewer.Should().Throw<ArgumentException>().WithMessage("uniDiskImages names 1 disks for 0 drives.");
        args["uniDisks"] = 1;
        args["romVersion"] = "255";
        Action early = () => Apple2DebugTarget.Launch(args);
        early.Should().Throw<ArgumentException>().WithMessage("A UniDisk 3.5 needs a ROM of version 0, 3 or 4, not 255*");
    });

    /// <summary>
    ///  The mouse is in the connector that it shares with a joystick unless the launch says otherwise. It moves a count for
    ///  two dots across in 40 columns, and is there for a host by its own request.
    /// </summary>
    [TestMethod]
    public void MouseIsInItsPort() => WithRoms((args, _) =>
    {
        using (Apple2DebugTarget target = Apple2DebugTarget.Launch(args))
        {
            Row(target, "gamePort").Value.Should().Be("Mouse");
            target.DeviceState().Bool("mouse").Should().BeTrue();
            target.Requests.Should().ContainKey("apple2c/mouse");
            Func<JsonObject, JsonObject> move = target.Requests["apple2c/mouse"];
            move(new() { ["dx"] = 3, ["dy"] = 2, ["pressed"] = true }).Bool("on").Should().BeFalse();
            target.Peek(0xC063).Should().BeLessThan(128, "the button is down");
            OffMachine.Off(target.Hardware(), []).Single(row => row.Id == "gamePort").Value.Should().Be("Mouse");
        }

        args["controllerType"] = "joystick";
        using (Apple2DebugTarget target = Apple2DebugTarget.Launch(args))
        {
            Row(target, "gamePort").Value.Should().Be("Controllers off");
            target.DeviceState().Bool("mouse").Should().BeFalse();
            target.Requests.Should().NotContainKey("apple2c/mouse");
        }

        args["controllerType"] = "koalaPad";
        using (Apple2DebugTarget target = Apple2DebugTarget.Launch(args))
        {
            Row(target, "gamePort").Value.Should().Be("KoalaPad");
            target.DeviceState().Bool("mouse").Should().BeFalse();
        }
    });

    /// <summary>
    ///  The 80/40 switch is a setting of the hardware, and serial port 1 takes the launch's printer.
    /// </summary>
    [TestMethod]
    public void SwitchAndPrinterAreHardware() => WithRoms((args, _) =>
    {
        args["printer"] = "imagewriter";
        using Apple2DebugTarget target = Apple2DebugTarget.Launch(args);
        Row(target, "printer").Value.Should().Contain("ImageWriter");
        target.InstalledDevices.Select(device => device.Kind).Should().Contain(DeviceKind.Printer);
        Row(target, "builtIn").Settings?.Single().Value.Should().BeFalse();
        target.HardwareAction("builtIn", "setSetting", new() { ["setting"] = "fortyColumns", ["value"] = true });
        Row(target, "builtIn").Settings?.Single().Value.Should().BeTrue();
    });

    /// <summary>
    ///  A launch goes from the firmware's request for a disk to AppleSoft, loads the program and runs it
    ///  by the line, and an error is AppleSoft's.
    /// </summary>
    /// <param name="version">The ROM's version, 5 being the IIc Plus's.</param>
    [TestMethod]
    [DataRow("255")]
    [DataRow("0")]
    [DataRow("3")]
    [DataRow("4")]
    [DataRow("5")]
    public void ProgramsDebugByTheLine(string version)
    {
        string program = Path.Join(Path.GetTempPath(), $"retrocore-iic-{Guid.NewGuid():N}.bas");
        File.WriteAllText(program, "10 A=1:B=2\n20 FOR I=1 TO 3:A=A+I:NEXT I\n30 PRINT A;B\n40 GOTO 999\n");
        try
        {
            using DapTestClient client = new();
            client.Request("initialize", []);
            JsonObject launch = new()
            {
                ["machine"] = DebugMachines.Apple2,
                ["model"] = version == "5" ? "iic-plus" : "iic",
                ["romVersion"] = version == "5" ? null : version,
                ["basic"] = program,
                ["stopOnEntry"] = true,
                ["speed"] = "max"
            };

            client.Request("launch", Apple2cRoms.WithRoms(launch, SetOf(version)));

            client.Request("setExceptionBreakpoints", new() { ["filters"] = new JsonArray("basicErrors") });
            if (version != "255")
            {
                // PRINT runs the first bank's COUT here, which is not the second bank's.
                client.Request("setInstructionBreakpoints", new()
                {
                    ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = "rom2:0xFDED" })
                });
            }

            client.Request("configurationDone", []);
            Stop(client, "entry");
            FirstFrame(client).String("name").Should().Be("10: A=1");
            client.Request("next", new() { ["threadId"] = BasicThread });
            Stop(client, "step");
            FirstFrame(client).String("name").Should().Be("10: B=2");
            client.Request("continue", new() { ["threadId"] = BasicThread });
            Stop(client, "exception").String("description").Should().StartWith("?UNDEF'D STATEMENT ERROR in 40");
            JsonObject arguments = new()
            {
                ["expression"] = "A",
                ["frameId"] = FirstFrame(client).Int("id"),
                ["context"] = "watch"
            };

            client.Request("evaluate", arguments).String("result").Should().Be("7");
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  A breakpoint in the second ROM bank stops the CPU there, where Retrocore Memory has the constants that only its
    ///  source names. The memory map says which bank is there.
    /// </summary>
    [TestMethod]
    public void SecondBankStopsWithItsNames()
    {
        // Where the ROM looks for a 3.5-inch disk: STA $CC80, the MIG's switch to the drive in the case.
        const string Selects = "0xE9E5";
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", new()
        {
            ["machine"] = DebugMachines.Apple2,
            ["model"] = "iic-plus",
            ["roms"] = "sdk",
            ["sdkRoms"] = BasicNames.Inputs,
            ["controllers"] = false,
            ["stopOnEntry"] = false,
            ["speed"] = "max"
        });

        client.Request("setInstructionBreakpoints", new()
        {
            ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = $"rom2:{Selects}" })
        });

        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("instruction breakpoint");
        JsonArray labels = client.Request("retro/memory/labels", new()
        {
            ["memoryReference"] = "0xCE20"
        }).Array("labels") ?? [];

        labels.OfType<JsonObject>()
            .Where(label => label.Int("address") is 0xCE20 or 0xCEA0)
            .Select(label => label.String("name"))
            .Should().Equal("Mig::NextPage", "Mig::FirstPage");

        // The memory map names the bank that is there.
        Mapping("0xD000").Should().StartWith("Reads system ROM, alternate bank, writes main language card");
        Mapping("rom:0xD000").Should().Be("Not mapped now: the CPU reads system ROM, alternate bank here");
        string? Mapping(string place) => client.Request("retro/memory/inspect", new()
        {
            ["memoryReference"] = place,
            ["address"] = 0xD000
        }).String("mapped");
    }

    /// <summary>
    ///  A data breakpoint in one ROM bank stops for reads of that bank alone, and names it.
    /// </summary>
    [TestMethod]
    public void WatchTellsTheRomBanksApart()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-iic").FullName;
        try
        {
            string source = Path.Join(folder, "banks.asm");
            File.WriteAllLines(source, [".cpu Ncr65C02", "Start:", "    lda $E000", "    sta $C028", "    lda $E000", "Loop:", "    jmp Loop"]);
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = DebugMachines.Apple2,
                ["model"] = "iic",
                ["roms"] = "sdk",
                ["sdkRoms"] = BasicNames.Inputs,
                ["controllers"] = false,
                ["source"] = source,
                ["stopOnEntry"] = true
            });

            client.Request("setDataBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(
                    new JsonObject { ["dataId"] = "bank:rom2:E000:1", ["accessType"] = "read" },
                    new JsonObject { ["dataId"] = "bank:rom:E000:1", ["accessType"] = "read" })
            });

            client.Request("configurationDone", []);
            Stop(client, "entry");
            client.Request("continue", new() { ["threadId"] = 1 });
            Stop(client, "data breakpoint").String("description").Should().EndWith("from rom:$E000.");
            client.Request("continue", new() { ["threadId"] = 1 });
            Stop(client, "data breakpoint").String("description").Should().EndWith("from rom2:$E000.");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A program goes on a DOS disk in the IIc's built-in drive, or the IIc Plus's first 5.25-inch one,
    ///  which the machine starts.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow("iic")]
    [DataRow("iic-plus")]
    public void DosDiskStarts(string model)
    {
        JsonObject args = new()
        {
            ["model"] = model,
            ["dos"] = "3.3",
            ["controllers"] = false
        };

        Apple2cRoms.WithRoms(args, model == "iic-plus" ? "apple2cp" : "apple2c4");
        using Apple2DebugTarget target = Apple2DebugTarget.Launch(args);

        // LDA #"A" ORA #$80, STA $0400, and a loop.
        target.LoadOnDosDisk(0x6000, [0xA9, 0xC1, 0x8D, 0x00, 0x04, 0x4C, 0x05, 0x60], "PROGRAM");
        bool isFast = false;
        for (int i = 0; i < 30 && target.ProgramCounter != 0x6005; i++)
        {
            ulong end = target.CycleCount + 1_020_484;
            while (target.CycleCount < end) { target.StepCycle(); }
            isFast |= target.Accelerated;
        }

        target.ProgramCounter.Should().Be(0x6005);
        target.Peek(0x0400).Should().Be(0xC1);
        isFast.Should().BeTrue("the disk port's motor turned");
    }

    /// <summary>
    ///  The IIc Plus has its accelerator among its hardware and no 80/40 switch, refuses a IIc's choice of ROM, and finds its
    ///  own ROM in the folder with a IIc's.
    /// </summary>
    [TestMethod]
    public void ThePlusHasItsHardware() => WithRoms((args, _) =>
    {
        args["model"] = "iic-plus";
        Apple2DebugTarget.MissingRoms(args).Should().BeNull();
        using (Apple2DebugTarget target = Apple2DebugTarget.Launch(args))
        {
            target.ProgramCounter.Should().Be(Entry);
            target.ThreadName.Should().Be("IIc Plus CPU");
            Row(target, "model").Name.Should().Be("Apple IIc Plus");
            Row(target, "rom").Value.Should().Be("version 5, 32 KB");
            Row(target, "accelerator").Value.Should().StartWith("4 MHz");
            Row(target, "builtIn").Settings.Should().BeNullOrEmpty();
            Row(target, "gamePort").Value.Should().Be("Mouse");
            Row(target, "disk").Value.Should().Be("The built-in 3.5-inch drive, and two 5.25-inch drives");
            JsonObject columns = new() { ["setting"] = "fortyColumns", ["value"] = true };
            Action setting = () => target.HardwareAction("builtIn", "setSetting", columns);
            setting.Should().Throw<ArgumentException>();
            Action add = () => target.HardwareAction("slot4", "addMouse", []);
            add.Should().Throw<ArgumentException>().WithMessage("The Apple IIc Plus has no slots*");
        }

        args["romVersion"] = "4";
        Action version = () => Apple2DebugTarget.Launch(args);
        version.Should().Throw<ArgumentException>().WithMessage("romVersion is the Apple IIc's*");
        args.Remove("romVersion");
        args["model"] = "iic";
        args["accelerator"] = true;
        Action other = () => Apple2DebugTarget.Launch(args);
        other.Should().Throw<ArgumentException>().WithMessage("accelerator is the Apple IIc Plus's.");
        args["model"] = "iie";
        args["roms"] = "sdk";
        args["sdkRoms"] = BasicNames.Inputs;
        args.Remove("romDirectory");
        other.Should().Throw<ArgumentException>().WithMessage("accelerator is the Apple IIc Plus's.");
    });

    /// <summary>
    ///  The IIc Plus's launch puts disks in its 3.5-inch drives, with as many outside as the list has places for, and its 5.25-inch
    ///  ones, and <c>diskImage</c> in the first of its size.
    /// </summary>
    [TestMethod]
    public void ThePlusTakesBothSizesOfDisk() => WithRoms((args, folder) =>
    {
        string small = Path.Join(folder, "small.dsk");
        string big = Path.Join(folder, "big.po");
        File.WriteAllBytes(small, new byte[35 * 16 * 256]);
        File.WriteAllBytes(big, new byte[1600 * 512]);
        args["model"] = "iic-plus";
        args["disk35Images"] = new JsonArray(null, big, null);
        args["disks"] = new JsonArray(null, small);
        args["uniDisks"] = 1;
        args["diskImage"] = small;
        using (Apple2DebugTarget target = Apple2DebugTarget.Launch(args))
        {
            Row(target, "disk").Value.Should().StartWith("The built-in 3.5-inch drive and 2 external, and two 5.25-inch drives, and a UniDisk");
            Full(target).Should().Equal(false, true, false, true, true, false);
            Row(target, "disk").Devices.Should().Equal("disk35d1", "disk35d2", "disk35d3", "disk525d1", "disk525d2", "unidisk1");
            IDevice drive = target.InstalledDevices.First(device => device.Kind == DeviceKind.FloppyDrive);
            target.DeviceAction(drive, "insert", new() { ["path"] = big });
            target.DeviceAction(drive, "writeProtect", new() { ["writeProtected"] = true });
            drive.Media?.WriteProtected.Should().BeTrue();
            target.DeviceAction(drive, "eject", []);
            drive.Media.Should().BeNull();
        }

        args["diskImage"] = big;
        using (Apple2DebugTarget target = Apple2DebugTarget.Launch(args))
        {
            Full(target).Should().Equal(true, true, false, false, true, false);
        }

        args["disk35Images"] = new JsonArray(big);
        Action twice = () => Apple2DebugTarget.Launch(args);
        twice.Should().Throw<ArgumentException>().WithMessage("Built-in drive already has a disk; diskImage goes there.");
        args.Remove("diskImage");
        args["dos"] = "3.3";
        twice.Should().Throw<ArgumentException>().WithMessage("dos starts from the first 5.25-inch drive*");
        args.Remove("dos");
        args["disk35Images"] = new JsonArray(null, null, null, null);
        twice.Should().Throw<ArgumentException>().WithMessage("disk35Images names at most 3 disks*");

        static IEnumerable<bool> Full(Apple2DebugTarget target) => target.InstalledDevices
            .Where(device => device.Kind == DeviceKind.FloppyDrive)
            .Select(device => device.Media is not null);
    });

    /// <summary>
    ///  The IIc Plus's beam breaks each frame, though its processor's cycles can pass the place, and a line's
    ///  cycles are the machine's.
    /// </summary>
    [TestMethod]
    public void ThePlusKeepsTheMachinesTime() => WithRoms((args, _) =>
    {
        const int Frames = 20;
        args["model"] = "iic-plus";
        using Apple2DebugTarget target = Apple2DebugTarget.Launch(args);
        target.HasOwnMachineClock.Should().BeTrue();

        // A loop that reads a switch, which waits for the machine's clock, between cycles from the cache.
        byte[] loop = [0xAD, 0x00, 0xC0, 0xEA, 0x4C, 0x00, 0x03];
        for (int i = 0; i < loop.Length; i++) { target.Poke((uint)(0x300 + i), loop[i]); }
        target.ProgramCounter = 0x300;
        int[] places = [100, 1001, 2002, 3003, 5005, 8008, 13000, 13001];
        target.SetBeamBreaks(places);
        List<int> breaks = [];
        ulong start = target.CycleCount;
        ulong end = start + (Frames * 65 * 262);
        int steps = 0;
        int lines = 0;
        while (target.CycleCount < end)
        {
            target.StepCycle();
            steps++;
            lines += target.LineCycles;
            if (target.CycleBreak() is { } place) { breaks.Add(place); }
        }

        lines.Should().Be((int)(target.CycleCount - start));
        target.MachineState()["cycles"]?.GetValue<ulong>().Should().Be(target.CycleCount);
        steps.Should().BeGreaterThan((int)(target.CycleCount - start));
        breaks.Should().Equal(Enumerable.Repeat(places, Frames).SelectMany(all => all));
    });

    /// <summary>
    ///  The launch's <c>accelerator</c> false starts the IIc Plus at 1 MHz, and Control-Reset turns the
    ///  accelerator on.
    /// </summary>
    [TestMethod]
    public void ThePlusCanStartSlow()
    {
        JsonObject args = new()
        {
            ["model"] = "iic-plus",
            ["controllers"] = false,
            ["accelerator"] = false
        };

        Apple2cRoms.WithRoms(args, "apple2cp");
        using Apple2DebugTarget target = Apple2DebugTarget.Launch(args);
        Row(target, "accelerator").Value.Should().Be("off, 1 MHz");
        Run(target, 1);
        Row(target, "accelerator").Value.Should().Be("off, 1 MHz");
        target.Machine.Bus.Peek(0xC000).Should().BeLessThan(0x80, "the ROM took the key");
        target.Machine.Reset();
        Run(target, 1);
        Row(target, "accelerator").Value.Should().StartWith("4 MHz");

        // To BASIC, for which the ROM takes the key too.
        using Apple2DebugTarget basic = Apple2DebugTarget.Launch(args);
        basic.StartBasic();
        Run(basic, 1);
        Row(basic, "accelerator").Value.Should().Be("off, 1 MHz");
        basic.Machine.Bus.Peek(0xC000).Should().BeLessThan(0x80);

        // A reset before anything runs.
        using Apple2DebugTarget reset = Apple2DebugTarget.Launch(args);
        reset.Reset();
        Run(reset, 1);
        Row(reset, "accelerator").Value.Should().StartWith("4 MHz");

        // A program that is put in the machine without its ROM.
        using Apple2DebugTarget direct = Apple2DebugTarget.Launch(args);
        direct.Poke(0x300, 0x80);
        direct.Poke(0x301, 0xFE);
        direct.ProgramCounter = 0x300;
        Run(direct, 1);
        Row(direct, "accelerator").Value.Should().Be("off, 1 MHz");
        direct.Machine.Bus.Peek(0xC000).Should().BeLessThan(0x80, "the program gets no key");

        static void Run(Apple2DebugTarget target, int seconds)
        {
            ulong end = target.CycleCount + (ulong)(seconds * target.ClockHertz);
            while (target.CycleCount < end) { target.StepCycle(); }
        }
    }

    private static JsonObject FirstFrame(DapTestClient client)
    {
        JsonObject trace = client.Request("stackTrace", new() { ["threadId"] = BasicThread });
        return (trace["stackFrames"] as JsonArray)?.OfType<JsonObject>().First()
            ?? throw new AssertFailedException("BASIC has no frame.");
    }

    private static JsonObject Stop(DapTestClient client, string reason)
    {
        JsonObject stop = client.Event("stopped");
        stop.String("reason").Should().Be(reason, stop.ToJsonString());
        return stop;
    }
}
