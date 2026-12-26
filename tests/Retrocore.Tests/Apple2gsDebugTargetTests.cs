// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.W65C816;
using Retrocore.Debug;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Machines.Apple2gs;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Media;
using System.Reflection;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The Apple IIgs under the debugger: its launch, disks, battery RAM, screen, keys and mouse, and a program with calls
///  between banks. Synthetic ROMs stand in for Apple's but where a test says it needs them.
/// </summary>
[TestClass]
public sealed class Apple2gsDebugTargetTests
{
    private const uint Entry = 0xFA62;

    /// <summary>
    ///  Makes a folder of synthetic ROM 01 and ROM 03 sets, whose reset handler is a loop at $00/FA62, the keyboard
    ///  microcontroller's firmware a loop too.
    /// </summary>
    /// <returns>The folder, for the caller to delete.</returns>
    internal static string RomFolder()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-iigs-").FullName;
        byte[] bank = new byte[Apple2gsBus.BankSize];
        byte[] loop = [0x4C, unchecked((byte)Entry), (byte)(Entry >> 8)];
        loop.CopyTo(bank, (int)Entry);
        bank[^4] = unchecked((byte)Entry);
        bank[^3] = (byte)(Entry >> 8);
        byte[] empty = new byte[Apple2gsBus.BankSize];
        WriteSet("apple2gsr1", [("342-0077-b", [.. empty, .. bank])], "341s0345.bin", firmwareSize: 0xC00);

        // The last bank is in the first half of the second chip's dump.
        WriteSet(
            "apple2gs",
            [("341-0728", [.. empty, .. empty]), ("341-0748", [.. bank, .. empty])],
            "341s0632-2.bin",
            firmwareSize: 0x1000);

        return folder;

