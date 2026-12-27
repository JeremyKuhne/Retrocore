// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Pc;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The PCjr under the debugger: its launch from a folder holding its ROMs, its cartridges, diskette, joysticks and
///  screen, and a program stepped through calls. ROMs made here stand in for IBM's, which CI does not have.
/// </summary>
[TestClass]
public sealed class PcjrDebugTargetTests
{
    private readonly string _folder = RomFolder();

    /// <summary>
    ///  Makes a folder with a set of ROMs in its own folder: a BIOS that jumps to its start and stays there, and blank
    ///  characters.
    /// </summary>
    /// <returns>The folder.</returns>
    internal static string RomFolder()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-pcjr-").FullName;
        byte[] bios = new byte[PcjrRoms.BiosSize];
        bios[0] = 0xEB;
        bios[1] = 0xFE;
        ReadOnlySpan<byte> jump = [0xEA, 0x00, 0x00, 0x00, 0xF0];
        jump.CopyTo(bios.AsSpan(0xFFF0));
        string set = Path.Join(folder, "ibmpcjr");
        Directory.CreateDirectory(set);
        File.WriteAllBytes(Path.Join(set, "bios.rom"), bios);
        File.WriteAllBytes(Path.Join(set, "cga.chr"), new byte[PcjrRoms.CharacterSize]);
        return folder;
    }

    /// <summary>
    ///  Deletes the folder.
    /// </summary>
    [TestCleanup]
    public void DeleteRoms() => Directory.Delete(_folder, recursive: true);

    /// <summary>
    ///  The launch loads the ROMs from their set's folder, fits what is asked for and lists its hardware.
    /// </summary>
    [TestMethod]
    public void LaunchBuildsTheMachineAsked()
    {
        string disk = Path.Join(_folder, "dos.img");
        File.WriteAllBytes(disk, new byte[360 * 1024]);
        using (PcjrDebugTarget target = Launch(new() { ["disks"] = new JsonArray(disk) }))
        {
            target.ProgramCounter.Should().Be(0xF_FFF0);
            (target.BootDrive?.Media?.Label).Should().Be(disk);
            IReadOnlyList<HardwareRow> hardware = target.Hardware();
            hardware.Select(row => row.Id).Should().Equal(
                "model", "rom", "memory", "drive0", "cartridge", "cartridge2", "cassette", "printer", "serial", "video",
                "sound", "joysticks");

            hardware[2].Value.Should().Be("128 KB of RAM");
            hardware[3].Value.Should().Be("dos.img");
            hardware[4].Value.Should().Be("none");
            target.Screens.Should().Equal(DebugScreens.WithComposite);
            target.Screen = "tv";
            target.Machine.Bus.Video.Monitor.Should().Be(CgaMonitor.Television);
            target.Screen = "composite";
            target.Machine.Bus.Video.Monitor.Should().Be(CgaMonitor.Composite);
            target.Screen = "color";
            target.Machine.Bus.Video.Monitor.Should().Be(CgaMonitor.Rgb);
            target.Accelerated.Should().BeFalse("no disk turns");
            JsonObject state = target.DisplayState(running: false);
            ((string?)state["machine"]).Should().Be("pcjr");
            ((string?)state["sound"]).Should().Be("speaker");
        }

        using PcjrDebugTarget small = Launch(
            new() { ["ramKilobytes"] = 64, ["floppyDrives"] = "none", ["sound"] = "off" });

        small.BootDrive.Should().BeNull();
        small.DefaultLoadAddress.Should().Be(0x2000);
        small.Hardware().Should().NotContain(row => row.Id == "drive0");
        small.Hardware()[2].Value.Should().Be("64 KB of RAM");
    }

    /// <summary>
    ///  Wrong options are refused, and a folder without the ROMs says which it lacks.
    /// </summary>
    [TestMethod]
    public void LaunchRefusesWhatThereIsNot()
    {
        Refused(new() { ["model"] = "jx" }, "There is one model of the PCjr: leave out model, which is jx.");
        Refused(new() { ["ramKilobytes"] = 256 }, "ramKilobytes is 64 or 128, not 256.");
        Refused(
            new() { ["floppyDrives"] = "360,360" },
            "floppyDrives is none or 360, the PCjr's one drive, not 360,360.");

        Refused(new() { ["disks"] = new JsonArray(null, "b.img") }, "There are 2 disks for one floppy drive.");

        Refused(
            new() { ["floppyDrives"] = "none", ["disks"] = new JsonArray("a.img") },
            "There are 1 disks for no drives.");

        string wrong = Path.Join(_folder, "wrong.rom");
        File.WriteAllBytes(wrong, new byte[100]);
        Refused(new() { ["cartridge"] = wrong }, "A PCjr cartridge is 2K, 4K, 8K, 16K, 32K or 64K, not 100 bytes.*");

        JsonObject args = new() { ["romDirectory"] = _folder, ["roms"] = "dumps" };
        PcjrDebugTarget.MissingRoms(args).Should().BeNull();
        File.Delete(Path.Join(_folder, "ibmpcjr", "cga.chr"));
        PcjrDebugTarget.MissingRoms(args).Should().Contain("cga.chr");

        void Refused(JsonObject options, string message)
        {
            Action launch = () => Launch(options);
            launch.Should().Throw<ArgumentException>().WithMessage(message);
        }
    }

    /// <summary>
    ///  Cartridges start in both slots, and one that goes in or comes out resets the machine; an image that doesn't fit
    ///  leaves the one that is there.
    /// </summary>
    [TestMethod]
    public void CartridgesChange()
    {
        string first = Cartridge("first.rom", 1);
        string second = Cartridge("second.rom", 2);
        using PcjrDebugTarget target = Launch(new() { ["cartridge"] = first, ["cartridge2"] = second });
        target.Peek(0xE_0003).Should().Be(1);
        target.Peek(0xD_0003).Should().Be(2);
        target.Regions.Select(region => region.Name).Should().Contain(["Left cartridge", "Right cartridge"]);
        target.Hardware().Single(row => row.Id == "cartridge2").Value.Should().Be("second.rom ($D0000)");

        target.Boot(0.01);
        target.ProgramCounter.Should().Be(0xF_0000);
        ICartridgeSlot<PcjrCartridge> left = target.Machine.CartridgeSlots[0];
        target.DeviceAction(left, "eject", []);
        target.ProgramCounter.Should().Be(0xF_FFF0);
        target.Peek(0xE_0003).Should().Be(2, "the right slot has the standard place then");
        left.ResetRequired.Should().BeFalse();

        target.DeviceAction(left, "insert", new() { ["path"] = first });
        target.Peek(0xE_0003).Should().Be(1);
        string wrong = Path.Join(_folder, "wrong.rom");
        File.WriteAllBytes(wrong, new byte[100]);
        Action insert = () => target.DeviceAction(left, "insert", new() { ["path"] = wrong });
        insert.Should().Throw<ArgumentException>();
        target.Peek(0xE_0003).Should().Be(1);

        string Cartridge(string name, byte value)
        {
            byte[] image = new byte[0x2000];
            ReadOnlySpan<byte> header = [0x55, 0xAA, 0x10, value];
            header.CopyTo(image);
            string path = Path.Join(_folder, name);
            File.WriteAllBytes(path, image);
            return path;
        }
    }

    /// <summary>
    ///  A saved session puts back the cartridges that were in both slots, or leaves out one that was taken out.
    /// </summary>
    [TestMethod]
    public void ARestoredSessionHasItsCartridges()
    {
        string now = Path.Join(_folder, "now.rom");
        File.WriteAllBytes(now, new byte[0x2000]);
        JsonObject configuration = new() { ["machine"] = "pcjr", ["cartridge"] = "a.rom" };
        JsonObject media = new() { ["cartridge"] = null, ["cartridge2"] = new JsonObject { ["path"] = now } };
        JsonObject moved = LaunchMedia.WithSaved(configuration, new JsonObject { ["media"] = media });
        moved.ContainsKey("cartridge").Should().BeFalse();
        ((string?)moved["cartridge2"]).Should().Be(now);
        moved.Should().HaveCount(2);
    }

    /// <summary>
    ///  A program loads in RAM, the program counter moves to it, and stepping it follows a near call, a far call and a
    ///  software interrupt.
    /// </summary>
    [TestMethod]
    public void AProgramStepsThroughItsCalls()
    {
        using PcjrDebugTarget target = Launch([]);
        target.Boot(0.01);

        // MOV AX,0; MOV SS,AX; MOV SP,1000; CALL 0016; CALL 1000:0017; a RET; a RETF.
        byte[] program =
        [
            0xB8, 0x00, 0x00, 0x8E, 0xD0, 0xBC, 0x00, 0x10, 0xE8, 0x0B, 0x00, 0x9A, 0x17, 0x00, 0x00, 0x10,
            0x90, 0x90, 0x90, 0x90, 0x90, 0x90, 0xC3, 0xCB
        ];

        target.Load(0x1_0000, program);
        target.ProgramArea.Should().Be(PcjrMemoryArea.Ram).And.Be(target.ReadArea(0x1_0000));
        target.ProgramCounter = 0x1_0000;
        for (int count = 0; count < 3; count++) { Step(); }
        target.StackPointer.Should().Be(0x1000);
        target.CallAt(target.ProgramCounter).Should().Be((0x1_0016u, 3));
        Step();
        target.ProgramCounter.Should().Be(0x1_0016);
        Step();
        target.ProgramCounter.Should().Be(0x1_000B);
        target.CallAt(target.ProgramCounter).Should().Be((0x1_0017u, 5));
        Step();
        Step();
        target.ProgramCounter.Should().Be(0x1_0010);

        Action past = () => target.Load(0x1_FFFF, [1, 2]);
        past.Should().Throw<ArgumentException>()
            .WithMessage("A program must fit in the 128 KB of RAM; it is at $1FFFF-$20000.");

        void Step()
        {
            do { target.StepCycle(); }
            while (!target.IsInstructionBoundary);
        }
    }

    /// <summary>
    ///  The text surface is the page the 6845 shows, wherever the processor's window is, and a graphics mode has none.
    /// </summary>
    [TestMethod]
    public void TheTextIsTheShownPage()
    {
        using PcjrDebugTarget target = Launch([]);
        PcjrVideo video = target.Machine.Bus.Video;

        // The gate array's mode control 1: 80 columns with the video on, then 640 by 200 graphics.
        Port(0x3DA, 0x00);
        Port(0x3DA, 0x09);
        Port(0x3DF, 0x3E);
        target.Poke(0x1_8000, (byte)'O');
        target.Poke(0x1_8002, (byte)'k');
        video.FetchAddress(address: 0, line: 0).Should().Be(0x1_8000);
        video.WindowAddress(0).Should().Be(0x1_C000);
        DebugTextSurface? text = target.ReadTextSurface("visibleText");
        (text?.Machine).Should().Be("pcjr");
        (text?.Columns).Should().Be(80);
        (text?.Rows).Should().HaveCount(25).And.HaveElementAt(0, "Ok".PadRight(80));
        Port(0x3DA, 0x00);
        Port(0x3DA, 0x0A);
        target.ReadTextSurface("visibleText").Should().BeNull();

        // MOV DX,port; MOV AL,value; OUT DX,AL; JMP to itself.
        void Port(int port, byte value)
        {
            byte[] program = [0xBA, (byte)port, (byte)(port >> 8), 0xB0, value, 0xEE, 0xEB, 0xFE];
            target.Load(0x1_0000, program);
            target.ProgramCounter = 0x1_0000;
            for (int count = 0; count < 100 || !target.IsInstructionBoundary; count++) { target.StepCycle(); }
        }
    }

    /// <summary>
    ///  Joysticks move, and the keys are held by a PC's scan codes, or the PCjr's own for Fn, until they are let go.
    /// </summary>
    [TestMethod]
    public void JoysticksMoveAndKeysAreHeld()
    {
        using PcjrDebugTarget target = Launch([]);
        target.Requests["retro/joystick"](new() { ["port"] = 1, ["up"] = true, ["fire"] = true });
        target.Hardware().Single(row => row.Id == "joysticks").Value
            .Should().EndWith("first at 128,0, button 1, second centered");

        PcjrKeyboard keyboard = target.Machine.Bus.Keyboard;
        Request(new() { ["code"] = (int)PcjrKeyboard.FunctionKey, ["pressed"] = true });
        Request(new() { ["code"] = (int)PcKey.A, ["pressed"] = true });
        Request(new() { ["code"] = 0x7F, ["pressed"] = true });
        keyboard.IsDown(PcjrKeyboard.FunctionKey).Should().BeTrue();
        Request(new() { ["code"] = (int)PcKey.A, ["pressed"] = false });
        keyboard.IsDown(PcKey.A).Should().BeFalse();
        Request(new() { ["releaseAll"] = true });
        keyboard.IsDown(PcjrKeyboard.FunctionKey).Should().BeFalse();

        void Request(JsonObject args) => target.Requests["ibmpc/key"](args);
    }

    /// <summary>
    ///  On the real BIOS, a boot for a program leaves the memory test out and gets to where the BIOS starts the machine;
    ///  the program's entry then has the interrupts its BIOS serves.
    /// </summary>
    /// <param name="kilobytes">The RAM.</param>
    /// <param name="roms">The launch's <c>roms</c>.</param>
    [TestMethod]
    [DataRow(64, "auto")]
    [DataRow(128, "auto")]
    [DataRow(128, "sdk")]
    public void TheBiosIsReadyForAProgram(int kilobytes, string roms)
    {
        // Without RETROCORE_PCJR_ROMS it is the SDK's build.
        using PcjrDebugTarget target = PcjrDebugTarget.Launch(
            new()
            {
                ["roms"] = roms,
                ["sdkRoms"] = PcSdkModules.RomDirectory,
                ["ramKilobytes"] = kilobytes,
                ["floppyDrives"] = "none"
            });

        target.BootForProgram();

        // With no drive it is at INT 18h's routine, before Cassette BASIC takes the keyboard's interrupt. INT 19h has
        // set mode 0 and its page 0, all spaces, in place of the page 7 of the tests.
        (target.Peek(0x60) | (target.Peek(0x61) << 8)).Should().Be(target.Machine.Processor.Registers.IP);
        (target.Peek(0x62) | (target.Peek(0x63) << 8)).Should().Be(target.CodeSegment);
        target.Peek(0x449).Should().Be(0, "CRT_MODE");
        target.Peek(0x462).Should().Be(0, "ACTIVE_PAGE");
        target.Peek(0xB_8000).Should().Be(0x20);
        target.Peek(0xB_8001).Should().Be(0x0F);
        target.Settle();

        // A program's 64K segment fits only with the 128K, below the screen's 16K.
        Action enter = () => target.Enter(segment: 0x0800, entry: 0x0100);
        if (kilobytes == 64)
        {
            enter.Should().Throw<ArgumentException>().WithMessage("*past the 48K of RAM*");
        }
        else
        {
            enter.Should().NotThrow();
            target.CodeSegment.Should().Be(0x0800);

            // MOV AX,1002h; MOV DX,0200h; XOR BX,BX; MOV ES,BX; INT 10h; JMP to itself. The BIOS takes the palette from
            // DS:DX, though the manual says ES:DX.
            ReadOnlySpan<byte> palette =
                [0xB8, 0x02, 0x10, 0xBA, 0x00, 0x02, 0x31, 0xDB, 0x8E, 0xC3, 0xCD, 0x10, 0xEB, 0xFE];

            byte[] colors = [15, 14, 13, 12, 11, 10, 9, 8, 7, 6, 5, 4, 3, 2, 1, 0, 0];
            target.Load(0x8100, palette);
            target.Load(0x8200, colors);
            target.RunCycles(PcTiming.ClockHertz / 10);
            PcjrVideo video = target.Machine.Bus.Video;
            Enumerable.Range(0, 16).Select(video.Palette).Should().Equal(colors[..16]);
        }

        // The BIOS's MEMORY_SIZE and TRUE_MEM, without the screen's 16K and with it.
        (target.Peek(0x413) | (target.Peek(0x414) << 8)).Should().Be(kilobytes - 16);
        (target.Peek(0x415) | (target.Peek(0x416) << 8)).Should().Be(kilobytes);
        DebugTextSurface? text = target.ReadTextSurface("visibleText");
        (text?.Columns).Should().Be(40);
    }

    /// <summary>
    ///  Launches the machine on ROMs that only loop.
    /// </summary>
    /// <param name="args">The launch's other arguments.</param>
    /// <returns>The target.</returns>
    internal static PcjrDebugTarget LaunchWith(JsonObject args)
    {
        string folder = RomFolder();
        try
        {
            args["romDirectory"] = folder;
            return PcjrDebugTarget.Launch(args);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    private PcjrDebugTarget Launch(JsonObject args)
    {
        args["romDirectory"] = _folder;
        return PcjrDebugTarget.Launch(args);
    }
}
