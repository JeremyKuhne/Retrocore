// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Desktop;
using Retrocore.Hosting;
using Retrocore.Isa;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Pc;
using Retrocore.Machines.Tandy1000;
using System.Reflection;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The Tandy 1000 under the debugger: its launch from a folder holding its ROMs, its disks, joysticks and screen, and
///  a program stepped through calls. ROMs made here stand in for Tandy's, which CI does not have.
/// </summary>
[TestClass]
public sealed class Tandy1000DebugTargetTests
{
    private readonly string _folder = RomFolder();

    /// <summary>
    ///  Makes a folder with both sets of ROMs, each in its own: a BIOS that jumps to its start and stays there, and blank
    ///  characters. The VGA's BIOS there has nothing but its marks.
    /// </summary>
    /// <returns>The folder.</returns>
    internal static string RomFolder()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-tandy1000-").FullName;
        byte[] bios = new byte[Tandy1000Roms.BiosSpace / 2];
        bios[0] = 0xEB;
        bios[1] = 0xFE;
        ReadOnlySpan<byte> jump = [0xEA, 0x00, 0x00, 0x00, 0xF8];
        jump.CopyTo(bios.AsSpan(0x7FF0));
        Make("t1000", "v010100.f0", "video-array.chr");
        Make("t1000sx", "8040328.u41", "bigblue.chr");
        byte[] vga = new byte[0x8000];
        vga[0] = 0x55;
        vga[1] = 0xAA;
        Directory.CreateDirectory(Path.Join(folder, "ibm_vga"));
        File.WriteAllBytes(Path.Join(folder, "ibm_vga", "ibm-vga.bin"), vga);
        return folder;

