// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug;
using Retrocore.Hosting;
using Retrocore.Machines.AtariST;
using Retrocore.Machines.Chips.Scsi;
using Retrocore.Machines.Devices;
using Retrocore.Media.Floppy;
using System.Reflection;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The Atari ST under the debugger: the launch from a folder of ROMs, breakpoints and the call stack in the ROM, the
///  keyboard, mouse, joysticks and disks, and a program in RAM. A synthetic ROM stands in for Atari's in most tests;
///  Atari's runs from MAME's set (see <see cref="StRoms"/>).
/// </summary>
[TestClass]
public sealed class StDebugTargetTests
{
    private const uint Entry = 0xFC_0008;
    private const uint Call = 0xFC_0080;
    private const uint Routine = 0xFC_0100;

    private const string Rom = """
                .cpu M68000
                .org 0
                .dbyt $0000, $8000          ; the stack
                .dbyt $00FC, $0008          ; the entry, in the ROM's own addresses
                MOVE.B #$05,[$FF8001].L     ; banks of 512 KB
                JMP [$FC0080].L
                .org $80
                JSR [$FC0100].L
        Done:   BRA Done
                .org $100
                MOVEQ #1,D0
                RTS
        """;

    /// <summary>
    ///  The launch stops at the ROM's reset entry with TOS 1.04, 1 MB, a color monitor and the speaker on, and lists
    ///  its hardware and devices.
    /// </summary>
    [TestMethod]
    public void LaunchStopsAtTheResetEntry()
    {
        string folder = RomFolder();
        try
        {
            StDebugTarget target = StDebugTarget.Launch(new() { ["romDirectory"] = folder, ["controllers"] = false });
            target.IsInstructionBoundary.Should().BeTrue();
            target.ProgramCounter.Should().Be(Entry);
            target.Frame.StackPointer.Should().Be(0x8000);
            target.CallStack.Depth().Should().Be(0);
            target.ContractModel.Should().Be("Atari ST");
            target.Machine.Bus.MemoryController.Ram.Length.Should().Be(0x10_0000);
            target.Hardware().Select(row => row.Id)
                .Should().Equal("model", "rom", "memory", "monitor", "chips", "sound", "disk", "hardDisk", "cartridge", "printer", "ports", "joysticks");

            target.Hardware()[1].Value.Should().Be("TOS 1.04");
            target.Devices.Installed.Should().HaveCount(7, "two drives, a hard disk, a cartridge port and three ports");
            target.Devices.Installed.Select(device => device.Id).Should().OnlyHaveUniqueItems();
            target.MachineState().String("machine").Should().Be("atarist");
            target.Screens[0].Should().Be("color");
            ((string?)target.DisplayState(running: false)["sound"]).Should().Be("speaker");
            target.Requests["retro/sound"](new() { ["mode"] = "off" }).String("mode").Should().Be("off");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Each version of TOS is its own ROM, in the folder or its set's; the memory and the monitor are the launch's,
    ///  and what the ST doesn't have is refused.
    /// </summary>
    [TestMethod]
    public void LaunchTakesItsOptions()
    {
        string folder = RomFolder();
        try
        {
            string set = Path.Join(folder, "st");
            Directory.CreateDirectory(set);
            byte[] rom = File.ReadAllBytes(Path.Join(folder, "tos104.bin"));
            rom[0x1000] = 0x5A;
            File.WriteAllBytes(Path.Join(set, "tos102.bin"), rom);
            JsonObject args = new()
            {
                ["romDirectory"] = folder,
                ["controllers"] = false,
                ["tos"] = "1.02",
                ["ramKilobytes"] = 512,
                ["monitor"] = "monochrome"
            };

            StDebugTarget target = StDebugTarget.Launch(args);
            target.Peek(0xFC_1000).Should().Be(0x5A);
            target.Machine.Bus.MemoryController.Ram.Length.Should().Be(0x8_0000);
            target.VideoSize.Should().Be((640, 400));
            target.Screens.Should().NotContain("color");
            target.Screen.Should().Be("white");
            target.Screens.Should().Equal("white", "green", "amber");
            JsonObject portable = new() { ["romDirectory"] = folder, ["controllers"] = false, ["model"] = "stacy" };
            StDebugTarget.Launch(portable).Screens.Should().Equal(["white"], "its own panel has no phosphor");
            portable["monitor"] = "color";
            StDebugTarget.Launch(portable).Screens.Should().Equal("color", "white", "green", "amber");

            Refuses("tos", "1.62", "The Atari ST's tos must be one of boot, 1.00, 1.02, 1.04, not 1.62.");
            Refuses("ramKilobytes", 256, "The Atari ST's ramKilobytes is 512, 1024, 2048, 4096, not 256.");
            Refuses("monitor", "rgb", "monitor must be color or monochrome.");
            Refuses("disks", new JsonArray("a.st", "b.st", "c.st"), "The Atari ST has two floppy drives.");
            Refuses("model", "falcon", "model must be st, megast, stacy, ste or megaste, not falcon.");

            void Refuses(string option, JsonNode value, string message)
            {
                JsonObject wrong = new() { ["romDirectory"] = folder, ["controllers"] = false, [option] = value };
                Action launch = () => StDebugTarget.Launch(wrong);
                launch.Should().Throw<ArgumentException>().WithMessage(message);
            }
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Hard disks go in the places their controllers' numbers give, change and save there, and a restart from a saved
    ///  machine has as many places as it had.
    /// </summary>
    [TestMethod]
    public void HardDisksGoOnTheHardDiskPort()
    {
        string folder = RomFolder();
        string image = Path.Join(folder, "disk.img");
        try
        {
            File.WriteAllBytes(image, new byte[8 * 512]);
            JsonObject args = new()
            {
                ["machine"] = "atarist",
                ["romDirectory"] = folder,
                ["controllers"] = false,
                ["hardDisks"] = new JsonArray(null, image)
            };

            StDebugTarget target = StDebugTarget.Launch(args);
            IReadOnlyList<ScsiHardDiskSlot> places = target.Machine.Bus.HardDisks;
            places.Select(place => place.BlockCount).Should().Equal(0, 8);
            target.InstalledDevices.Select(device => device.Id).Should().Contain(["acsi0", "acsi1"]);
            target.Hardware().Single(row => row.Id == "hardDisk").Value.Should().Be("1");
            places[1].Disk?.WriteBlock(3, [.. Enumerable.Repeat((byte)0x5A, 512)]);
            Request("save");
            File.ReadAllBytes(image)[(3 * 512)..(4 * 512)].Should().OnlyContain(value => value == 0x5A);
            JsonNode? state = Request("eject")["hardDisks"]?[1];
            state?["mounted"]?.GetValue<bool>().Should().BeFalse();
            places[1].Media.Should().BeNull();

            JsonObject saved = new() { ["media"] = new JsonObject { ["acsi2"] = new JsonObject() } };
            JsonObject restart = LaunchMedia.WithSaved(new() { ["machine"] = "atarist" }, saved);
            restart["hardDisks"]?.ToJsonString().Should().Be("[null,null,null]");

            args["hardDisks"] = new JsonArray([.. Enumerable.Repeat<JsonNode?>(element: null, count: 9)]);
            ((Action)(() => StDebugTarget.Launch(args))).Should().Throw<ArgumentException>()
                .WithMessage("The hard disk port takes 8 hard disks.");

            JsonObject Request(string action) => target.Requests["retro/media"](
                new() { ["device"] = "hardDisk", ["drive"] = 1, ["action"] = action });
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  The Mega ST's launch has its memory and its clock's time, and refuses what the Mega ST didn't have.
    /// </summary>
    [TestMethod]
    public void LaunchesAMegaSt()
    {
        string folder = RomFolder();
        try
        {
            StDebugTarget target = StDebugTarget.Launch(Arguments("time", "1987-09-01T10:20:30"));
            target.MachineState().String("machine").Should().Be("atarist");
            target.ContractModel.Should().Be("Atari Mega ST");
            target.Machine.Bus.MemoryController.Ram.Length.Should().Be(0x20_0000);
            target.Hardware().Single(row => row.Id == "chips").Value.Should().Contain("RP5C15");
            target.Peek(0xFF_FC21).Should().Be(0xF0);
            target.Peek(0xFF_FC23).Should().Be(0xF3);
            target.Peek(0xFF_FC37).Should().Be(0xF7, "the years count from 1980");

            Refuses("tos", "1.00", "TOS 1.00 is older than the Atari Mega ST: tos must be 1.02 or 1.04.");
            Refuses("ramKilobytes", 1024, "The Atari Mega ST's ramKilobytes is 2048, 4096, not 1024.");
            Refuses("time", "noon-ish", "time must be a date and time*");

            void Refuses(string option, JsonNode value, string message)
            {
                Action launch = () => StDebugTarget.Launch(Arguments(option, value));
                launch.Should().Throw<ArgumentException>().WithMessage(message);
            }
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        JsonObject Arguments(string option, JsonNode value) =>
            new() { ["romDirectory"] = folder, ["controllers"] = false, ["model"] = "megast", [option] = value };
    }

    /// <summary>
    ///  A launch's cartridge is in the port as the machine starts. Another goes in or it comes out while the machine
    ///  runs, which asks for a reset, and a restart has the one that is in.
    /// </summary>
    [TestMethod]
    public void CartridgesGoInThePort()
    {
        string folder = RomFolder();
        try
        {
            string first = Path.Join(folder, "first.bin");
            string second = Path.Join(folder, "second.img");
            File.WriteAllBytes(first, [0x12, 0x34]);
            File.WriteAllBytes(second, [0x56, 0x78]);
            JsonObject args = new()
            {
                ["romDirectory"] = folder,
                ["controllers"] = false,
                ["machine"] = "atarist",
                ["cartridge"] = first
            };

            StDebugTarget target = StDebugTarget.Launch(args);
            CartridgeSlot<StCartridge> port = target.Machine.Bus.CartridgePort;
            target.Peek(0xFA_0001).Should().Be(0x34);
            port.ResetRequired.Should().BeFalse();
            target.Hardware().Single(row => row.Id == "cartridge").Value.Should().Be("first.bin");

            target.DeviceAction(port, "insert", new() { ["path"] = second });
            target.Peek(0xFA_0001).Should().Be(0x78);
            port.ResetRequired.Should().BeTrue();
            target.Machine.PressReset();
            port.ResetRequired.Should().BeFalse();
            JsonObject media = new() { [port.Id] = new JsonObject { ["path"] = second } };
            JsonObject saved = new() { ["media"] = media };
            StDebugTarget restarted = StDebugTarget.Launch(LaunchMedia.WithSaved(args, saved));
            restarted.Peek(0xFA_0001).Should().Be(0x78);

            target.DeviceAction(port, "eject", []);
            target.Peek(0xFA_0001).Should().Be(0xFF);
            File.WriteAllBytes(first, new byte[3]);
            Action odd = () => StDebugTarget.Launch(args);
            odd.Should().Throw<ArgumentException>().WithMessage("An Atari ST cartridge has an even number*");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  The display's keys and game controllers move the joysticks together: the first controller the one in port 1,
    ///  the second the one in port 0, and a target that ends lets go of what they held.
    /// </summary>
    [TestMethod]
    public void JoysticksTakeKeysAndControllers()
    {
        string folder = RomFolder();
        try
        {
            StDebugTarget target = StDebugTarget.Launch(new() { ["romDirectory"] = folder, ["controllers"] = false });
            StKeyboard keyboard = target.Machine.Bus.Keyboard;
            Joysticks().Should().Be("controllers off; port 1 centred, port 0 centred");
            target.Requests["retro/joystick"](new() { ["port"] = 1, ["up"] = true });
            ControllerState pushed = new("First", 32767, 0, ControllerButtons.South);
            target.ApplyControllers([pushed, new("Second", 0, -32768, ControllerButtons.Left)]);
            keyboard.Joystick1.Should().Be(StJoystick.Up | StJoystick.Right | StJoystick.Fire);
            keyboard.Joystick0.Should().Be(StJoystick.Up | StJoystick.Left);
            Joysticks().Should().Be("controllers off; port 1 up, right, fire, port 0 up, left");

            target.ApplyControllers([new("First", 16384, -16384, ControllerButtons.Start)]);
            keyboard.Joystick1.Should().Be(StJoystick.Up, "half way is not past it, and Start is no switch");
            keyboard.Joystick0.Should().Be(StJoystick.None, "the second is gone");

            target.ApplyControllers([pushed]);
            target.Dispose();
            keyboard.Joystick1.Should().Be(StJoystick.Up, "the key is still held");

            string Joysticks() => target.Hardware().Single(row => row.Id == "joysticks").Value;
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  The STE's launch takes its own versions of TOS from its own set, and its joysticks are ports 3 to 6.
    /// </summary>
    [TestMethod]
    public void LaunchesAnSte()
    {
        string folder = RomFolder("atariste");
        try
        {
            StDebugTarget target = StDebugTarget.Launch(Arguments("sound", "off"));
            target.ContractModel.Should().Be("Atari STE");
            target.Machine.Bus.MemoryController.Ram.Length.Should().Be(0x10_0000);
            target.Hardware().Single(row => row.Id == "rom").Value.Should().Be("TOS 1.62");
            target.StartupSeconds.Should().BeInRange(40.5, 45, "it is longer without a disk");

            JsonObject sticks = Hold(4);
            sticks.String("port4").Should().Be("up, fire");
            sticks.String("port1").Should().Be("centred");
            target.Machine.Bus.Controllers?.Joystick(1).Should().Be(StJoystick.Up | StJoystick.Fire);
            ((Action)(() => Hold(7))).Should().Throw<ArgumentException>().WithMessage("port must be 1 to 6.");

            ControllerState[] pads = [.. Enumerable.Repeat(new ControllerState("Pad", 0, 0, ControllerButtons.None), 7)];
            pads[3] = new("Pad", 0, 32767, ControllerButtons.North);
            target.ApplyControllers(pads);
            target.Machine.Bus.Controllers?.Joystick(1).Should().Be(StJoystick.Up | StJoystick.Down | StJoystick.Fire);

            Refuses("tos", "1.04", "The Atari STE's tos must be one of 1.06, 1.62, not 1.04.");
            Refuses("tos", "1.00", "TOS 1.00 is older than the Atari STE: tos must be 1.06 or 1.62.");
            StDebugTarget.Launch(Arguments("tos", "1.06"))
                .Machine.Bus.Peek(0xE0_0003).Should().Be(0x06, "the SDK builds TOS 1.06");

            File.Delete(Path.Join(folder, "ste", "tos162.bin"));
            Refuses("roms", "dumps", "tos162.bin is missing; romDirectory needs MAME's ste set*");

            JsonObject Hold(int port) => target.Requests["retro/joystick"](
                new() { ["port"] = port, ["up"] = true, ["fire"] = true });

            void Refuses(string option, JsonNode value, string message)
            {
                Action launch = () => StDebugTarget.Launch(Arguments(option, value));
                launch.Should().Throw<ArgumentException>().WithMessage(message);
            }
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        JsonObject Arguments(string option, JsonNode value) =>
            new() { ["romDirectory"] = folder, ["controllers"] = false, ["model"] = "ste", [option] = value };
    }

    /// <summary>
    ///  The Mega STE's launch takes TOS 2.06, or 2.05 from its two chips, has the STE's sound but not its controller
    ///  ports, and has a clock and two more serial ports.
    /// </summary>
    [TestMethod]
    public void LaunchesAMegaSte()
    {
        string folder = RomFolder("megaste");
        try
        {
            StDebugTarget target = StDebugTarget.Launch(Arguments("time", "1991-09-01T10:20:30"));
            target.ContractModel.Should().Be("Atari Mega STE");
            target.Machine.Bus.MemoryController.Ram.Length.Should().Be(0x20_0000);
            Row("rom").Value.Should().Be("TOS 2.06");
            Row("chips").Value.Should().Contain("RP5C15").And.Contain("Z8530");
            Row("disk").Value.Should().Be("Two, double- and high-density");
            Row("ports").Devices.Should().Equal("serial", "midi", "modem2", "serial2");
            target.InstalledDevices.Select(device => device.Id).Should().Contain(["modem2", "serial2"]);
            target.StartupSeconds.Should().BeInRange(26.5, 30, "a key ends TOS's wait for a hard disk");
            ((Action)(() => target.Requests["retro/joystick"](new() { ["port"] = 3, ["up"] = true })))
                .Should().Throw<ArgumentException>();

            Refuses("tos", "1.62", "The Atari Mega STE's tos must be one of 2.05, 2.06, not 1.62.");
            Refuses("ramKilobytes", 512, "The Atari Mega STE's ramKilobytes is 1024, 2048, 4096, not 512.");
            ((Action)(() => StDebugTarget.Launch(new()
            {
                ["romDirectory"] = folder,
                ["model"] = "megaste",
                ["tos"] = "2.05",
                ["roms"] = "dumps"
            }))).Should().Throw<ArgumentException>()
                .WithMessage("atari mega ste 205 018*is missing; romDirectory needs MAME's megaste set*");

            StDebugTarget.Launch(Arguments("tos", "2.05")).Machine.Bus.Peek(0xE0_0003).Should().Be(5, "the SDK builds TOS 2.05");

            string set = Path.Join(folder, "megaste");
            byte[] rom = File.ReadAllBytes(Path.Join(set, "tos206.bin"));
            Half("018", 0);
            Half("019", 1);
            target = StDebugTarget.Launch(Arguments("tos", "2.05"));
            target.StartupSeconds.Should().Be(130);
            Enumerable.Range(0, 0x40).Select(i => target.Peek(0xE0_0000 + (uint)i)).Should().Equal(rom[..0x40]);

            HardwareRow Row(string id) => target.Hardware().Single(row => row.Id == id);

            void Half(string chip, int odd) => File.WriteAllBytes(
                Path.Join(set, $"atari mega ste 205 {chip} tms27c010.bin"),
                [.. rom.Where((_, i) => (i & 1) == odd)]);

            void Refuses(string option, JsonNode value, string message)
            {
                Action launch = () => StDebugTarget.Launch(Arguments(option, value));
                launch.Should().Throw<ArgumentException>().WithMessage(message);
            }
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        JsonObject Arguments(string option, JsonNode value) =>
            new() { ["romDirectory"] = folder, ["controllers"] = false, ["model"] = "megaste", [option] = value };
    }

    /// <summary>
    ///  A STacy has its LCD panel unless the launch has a color monitor, the clock, TOS 1.04 and 1 MB at least.
    /// </summary>
    [TestMethod]
    public void LaunchesAStacy()
    {
        string folder = RomFolder();
        try
        {
            StDebugTarget target = StDebugTarget.Launch(Arguments("time", "1989-12-01T10:20:30"));
            target.ContractModel.Should().Be("Atari STacy");
            target.Machine.Bus.MemoryController.Ram.Length.Should().Be(0x10_0000);
            target.Machine.Bus.Lcd.Should().NotBeNull();
            Row("rom").Value.Should().Be("TOS 1.04");
            Row("monitor").Value.Should().Be("The LCD panel, monochrome");
            Row("chips").Value.Should().Contain("RP5C15").And.Contain("SHADOW");

            Refuses("tos", "1.02", "The Atari STacy's tos must be one of 1.04, not 1.02.");
            Refuses("ramKilobytes", 512, "The Atari STacy's ramKilobytes is 1024, 2048, 4096, not 512.");

            target = StDebugTarget.Launch(Arguments("monitor", "color"));
            target.Machine.Bus.Lcd.Should().BeNull();
            Row("monitor").Value.Should().Be("SC1224, color");
            Row("chips").Value.Should().NotContain("SHADOW");

            HardwareRow Row(string id) => target.Hardware().Single(row => row.Id == id);

            void Refuses(string option, JsonNode value, string message)
            {
                Action launch = () => StDebugTarget.Launch(Arguments(option, value));
                launch.Should().Throw<ArgumentException>().WithMessage(message);
            }
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        JsonObject Arguments(string option, JsonNode value) =>
            new() { ["romDirectory"] = folder, ["controllers"] = false, ["model"] = "stacy", [option] = value };
    }

    /// <summary>
    ///  A ROM that is missing is a reason not to run; one of the wrong size is a fault.
    /// </summary>
    [TestMethod]
    public void MissingRomsAreNamed()
    {
        string folder = RomFolder();
        try
        {
            JsonObject args = new() { ["romDirectory"] = folder, ["controllers"] = false };
            StDebugTarget.MissingRoms(args).Should().BeNull();
            args["tos"] = "1.00";
            StDebugTarget.MissingRoms(args).Should().BeNull("the SDK builds TOS 1.00");
            args["tos"] = "1.04";
            string tos = Path.Join(folder, "tos104.bin");
            File.Move(tos, tos + ".away");
            StDebugTarget.MissingRoms(args).Should().BeNull("the SDK builds TOS 1.04");
            args["roms"] = "dumps";
            StDebugTarget.MissingRoms(args).Should().Contain("tos104.bin is missing").And.NotEndWith(".");
            File.Move(tos + ".away", tos);
            args.Remove("roms");
            args["tos"] = "boot";
            StDebugTarget.MissingRoms(args).Should().BeNull("the SDK builds the boot ROM");
            args["roms"] = "dumps";
            StDebugTarget.MissingRoms(args).Should().Contain("tos099.bin is missing");
            args.Remove("roms");
            args.Remove("tos");
            string keyboard = Path.Join(folder, "keyboard.u1");
            File.WriteAllBytes(keyboard, [0]);
            Action wrong = () => StDebugTarget.MissingRoms(args);
            wrong.Should().Throw<ArgumentException>().WithMessage("*keyboard.u1 has 1 bytes, not 4096*");
            File.Delete(keyboard);
            StDebugTarget.MissingRoms(args).Should().BeNull("the SDK builds the keyboard's");
            args["sdkRoms"] = folder;
            wrong.Should().Throw<ArgumentException>().WithMessage("There is no *IntelligentKeyboard.asm to build*");
            args["roms"] = "dumps";
            StDebugTarget.MissingRoms(args).Should().Contain("keyboard.u1 is missing");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Direct replacement and Undo signal changes to TOS without changing the disks' actual protection or data.
    /// </summary>
    [TestMethod]
    public void ReplacingAndUndoingAFloppyShowMediaChanges()
    {
        string folder = RomFolder();
        string first = Path.Join(folder, "first.st");
        string second = Path.Join(folder, "second.st");
        try
        {
            byte[] original = StBoard.FormattedImage();
            File.WriteAllBytes(first, original);
            File.WriteAllBytes(second, original);
            JsonObject args = new()
            {
                ["romDirectory"] = folder,
                ["disks"] = new JsonArray(first)
            };

            StDebugTarget target = StDebugTarget.Launch(args);
            var fdc = target.Machine.Bus.FloppyController;
            FloppyDisk disk = target.Machine.Drives[0].Disk ?? throw new AssertFailedException("No first disk.");
            byte[] data = [.. Enumerable.Repeat((byte)0x5A, StBoard.SectorSize)];
            disk.Write(disk.Track(0, 0)[8], data, dataAddressMark: 0xFB);
            fdc.Write(0, 0xD0);
            fdc.SelectDrive(0, 0);
            Reselect();
            Status().Should().Be(0);

            JsonObject replaced = Request("insert", ("path", second), ("discard", true));
            (replaced["outcome"]?.GetValue<string>()).Should().Be("discarded");
            FloppyDisk replacement = target.Machine.Drives[0].Disk ?? throw new AssertFailedException("No replacement.");
            replacement.Should().NotBeSameAs(disk);
            replacement.IsWriteProtected.Should().BeFalse();
            Status().Should().Be(0x40);
            Reselect();
            Status().Should().Be(0);

            JsonNode undo = replaced["undo"]?.DeepClone() ?? throw new AssertFailedException("No undo for the dirty disk.");
            (Request("undo", ("medium", undo))["outcome"]?.GetValue<string>()).Should().Be("undone");
            target.Machine.Drives[0].Disk.Should().BeSameAs(disk);
            disk.Track(0, 0)[8].Data.ToArray().Should().Equal(data);
            File.ReadAllBytes(first).Should().Equal(original);
            Status().Should().Be(0x40);
            Reselect();
            Status().Should().Be(0);

            Request("eject", ("discard", true));
            target.Machine.Drives[0].Disk.Should().BeNull();
            Status().Should().Be(0x40);
            Reselect();
            Status().Should().Be(0x40);

            void Reselect()
            {
                fdc.SelectDrive(1, 0);
                fdc.SelectDrive(0, 0);
            }

            int Status() => fdc.Read(0) & 0x40;

            JsonObject Request(string action, params (string Name, JsonNode Value)[] with)
            {
                JsonObject request = new() { ["device"] = "disk", ["drive"] = 0, ["action"] = action };
                foreach ((string name, JsonNode value) in with) { request[name] = value; }
                return target.Requests["retro/media"](request);
            }
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  <c>disks</c> fills drives A and B, an empty entry leaving its drive empty; the media request saves, ejects,
    ///  inserts and locks by drive number.
    /// </summary>
    [TestMethod]
    public void DisksGoInTheDrives()
    {
        string folder = RomFolder();
        string first = Path.Join(folder, "first.st"), second = Path.Join(folder, "second.msa");
        try
        {
            File.WriteAllBytes(first, StBoard.FormattedImage());
            File.WriteAllBytes(second, MsaFormat.Encode(StBoard.Disk(StBoard.FormattedImage())).Bytes);
            JsonObject args = new()
            {
                ["romDirectory"] = folder,
                ["controllers"] = false,
                ["disks"] = new JsonArray(null, second)
            };

            StDebugTarget target = StDebugTarget.Launch(args);
            Mounted().Should().Equal(false, true);

            Request("insert", drive: 0, ("path", first));
            Mounted().Should().Equal(true, true);
            FloppyDisk disk = target.Machine.Drives[0].Disk ?? throw new AssertFailedException("The disk is out.");
            byte[] data = [.. Enumerable.Repeat((byte)0x5A, StBoard.SectorSize)];
            disk.Write(disk.Track(0, 0)[8], data, dataAddressMark: 0xFB);
            Request("save", drive: 0);
            File.ReadAllBytes(first)[(8 * StBoard.SectorSize)..(9 * StBoard.SectorSize)]
                .Should().OnlyContain(value => value == 0x5A);

            // A protected disk saves as what it was.
            FloppyDisk copied = StBoard.Disk(StBoard.FormattedImage());
            copied.SetTrackImage(79, 0, new byte[6300]);
            string third = Path.Join(folder, "third.stx");
            File.WriteAllBytes(third, StxFormat.Encode(copied).Bytes);
            Request("insert", drive: 0, ("path", third));
            disk = target.Machine.Drives[0].Disk ?? throw new AssertFailedException("The disk is out.");
            disk.Write(disk.Track(0, 0)[8], data, dataAddressMark: 0xFB);
            Request("save", drive: 0);
            FloppyDisk saved = StxFormat.Read(File.ReadAllBytes(third));
            saved.Track(0, 0)[8].Data.ToArray().Should().Equal(data);
            saved.TrackImage(79, 0).Length.Should().Be(6300);

            // An IPF is only read, and saves as an STX.
            string fourth = Path.Join(folder, "fourth.ipf");
            byte[] ipf = IpfFormatTests.Disk();
            File.WriteAllBytes(fourth, ipf);
            Request("insert", drive: 0, ("path", fourth));
            disk = target.Machine.Drives[0].Disk ?? throw new AssertFailedException("The disk is out.");
            disk.Write(disk.Track(0, 0)[8], data, dataAddressMark: 0xFB);
            Request("save", drive: 0);
            File.ReadAllBytes(fourth).Should().Equal(ipf);
            string fifth = Path.Join(folder, "fifth.stx");
            Request("save", drive: 0, ("path", fifth));
            saved = StxFormat.Read(File.ReadAllBytes(fifth));
            saved.Track(0, 0)[8].Data.ToArray().Should().Equal(data);
            saved.TrackImage(0, 0).IsEmpty.Should().BeFalse();

            Request("writeProtect", drive: 1, ("writeProtected", true));
            target.Machine.Drives[1].Disk?.IsWriteProtected.Should().BeTrue();
            Request("eject", drive: 1);
            Mounted().Should().Equal(true, false);
            Action absent = () => Request("eject", drive: 2);
            absent.Should().Throw<ArgumentException>().WithMessage("There is no drive 2.");

            bool?[] Mounted() =>
                [.. (target.DeviceState()["media"].Array("disks") ?? []).Select(item => item.Bool("mounted"))];

            void Request(string action, int drive, params (string Name, JsonNode Value)[] with)
            {
                JsonObject request = new() { ["device"] = "disk", ["drive"] = drive, ["action"] = action };
                foreach ((string name, JsonNode value) in with) { request[name] = value; }
                target.Requests["retro/media"](request);
            }
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Under the debug adapter, a breakpoint in the ROM stops inside a call the call stack follows back to its caller,
    ///  the video request gives the whole screen, and the requests hold keys, the mouse's buttons and the joysticks.
    /// </summary>
    [TestMethod]
    public void BreakpointCallStackVideoAndKeys()
    {
        string folder = RomFolder();
        try
        {
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "atarist",
                ["romDirectory"] = folder,
                ["controllers"] = false,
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
            StDebugTarget target = Target(client);
            target.ProgramCounter.Should().Be(Routine);

            JsonArray frames = client.Request("stackTrace", new() { ["threadId"] = 1 }).Array("stackFrames") ?? [];
            frames.Should().HaveCount(2, "the routine, and its caller");
            frames[1].String("instructionPointerReference").Should().Be($"0x{Call:X6}");

            JsonObject video = client.Request("retro/video", []);
            (int width, int height) = target.VideoSize;
            video.Int("width").Should().Be(width);
            Convert.FromBase64String(video.String("pixels") ?? "").Length.Should().Be(width * height * 4);

            StKeyboard keyboard = target.Machine.Bus.Keyboard;
            Press((int)StKey.Control, pressed: true);
            Press((int)StKey.C, pressed: true);
            Press((int)StKey.C, pressed: false);
            Press(code: 0x7F, pressed: true);
            (keyboard.IsDown(StKey.Control), keyboard.IsDown(StKey.C)).Should().Be((true, false));
            client.Request("atarist/key", new() { ["releaseAll"] = true });
            keyboard.IsDown(StKey.Control).Should().BeFalse();

            client.Request("retro/joystick", new() { ["port"] = 1, ["up"] = true, ["fire"] = true });
            keyboard.Joystick1.Should().Be(StJoystick.Up | StJoystick.Fire);
            JsonObject sticks = client.Request("retro/joystick", new() { ["port"] = 2, ["left"] = true });
            keyboard.Joystick0.Should().Be(StJoystick.Left);
            (sticks.String("port1"), sticks.String("port2")).Should().Be(("up, fire", "left"));
            client.Request("atarist/mouse", new() { ["dx"] = 3, ["dy"] = -2, ["pressed"] = true });

            void Press(int code, bool pressed) =>
                client.Request("atarist/key", new() { ["code"] = code, ["pressed"] = pressed });
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A program that doesn't fit in memory, or would write over the reset vectors, is refused.
    /// </summary>
    [TestMethod]
    public void LoadChecksTheMemory()
    {
        string folder = RomFolder();
        try
        {
            StDebugTarget target = StDebugTarget.Launch(new()
            {
                ["romDirectory"] = folder,
                ["controllers"] = false,
                ["ramKilobytes"] = 512
            });

            // The ROM's first instruction makes the banks whole.
            target.Boot(0.001, forProgram: true);
            target.Load(0x7_FFFE, [1, 2]);
            target.Peek(0x7_FFFF).Should().Be(2);
            Action past = () => target.Load(0x7_FFFF, [1, 2]);
            past.Should().Throw<ArgumentException>().WithMessage("*512 KB of RAM*$07FFFF to $080000.");
            Action low = () => target.Load(4, [1, 2]);
            low.Should().Throw<ArgumentException>();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A boot duration one clock past <c>KeySeconds</c>, which the first four-second run overshoots within its last
    ///  68000 step, stops there rather than underflowing the remaining budget.
    /// </summary>
    [TestMethod]
    [Timeout(120_000, CooperativeCancellation = false)]
    public void BootJustPastKeySecondsStopsAfterOvershoot()
    {
        string folder = RomFolder();
        try
        {
            StDebugTarget target = StDebugTarget.Launch(new()
            {
                ["romDirectory"] = folder,
                ["controllers"] = false
            });

            target.Boot(4 + (1.0 / StMachine.ClocksPerSecond), forProgram: true);
            target.Machine.Clock.Should().BeInRange(4 * StMachine.ClocksPerSecond, 6 * StMachine.ClocksPerSecond);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  With Atari's ROM, a launch's program loads into RAM once TOS has drawn the desktop, and runs in supervisor mode
    ///  with the keyboard's and the timers' interrupts let through.
    /// </summary>
    /// <param name="tos">The version.</param>
    /// <param name="kilobytes">The memory.</param>
    [TestMethod]
    [DataRow("1.00", 1024)]
    [DataRow("1.04", 512)]
    [DataRow("1.04", 4096)]
    public void ProgramRunsOnceTosIsReady(string tos, int kilobytes)
    {
        StRoms.LoadOrSkip($"st/tos{tos.Replace(".", "", StringComparison.Ordinal)}.bin");
        string folder = Directory.CreateTempSubdirectory("retrocore-st-").FullName;
        try
        {
            string source = Path.Join(folder, "program.s"), disk = Path.Join(folder, "disk.st");
            File.WriteAllBytes(disk, StBoard.FormattedImage());
            File.WriteAllText(source, """
                .cpu M68000
                        MOVE.W #$1234,[$018000].L
                        MOVEQ #1,D0
                """);

            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "atarist",
                ["romDirectory"] = StRoms.Directory,
                ["controllers"] = false,
                ["tos"] = tos,
                ["ramKilobytes"] = kilobytes,
                ["disks"] = new JsonArray(disk),
                ["source"] = source,
                ["stopOnEntry"] = true
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            StDebugTarget target = Target(client);
            target.ProgramCounter.Should().Be(0x01_0000);
            (target.Machine.Processor.Registers.StatusRegister & 0x2700).Should().Be(0x2300);
            StMemoryController memory = target.Machine.Bus.MemoryController;
            memory.VideoBase.Should().Be((uint)(kilobytes * 1024) - 0x8000);

            // The desktop's menu bar is white, and the desk below it isn't: a screen of zeros has no desktop yet.
            ReadOnlySpan<byte> desk = memory.Ram.Slice((int)memory.VideoBase + (100 * 160), 160);
            desk.ContainsAnyExcept((byte)0).Should().BeTrue();

            client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = "0x010008" })
            });

            client.Request("continue", new() { ["threadId"] = 1 });
            client.Event("stopped").String("reason").Should().Be("instruction breakpoint");
            memory.Ram[0x1_8000..0x1_8002].ToArray().Should().Equal(0x12, 0x34);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  With Atari's ROM, breakpoints stop at TOS's calls by their names and log them, the call stack names the call
    ///  whose routine is running, and the listing and expressions know Line-A's words and the system variables.
    /// </summary>
    [TestMethod]
    public void CallsAndVariablesHaveNames()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-st-").FullName;
        try
        {
            string source = Path.Join(folder, "program.s"), disk = Path.Join(folder, "disk.st");
            File.WriteAllBytes(disk, StBoard.FormattedImage());
            File.WriteAllText(source, """
                .cpu M68000
                        .dbyt $A000
                        MOVE.L #Text,-[A7]
                        MOVE.W #9,-[A7]
                        TRAP #1
                        ADDQ.L #6,A7
                        MOVE.W #4,-[A7]
                        TRAP #14
                        ADDQ.L #2,A7
                        MOVE.L #Block,D1
                        MOVE.W #$C8,D0
                        TRAP #2
                Text:   .byte "Hi", 0, 0
                Block:  .dbyt 1, Control - $10000, 0, 0, 1, Control - $10000, 0, 0, 1, Names - $10000
                Control: .dbyt 52, 1, 1, 1, 0
                Names:  .dbyt 1, Text - $10000
                """);

            using DapTestClient client = new();
            client.Request("initialize", []);
            JsonArray breakpoints =
            [
                new JsonObject { ["name"] = "gemdos Cconws", ["logMessage"] = "{gemdos} at {PC}" },
                new JsonObject { ["name"] = "bios bconout" },
                new JsonObject { ["name"] = "xbios Getrez" },
                new JsonObject { ["name"] = "aes" },
                new JsonObject { ["name"] = "linea nothing" }
            ];

            client.Request("launch", new()
            {
                ["machine"] = "atarist",
                ["romDirectory"] = StRoms.Directory,
                ["controllers"] = false,
                ["disks"] = new JsonArray(disk),
                ["source"] = source,
                ["stopOnEntry"] = true
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            client.Request("setFunctionBreakpoints", new() { ["breakpoints"] = breakpoints }).Array("breakpoints")
                ?.OfType<JsonObject>().Select(breakpoint => breakpoint.Bool("verified"))
                .Should().Equal(true, true, true, true, false);

            client.Request("disassemble", new()
            {
                ["memoryReference"] = "0x010000",
                ["instructionCount"] = 1
            }).Array("instructions")?[0].String("instruction").Should().Be(".dbyt $A000 ; Initialization");

            Read("[_drvbits].l").Should().StartWith("$3 ", "TOS lists drives A and B");
            Read("[_sysbase].l").Should().StartWith("$FC0000 ");
            Read("[_nflops].w").Should().StartWith("$2 ");
            Read("[phystop].l").Should().StartWith("$100000 ");

            client.Request("continue", new() { ["threadId"] = 1 });
            client.Event("output").String("output").Should().Contain("Cconws \"Hi\" at $1000C");
            client.Event("stopped").String("description").Should().StartWith("BIOS call Bconout ($03) at $FC");
            JsonArray frames = client.Request("stackTrace", new() { ["threadId"] = 1 }).Array("stackFrames") ?? [];
            frames.Should().Contain(frame => (frame.String("name") ?? "").EndsWith(" (Cconws)", StringComparison.Ordinal));

            client.Request("setFunctionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(breakpoints[2]?.DeepClone(), breakpoints[3]?.DeepClone())
            });

            client.Request("continue", new() { ["threadId"] = 1 });
            client.Event("stopped").String("description").Should().Be("XBIOS call Getrez ($04) at $010014.");
            client.Request("continue", new() { ["threadId"] = 1 });
            client.Event("stopped").String("description").Should().Be("AES call form_alert ($34) at $010022.");
            StDebugTarget target = Target(client);
            target.DescribeSystemCall(target.ProgramCounter).Should().Be("form_alert \"Hi\"");

            string Read(string expression) =>
                client.Request("evaluate", new() { ["expression"] = expression }).String("result") ?? "";
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Gets a session's target.
    /// </summary>
    /// <param name="client">The session's client.</param>
    /// <returns>The target.</returns>
    internal static StDebugTarget Target(DapTestClient client) => (StDebugTarget)(typeof(DebugSession)
        .GetField("_target", BindingFlags.Instance | BindingFlags.NonPublic)
        ?.GetValue(client.Session) ?? throw new AssertFailedException("No target field."));

    /// <summary>
    ///  Writes the synthetic ROM as TOS 1.04, with a keyboard ROM of zeros.
    /// </summary>
    /// <returns>The folder, which the caller deletes.</returns>
    internal static string RomFolder()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-st-").FullName;
        byte[] rom = LisaBusTests.Rom(Rom);
        Array.Resize(ref rom, StModel.RomSize);
        File.WriteAllBytes(Path.Join(folder, "tos104.bin"), rom);
        File.WriteAllBytes(Path.Join(folder, "keyboard.u1"), new byte[StKeyboard.RomSize]);
        return folder;
    }

    /// <summary>
    ///  Writes a folder of ROMs for a machine of the catalog's.
    /// </summary>
    /// <param name="machine">The machine's ID.</param>
    /// <returns>The folder, which the caller deletes.</returns>
    internal static string RomFolder(string machine) => machine switch
    {
        "atariste" => SteRomFolder("ste", "tos162.bin"),
        "megaste" => SteRomFolder("megaste", "tos206.bin"),
        _ => RomFolder()
    };

    /// <summary>
    ///  Writes a folder of ROMs whose set's folder has a synthetic TOS of the STE's or Mega STE's.
    /// </summary>
    /// <param name="name">The set's name.</param>
    /// <param name="tos">The ROM's.</param>
    /// <returns>The folder, which the caller deletes.</returns>
    private static string SteRomFolder(string name, string tos)
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-ste-").FullName;
        string set = Directory.CreateDirectory(Path.Join(folder, name)).FullName;
        byte[] rom = LisaBusTests.Rom(Rom);
        Array.Resize(ref rom, StModel.SteRomSize);
        File.WriteAllBytes(Path.Join(set, tos), rom);
        File.WriteAllBytes(Path.Join(set, "keyboard.u1"), new byte[StKeyboard.RomSize]);
        return folder;
    }
}
