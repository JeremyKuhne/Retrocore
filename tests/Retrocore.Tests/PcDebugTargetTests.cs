// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Desktop;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Isa;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Pc;
using Retrocore.Media;
using System.Reflection;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The IBM PC under the debugger: its launch from a folder holding its ROMs, its disks, keys and screens, and a program
///  stepped through calls. ROMs made here stand in for IBM's, which CI does not have.
/// </summary>
[TestClass]
public sealed class PcDebugTargetTests
{
    private readonly string _folder = RomFolder();

    /// <summary>
    ///  Makes a folder with the sets of ROMs, each in its own: a BIOS that jumps to its start and stays there, blank
    ///  characters, and an EGA's and a VGA's BIOS with nothing but their marks.
    /// </summary>
    /// <returns>The folder.</returns>
    internal static string RomFolder()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-ibmpc-").FullName;
        byte[] bios = new byte[PcRoms.BiosSize];
        bios[0] = 0xEB;
        bios[1] = 0xFE;
        ReadOnlySpan<byte> jump = [0xEA, 0x00, 0xE0, 0x00, 0xF0];
        jump.CopyTo(bios.AsSpan(0x1FF0));
        Make("ibm5150", "1501476.u33", bios);

        // The PC XT's: the same, in the end of two ROMs of 32K.
        byte[] xt = new byte[PcRoms.XtBiosSize];
        bios.CopyTo(xt, xt.Length - bios.Length);
        Make("ibm5160", "5000027.u19", xt[..(xt.Length / 2)]);
        Make("ibm5160", "1501512.u18", xt[(xt.Length / 2)..]);

        // The PC AT's: a jump at the reset's entry to one that stays there, in an even and an odd half.
        byte[] at = new byte[AtRoms.HalfSize * 2];
        at[0xE000] = 0xEB;
        at[0xE001] = 0xFE;
        jump.CopyTo(at.AsSpan(0xFFF0));
        byte[] even = [.. at.Where(static (_, index) => index % 2 == 0)];
        byte[] odd = [.. at.Where(static (_, index) => index % 2 == 1)];
        Make("ibm5170", "6480090.u27", even);
        Make("ibm5170", "6480091.u47", odd);
        Make("ibm5170a", "62x0820.u27", even);
        Make("ibm5170a", "62x0821.u47", odd);
        Make("cga", "5788005.u33", new byte[PcRoms.CharacterSize]);
        byte[] ega = new byte[PcRoms.EgaBiosSize];
        ega[0] = 0x55;
        ega[1] = 0xAA;
        Make("ega", "6277356.u44", ega);

        // MAME's file has 8K of zeros after the 24K.
        byte[] vga = new byte[0x8000];
        vga[0] = 0x55;
        vga[1] = 0xAA;
        Make("ibm_vga", "ibm-vga.bin", vga);
        return folder;