        void Make(string set, string name, string characters)
        {
            string path = Path.Join(folder, set);
            Directory.CreateDirectory(path);
            File.WriteAllBytes(Path.Join(path, name), bios);
            File.WriteAllBytes(Path.Join(path, characters), new byte[Tandy1000Video.CharacterSize]);
        }
    }

    // Adds the hard disk card's BIOS, one that only returns, in the folder that the plans repository has it in.
    private string AddCard(string name = "hard.img")
    {
        string card = Path.Join(_folder, "wd1002s-wx2");
        Directory.CreateDirectory(card);
        File.WriteAllBytes(Path.Join(card, "wdbios.rom"), XtFixedDiskTests.Rom());
        string disk = Path.Join(_folder, name);
        File.WriteAllBytes(disk, new byte[615 * 4 * 17 * 512]);
        return disk;
    }

    /// <summary>
    ///  Deletes the folder.
    /// </summary>
    [TestCleanup]
    public void DeleteRoms() => Directory.Delete(_folder, recursive: true);

    /// <summary>
    ///  The launch loads each model's ROMs from the folder or their set's, puts the disks in the drives asked for and
    ///  lists its hardware.
    /// </summary>
    [TestMethod]
    public void LaunchBuildsTheMachineAsked()
    {
        string disk = Path.Join(_folder, "dos.img");
        File.WriteAllBytes(disk, new byte[360 * 1024]);
        using (Tandy1000DebugTarget target = Launch(new() { ["disks"] = new JsonArray(null, disk) }))
        {
            target.Machine.Model.Should().Be(Tandy1000Model.Tandy1000);
            target.ProgramCounter.Should().Be(0xF_FFF0);
            target.Screens.Should().Equal(DebugScreens.WithComposite);
            target.Machine.Bus.Video.Monitor.Should().Be(CgaMonitor.Rgb);
            target.Screen = "tv";
            target.Machine.Bus.Video.Monitor.Should().Be(CgaMonitor.Television);
            target.Screen = "composite";
            target.Machine.Bus.Video.Monitor.Should().Be(CgaMonitor.Composite);
            target.Screen = "amber";
            target.Machine.Bus.Video.Monitor.Should().Be(CgaMonitor.Rgb);
            target.Machine.Drives.Should().HaveCount(2).And.OnlyContain(drive => drive.Info.Tracks == 40);
            IReadOnlyList<HardwareRow> hardware = target.Hardware();
            hardware.Select(row => row.Id).Should().Equal(
                "model", "rom", "memory", "drive0", "drive1", "printer", "serial", "video", "sound", "joysticks");

            hardware[0].Name.Should().Be("Tandy 1000");
            hardware[2].Value.Should().Be("640 KB of RAM");
            hardware[3].Value.Should().Be("empty");
            hardware[4].Value.Should().Be("dos.img");
            hardware[6].Value.Should().Be("COM1, to a ready device");
            target.InstalledDevices.Should().Contain(device => device.Id == "serial");
            target.Requests.Should().NotContainKey("tandy1000/mouse");
            ((bool?)target.MachineState()["mouse"]).Should().BeFalse();
            target.Accelerated.Should().BeFalse("no disk turns");
            JsonObject state = target.DisplayState(running: false);
            ((string?)state["machine"]).Should().Be("tandy1000");
            ((string?)state["sound"]).Should().Be("speaker");
        }

        using Tandy1000DebugTarget sx = Launch(
            new()
            {
                ["model"] = "1000sx",
                ["ramKilobytes"] = 384,
                ["floppyDrives"] = "720",
                ["sound"] = "off"
            });

        sx.Machine.Model.Should().Be(Tandy1000Model.Tandy1000Sx);
        sx.Hardware()[0].Name.Should().Be("Tandy 1000 SX");
        sx.Hardware()[2].Value.Should().Be("384 KB of RAM");
        sx.Machine.Drives.Should().ContainSingle().Which.Info.Tracks.Should().Be(80);
    }

    /// <summary>
    ///  A mouse takes the serial port's place, and the Desktop moves it: a step for a dot or a line of the picture's
    ///  graphics, and 16 down for a row of text, of whatever height.
    /// </summary>
    [TestMethod]
    public void TheMouseMoves()
    {
        using MachineHost host = new(new()
        {
            ["machine"] = "tandy1000",
            ["romDirectory"] = _folder,
            ["serialPort"] = "mouse"
        });

        host.SteppingMouseButtons.Should().Be(2);
        Tandy1000DebugTarget target = (typeof(MachineHost)
            .GetField("_target", BindingFlags.Instance | BindingFlags.NonPublic)
            ?.GetValue(host) as Tandy1000DebugTarget) ?? throw new AssertFailedException("No Tandy 1000 target.");

        ((bool?)target.MachineState()["mouse"]).Should().BeTrue();
        target.InstalledDevices.Should().NotContain(device => device.Id == "serial");
        target.Hardware().Single(row => row.Id == "serial").Value.Should().Be("COM1, a mouse");

        PcSerialAdapter board = target.Machine.Bus.Serial ?? throw new AssertFailedException("There is no board.");
        target.Machine.Bus.Out(0x3D8, 0x0A);
        board.WritePort(0x3FB, 0x82);
        board.WritePort(0x3F8, PcSerialMouse.BaudDivisor);
        board.WritePort(0x3FB, 0x02);
        board.WritePort(0x3FC, 0x03);
        Characters().Should().Equal((byte)'M');
        host.StepMouse(5, -3, pressed: true, button: 2);
        Characters().Should().Equal(0x5C, 0x05, 0x3D);
        target.Requests["tandy1000/mouse"](new() { ["dx"] = 1, ["pressed"] = false, ["button"] = 2 });
        Characters().Should().Equal(0x40, 0x01, 0x00);

        // The BIOS's text on a monitor has rows of 9 lines, 18 of the picture's.
        target.Machine.Bus.Out(0x3D8, 0x09);
        target.Machine.Bus.Out(0x3D4, 0x09);
        target.Machine.Bus.Out(0x3D5, 0x08);
        target.Requests["tandy1000/mouse"](new() { ["dy"] = 9 });
        Characters().Should().Equal(0x40, 0x00, 0x08);
        target.Requests["tandy1000/mouse"](new() { ["dy"] = 18 });
        Characters().Should().Equal(0x40, 0x00, 0x10);

        byte[] Characters()
        {
            List<byte> characters = [];
            for (int clock = 0; clock < 200_000; clock++)
            {
                board.Advance(3);
                if (board.Uart.HasData) { characters.Add(board.ReadPort(0x3F8)); }
            }

            return [.. characters];
        }
    }

    /// <summary>
    ///  A VGA in the SX names the machine, and is a row of its hardware with its own memory, its monitor's screens, its
    ///  modes' sizes and its text. The first 1000 can't have one.
    /// </summary>
    [TestMethod]
    public void TheSxTakesAVga()
    {
        using (Tandy1000DebugTarget own = Launch(new() { ["model"] = "1000sx", ["displayAdapter"] = "tandy" }))
        {
            own.Machine.Vga.Should().BeNull();
            own.Regions.Should().NotContain(region => region.Start == 0xC_0000);
        }

        using Tandy1000DebugTarget target = Launch(new() { ["model"] = "1000sx", ["displayAdapter"] = "vga" });
        target.ContractModel.Should().Be("Tandy 1000 SX with VGA");
        target.Hardware().Single(row => row.Id == "video").Value.Should().Be("Video Graphics Array, 256 KB, color display");
        target.Regions.Should().Contain(new DebugRegion("VGA memory", 0xA_0000, 0x2_0000, "ram"));
        target.Regions.Should().Contain(new DebugRegion("VGA BIOS", 0xC_0000, 0x6000, "rom"));
        target.Peek(0xC_0001).Should().Be(0xAA);
        target.Screens.Should().Equal("color", "white", "green", "amber");
        target.ReadySeconds.Should().Be(10.6);

        Vga vga = target.Machine.Vga ?? throw new AssertFailedException("There is no VGA.");
        target.Machine.Bus.Out(0xA0, 0x01);
        target.Machine.Bus.Out(0x46E8, 0x0E);
        SetMode("03+");
        target.Poke(0xB_8000, (byte)'O');
        target.Poke(0xB_8002, (byte)'k');
        (target.ReadTextSurface("visibleText")?.Rows).Should().HaveCount(25).And.HaveElementAt(0, "Ok".PadRight(80));
        target.VideoSize.Should().Be((738, 414));
        SetMode("13");
        target.VideoSize.Should().Be((vga.Width, vga.Height));
        target.RenderVideo().Length.Should().Be(vga.Width * vga.Height * 4);
        (target.ReadTextSurface("visibleText")?.Rows).Should().BeNullOrEmpty("the mode is a graphics one");

        using Tandy1000DebugTarget gray = Launch(new()
        {
            ["model"] = "1000sx",
            ["displayAdapter"] = "vga",
            ["vgaMonitor"] = "monochrome"
        });

        gray.Screens.Should().Equal("white", "green", "amber");
        gray.Screen.Should().Be("white");

        Refused(new() { ["displayAdapter"] = "vga" }, "*displayAdapter vga needs model 1000sx.");
        JsonObject adapter = new() { ["model"] = "1000sx", ["displayAdapter"] = "ega" };
        Refused(adapter, "displayAdapter must be tandy or vga, not ega.");
        JsonObject monitor = new() { ["model"] = "1000sx", ["displayAdapter"] = "vga", ["vgaMonitor"] = "8514" };
        Refused(monitor, "vgaMonitor must be color or monochrome, not 8514.");

        void SetMode(string mode)
        {
            VgaTests.SetMode(vga, mode);
            for (int frame = 0; frame < 5; frame++) { target.RunCycles(vga.CyclesPerFrame); }
        }

        void Refused(JsonObject options, string message)
        {
            Action launch = () => Launch(options).Dispose();
            launch.Should().Throw<Exception>().WithMessage(message);
        }
    }

    /// <summary>
    ///  The launch's hard disks bring their card, which the hardware list, the memory areas and the time to start show.
    ///  Without them the card is there only when asked for.
    /// </summary>
    [TestMethod]
    public void HardDisksBringTheirCard()
    {
        string disk = AddCard();
        using (Tandy1000DebugTarget without = Launch([]))
        {
            without.Machine.Bus.FixedDisks.Should().BeNull();
            without.ReadySeconds.Should().Be(9);
            without.Regions.Should().NotContain(region => region.Start == 0xC_8000);
        }

        using (Tandy1000DebugTarget empty = Launch(new() { ["hardDiskCard"] = true, ["model"] = "1000sx" }))
        {
            empty.ReadySeconds.Should().Be(38);
            HardwareRow row = empty.Hardware().Single(row => row.Id == "hardDisk0");
            row.Value.Should().Be("none");
            row.Description.Should().StartWith("No drive is there without an image.");
        }

        using Tandy1000DebugTarget target = Launch(new() { ["hardDisks"] = new JsonArray(disk) });
        target.ReadySeconds.Should().Be(16);
        target.Regions.Should().ContainSingle(region => region.Start == 0xC_8000).Which.Length.Should().Be(0x2000);
        IReadOnlyList<HardwareRow> hardware = target.Hardware();
        hardware.Select(row => row.Id).Should().ContainInConsecutiveOrder("drive1", "hardDisk0", "hardDisk1");
        hardware.Single(row => row.Id == "hardDisk0").Value.Should().Be("hard.img");
        hardware.Single(row => row.Id == "hardDisk0").Description.Should().StartWith("615 cylinders, 4 heads, 17 sectors a track");
        target.InstalledDevices.Select(device => device.Id).Should().Contain(["hd0", "hd1"]);

        // The machine hurries while the card works too.
        target.Accelerated.Should().BeTrue("the self-test runs");
        target.Boot(0.1);
        target.Accelerated.Should().BeFalse();
    }

    /// <summary>
    ///  A hard disk goes in and comes out through <c>retro/media</c> and its device, while the machine runs.
    /// </summary>
    [TestMethod]
    public void HardDisksChange()
    {
        string disk = AddCard();
        using Tandy1000DebugTarget target = Launch(new() { ["hardDiskCard"] = true });
        XtFixedDisk place = target.Machine.Bus.FixedDisks?.Drives[1]
            ?? throw new AssertFailedException("There is no card.");

        Func<JsonObject, JsonObject> media = target.Requests["retro/media"];
        JsonObject insert = new() { ["action"] = "insert", ["device"] = "hardDisk", ["drive"] = 1, ["path"] = disk };
        JsonObject state = media(insert);
        ((bool?)state["hardDisks"]?[0]?["mounted"]).Should().BeFalse();
        ((string?)state["hardDisks"]?[1]?["path"]).Should().Be(disk);
        place.IsConnected.Should().BeTrue();
        target.Hardware().Single(row => row.Id == "hardDisk1").Value.Should().Be("hard.img");
        target.DeviceAction(place, "eject", []);
        place.IsConnected.Should().BeFalse();

        using Tandy1000DebugTarget without = Launch([]);
        Action none = () => without.Requests["retro/media"](
            new() { ["action"] = "eject", ["device"] = "hardDisk", ["drive"] = 0 });

        none.Should().Throw<ArgumentException>().WithMessage("device must be disk;*");
        JsonObject floppy = new() { ["action"] = "eject", ["device"] = "disk", ["drive"] = 0 };
        without.Requests["retro/media"](floppy).Should().NotContainKey("hardDisks");
    }

    /// <summary>
    ///  Wrong options are refused, and a folder without the ROMs says which it lacks.
    /// </summary>
    [TestMethod]
    public void LaunchRefusesWhatThereIsNot()
    {
        Refused(new() { ["model"] = "1000hx" }, "model must be 1000 or 1000sx, not 1000hx.");
        Refused(new() { ["ramKilobytes"] = 200 }, "ramKilobytes is 128, 256, 384, 512 or 640, not 200.");
        Refused(new() { ["floppyDrives"] = "1200" }, "A floppy drive is 360 or 720, not \"1200\".");
        Refused(new() { ["floppyDrives"] = "360,360,360" }, "floppyDrives is one or two drives, not 3.");
        Refused(
            new() { ["floppyDrives"] = "360", ["disks"] = new JsonArray(null, "b.img") },
            "There are 2 disks for 1 floppy drives.");

        Refused(new() { ["serialPort"] = "modem" }, "serialPort must be file or mouse, not modem.");
        Refused(new() { ["soundCard"] = "sb" }, "soundCard must be none or adlib, not sb.");
        Refused(new() { ["midiCard"] = "mt32" }, "midiCard must be none, mpu401 or lapci, not mt32.");
        Refused(
            new() { ["hardDiskCard"] = true },
            "*wdbios.rom, the hard disk card's BIOS*");

        string hard = AddCard();
        Refused(
            new() { ["hardDiskCard"] = false, ["hardDisks"] = new JsonArray(hard) },
            "hardDisks needs the hard disk card, which hardDiskCard false leaves out.");

        Refused(
            new() { ["ramKilobytes"] = 128, ["hardDisks"] = new JsonArray(hard) },
            "The hard disk card needs DMA, which a Tandy 1000 has with more than 128 KB: set ramKilobytes to 256 or more.");

        Refused(
            new() { ["hardDisks"] = new JsonArray(hard, null, null) },
            "The Tandy 1000's hard disk card takes 2 hard disks, not 3.");

        Directory.Delete(Path.Join(_folder, "t1000"), recursive: true);
        JsonObject args = new() { ["romDirectory"] = _folder, ["roms"] = "dumps" };
        Tandy1000DebugTarget.MissingRoms(args).Should().Contain("v010100.f0");
        args["model"] = "1000sx";
        Tandy1000DebugTarget.MissingRoms(args).Should().BeNull();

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
        using Tandy1000DebugTarget target = Launch([]);
        target.Boot(0.01);

        // MOV AX,0; MOV SS,AX; MOV SP,1000; CALL +9 (0015); INT 60; CALL 1000:0015; NOP; NOP; NOP; RET; RETF.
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
        using Tandy1000DebugTarget target = Launch([]);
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
        using Tandy1000DebugTarget target = Launch(new() { ["ramKilobytes"] = 256 });
        Action past = () => target.Load(0x3_FFFF, [1, 2]);
        past.Should().Throw<ArgumentException>()
            .WithMessage("A program must fit in the 256 KB of RAM; it is at $3FFFF-$40000.");
    }

    /// <summary>
    ///  The SX's screen has as many frames a second at either of its speeds.
    /// </summary>
    [TestMethod]
    public void TheFrameRateIsTheVideosOwn()
    {
        using Tandy1000DebugTarget target = Launch(new() { ["model"] = "1000sx" });
        target.FramesPerSecond.Should().BeApproximately(59.92, 0.01);
        target.Machine.Bus.Out(0x62, 0x08);
        target.Machine.Bus.DotsPerClock.Should().Be(2);
        target.FramesPerSecond.Should().BeApproximately(59.92, 0.01);
    }

    /// <summary>
    ///  A program belongs to the RAM it loads in, also when that is what the video shares.
    /// </summary>
    [TestMethod]
    public void AProgramIsInTheRamThereIs()
    {
        using Tandy1000DebugTarget target = Launch(new() { ["ramKilobytes"] = 256 });
        target.Machine.Bus.Out(0xA0, 0x02);
        target.Load(0x1_0000, [0x90]);
        target.ProgramArea.Should().Be(Tandy1000MemoryArea.Ram).And.Be(target.ReadArea(0x1_0000));
        target.Load(0x2_0000, [0x90]);
        target.ProgramArea.Should().Be(Tandy1000MemoryArea.SharedRam).And.Be(target.ReadArea(0x2_0000));
    }

    /// <summary>
    ///  Disks go in, are write-protected and come out while the machine runs, and the hardware list and
    ///  <c>retro/media</c> follow.
    /// </summary>
    [TestMethod]
    public void DisksChange()
    {
        using Tandy1000DebugTarget target = Launch([]);
        string disk = Path.Join(_folder, "dos.img");
        File.WriteAllBytes(disk, new byte[360 * 1024]);
        FloppyDrive drive = target.Machine.Drives[0];
        target.DeviceAction(drive, "insert", new() { ["path"] = disk });
        drive.Media?.Label.Should().Be(disk);
        target.DeviceAction(drive, "writeProtect", new() { ["writeProtected"] = true });
        drive.Disk?.IsWriteProtected.Should().BeTrue();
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
    ///  <c>retro/joystick</c> plugs in and moves a joystick, port 1 the right one.
    /// </summary>
    [TestMethod]
    public void JoysticksMove()
    {
        using Tandy1000DebugTarget target = Launch([]);
        Func<JsonObject, JsonObject> joystick = target.Requests["retro/joystick"];
        joystick(new() { ["port"] = 1, ["up"] = true, ["fire"] = true });
        target.Hardware().Single(row => row.Id == "joysticks").Value
            .Should().EndWith("right at 128,0, button 1, left centered");
    }

    /// <summary>
    ///  The text surface is the page the 6845 shows, in 80 columns, and a graphics mode has none.
    /// </summary>
    [TestMethod]
    public void TheTextIsTheShownPage()
    {
        using Tandy1000DebugTarget target = Launch([]);
        target.Boot(0.01);

        // MOV DX,3D8; MOV AL,the mode; OUT DX,AL; JMP $.
        target.Load(0x1_0000, [0xBA, 0xD8, 0x03, 0xB0, 0x29, 0xEE, 0xB0, 0x0A, 0xEE, 0xEB, 0xFE]);
        target.ProgramCounter = 0x1_0000;
        target.Poke(0xB_8000, (byte)'O');
        target.Poke(0xB_8002, (byte)'k');
        RunTo(0x1_0006);
        DebugTextSurface? text = target.ReadTextSurface("visibleText");
        (text?.Columns).Should().Be(80);
        (text?.Rows).Should().HaveCount(25).And.HaveElementAt(0, "Ok".PadRight(80));
        RunTo(0x1_0009);
        target.ReadTextSurface("visibleText").Should().BeNull();

        void RunTo(uint address)
        {
            while (target.ProgramCounter != address || !target.IsInstructionBoundary) { target.StepCycle(); }
        }
    }

    /// <summary>
    ///  Without a choice of drives, a disk of 80 tracks gets a 720K one and the other drive stays 360K.
    /// </summary>
    [TestMethod]
    public void TheDrivesFitTheDisks()
    {
        string disk = Path.Join(_folder, "dos.img");
        File.WriteAllBytes(disk, new byte[720 * 1024]);
        using Tandy1000DebugTarget target = Launch(new() { ["disks"] = new JsonArray(disk) });
        target.Machine.Drives.Select(drive => drive.Info.Tracks).Should().Equal(80, 40);
    }

    /// <summary>
    ///  The screen's keys are held by their scan codes until they are let go, one or all, and a code that no key has
    ///  does nothing.
    /// </summary>
    [TestMethod]
    public void KeysAreHeld()
    {
        using Tandy1000DebugTarget target = Launch([]);
        Tandy1000Keyboard keyboard = target.Machine.Bus.Keyboard;
        Request(new() { ["code"] = (int)Tandy1000Key.F1, ["pressed"] = true });
        Request(new() { ["code"] = (int)Tandy1000Key.Alt, ["pressed"] = true });
        Request(new() { ["code"] = 0x7F, ["pressed"] = true });
        keyboard.IsDown(Tandy1000Key.F1).Should().BeTrue();
        Request(new() { ["code"] = (int)Tandy1000Key.F1, ["pressed"] = false });
        keyboard.IsDown(Tandy1000Key.F1).Should().BeFalse();
        keyboard.IsDown(Tandy1000Key.Alt).Should().BeTrue();
        Request(new() { ["releaseAll"] = true });
        keyboard.IsDown(Tandy1000Key.Alt).Should().BeFalse();

        void Request(JsonObject args) => target.Devices.Requests["tandy1000/key"](args);
    }

    /// <summary>
    ///  Launches the machine on ROMs that only loop.
    /// </summary>
    /// <param name="args">The launch's other arguments.</param>
    /// <returns>The target.</returns>
    internal static Tandy1000DebugTarget LaunchWith(JsonObject args)
    {
        string folder = RomFolder();
        try
        {
            args["romDirectory"] = folder;
            return Tandy1000DebugTarget.Launch(args);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    private Tandy1000DebugTarget Launch(JsonObject options)
    {
        options["romDirectory"] = _folder;
        options["controllers"] = false;
        return Tandy1000DebugTarget.Launch(options);
    }
}