        void WriteSet(string name, (string Name, byte[] Bytes)[] chips, string firmwareName, int firmwareSize)
        {
            string set = Path.Join(folder, name);
            Directory.CreateDirectory(set);
            foreach ((string chip, byte[] bytes) in chips) { File.WriteAllBytes(Path.Join(set, chip), bytes); }
            File.WriteAllBytes(Path.Join(set, "344s0047.bin"), new byte[Apple2gsVideo.CharacterRomSize]);

            // The firmware ends at $1FFF, and its first bytes branch to themselves, from the reset vector at the end.
            byte[] firmware = new byte[firmwareSize];
            firmware[0] = 0x80;
            firmware[1] = 0xFE;
            firmware[^2] = 0x00;
            firmware[^1] = (byte)((0x2000 - firmwareSize) >> 8);
            File.WriteAllBytes(Path.Join(set, firmwareName), firmware);
        }
    }

    private static void WithRoms(Action<JsonObject, string> test)
    {
        string folder = RomFolder();
        try
        {
            test(new JsonObject { ["romDirectory"] = folder, ["controllers"] = false }, folder);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  The launch stops at the reset's handler, and lists the disk port's drives and the serial ports.
    /// </summary>
    [TestMethod]
    public void LaunchStopsAtTheResetsHandler() => WithRoms((args, _) =>
    {
        using Apple2gsDebugTarget target = Apple2gsDebugTarget.Launch(args);
        target.IsInstructionBoundary.Should().BeTrue();
        target.ProgramCounter.Should().Be(Entry);
        target.Peek(Entry).Should().Be(0x4C);
        target.InstructionSet.AddressMask.Should().Be(0xFF_FFFF);
        target.Devices.Installed.Select(device => device.Id).Should().Equal(
            "disk35d1",
            "disk35d2",
            "disk525d1",
            "disk525d2",
            "serial1",
            "serial2");

        string[] rows = ["model", "rom", "memory", "sound", "disk", "serial", "printer", "gamePort", "batteryRam"];
        target.Hardware().Select(row => row.Id).Where(id => !id.StartsWith("slot", StringComparison.Ordinal)).Should().Equal(rows);
        target.Hardware().Single(row => row.Id == "memory").Value.Should().Be("4352 KB");
        target.Program.Load(0x02_FFFF, [0x12, 0x34]);
        target.Peek(0x03_0000).Should().Be(0x34);
        Action rom = () => target.Program.Load(0xFF_0000, [0x12]);
        rom.Should().Throw<ArgumentException>();
    });

    /// <summary>
    ///  A wrong option is refused with what it takes.
    /// </summary>
    /// <param name="option">The option.</param>
    /// <param name="value">Its value, as JSON.</param>
    /// <param name="message">What the message starts with.</param>
    [TestMethod]
    [DataRow("model", "\"rom02\"", "model must be rom01, rom03 or rom00.")]
    [DataRow("ramKilobytes", "300", "ramKilobytes is the logic board's 256 and a card's 64 KB banks, up to 4352, not 300.")]
    [DataRow("time", "\"noon-ish\"", "time must be a date and time")]
    [DataRow("diskController", "\"diskII\"", "An Apple IIgs's diskController is blockController")]
    [DataRow("model", "\"rom00\"", "342-0077-a is missing; romDirectory needs MAME's apple2gsr0 set unzipped.")]
    public void WrongOptionsAreRefused(string option, string value, string message) => WithRoms((args, _) =>
    {
        args[option] = JsonNode.Parse(value);
        Action launch = () => Apple2gsDebugTarget.Launch(args);
        launch.Should().Throw<ArgumentException>().WithMessage($"{message}*");
    });

    /// <summary>
    ///  <c>retrocore test</c> asks after each model's own ROMs: they are missing where the folder lacks them, and a chip
    ///  of the wrong size is a fault.
    /// </summary>
    [TestMethod]
    public void MissingRomsAreTheModels() => WithRoms((args, folder) =>
    {
        Apple2gsDebugTarget.MissingRoms(args).Should().BeNull();
        args["model"] = "rom01";
        Apple2gsDebugTarget.MissingRoms(args).Should().BeNull();
        args["model"] = "rom03";
        Apple2gsDebugTarget.MissingRoms(args).Should().BeNull();
        args["model"] = "rom00";
        Apple2gsDebugTarget.MissingRoms(args).Should().Be("342-0077-a is missing; romDirectory needs MAME's apple2gsr0 set unzipped");

        File.WriteAllBytes(Path.Join(folder, "apple2gs", "341-0728"), [0]);
        args["model"] = "rom03";
        Action wrong = () => Apple2gsDebugTarget.MissingRoms(args);
        wrong.Should().Throw<ArgumentException>().WithMessage("*341-0728*");

        // The SDK has them all.
        args["roms"] = "sdk";
        Apple2gsDebugTarget.MissingRoms(args).Should().BeNull();
        args["model"] = "rom00";
        Apple2gsDebugTarget.MissingRoms(args).Should().BeNull();
    });

    /// <summary>
    ///  Without dumps, the SDK builds everything a machine needs: it starts, and its keyboard types with the firmware of
    ///  its microcontroller.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow("rom00")]
    [DataRow("rom01")]
    [DataRow("rom03")]
    public void TheSdksRomsStart(string model)
    {
        JsonObject args = new() { ["roms"] = "sdk", ["model"] = model, ["controllers"] = false };
        using Apple2gsDebugTarget target = Apple2gsDebugTarget.Launch(args);
        target.Hardware().Single(row => row.Id == "rom").Description.Should().StartWith("The SDK's build");
        target.Machine.RunUntil("Check startup device", seconds: 30);
        target.Reset();
        target.Machine.RunUntil("]", seconds: 10);
        target.Machine.Type("PRINT 6*7\r");
        target.Machine.RunUntil("42", seconds: 5);
    }

    /// <summary>
    ///  <c>diskController</c> puts the block controller in for a small image too, and a hard disk whose image is gone
    ///  or was exchanged for a small one still finds its controller at the next launch.
    /// </summary>
    /// <param name="extension">The hard disk image's extension.</param>
    [TestMethod]
    [DataRow("po")]
    [DataRow("dsk")]
    [DataRow("img")]
    public void TheBlockControllerStaysForItsDisk(string extension) => WithRoms((args, folder) =>
    {
        string hard = Path.Join(folder, $"hard.{extension}");
        string small = Path.Join(folder, "small.po");
        File.WriteAllBytes(small, new byte[800 * 1024]);
        args["machine"] = "apple2gs";
        args["diskImage"] = hard;
        JsonObject emptied = OffMachine.WithoutGoneImages(args, [hard], []);
        MediaIn(emptied).Should().Equal(("blockController", null));

        File.WriteAllBytes(hard, new byte[5000 * 1024]);
        MediaIn(args).Should().Equal(("blockController", hard));
        JsonObject saved = new()
        {
            ["media"] = new JsonObject { ["blockController"] = new JsonObject { ["path"] = small } }
        };

        MediaIn(LaunchMedia.WithSaved(args, saved)).Should().Equal(("blockController", small));

        // A floppy that the launch names is not slot 7's disk.
        string floppy = Path.Join(folder, "floppy.po");
        File.WriteAllBytes(floppy, new byte[800 * 1024]);
        args["diskImage"] = floppy;
        LaunchMedia.WithSaved(args, saved).Should().BeSameAs(args);

        static (string Id, string? Label)[] MediaIn(JsonObject launch)
        {
            using Apple2gsDebugTarget target = Apple2gsDebugTarget.Launch(launch);
            return
            [
                .. target.Devices.Installed
                    .Where(device => device.Media is not null || device.Id == "blockController")
                    .Select(device => (device.Id, device.Media?.Label))
            ];
        }
    });

    /// <summary>
    ///  <c>diskImage</c> goes in the drive of its size, and a larger ProDOS disk in a block controller in slot 7.
    /// </summary>
    /// <param name="kilobytes">The image's size.</param>
    /// <param name="device">The device it goes in.</param>
    [TestMethod]
    [DataRow(140, "disk525d1")]
    [DataRow(160, "disk525d1")]
    [DataRow(800, "disk35d1")]
    [DataRow(400, "disk35d1")]
    [DataRow(5000, "blockController")]
    public void DiskImageGoesWhereItFits(int kilobytes, string device) => WithRoms((args, folder) =>
    {
        string image = Path.Join(folder, "disk.po");
        File.WriteAllBytes(image, new byte[kilobytes * 1024]);
        args["diskImage"] = image;
        using Apple2gsDebugTarget target = Apple2gsDebugTarget.Launch(args);
        IDevice[] loaded = [.. target.Devices.Installed.Where(installed => installed.Media is not null)];
        loaded.Select(installed => installed.Id).Should().Equal(device);
        loaded[0].Media?.Label.Should().Be(image);
        target.Devices.DeviceAction(loaded[0], "eject", []);
        loaded[0].Media.Should().BeNull();
        target.Devices.DeviceAction(loaded[0], "insert", new JsonObject { ["path"] = image });
        loaded[0].Media?.Label.Should().Be(image);
    });

    /// <summary>
    ///  The battery RAM is what its file has, and goes back to it when it has changed; the clock starts at the
    ///  launch's time.
    /// </summary>
    [TestMethod]
    public void BatteryRamIsKeptInItsFile() => WithRoms((args, folder) =>
    {
        string file = Path.Join(folder, "battery.bin");
        args["batteryRam"] = file;
        args["time"] = "1988-09-15T09:30:00";
        using (Apple2gsDebugTarget target = Apple2gsDebugTarget.Launch(args))
        {
            MacRealTimeClock clock = target.Machine.Bus.MegaII.Vgc.RealTimeClock;
            // The days from 1904 to 1988 are 84 years with 21 leap days, and September 15 is day 259 of a leap year.
            clock.Seconds.Should().Be((((84 * 365) + 21 + 258) * 86_400u) + (9 * 3600) + (30 * 60));
            clock.Ram[0x25] = 0x5A;
            target.CheckpointRecordings();
        }

        File.ReadAllBytes(file).Should().HaveCount(256).And.HaveElementAt(0x25, 0x5A);
        using (Apple2gsDebugTarget target = Apple2gsDebugTarget.Launch(args))
        {
            target.Machine.Bus.MegaII.Vgc.RealTimeClock.Ram[0x25].Should().Be(0x5A);
            File.Delete(file);
            target.CheckpointRecordings();
            File.Exists(file).Should().BeFalse("nothing changed");
            target.SaveRecordings();
            File.Exists(file).Should().BeTrue();
        }

        File.WriteAllBytes(file, new byte[20]);
        Action launch = () => Apple2gsDebugTarget.Launch(args);
        launch.Should().Throw<ArgumentException>().WithMessage("*has 20 bytes; the clock chip's RAM has 256.");
    });

    /// <summary>
    ///  The text rows are the text page's, in 40 columns and in 80.
    /// </summary>
    [TestMethod]
    public void TextRowsAreTheTextPage() => WithRoms((args, _) =>
    {
        using Apple2gsDebugTarget target = Apple2gsDebugTarget.Launch(args);
        Span<byte> ram = target.Machine.Bus.MegaII.Ram;
        "HI"u8.CopyTo(ram[0x480..]);
        ram[0x480] |= 0x80;
        ram[0x481] = 0x09;
        ram[0x1_0480] = 0xE1;
        Row().Should().StartWith("HI");
        target.Machine.Bus.Write(0xC00D, W65C816BusAccess.Data, 0);
        Row().Should().StartWith("aH");

        string Row() => (string?)target.DisplayState(running: false)["rows"]?[1] ?? "";
    });

    /// <summary>
    ///  A program with a call to another bank, launched as a source: it loads at its address, stops at its entry with
    ///  the registers as ProDOS 8 leaves them, and shows the call on the stack.
    /// </summary>
    [TestMethod]
    public void ProgramsCallBetweenBanks() => WithRoms((args, folder) =>
    {
        string source = Path.Join(folder, "main.asm");
        File.WriteAllText(source, """
                        .cpu W65C816
                        .org $2000
                Main:   jsl $030000
                        rts
            """);

        args["machine"] = "apple2gs";
        args["source"] = source;
        args["stopOnEntry"] = true;
        args["bootSeconds"] = 0.01;
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", args.DeepClone().AsObject());
        Apple2gsDebugTarget target = (Apple2gsDebugTarget)(typeof(DebugSession)
            .GetField("_target", BindingFlags.Instance | BindingFlags.NonPublic)
            ?.GetValue(client.Session) ?? throw new AssertFailedException("No target field."));

        target.ProgramCounter.Should().Be(0x2000u);
        target.Frame.StackPointer.Should().Be(0x01FF);
        target.CallAt(0x2000).Should().Be((0x03_0000u, 4));
        target.Program.Load(0x03_0000, [0x6B]);
        do { target.StepCycle(); } while (!target.IsInstructionBoundary);
        target.ProgramCounter.Should().Be(0x03_0000u);
        target.CallStack.Depth().Should().Be(1);
        do { target.StepCycle(); } while (!target.IsInstructionBoundary);
        target.ProgramCounter.Should().Be(0x2004u);
        target.CallStack.Depth().Should().Be(0);
    });

    /// <summary>
    ///  A listing names the Toolbox and GS/OS calls a program makes, with the parameters after an inline GS/OS call,
    ///  and breakpoints and log messages name them as the program makes them.
    /// </summary>
    [TestMethod]
    public void SystemCallsAreNamed() => WithRoms((args, folder) =>
    {
        string source = Path.Join(folder, "main.asm");
        File.WriteAllText(source, """
                        .cpu W65C816
                        .org $2000
                Main:   clc
                        xce
                        rep #$30
                        .a16
                        .i16
                        ldx #$0E09
                        jsl $E10000
                        ldx #$090E
                        nop
                        jsl $E10000
                        jsl $E100A8
                        .word $2010
                        .dword Block
                        pea 0
                        pea Close
                        pea $2014
                        jsl $E100B0
                        jsl $E10064
                        ldx #$0109
                        jsl $E10000
                Done:   bra Done
                Block:  .word 2, 0
                        .dword Name
                Name:   .word 5
                        .byte "NOTES"
                Close:  .word 1, 3
            """);

        args["machine"] = "apple2gs";
        args["source"] = source;
        args["stopOnEntry"] = true;
        args["bootSeconds"] = 0.01;
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", args.DeepClone().AsObject());
        Apple2gsDebugTarget target = (Apple2gsDebugTarget)(typeof(DebugSession)
            .GetField("_target", BindingFlags.Instance | BindingFlags.NonPublic)
            ?.GetValue(client.Session) ?? throw new AssertFailedException("No target field."));

        // The system's side: the dispatcher and the stack call return, and the inline call returns past its parameters.
        byte[] inline =
        [
            0xA3, 0x01, // lda 1,s
            0x18, // clc
            0x69, 0x06, 0x00, // adc #6
            0x83, 0x01, // sta 1,s
            0x6B // rtl
        ];

        target.Program.Load(0xE1_0000, [0x6B]);
        target.Program.Load(0xE1_0064, [0x6B]);
        target.Program.Load(0x03_0000, inline);
        target.Program.Load(0xE1_00A8, [0x5C, 0x00, 0x00, 0x03]);
        target.Program.Load(0xE1_00B0, [0x6B]);

        string[] rows = [.. (client.Request("disassemble", new JsonObject
        {
            ["memoryReference"] = "0x2000",
            ["instructionCount"] = 18
        }).Array("instructions") ?? []).OfType<JsonObject>().Select(row => row.String("instruction") ?? "")];

        rows.Should().Equal(
            "CLC",
            "XCE",
            "REP #$30",
            "LDX #$0E09",
            "JSL $E10000 ; tool SyncADBReceive",
            "LDX #$090E",
            "NOP",
            "JSL $E10000 ; DISPATCH1",
            "JSL $E100A8 ; gsos Open",
            ".word $2010",
            $".dword ${Label("Block"):X8}",
            "PEA $0000",
            $"PEA ${Label("Close"):X4}",
            "PEA $2014",
            "JSL $E100B0",
            "JSL $E10064 ; INCBUSYFLG",
            "LDX #$0109",
            "JSL $E10000 ; tool $0109");

        client.Request("setFunctionBreakpoints", new JsonObject
        {
            ["breakpoints"] = new JsonArray(
                new JsonObject { ["name"] = "tool sync adb receive" },
                new JsonObject { ["name"] = "gsos $2010" },
                new JsonObject { ["name"] = "gsos", ["logMessage"] = "{gsos}, {tool}" },
                new JsonObject { ["name"] = "tool $0109" },
                new JsonObject { ["name"] = "tool nothing" },
                new JsonObject { ["name"] = "sos OPEN" })
        }).Array("breakpoints")?.OfType<JsonObject>().Select(breakpoint => breakpoint.Bool("verified"))
            .Should().Equal(true, true, true, true, false, false);

        ContinueTo("Toolbox call SyncADBReceive ($0E09) at $002007.");
        ContinueTo("GS/OS call Open ($2010) at $002013.", "Open \"NOTES\", {tool: no Toolbox call is made here}");
        target.SystemCall(0x2013).Should().Be(new SystemCall(GsOsCalls.Set, 0x2010));
        target.DescribeSystemCall(0x2013).Should().Be("Open \"NOTES\"");
        target.CallAt(0x2013).Should().Be((0xE1_00A8u, 10));
        client.Request("next", new JsonObject { ["threadId"] = 1 });
        client.Event("stopped").String("reason").Should().Be("step");
        target.ProgramCounter.Should().Be(0x201Du, "a step over the call goes past its parameters");
        ContinueTo("Toolbox call $0109 at $002031.", "Close ref 3, {tool: no Toolbox call is made here}");

        int Label(string name)
        {
            JsonObject arguments = new() { ["expression"] = name };
            string value = client.Request("evaluate", arguments).String("result") ?? "";
            return Convert.ToInt32(value.Split(' ')[0].TrimStart('$'), fromBase: 16);
        }

        void ContinueTo(string description, string? logged = null)
        {
            client.Request("continue", new JsonObject { ["threadId"] = 1 });
            if (logged is not null) { client.Event("output").String("output").Should().Contain(logged); }
            client.Event("stopped").String("description").Should().Be(description);
        }
    });

    /// <summary>
    ///  A call is found by its name, however its words are set apart, or by its number.
    /// </summary>
    [TestMethod]
    public void SystemCallsParse()
    {
        SosCalls.Set.Parse("get file info").Should().Be(0xC4);
        SosCalls.Set.Parse("$00C8").Should().Be(0xC8);
        SosCalls.Set.Parse("$01C8").Should().BeNull();
        SosCalls.Set.Parse("$FF").Should().BeNull("SOS has no such call");
        ToolboxCalls.Set.Parse("NewWindow").Should().Be(0x090E);
        ToolboxCalls.Set.Parse("$0109").Should().Be(0x0109, "a call without a name");
        ToolboxCalls.Set.Parse("$10109").Should().BeNull();
        GsOsCalls.Set.Parse("ProDOS 16 OPEN").Should().Be(0x0010);
        GsOsCalls.Set.Parse("open").Should().Be(0x2010);
    }

    /// <summary>
    ///  With Apple's ROM, the disk of ProDOS 8 starts, a key pressed by its code types, and a program that BASIC saves
    ///  changes the disk that the host sees.
    /// </summary>
    [TestMethod]
    public void ProDos8RunsUnderTheDebugger()
    {
        byte[] disk = Apple2gsSystemDiskTests.BuildProDos8OrSkip(blocks: 1600);
        WithRoms((_, folder) => RunProDos8(Path.Join(folder, "work.po"), disk));
    }

    private static void RunProDos8(string image, byte[] disk)
    {
        File.WriteAllBytes(image, disk);
        JsonObject args = new() { ["diskImage"] = image, ["controllers"] = false };
        Apple2gsRoms.GiveOrSkip(args, Apple2gsRomVersion.Rom01);
        using Apple2gsDebugTarget target = Apple2gsDebugTarget.Launch(args);

        IMediumSlot drive = (IMediumSlot)target.Devices.Installed[0];
        int mount = drive.MountGeneration;
        target.Machine.RunUntil("PRODOS BASIC", seconds: 40);
        target.Devices.Installed[0].Media?.Changed.Should().BeFalse();
        PressKey(0x12, pressed: true);
        target.Machine.Run(seconds: 0.1);
        PressKey(0x12, pressed: false);
        target.Machine.Type("0 PRINT 355/113\rSAVE PI\rCAT\r");
        target.Machine.RunUntil("BLOCKS FREE", seconds: 30);
        target.Machine.Screen().Should().Contain(" PI              BAS");
        target.Devices.Installed[0].Media?.Changed.Should().BeTrue();
        target.Machine.Screen().Should().Contain("]10 PRINT 355/113", "the key typed the line number's 1");
        drive.MountGeneration.Should().Be(mount);

        // Control-Reset alone goes back to BASIC; with Open Apple down it starts the machine again.
        target.Machine.Type("HOME\r");
        target.Machine.Run(seconds: 1);
        target.Reset();
        target.Machine.Run(seconds: 5);
        target.Machine.Screen().Should().NotContain("PRODOS BASIC");
        target.Machine.Type("LIST\r");
        target.Machine.RunUntil("355 / 113", seconds: 5);
        PressKey(AdbKeyboard.Command, pressed: true);
        target.Machine.Run(seconds: 0.1);
        target.Reset();
        target.Machine.Run(seconds: 1);
        PressKey(AdbKeyboard.Command, pressed: false);
        target.Machine.RunUntil("PRODOS BASIC", seconds: 40);

        void PressKey(int code, bool pressed) =>
            target.Requests["apple2gs/key"](new JsonObject { ["code"] = code, ["pressed"] = pressed });
    }

    /// <summary>
    ///  With Apple's ROM a session runs on while the keyboard microcontroller holds the reset line, for as long as
    ///  Control-Reset is down, and pauses at an instruction afterwards.
    /// </summary>
    [TestMethod]
    public void SessionsRunThroughAHeldReset()
    {
        using DapTestClient client = new();
        client.Request("initialize", []);
        JsonObject launch = new()
        {
            ["machine"] = "apple2gs",
            ["speed"] = "max",
            ["stopOnEntry"] = false,
            ["controllers"] = false
        };

        Apple2gsRoms.GiveOrSkip(launch, Apple2gsRomVersion.Rom01);
        client.Request("launch", launch);

        client.Request("configurationDone", []);
        RunFor(seconds: 4);
        client.Request("apple2gs/key", Key(AdbKeyboard.Control, pressed: true));
        client.Request("apple2gs/key", Key(AdbKeyboard.ResetKey, pressed: true));
        Apple2gsDebugTarget target = (Apple2gsDebugTarget)(typeof(DebugSession)
            .GetField("_target", BindingFlags.Instance | BindingFlags.NonPublic)
            ?.GetValue(client.Session) ?? throw new AssertFailedException("No target field."));

        SpinWait.SpinUntil(() => target.IsHeld, TimeSpan.FromSeconds(30)).Should().BeTrue("the keys hold the reset line");
        RunFor(seconds: 1);
        target.IsHeld.Should().BeTrue("the keys are still down");
        client.Request("apple2gs/key", new JsonObject { ["releaseAll"] = true });
        RunFor(seconds: 2);
        target.IsHeld.Should().BeFalse("the keys are up");
        client.Request("pause", new JsonObject { ["threadId"] = 1 });
        client.Event("stopped").String("reason").Should().Be("pause");
        client.Request("evaluate", new JsonObject { ["expression"] = "PC" }).String("result").Should().StartWith("$");

        void RunFor(int seconds)
        {
            long end = Cycles() + seconds * 2_863_636L;
            for (int tries = 0; tries < 600; tries++)
            {
                if (Cycles() > end) { return; }
                Thread.Sleep(50);
            }

            throw new AssertFailedException($"The machine did not run for {seconds} seconds.");
        }

        long Cycles() => (long?)client.Request("retro/video", [])["cycles"] ?? 0;

        static JsonObject Key(byte code, bool pressed) => new() { ["code"] = code, ["pressed"] = pressed };
    }

    /// <summary>
    ///  The launch's UniDisk 3.5 drives join the disk port's own.
    /// </summary>
    [TestMethod]
    public void UniDisksJoinTheDiskPort() => WithRoms((args, folder) =>
    {
        string image = Path.Join(folder, "disk.po");
        File.WriteAllBytes(image, new byte[800 * 1024]);
        args["uniDisks"] = 4;
        args["uniDiskImages"] = new JsonArray(null, image);
        using (Apple2gsDebugTarget target = Apple2gsDebugTarget.Launch(args))
        {
            HardwareRow row = target.Hardware().Single(row => row.Id == "disk");
            row.Value.Should().EndWith("and 4 UniDisk 3.5 drives");
            row.Devices.Should().EndWith(["unidisk1", "unidisk2", "unidisk3", "unidisk4"]);
            target.Machine.Bus.MegaII.Disks.UniDisks[1].Media?.Label.Should().Be(image);
        }

        args["uniDisks"] = 5;
        Action launch = () => Apple2gsDebugTarget.Launch(args);
        launch.Should().Throw<ArgumentException>().WithMessage("uniDisks must be 0 to 4.");
    });

    /// <summary>
    ///  A disk that the machine ejects is kept for the host with its image's name, and a disk's mount number changes
    ///  as it goes.
    /// </summary>
    [TestMethod]
    public void TheHostTakesADiskTheMachineEjects() => WithRoms((args, folder) =>
    {
        string image = Path.Join(folder, "disk.po");
        File.WriteAllBytes(image, new byte[800 * 1024]);
        args["disk35Images"] = new JsonArray(image);
        using Apple2gsDebugTarget target = Apple2gsDebugTarget.Launch(args);
        IEjectingSlot slot = (IEjectingSlot)target.Devices.Installed[0];
        int mount = slot.MountGeneration;
        slot.HasEjected.Should().BeFalse();

        // The eject strobe is LSTRB with CA0, CA1 and CA2 high and SEL low.
        SonyDrive drive = target.Machine.Bus.MegaII.Disks.Drive35(1);
        const int Strobe = 8;
        drive.SetLines(phases: 7, select: false, enabled: true);
        drive.SetLines(phases: 7 | Strobe, select: false, enabled: true);
        drive.Disk.Should().BeNull();
        slot.HasEjected.Should().BeTrue();
        slot.MountGeneration.Should().NotBe(mount);
        slot.Medium.Should().BeNull();
        EjectedMedium ejected = slot.TakeEjected().Should().ContainSingle().Subject;
        ejected.Label.Should().Be(image);
        slot.HasEjected.Should().BeFalse();
    });

    /// <summary>
    ///  The Desktop's UniDisk setting is the drives that the launch's images bring, and fewer drives take images with them.
    /// </summary>
    [TestMethod]
    public void TheUniDiskSettingFollowsTheImages()
    {
        JsonObject two = new()
        {
            ["machine"] = "apple2gs",
            ["model"] = "rom01",
            ["uniDiskImages"] = new JsonArray("a.po", null)
        };

        MachineChoice drives = (MachineCatalog.Find(two) ?? throw new AssertFailedException("No Apple IIgs."))
            .Choices.Single(choice => choice.Option == "uniDisks");

        MachineCatalog.Value(drives, new() { ["machine"] = "apple2gs", ["model"] = "rom01" }).Should().Be(0);
        MachineCatalog.Value(drives, two).Should().Be(2);
        MachineCatalog.WithSetting(two, drives, 1).ToJsonString()
            .Should().Be("""{"machine":"apple2gs","model":"rom01","uniDiskImages":["a.po"]}""");

        MachineCatalog.WithSetting(two, drives, 0).ToJsonString().Should().Be("""{"machine":"apple2gs","model":"rom01"}""");
        MachineCatalog.WithSetting(two, drives, 3).Int("uniDisks").Should().Be(3);
    }

    /// <summary>
    ///  A machine file's 3.5-inch disks are found from its folder, and one that is gone leaves its drive empty.
    /// </summary>
    /// <param name="option">The option that lists them.</param>
    [TestMethod]
    [DataRow("disk35Images")]
    [DataRow("uniDiskImages")]
    public void ThreeAndAHalfInchDisksGoWithTheMachineFile(string option)
    {
        string folder = Path.GetFullPath(Path.Join(Path.GetTempPath(), "machine"));
        JsonObject launch = new() { ["machine"] = "apple2gs", [option] = new JsonArray(null, "gone.po") };
        LaunchMedia.Place(launch, folder, workspace: null);
        string gone = Path.Join(folder, "gone.po");
        launch.Array(option)?[1]?.GetValue<string>().Should().Be(gone);

        List<string> problems = [];
        MachineCatalog.WithoutGoneMedia(launch, problems)[option]?.ToJsonString().Should().Be("[null,null]");
        problems.Should().ContainSingle().Which.Should().StartWith(gone);
    }
}