        void Make(string set, string name, byte[] bytes)
        {
            string path = Path.Join(folder, set);
            Directory.CreateDirectory(path);
            File.WriteAllBytes(Path.Join(path, name), bytes);
        }
    }

    /// <summary>
    ///  Deletes the folder.
    /// </summary>
    [TestCleanup]
    public void DeleteRoms() => Directory.Delete(_folder, recursive: true);


    /// <summary>
    ///  The launch loads the ROMs from their sets' folders, puts the disks in the drives asked for and lists its hardware.
    /// </summary>
    [TestMethod]
    public void LaunchBuildsTheMachineAsked()
    {
        string disk = Path.Join(_folder, "dos.img");
        File.WriteAllBytes(disk, new byte[360 * 1024]);
        using (PcDebugTarget target = Launch(new() { ["disks"] = new JsonArray(null, disk) }))
        {
            target.ProgramCounter.Should().Be(0xF_FFF0);
            target.FramesPerSecond.Should().BeApproximately(59.92, 0.01);
            IReadOnlyList<HardwareRow> hardware = target.Hardware();
            hardware.Select(row => row.Id).Should().Equal(
                "model", "rom", "memory", "drive0", "drive1", "cassette", "printer", "serial", "video", "sound", "joysticks");

            hardware[1].Value.Should().Be("BIOS", "these have no date");
            hardware[2].Value.Should().Be("640 KB of RAM");
            hardware[3].Value.Should().Be("empty");
            hardware[4].Value.Should().Be("dos.img");
            hardware[5].Value.Should().Be("empty");
            hardware[6].Value.Should().Be("none");
            hardware[7].Value.Should().Be("COM1, to a ready device");
            hardware[8].Value.Should().Be("Color/Graphics Monitor Adapter");
            target.Accelerated.Should().BeFalse("no disk turns");
            JsonObject state = target.DisplayState(running: false);
            ((string?)state["machine"]).Should().Be("ibmpc");
            ((string?)state["model"]).Should().Be("IBM PC");
            ((string?)state["sound"]).Should().Be("speaker");
        }

        for (int chip = 0; chip < 4; chip++)
        {
            string name = new[] { "5000019.u29", "5000021.u30", "5000022.u31", "5000023.u32" }[chip];
            File.WriteAllBytes(Path.Join(_folder, "ibm5150", name), new byte[PcRoms.BasicSize / 4]);
        }

        using PcDebugTarget ega = Launch(
            new()
            {
                ["model"] = "5150",
                ["ramKilobytes"] = 64,
                ["displayAdapter"] = "ega",
                ["egaKilobytes"] = 64,
                ["monitor"] = "monochrome",
                ["floppyDrives"] = "none",
                ["sound"] = "off"
            });

        IReadOnlyList<HardwareRow> rows = ega.Hardware();
        rows.Select(row => row.Id).Should().Equal(
            "model",
            "rom",
            "memory",
            "cassette",
            "printer",
            "serial",
            "video",
            "sound",
            "joysticks");

        rows[1].Value.Should().Be("BIOS and Cassette BASIC");
        rows[2].Value.Should().Be("64 KB of RAM");
        rows[6].Value.Should().Be("Enhanced Graphics Adapter, 64 KB, 5151 monochrome display");
        ega.ContractModel.Should().Be("IBM PC with EGA");
    }

    /// <summary>
    ///  Without a choice of drives there are two, or as many as the disks.
    /// </summary>
    /// <param name="disks">The disks.</param>
    /// <param name="drives">The drives.</param>
    [TestMethod]
    [DataRow(0, 2)]
    [DataRow(1, 2)]
    [DataRow(3, 3)]
    public void TheDrivesFitTheDisks(int disks, int drives)
    {
        string disk = Path.Join(_folder, "dos.img");
        File.WriteAllBytes(disk, new byte[160 * 1024]);
        using PcDebugTarget target = Launch(
            new() { ["disks"] = new JsonArray([.. Enumerable.Repeat(disk, disks).Select(path => (JsonNode)path)]) });

        target.Machine.Bus.Diskettes.Slots.Should().HaveCount(drives);
        target.Machine.Bus.Diskettes.Slots.Count(drive => drive.Disk is not null).Should().Be(disks);
    }

    /// <summary>
    ///  Wrong options are refused, and a folder without the ROMs says which it lacks.
    /// </summary>
    [TestMethod]
    public void LaunchRefusesWhatThereIsNot()
    {
        Refused(new() { ["model"] = "5161" }, "model must be 5150, 5160, 5170 or clone286, not 5161.");
        Refused(new() { ["ramKilobytes"] = 80 }, "ramKilobytes is 16, 32, 48, or 64 to 640 in steps of 32, not 80.");
        Refused(new() { ["displayAdapter"] = "svga" }, "displayAdapter must be cga, ega, vga or mda, not svga.");
        Refused(new() { ["vgaMonitor"] = "8514" }, "vgaMonitor must be color or monochrome, not 8514.");
        Refused(new() { ["serialPort"] = "modem" }, "serialPort must be file or mouse, not modem.");
        Refused(new() { ["soundCard"] = "sb" }, "soundCard must be none or adlib, not sb.");
        Refused(new() { ["midiCard"] = "mt32" }, "midiCard must be none, mpu401 or lapci, not mt32.");
        Refused(new() { ["cgaVersion"] = "1984" }, "cgaVersion must be old or new, not 1984.");
        Refused(new() { ["egaKilobytes"] = 512 }, "egaKilobytes is 64, 128 or 256, not 512.");
        Refused(new() { ["monitor"] = "rgb" }, "monitor must be enhanced, color or monochrome, not rgb.");
        Refused(new() { ["floppyDrives"] = "360,360,360,360,360" }, "floppyDrives is up to four drives, not 5.");
        Refused(
            new() { ["floppyDrives"] = "360", ["disks"] = new JsonArray(null, "b.img") },
            "There are 2 disks for 1 floppy drives.");

        Directory.Delete(Path.Join(_folder, "ega"), recursive: true);
        JsonObject args = new() { ["romDirectory"] = _folder, ["roms"] = "dumps", ["displayAdapter"] = "ega" };
        PcDebugTarget.MissingRoms(args).Should().Contain("6277356.u44");
        args["displayAdapter"] = "cga";
        PcDebugTarget.MissingRoms(args).Should().BeNull();

        void Refused(JsonObject options, string message)
        {
            Action launch = () => Launch(options);
            launch.Should().Throw<ArgumentException>().WithMessage(message);
        }
    }

    /// <summary>
    ///  A program loads in RAM, the program counter moves to it, and stepping it follows a near call, a far call and a
    ///  software interrupt.
    /// </summary>
    [TestMethod]
    public void AProgramStepsThroughItsCalls()
    {
        using PcDebugTarget target = Launch([]);
        target.Boot(0.01);

        // MOV AX,0; MOV SS,AX; MOV SP,1000; CALL 0015; INT 60; CALL 1000:0016; NOP; NOP; NOP; RET; RETF; IRET.
        byte[] program =
        [
            0xB8, 0x00, 0x00, 0x8E, 0xD0, 0xBC, 0x00, 0x10, 0xE8, 0x0A, 0x00, 0xCD, 0x60, 0x9A, 0x16, 0x00, 0x00, 0x10,
            0x90, 0x90, 0x90, 0xC3, 0xCB, 0xCF
        ];

        target.Load(0x1_0000, program);
        target.Load(0x60 * 4, [0x17, 0x00, 0x00, 0x10]);
        target.ProgramCounter = 0x1_0000;
        target.Frame[Index("CS")].Should().Be(0x1000);
        for (int count = 0; count < 3; count++) { Step(); }
        target.StackPointer.Should().Be(0x1000);
        target.ProgramCounter.Should().Be(0x1_0008);

        target.CallAt(target.ProgramCounter).Should().Be((0x1_0015u, 3));
        Call(0x1_0015, back: 0x1_000B);
        target.CallAt(target.ProgramCounter).Should().Be((0x1_0017u, 2));
        Call(0x1_0017, back: 0x1_000D);
        target.CallAt(target.ProgramCounter).Should().Be((0x1_0016u, 5));
        Call(0x1_0016, back: 0x1_0012);

        void Call(uint routine, uint back)
        {
            Step();
            target.ProgramCounter.Should().Be(routine);
            target.CallStack.ReturnTarget().Should().Be((back, 0x1000));
            Step();
            target.ProgramCounter.Should().Be(back);
            target.CallStack.ReturnTarget().Should().BeNull();
        }

        void Step()
        {
            do { target.StepCycle(); }
            while (!target.IsInstructionBoundary);
        }

        int Index(string name) => target.Registers.IndexOf(name);
    }

    /// <summary>
    ///  A register points where the CPU uses it: an offset in its segment, and a segment at its start.
    /// </summary>
    [TestMethod]
    public void RegistersPointThroughTheirSegments()
    {
        using PcDebugTarget target = Launch([]);
        target.Machine.Processor.Registers = new() { CS = 0x1000, DS = 0x2000, SS = 0x3000, ES = 0x4000 };
        Pointed("IP").Should().Be(0x1_0010);
        Pointed("SP").Should().Be(0x3_0010);
        Pointed("BP").Should().Be(0x3_0010);
        Pointed("SI").Should().Be(0x2_0010);
        Pointed("ES").Should().Be(0x0_0100);
        Pointed("AX").Should().BeNull();

        int? Pointed(string name)
        {
            IsaRegister register = target.Registers.Listed.Single(register => register.Name == name);
            return target.PointsTo(register, 0x10);
        }
    }

    /// <summary>
    ///  A program loads only where there is RAM.
    /// </summary>
    [TestMethod]
    public void AProgramNeedsRam()
    {
        using PcDebugTarget target = Launch(new() { ["ramKilobytes"] = 256 });
        Action past = () => target.Load(0x3_FFFF, [1, 2]);
        past.Should().Throw<ArgumentException>()
            .WithMessage("A program must fit in the 256 KB of RAM; it is at $3FFFF-$40000.");

        target.Load(0x1_0000, [0x90]);
        target.ProgramArea.Should().Be(target.ReadArea(0x1_0000));
    }



    /// <summary>
    ///  Disks go in, are write-protected and come out while the machine runs, and the hardware list and
    ///  <c>retro/media</c> follow.
    /// </summary>
    [TestMethod]
    public void DisksChange()
    {
        using PcDebugTarget target = Launch([]);
        string disk = Path.Join(_folder, "dos.img");
        File.WriteAllBytes(disk, new byte[360 * 1024]);
        FloppyDrive drive = target.Machine.Bus.Diskettes.Slots[0];
        target.DeviceAction(drive, "insert", new() { ["path"] = disk });
        (drive.Media?.Label).Should().Be(disk);
        target.DeviceAction(drive, "writeProtect", new() { ["writeProtected"] = true });
        (drive.Disk?.IsWriteProtected).Should().BeTrue();
        Func<JsonObject, JsonObject> media = target.Requests["retro/media"];
        JsonObject state = media(new() { ["action"] = "eject", ["device"] = "disk", ["drive"] = 0 });
        drive.Disk.Should().BeNull();
        ((bool?)state["disks"]?[0]?["mounted"]).Should().BeFalse();
        Action none = () => media(new() { ["action"] = "eject", ["device"] = "disk", ["drive"] = 2 });
        none.Should().Throw<ArgumentException>().WithMessage("There is no drive 2.");
        Action other = () => target.DeviceAction(drive, "play", []);
        other.Should().Throw<ArgumentException>().WithMessage("Drive A does not support play.");
    }

    /// <summary>
    ///  A mouse takes the serial port's place, and the Desktop moves it: a step for a dot of the CGA's picture, two for
    ///  a line of the EGA's graphics of 350, and 8 by 16 for a character of 9 dots by 14 lines.
    /// </summary>
    [TestMethod]
    public void TheMouseMoves()
    {
        JsonObject configuration = new()
        {
            ["machine"] = "ibmpc",
            ["romDirectory"] = _folder,
            ["serialPort"] = "mouse"
        };

        using MachineHost host = new(configuration);
        host.SteppingMouseButtons.Should().Be(2);
        PcDebugTarget shown = (typeof(MachineHost).GetField("_target", BindingFlags.Instance | BindingFlags.NonPublic)
            ?.GetValue(host) as PcDebugTarget) ?? throw new AssertFailedException("No IBM PC target.");

        Reports(shown, [], () => host.StepMouse(5, -3, pressed: true, button: 2)).Should().Equal(0x5C, 0x05, 0x3D);
        using PcDebugTarget none = Launch([]);
        none.Requests.Should().NotContainKey("ibmpc/mouse");
        ((bool?)none.MachineState()["mouse"]).Should().BeFalse();

        using PcDebugTarget target = Launch(new() { ["serialPort"] = "mouse" });
        ((bool?)target.MachineState()["mouse"]).Should().BeTrue();
        target.InstalledDevices.Should().NotContain(device => device.Id == "serial");
        target.Hardware().Single(row => row.Id == "serial").Value.Should().Be("COM1, a mouse");
        Reports(target, new() { ["dx"] = 5, ["dy"] = -3, ["pressed"] = true, ["button"] = 2 })
            .Should().Equal(0x5C, 0x05, 0x3D);

        Reports(target, new() { ["pressed"] = false, ["button"] = 2 }).Should().Equal(0x40, 0x00, 0x00);
        Action middle = () => target.Requests["ibmpc/mouse"](new() { ["pressed"] = true, ["button"] = 1 });
        middle.Should().Throw<ArgumentException>().WithMessage("button must be 0*");

        // On the monochrome display a character of 9 dots by 14 lines is 8 steps by 16, and what is left of a step counts.
        using PcDebugTarget mda = Launch(new() { ["serialPort"] = "mouse", ["displayAdapter"] = "mda" });
        Reports(mda, new() { ["dx"] = 5, ["dy"] = 7 }).Should().Equal(0x40, 0x04, 0x08);
        Reports(mda, new() { ["dx"] = 4, ["dy"] = 7 }).Should().Equal(0x40, 0x04, 0x08);

        // The EGA's too, on its monochrome display.
        using PcDebugTarget ega = Launch(new()
        {
            ["serialPort"] = "mouse",
            ["displayAdapter"] = "ega",
            ["monitor"] = "monochrome"
        });

        SetMode(ega, "07");
        Reports(ega, new() { ["dx"] = 9, ["dy"] = 7 }).Should().Equal(0x40, 0x08, 0x08);

        // Its graphics of 350 lines have two steps for each.
        using PcDebugTarget enhanced = Launch(new() { ["serialPort"] = "mouse", ["displayAdapter"] = "ega" });
        SetMode(enhanced, "10");
        Reports(enhanced, new() { ["dx"] = 9, ["dy"] = 7 }).Should().Equal(0x40, 0x09, 0x0E);

        // The VGA's text of 9 dots by 16 lines, its 480 lines, and its 200 lines shown twice each.
        using PcDebugTarget vga = Launch(new() { ["serialPort"] = "mouse", ["displayAdapter"] = "vga" });
        SetVgaMode(vga, "03+");
        Reports(vga, new() { ["dx"] = 9, ["dy"] = 8 }).Should().Equal(0x40, 0x08, 0x08);
        SetVgaMode(vga, "12");
        Reports(vga, new() { ["dx"] = 9, ["dy"] = 7 }).Should().Equal(0x40, 0x09, 0x0E);
        SetVgaMode(vga, "13");
        Reports(vga, new() { ["dx"] = 9, ["dy"] = 7 }).Should().Equal(0x40, 0x09, 0x07);

        static void SetMode(PcDebugTarget target, string mode)
        {
            EgaTests.SetMode(target.Machine.Ega ?? throw new AssertFailedException("There is no EGA."), mode);
            target.RunCycles(target.Machine.Video.CyclesPerFrame * 2);
        }

        static byte[] Reports(PcDebugTarget target, JsonObject args, Action? move = null)
        {
            PcSerialAdapter card = target.Machine.Serial ?? throw new AssertFailedException("There is no port.");
            List<byte> characters = [];
            if (card.Uart.Divisor == 0)
            {
                card.WritePort(0x3FB, 0x82);
                card.WritePort(0x3F8, PcSerialMouse.BaudDivisor);
                card.WritePort(0x3FB, 0x02);
                card.WritePort(0x3FC, 0x03);
                Run();
                characters.Should().Equal((byte)'M');
                characters.Clear();
            }

            if (move is null) { target.Requests["ibmpc/mouse"](args); }
            else { move(); }
            Run();
            return [.. characters];

            void Run()
            {
                for (int clock = 0; clock < 200_000; clock++)
                {
                    card.Clock();
                    if (card.Uart.HasData) { characters.Add(card.ReadPort(0x3F8)); }
                }
            }
        }
    }

    /// <summary>
    ///  The cassette plays a recording from the launch or later, records to a file that is there from the start, and
    ///  keeps its tape when the next one can't be read.
    /// </summary>
    [TestMethod]
    public void TapesChange()
    {
        string tape = Path.Join(_folder, "program.wav");
        LevelTape levels = new();
        levels.Append(1000, high: true);
        File.WriteAllBytes(tape, levels.ToWave());
        using PcDebugTarget target = Launch(new() { ["cassette"] = tape, ["fastCassette"] = false });
        PcCassetteDrive drive = PcMachineTests.Deck(target.Machine);
        target.InstalledDevices.Should().Contain(drive);
        target.Hardware().Single(row => row.Id == "cassette").Value.Should().Be("program.wav");
        drive.Transport.Should().Be(new TapeTransport(Motor: false, TapeMode.Playing, Position: 0, Length: 1000));
        target.Accelerated.Should().BeFalse("the motor is off");
        drive.Cassette.Motor = true;
        target.Accelerated.Should().BeFalse("the launch asked for the tape's own speed");
        target.FastCassette = true;
        target.Accelerated.Should().BeTrue();

        Func<JsonObject, JsonObject> media = target.Requests["retro/media"];
        string text = Path.Join(_folder, "program.txt");
        File.WriteAllText(text, "10 PRINT");
        Action wrong = () => media(new() { ["action"] = "insert", ["device"] = "cassette", ["path"] = text });
        wrong.Should().Throw<ArgumentException>().WithMessage("*is not a .wav recording*");
        Action format = () => media(new() { ["action"] = "record", ["device"] = "cassette", ["path"] = text + "2" });
        format.Should().Throw<ArgumentException>().WithMessage("Cassette records to a .wav file*");
        (drive.Media?.Label).Should().Be(tape);
        string second = Path.Join(_folder, "second.wav");
        levels.Append(500, high: false);
        File.WriteAllBytes(second, levels.ToWave());
        JsonObject inserted = media(new() { ["action"] = "insert", ["device"] = "cassette", ["path"] = second });
        ((string?)inserted["cassette"]?["path"]).Should().Be(second);
        ((long?)inserted["cassette"]?["length"]).Should().Be(1500);

        string recording = Path.Join(_folder, "new.wav");
        JsonObject state = media(new() { ["action"] = "record", ["device"] = "cassette", ["path"] = recording });
        ((bool?)state["cassette"]?["recording"]).Should().BeTrue();
        File.Exists(recording).Should().BeTrue();
        target.RunCycles(PcTiming.ClockHertz / 100);
        (drive.Cassette.Tape?.Frames).Should().BeInRange(440, 442);
        state = media(new() { ["action"] = "save", ["device"] = "cassette" });
        (drive.Cassette.Tape?.IsDirty).Should().BeFalse(state.ToJsonString());
        LevelTape.FromWave(File.ReadAllBytes(recording)).Frames.Should().Be(drive.Cassette.Tape?.Frames);
        media(new() { ["action"] = "eject", ["device"] = "cassette" });
        drive.Media.Should().BeNull();
        target.Accelerated.Should().BeFalse("there is no tape");

        Action missing = () => Launch(new() { ["cassette"] = Path.Join(_folder, "gone.wav") });
        missing.Should().Throw<ArgumentException>().WithMessage("*doesn't exist*");
    }

    /// <summary>
    ///  Without a disk, IBM's BIOS starts Cassette BASIC, and what the Desktop types there loads and runs the program on
    ///  the tape.
    /// </summary>
    [TestMethod]
    public void TheDesktopLoadsATape()
    {
        string path = Path.Join(_folder, "hello.wav");
        using PcDebugTarget target = PcDebugTarget.Launch(new()
        {
            ["roms"] = "sdk",
            ["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs", "Pc"),
            ["ramKilobytes"] = 64,
            ["floppyDrives"] = "none"
        });

        target.Boot(target.ReadySeconds);
        PcCassetteDrive drive = PcMachineTests.Deck(target.Machine);
        target.DeviceAction(drive, "record", new() { ["path"] = path });
        StartupStep[] save = [new("Ok", "10 PRINT \"HEL\";\"LO\"\nSAVE\"HELLO\"\n"), new("Ok", "NEW\nCLS\n")];
        LoadScript saving = new("SAVE", save) { Footer = "1LIST" };
        Do(saving);
        LevelTape tape = drive.Eject() ?? throw new AssertFailedException("The recording is gone.");
        File.WriteAllBytes(path, tape.ToWave());
        target.DeviceAction(drive, "insert", new() { ["path"] = path });
        CatalogMachine machine = MachineCatalog.Machines.Single(machine => machine.Id == "ibmpc");
        Do(LoadScript.For(machine, StartKind.Tape, path) ?? throw new AssertFailedException("No script."));
        for (int tenth = 0; tenth < 300 && !IsRun(); tenth++) { target.RunCycles(target.ClockHertz / 10); }
        IsRun().Should().BeTrue(Screen());

        bool IsRun() => Screen().Split('\n').Contains("HELLO");

        string Screen() =>
            string.Join('\n', target.ReadTextSurface("visibleText")?.Rows.Select(line => line.TrimEnd()) ?? []);

        void Do(LoadScript script)
        {
            StartupRun typing = new(script);
            for (int tenth = 0; tenth < 600 && !typing.Done; tenth++)
            {
                target.RunCycles(target.ClockHertz / 10);
                if (typing.Next(Screen()) is not { } typed) { continue; }
                foreach (char character in typed) { target.Key(character).Should().BeTrue(); }
            }

            typing.Done.Should().BeTrue(Screen());
        }
    }

    /// <summary>
    ///  The text surface is the page the CGA shows, in 80 columns, and a graphics mode has none.
    /// </summary>
    [TestMethod]
    public void TheTextIsTheShownPage()
    {
        using PcDebugTarget target = Launch([]);
        target.Boot(0.01);

        // MOV DX,3D8; MOV AL,the mode; OUT DX,AL; NOP, as the write lands with the next instruction's first clock; JMP $.
        target.Load(0x1_0000, [0xBA, 0xD8, 0x03, 0xB0, 0x29, 0xEE, 0x90, 0xB0, 0x0A, 0xEE, 0x90, 0xEB, 0xFE]);
        target.ProgramCounter = 0x1_0000;
        target.Poke(0xB_80A0, (byte)'O');
        target.Poke(0xB_80A2, (byte)'k');
        Cga cga = target.Machine.Cga ?? throw new AssertFailedException("There is no CGA.");
        cga.WritePort(0x3D4, 0x0D);
        cga.WritePort(0x3D5, 80);
        (target.ReadTextSurface("visibleText")?.Rows).Should().BeEmpty("the picture is off");
        RunTo(0x1_0007);
        DebugTextSurface? text = target.ReadTextSurface("visibleText");
        (text?.Columns).Should().Be(80);
        (text?.Rows).Should().HaveCount(25).And.HaveElementAt(0, "Ok".PadRight(80));
        RunTo(0x1_000B);
        target.ReadTextSurface("visibleText").Should().BeNull();

        void RunTo(uint address)
        {
            while (target.ProgramCounter != address || !target.IsInstructionBoundary) { target.StepCycle(); }
        }
    }

    /// <summary>
    ///  With an EGA the text is in the window that its registers give, with their columns and rows.
    /// </summary>
    [TestMethod]
    public void TheEgasTextIsTheShownPage()
    {
        using PcDebugTarget target = Launch(new() { ["displayAdapter"] = "ega", ["monitor"] = "monochrome" });
        target.ReadTextSurface("visibleText").Should().BeNull("nothing has set a mode");
        Ega ega = target.Machine.Ega ?? throw new AssertFailedException("There is no EGA.");
        ega.WritePort(0x3C2, 0x22);
        Indexed(0x3C4, 2, 3);
        Indexed(0x3C4, 4, 3);
        Indexed(0x3CE, 5, 0x10);
        Indexed(0x3CE, 6, 0x0A);
        Indexed(0x3CE, 8, 0xFF);
        Indexed(0x3B4, 0x01, 79);
        Indexed(0x3B4, 0x07, 0x02);
        Indexed(0x3B4, 0x09, 13);
        Indexed(0x3B4, 0x0D, 80);
        Indexed(0x3B4, 0x12, 0x5D);
        Indexed(0x3B4, 0x13, 40);
        target.Poke(0xB_00A0, (byte)'O');
        target.Poke(0xB_00A2, (byte)'k');
        target.Poke(0xB_0140, (byte)'2');
        (target.ReadTextSurface("visibleText")?.Rows).Should().BeEmpty("the picture is off");
        ega.WritePort(0x3C0, 0x20);
        DebugTextSurface? text = target.ReadTextSurface("visibleText");
        (text?.Rows).Should().HaveCount(25).And.HaveElementAt(0, "Ok".PadRight(80)).And.HaveElementAt(1, "2".PadRight(80));

        void Indexed(int port, int index, byte value)
        {
            ega.WritePort(port, (byte)index);
            ega.WritePort(port + 1, value);
        }
    }

    /// <summary>
    ///  With the monochrome adapter the text is the page its 6845 shows, and the machine is named for the adapter.
    /// </summary>
    [TestMethod]
    public void TheMonochromeAdaptersTextIsTheShownPage()
    {
        using PcDebugTarget target = Launch(new() { ["displayAdapter"] = "mda" });
        target.ContractModel.Should().Be("IBM PC with MDA");
        target.Hardware().Single(row => row.Id == "video").Value
            .Should().Be("Monochrome Display and Printer Adapter, 5151 monochrome display");

        target.Regions.Should().Contain(new DebugRegion("MDA memory", 0xB_0000, 0x1000, "ram"));
        Mda mda = target.Machine.Mda ?? throw new AssertFailedException("There is no MDA.");
        target.Poke(0xB_00A0, (byte)'O');
        target.Poke(0xB_00A2, (byte)'k');
        mda.WritePort(0x3B4, 0x0D);
        mda.WritePort(0x3B5, 80);
        (target.ReadTextSurface("visibleText")?.Rows).Should().BeEmpty("the picture is off");
        mda.WritePort(0x3B8, 0x28);
        (target.ReadTextSurface("visibleText")?.Rows).Should().BeEmpty("the clock is off");
        mda.WritePort(0x3B8, 0x29);
        DebugTextSurface? text = target.ReadTextSurface("visibleText");
        (text?.Rows).Should().HaveCount(25).And.HaveElementAt(0, "Ok".PadRight(80));
    }

    /// <summary>
    ///  A program in the monochrome adapter's memory while its clock is off hangs the PC, and not the debugger.
    /// </summary>
    [TestMethod]
    public void AHungFetchEnds()
    {
        using PcDebugTarget target = Launch(new() { ["displayAdapter"] = "mda" });
        target.ProgramCounter = 0xB_0000;
        ulong start = target.CycleCount;
        for (int step = 0; step < 100; step++) { target.StepCycle(); }
        target.CycleCount.Should().BeInRange(start + 100, start + 20_000);
        target.IsInstructionBoundary.Should().BeFalse();
        Action boot = () => target.Boot(0.001);
        boot.Should().Throw<ArgumentException>().WithMessage("The BIOS stopped the 8088*");
    }

    /// <summary>
    ///  The printer is on the monochrome adapter's port, or on a card of its own beside another display adapter.
    /// </summary>
    /// <param name="adapter">The display adapter.</param>
    /// <param name="port">The port of the printer's data.</param>
    [TestMethod]
    [DataRow("cga", 0x378)]
    [DataRow("ega", 0x378)]
    [DataRow("vga", 0x378)]
    [DataRow("mda", 0x3BC)]
    public void ThePrinterHasAPort(string adapter, int port)
    {
        using PcDebugTarget target = Launch(new() { ["displayAdapter"] = adapter, ["printer"] = "mx80" });
        target.Hardware().Single(row => row.Id == "printer").Value.Should().StartWith("Epson MX-80");
        OutputDevice printer = target.Devices.Installed.OfType<OutputDevice>().Single(device => device.Id == "printer");

        // MOV DX,port; MOV AL,'A'; OUT DX,AL; ADD DX,2; MOV AL,1; OUT DX,AL; NOP; JMP $.
        target.Load(
            0x1_0000,
            [
                0xBA, (byte)port, (byte)(port >> 8), 0xB0, 0x41, 0xEE, 0x83, 0xC2, 0x02, 0xB0, 0x01, 0xEE, 0x90, 0xEB, 0xFE
            ]);

        target.Boot(0.001);
        target.ProgramCounter = 0x1_0000;
        while (target.ProgramCounter != 0x1_000D || !target.IsInstructionBoundary) { target.StepCycle(); }
        target.RunCycles(target.ClockHertz / 10);
        printer.Held.ToArray().Should().Equal((byte)'A');
    }

    /// <summary>
    ///  The serial port takes what the host sends, and holds what a program sends there.
    /// </summary>
    [TestMethod]
    public void TheSerialPortEchoes()
    {
        using PcDebugTarget target = Launch([]);
        target.Boot(0.001);

        // The divisor 12 and eight bits; then each character that comes is read, incremented and sent.
        target.Load(
            0x1_0000,
            [
                0xBA, 0xFB, 0x03,       // MOV DX,3FBh
                0xB0, 0x83, 0xEE,       // MOV AL,83h; OUT DX,AL
                0xBA, 0xF8, 0x03,       // MOV DX,3F8h
                0xB8, 0x0C, 0x00, 0xEF, // MOV AX,12; OUT DX,AX
                0xBA, 0xFB, 0x03,       // MOV DX,3FBh
                0xB0, 0x03, 0xEE,       // MOV AL,3; OUT DX,AL
                0xBA, 0xFD, 0x03,       // MOV DX,3FDh
                0xEC, 0xA8, 0x01,       // IN AL,DX; TEST AL,1
                0x74, 0xFB,             // JZ to the IN
                0xBA, 0xF8, 0x03, 0xEC, // MOV DX,3F8h; IN AL,DX
                0xFE, 0xC0, 0xEE,       // INC AL; OUT DX,AL
                0xEB, 0xEF              // JMP to MOV DX,3FDh
            ]);

        target.ProgramCounter = 0x1_0000;
        target.RunCycles(target.ClockHertz / 1000);
        OutputDevice serial = target.Devices.Installed.OfType<OutputDevice>().Single(device => device.Id == "serial");
        (serial.Input is not null).Should().BeTrue();
        serial.Input?.Send("HAL"u8);
        target.RunCycles(target.ClockHertz / 100);
        serial.Held.ToArray().Should().Equal("IBM"u8.ToArray());
    }

    /// <summary>
    ///  <c>retro/joystick</c> plugs in and moves a joystick, port 1 the first one, which a program reads at 201h.
    /// </summary>
    [TestMethod]
    public void JoysticksMove()
    {
        using PcDebugTarget target = Launch(new() { ["controllers"] = false });
        Joysticks().Should().EndWith("first not plugged in, second not plugged in");
        target.Requests["retro/joystick"](new() { ["port"] = 1, ["up"] = true, ["fire"] = true });
        Joysticks().Should().EndWith("first at 128,0, button 1, second not plugged in");
        (target.Machine.Game?.ReadPort(0x201)).Should().Be(0xE0);
        target.Requests["retro/joystick"](new() { ["port"] = 1 });
        Joysticks().Should().EndWith("first centered, second not plugged in");
        using PcDebugTarget read = Launch([]);
        read.Hardware().Single(row => row.Id == "joysticks").Value.Should().NotContain("not plugged in");

        string Joysticks() => target.Hardware().Single(row => row.Id == "joysticks").Value;
    }

    /// <summary>
    ///  A CGA's color monitor is an RGB one, and it has composite output too; an EGA's monitors have what they show.
    /// </summary>
    [TestMethod]
    public void EachAdapterHasItsScreens()
    {
        using PcDebugTarget cga = Launch([]);
        (cga.Machine.Cga?.Version).Should().Be(CgaVersion.Old);
        cga.Screens.Should().Equal("color", "composite", "tv", "white", "green", "amber");
        cga.Screen = "tv";
        (cga.Machine.Cga?.Monitor).Should().Be(CgaMonitor.Television);
        cga.Screen = "composite";
        (cga.Machine.Cga?.Monitor).Should().Be(CgaMonitor.Composite);
        cga.Screen = "amber";
        (cga.Machine.Cga?.Monitor).Should().Be(CgaMonitor.Rgb);

        using PcDebugTarget fresh = Launch(new() { ["cgaVersion"] = "new" });
        (fresh.Machine.Cga?.Version).Should().Be(CgaVersion.New);
        fresh.Hardware().Single(row => row.Id == "video").Value.Should().EndWith("the new version");
        using PcDebugTarget enhanced = Launch(new() { ["displayAdapter"] = "ega" });
        enhanced.Screens.Should().Equal("color", "white", "green", "amber");
        using PcDebugTarget mono = Launch(new() { ["displayAdapter"] = "ega", ["monitor"] = "monochrome" });
        mono.Screens.Should().Equal("green", "white", "amber");
        mono.Screen.Should().Be("green");
        cga.ScanLines.Should().Be(240);
        enhanced.ScanLines.Should().Be(240, "nothing has set a mode");
        EgaTests.SetMode(enhanced.Machine.Ega ?? throw new AssertFailedException("There is no EGA."), "10");
        enhanced.RunCycles(enhanced.Machine.Video.CyclesPerFrame * 2);
        enhanced.ScanLines.Should().Be(480, "the frame has 350 lines, each a row");
        mono.ScanLines.Should().Be(382);
        using PcDebugTarget mda = Launch(new() { ["displayAdapter"] = "mda" });
        mda.Screens.Should().Equal("green", "white", "amber");
        mda.ScanLines.Should().Be(382);
        mda.VideoSize.Should().Be(mono.VideoSize);
    }

    /// <summary>
    ///  The EGA's monochrome display, which is green, is as bright on a white phosphor.
    /// </summary>
    [TestMethod]
    public void AWhitePhosphorShowsTheMonochromePicture()
    {
        using PcDebugTarget target = Launch(new() { ["displayAdapter"] = "ega", ["monitor"] = "monochrome" });
        Ega ega = target.Machine.Ega ?? throw new AssertFailedException("There is no EGA.");
        EgaTests.SetMode(ega, "07");

        // The border, in the 5151's normal brightness.
        EgaTests.WriteAttribute(ega, 0x11, 0x08);
        target.RunCycles(ega.CyclesPerFrame * 2);
        target.Screen = "white";
        for (int channel = 0; channel < 3; channel++)
        {
            Brightest(channel).Should().Be(0xAA);
        }

        int Brightest(int channel)
        {
            int most = 0;
            ReadOnlySpan<byte> pixels = target.RenderVideo();
            for (int index = channel; index < pixels.Length; index += 4)
            {
                most = Math.Max(most, pixels[index]);
            }

            return most;
        }
    }

    /// <summary>
    ///  Changing the EGA for a CGA in the Desktop starts it on a CGA's monitor, and not on the one that the EGA had.
    /// </summary>
    [TestMethod]
    public void AnotherAdapterHasItsOwnMonitor()
    {
        JsonObject configuration = new()
        {
            ["machine"] = "ibmpc",
            ["romDirectory"] = _folder,
            ["displayAdapter"] = "ega",
            ["monitor"] = "monochrome"
        };

        using MachineSession session = new(configuration, DesktopSettings.Load(path: null));
        session.Host.Screen.Should().Be("green");
        session.SetSetting(MachineCatalog.s_pcAdapter, "cga");
        session.Host.Screen.Should().Be("color");
    }

    /// <summary>
    ///  Only the settings of the display adapter that a machine has are shown.
    /// </summary>
    /// <param name="machine">The machine's id in the catalog.</param>
    /// <param name="adapter">Its display adapter, or null to leave it out.</param>
    /// <param name="shown">The adapters' settings that are shown.</param>
    [TestMethod]
    [DataRow("ibmpc", null, "cgaVersion")]
    [DataRow("ibmpc", "cga", "cgaVersion")]
    [DataRow("ibmpc", "ega", "monitor egaKilobytes")]
    [DataRow("ibmpc", "vga", "vgaMonitor")]
    [DataRow("ibmpc", "mda", "")]
    [DataRow("tandy1000", null, "")]
    [DataRow("tandy1000", "vga", "vgaMonitor")]
    public void AnAdaptersSettingsShowOnlyWithIt(string machine, string? adapter, string shown)
    {
        CatalogMachine found = MachineCatalog.Machines.First(candidate => candidate.Configuration["machine"] == machine
            && candidate.Choices.Any(choice => choice.Option == "vgaMonitor"));

        JsonObject configuration = MachineCatalog.Configuration(found);
        if (adapter is not null) { configuration["displayAdapter"] = adapter; }
        string.Join(' ', found.Choices
            .Where(choice => choice.OnlyAdapter is not null && MachineCatalog.IsShown(choice, configuration))
            .Select(choice => choice.Option)).Should().Be(shown);
    }

    /// <summary>
    ///  The screen's keys are held by their scan codes until they are let go, one or all, and a code that no key has
    ///  does nothing.
    /// </summary>
    [TestMethod]
    public void KeysAreHeld()
    {
        using PcDebugTarget target = Launch([]);
        PcKeyboard keyboard = target.Machine.Bus.Keyboard;
        Request(new() { ["code"] = (int)PcKey.F1, ["pressed"] = true });
        Request(new() { ["code"] = (int)PcKey.Alt, ["pressed"] = true });
        int pending = keyboard.Pending;
        Request(new() { ["code"] = 0x7F, ["pressed"] = true });
        keyboard.Pending.Should().Be(pending);
        keyboard.IsDown(PcKey.F1).Should().BeTrue();
        Request(new() { ["code"] = (int)PcKey.F1, ["pressed"] = false });
        keyboard.IsDown(PcKey.F1).Should().BeFalse();
        keyboard.IsDown(PcKey.Alt).Should().BeTrue();
        Request(new() { ["releaseAll"] = true });
        keyboard.IsDown(PcKey.Alt).Should().BeFalse();

        void Request(JsonObject args) => target.Devices.Requests["ibmpc/key"](args);
    }

    /// <summary>
    ///  A launch's <c>model</c> makes a PC XT, whose rows and memory have the hard disks, and no cassette.
    /// </summary>
    [TestMethod]
    public void ThePcXtIsAModel()
    {
        string path = Path.Join(_folder, "disk.img");
        File.WriteAllBytes(path, new byte[306 * 4 * 17 * 512]);
        using PcDebugTarget target = LaunchXt(new() { ["hardDisks"] = new JsonArray(path) });
        target.Machine.Model.Should().Be(PcModel.Ibm5160);
        target.ThreadName.Should().Be("IBM PC XT 8088");
        target.ContractModel.Should().Be("IBM PC XT");
        IReadOnlyList<HardwareRow> rows = target.Hardware();
        rows.Single(static row => row.Id == "model").Name.Should().Be("IBM PC XT");
        rows.Single(static row => row.Id == "rom").Value.Should().StartWith("BIOS 11/08/82");
        rows.Single(static row => row.Id == "hardDisk0").Value.Should().Be("disk.img");
        rows.Single(static row => row.Id == "hardDisk1").Value.Should().Be("none");
        rows.Should().NotContain(static row => row.Id == "cassette");
        target.Regions.Should().Contain(new DebugRegion("Fixed disk adapter ROM", 0xC_8000, 0x2000, "rom"));
        target.Regions.Should().Contain(new DebugRegion("Cassette BASIC", 0xF_6000, 0x8000, "rom"));

        // Its drive's medium changes as a diskette's does.
        XtFixedDisk drive = target.Machine.Bus.FixedDisks?.Drives[0] ?? throw new AssertFailedException("No adapter.");
        target.DeviceAction(drive, "eject", []);
        drive.IsConnected.Should().BeFalse();
        using PcDebugTarget without = LaunchXt([]);
        without.Machine.Bus.FixedDisks.Should().BeNull("there is an adapter only for hard disks or when it is asked for");
        using PcDebugTarget empty = LaunchXt(new() { ["hardDiskCard"] = true });
        empty.Machine.Bus.FixedDisks.Should().NotBeNull();
    }

    /// <summary>
    ///  With <c>biosYear</c> 1986 a PC XT has the 101-key keyboard, and a 720K drive for a disk of 80 tracks.
    /// </summary>
    [TestMethod]
    public void ThePcXtOf1986HasTheNewKeyboardAndDrives()
    {
        string path = Path.Join(_folder, "disk.img");
        File.WriteAllBytes(path, new byte[80 * 2 * 9 * 512]);
        using PcDebugTarget target = LaunchXt(new() { ["biosYear"] = 1986, ["disks"] = new JsonArray(path) });
        target.Hardware().Single(static row => row.Id == "rom").Value.Should().StartWith("BIOS 05/09/86");
        target.Machine.Bus.Diskettes.Slots.Select(static drive => drive.Info.Tracks).Should().Equal(80, 40);
        PcKeyboard keyboard = target.Machine.Bus.Keyboard;
        target.Devices.Requests["ibmpc/key"](new() { ["code"] = (int)PcKey.Up, ["pressed"] = true });
        keyboard.IsDown(PcKey.Up).Should().BeTrue();
        keyboard.IsDown(PcKey.Keypad8).Should().BeFalse();

        // The keyboard of 83 keys has the older key in its place, and its XT the drives that are asked for.
        using PcDebugTarget older = LaunchXt(new() { ["floppyDrives"] = "360,720" });
        older.Machine.Bus.Diskettes.Slots.Select(static drive => drive.Info.Tracks).Should().Equal(40, 80);
        older.Devices.Requests["ibmpc/key"](new() { ["code"] = (int)PcKey.Up, ["pressed"] = true });
        older.Devices.Requests["ibmpc/key"](new() { ["code"] = (int)PcKey.Pause, ["pressed"] = true });
        older.Machine.Bus.Keyboard.IsDown(PcKey.Keypad8).Should().BeTrue();
        older.Machine.Bus.Keyboard.IsDown(PcKey.ScrollLock).Should().BeTrue();
    }

    /// <summary>
    ///  What the other model has isn't taken, with a message that says so.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="option">The option.</param>
    /// <param name="value">Its value, as JSON.</param>
    /// <param name="message">What the message says.</param>
    [TestMethod]
    [DataRow("5160", "cassette", "\"tape.wav\"", "*no cassette port*")]
    [DataRow("5160", "floppyDrives", "\"none\"", "*1 to 4 floppy drives*")]
    [DataRow("5160", "ramKilobytes", "64", "*128, 192, or 256 to 640*")]
    [DataRow("5160", "hardDisks", "[\"a.img\", \"b.img\", \"c.img\"]", "*takes 2 hard disks, not 3*")]
    [DataRow("5160", "biosYear", "1985", "*1982 or 1986, not 1985*")]
    [DataRow("5150", "biosYear", "1986", "*needs model 5160*")]
    [DataRow("5160", "floppyDrives", "\"1200\"", "*360 or 720, not \"1200\"*")]
    [DataRow("5150", "hardDisks", "[\"a.img\"]", "*need model 5160*")]
    [DataRow("5150", "hardDiskCard", "true", "*need model 5160*")]
    public void EachModelTakesItsOwnOptions(string model, string option, string value, string message)
    {
        Action launch = () => PcDebugTarget.Launch(new()
        {
            ["model"] = model,
            ["roms"] = "sdk",
            ["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs", "Pc"),
            [option] = JsonNode.Parse(value)
        });

        launch.Should().Throw<ArgumentException>().WithMessage(message);
    }

    private static PcDebugTarget LaunchXt(JsonObject args)
    {
        args["model"] = PcDebugTarget.ModelXt;
        args["roms"] = "sdk";
        args["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs", "Pc");
        args["controllers"] = false;
        args["sound"] = "off";
        return PcDebugTarget.Launch(args);
    }

    /// <summary>
    ///  Launches the machine on ROMs that only loop.
    /// </summary>
    /// <param name="args">The launch's other arguments.</param>
    /// <returns>The target.</returns>
    internal static PcDebugTarget LaunchWith(JsonObject args)
    {
        string folder = RomFolder();
        try
        {
            args["romDirectory"] = folder;
            return PcDebugTarget.Launch(args);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Before a program loads, IBM's BIOS gets past its tests, but for the memory's, to a screen and interrupts that work.
    /// </summary>
    /// <param name="adapter">The display adapter.</param>
    /// <param name="monitor">The EGA's monitor.</param>
    /// <param name="mode">The BIOS's video mode.</param>
    [TestMethod]
    [DataRow("cga", null, 3)]
    [DataRow("mda", null, 7)]
    [DataRow("ega", "enhanced", 3)]
    [DataRow("ega", "monochrome", 7)]
    [DataRow("vga", null, 3)]
    public void TheBiosIsReadyForAProgram(string adapter, string? monitor, int mode)
    {
        using PcDebugTarget target = PcDebugTarget.Launch(
            new()
            {
                ["romDirectory"] = Environment.GetEnvironmentVariable("RETROCORE_IBMPC_ROMS"),
                ["displayAdapter"] = adapter,
                ["monitor"] = monitor
            });

        target.Boot(target.ReadySeconds);
        target.Peek(0x449).Should().Be((byte)mode);
        (target.Peek(0x413) | (target.Peek(0x414) << 8)).Should().Be(640);

        // IN AL,21h, and a wait for the timer's interrupt to count.
        target.Load(0x1_0000, [0xE4, 0x21, 0xFB, 0xEB, 0xFE]);
        target.ProgramCounter = 0x1_0000;
        byte count = target.Peek(0x46C);
        target.RunCycles(target.ClockHertz / 5);
        target.Peek(0x46C).Should().NotBe(count);
        (target.Frame[target.Registers.IndexOf("AX")] & 0x43).Should().Be(0, "the timer, the keyboard and the diskettes interrupt");
    }

    /// <summary>
    ///  A VGA is a row of the hardware, names the machine, and has its monitor's screens and its own memory.
    /// </summary>
    [TestMethod]
    public void TheVgaIsAnAdapter()
    {
        using PcDebugTarget color = Launch(new() { ["displayAdapter"] = "vga" });
        color.ContractModel.Should().Be("IBM PC with VGA");
        color.Hardware().Single(row => row.Id == "video").Value
            .Should().Be("Video Graphics Array, 256 KB, color display");

        color.Regions.Should().Contain(new DebugRegion("VGA memory", 0xA_0000, 0x2_0000, "ram"));
        color.Regions.Should().Contain(new DebugRegion("VGA BIOS", 0xC_0000, 0x6000, "rom"));
        color.Peek(0xC_0001).Should().Be(0xAA);
        color.Screens.Should().Equal("color", "white", "green", "amber");
        using PcDebugTarget gray = Launch(new() { ["displayAdapter"] = "vga", ["vgaMonitor"] = "monochrome" });
        gray.Machine.Vga?.Monitor.Should().Be(VgaMonitor.Monochrome);
        gray.Screens.Should().Equal("white", "green", "amber");
        gray.Screen.Should().Be("white");
        gray.Hardware().Single(row => row.Id == "video").Value.Should().EndWith("monochrome display");
    }

    /// <summary>
    ///  The text on the screen is read in each of the VGA's sizes, from where its CRT controller starts.
    /// </summary>
    /// <param name="lines">The lines of the picture, 257 to 512.</param>
    /// <param name="scan">
    ///  The maximum scan line register: the last line of a character's cell, bit 7 to show each twice, and bit 6 for the
    ///  line compare, as the mode has it.
    /// </param>
    /// <param name="rows">The rows of text.</param>
    [TestMethod]
    [DataRow(400, 0x4F, 25)]
    [DataRow(400, 0xC7, 25)]
    [DataRow(400, 0x4D, 28)]
    [DataRow(350, 0x47, 43)]
    [DataRow(400, 0x47, 50)]
    public void TheVgasTextIsTheShownPage(int lines, int scan, int rows)
    {
        using PcDebugTarget target = Launch(new() { ["displayAdapter"] = "vga" });
        Vga vga = SetVgaMode(target, "03+");
        vga.WritePort(0x3D4, 0x09);
        vga.WritePort(0x3D5, (byte)scan);
        vga.WritePort(0x3D4, 0x12);
        vga.WritePort(0x3D5, (byte)(lines - 1));
        vga.WritePort(0x3D4, 0x0D);
        vga.WritePort(0x3D5, 80);
        target.RunCycles(vga.CyclesPerFrame * 2);
        target.Poke(0xB_80A0, (byte)'O');
        target.Poke(0xB_80A2, (byte)'k');
        DebugTextSurface? text = target.ReadTextSurface("visibleText");
        (text?.Rows).Should().HaveCount(rows).And.HaveElementAt(0, "Ok".PadRight(80));
        vga.WritePort(0x3C4, 0x01);
        vga.WritePort(0x3C5, 0x20);
        (target.ReadTextSurface("visibleText")?.Rows).Should().BeEmpty("the screen is off");
        SetVgaMode(target, "12");
        (target.ReadTextSurface("visibleText")?.Rows).Should().BeNullOrEmpty("the mode is a graphics one");
    }

    /// <summary>
    ///  The picture has the size of the mode, and changes with it while the machine runs.
    /// </summary>
    [TestMethod]
    public void TheVgasPictureHasItsModesSize()
    {
        using PcDebugTarget target = Launch(new() { ["displayAdapter"] = "vga" });
        List<(int Width, int Height)> sizes = [];
        foreach (string mode in (string[])["03+", "12", "13", "10"])
        {
            Vga vga = SetVgaMode(target, mode);
            target.VideoSize.Should().Be((vga.Width, vga.Height));
            target.RenderVideo().Length.Should().Be(vga.Width * vga.Height * 4);
            target.ScanLines.Should().Be(vga.Height, "each of the frame's lines is a row");
            sizes.Add((vga.Width, vga.Height));
        }

        sizes.Should().OnlyHaveUniqueItems(string.Join(" ", sizes));
    }

    private static Vga SetVgaMode(PcDebugTarget target, string mode)
    {
        Vga vga = target.Machine.Vga ?? throw new AssertFailedException("There is no VGA.");
        vga.WritePort(0x46E8, 0x0E);
        VgaTests.SetMode(vga, mode);

        // The frame changes size once two in a row have the new one.
        for (int frame = 0; frame < 5; frame++) { target.RunCycles(vga.CyclesPerFrame); }
        return vga;
    }

    private PcDebugTarget Launch(JsonObject options)
    {
        options["romDirectory"] = _folder;
        return PcDebugTarget.Launch(options);
    }
}
