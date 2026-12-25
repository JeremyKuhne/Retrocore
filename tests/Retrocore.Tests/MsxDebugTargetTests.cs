// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Desktop;
using Retrocore.Hosting;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Msx;
using Retrocore.Media.Volumes;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The MSX under the debugger: its launch from a folder holding the SVI-728's ROM, its cartridge, tapes, joysticks and
///  programs. A ROM that only loops stands in for Spectravideo's, but in the tests that load a tape in BASIC.
/// </summary>
[TestClass]
public sealed class MsxDebugTargetTests
{
    private const string BiosName = "728bios.rom";

    /// <summary>
    ///  The launch loads the ROM from the folder or its <c>svi728</c> folder, the cartridge and the tape, and lists its
    ///  hardware; an unknown <c>model</c> or <c>video</c>, and a folder without the ROM, are refused,
    ///  and <c>roms</c> <c>sdk</c> takes the SDK's build.
    /// </summary>
    [TestMethod]
    public void LaunchLoadsTheRomCartridgeAndTape()
    {
        string folder = RomFolder();
        try
        {
            string game = Path.Join(folder, "game.rom");
            File.WriteAllBytes(game, [(byte)'A', (byte)'B', 0x10, 0x40, .. new byte[0x1FFC]]);
            string tape = Path.Join(folder, "game.cas");
            File.WriteAllBytes(tape, BasicTape());
            using (MsxDebugTarget target = MsxDebugTarget.Launch(new()
            {
                ["romDirectory"] = folder,
                ["cartridge"] = game,
                ["cassette"] = tape,
                ["controllers"] = false
            }))
            {
                target.Peek(0x0000).Should().Be(0x18, "the ROM's first byte");
                target.Machine.Bus.Tms9918?.Model.Should().Be(Tms9918Model.Tms9918A);
                target.ThreadName.Should().Be("MSX Z80");
                target.DefaultLoadAddress.Should().Be(0xC000);
                IReadOnlyList<HardwareRow> hardware = target.Hardware();
                hardware.Select(row => row.Id).Should().Equal(
                    "model", "rom", "memory", "cartridge", "cartridgeRam", "disks", "cassette", "printer", "video", "sound", "joysticks");

                hardware[0].Name.Should().Be("SVI-728");
                hardware[1].Value.Should().NotContain("SDK");
                hardware[3].Value.Should().Be("game.rom ($4000)");
                hardware[6].Value.Should().Be("game.cas");
                target.Accelerated.Should().BeFalse("the motor is off");
                JsonObject state = target.DisplayState(running: false);
                ((string?)state["machine"]).Should().Be("msx");
                ((string?)state["sound"]).Should().Be("speaker");
            }

            using (MsxDebugTarget pal = Launch(folder, ("video", "pal"), ("model", "svi728"), ("sound", "off")))
            {
                pal.Machine.Bus.Tms9918?.Model.Should().Be(Tms9918Model.Tms9929A);
                pal.Hardware()[0].Name.Should().Be("SVI-728 (PAL)");
                ((string?)pal.DisplayState(running: false)["sound"]).Should().Be("off");
            }

            Action video = () => Launch(folder, ("video", "secam"));
            video.Should().Throw<ArgumentException>().WithMessage("video is ntsc or pal, not secam.");
            Action model = () => Launch(folder, ("model", "hb10"));
            model.Should().Throw<ArgumentException>().WithMessage("model must be svi728, not hb10.");
            using (MsxDebugTarget sdk = Launch(folder, ("roms", "sdk")))
            {
                sdk.Hardware()[1].Value.Should().Contain("SDK");
            }

            Directory.Delete(Path.Join(folder, "svi728"), recursive: true);
            JsonObject args = new() { ["romDirectory"] = folder, ["roms"] = "dumps" };
            MsxDebugTarget.MissingRoms(args).Should().Contain(BiosName);
            File.WriteAllBytes(Path.Join(folder, BiosName), new byte[MsxRoms.BiosSize]);
            MsxDebugTarget.MissingRoms(args).Should().BeNull("the ROM may be in the folder itself");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A program goes in the RAM that BASIC selects, from <c>$8000</c>, and one anywhere else is refused.
    /// </summary>
    [TestMethod]
    public void ProgramsLoadInRam()
    {
        using MsxDebugTarget target = Launch();
        target.Load(0xC000, [0x3E, 0x05]);
        target.Machine.Bus.Ram[0xC000].Should().Be(0x3E);
        Action low = () => target.Load(0x4000, [1]);
        low.Should().Throw<ArgumentException>().WithMessage("A program goes in RAM, $8000-$FFFF; it is at $4000-$4000.*");
        Action high = () => target.Load(0xFFFF, [1, 2]);
        high.Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  <c>retro/joystick</c> holds a joystick's switches and triggers by port.
    /// </summary>
    [TestMethod]
    public void JoystickHoldsTheSwitches()
    {
        using MsxDebugTarget target = Launch();
        Func<JsonObject, JsonObject> joystick = target.Requests["retro/joystick"];
        joystick(new() { ["port"] = 1, ["up"] = true, ["fire"] = true });
        MsxBus bus = target.Machine.Bus;
        bus.Joystick(0).Should().Be(MsxJoystick.Up | MsxJoystick.TriggerA);
        bus.Joystick(1).Should().Be(MsxJoystick.None);
        joystick(new() { ["port"] = 2, ["left"] = true, ["down"] = true });
        bus.Joystick(1).Should().Be(MsxJoystick.Left | MsxJoystick.Down);
        target.Hardware().Single(row => row.Id == "joysticks").Value
            .Should().EndWith("joystick 1 up, trigger a, joystick 2 down, left");

        joystick(new() { ["port"] = 1 });
        bus.Joystick(0).Should().Be(MsxJoystick.None);
    }

    /// <summary>
    ///  The cartridge goes in and out while the machine runs, and a tape is put in, recorded and taken out.
    /// </summary>
    [TestMethod]
    public void MediaChange()
    {
        string folder = RomFolder();
        try
        {
            using MsxDebugTarget target = Launch(folder);
            string game = Path.Join(folder, "game.rom");
            File.WriteAllBytes(game, [(byte)'A', (byte)'B', 0x10, 0x40, .. new byte[0x3FFC]]);
            ICartridgeSlot<MsxCartridge> slot = target.Machine.Bus.CartridgeSlot;
            target.DeviceAction(slot, "insert", new() { ["path"] = game });
            target.Hardware().Single(row => row.Id == "cartridge").Value.Should().Be("game.rom ($4000)");
            target.DeviceAction(slot, "eject", []);
            slot.Cartridge.Should().BeNull();

            MsxCassetteDrive drive = target.Machine.Bus.CassetteDrive;
            string tape = Path.Join(folder, "tape.cas");
            File.WriteAllBytes(tape, BasicTape());
            target.DeviceAction(drive, "insert", new() { ["path"] = tape });
            drive.Media?.Label.Should().Be(tape);
            string none = Path.Join(folder, "none.cas");
            Action missing = () => target.DeviceAction(drive, "insert", new() { ["path"] = none });
            missing.Should().Throw<IOException>();
            drive.Media?.Label.Should().Be(tape, "a tape that can't be read leaves the one that is in");

            string blank = Path.Join(folder, "blank.cas");
            target.DeviceAction(drive, "record", new() { ["path"] = blank });
            drive.Media?.Label.Should().Be(blank);
            File.Exists(blank).Should().BeTrue();
            target.DeviceAction(drive, "eject", []);
            drive.Media.Should().BeNull();
            Action other = () => target.DeviceAction(drive, "rewind it", []);
            other.Should().Throw<ArgumentException>().WithMessage("* does not support rewind it.");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  <c>disks</c> fits the disk interface with its ROM and puts an image in each drive, <c>diskController</c> fits it
    ///  empty, a drive's disk is protected, taken out and changed, and what doesn't fit is refused.
    /// </summary>
    [TestMethod]
    public void DisksGoInTheInterfacesDrives()
    {
        string folder = RomFolder();
        try
        {
            string first = Path.Join(folder, "first.dsk");
            File.WriteAllBytes(first, NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == "msx-360"), ".dsk"));
            string second = Path.Join(folder, "second.dmk");
            File.WriteAllBytes(second, NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == "msx"), ".dmk"));
            JsonObject args = new()
            {
                ["romDirectory"] = folder,
                ["disks"] = new JsonArray(first, second),
                ["controllers"] = false
            };

            MsxDebugTarget.MissingRoms(args).Should().Contain("fs_cf351.rom");
            Action missing = () => MsxDebugTarget.Launch(args);
            missing.Should().Throw<MissingRomsException>().WithMessage("The MSX's disk drives need a disk interface's ROM*");

            string set = Directory.CreateDirectory(Path.Join(folder, "fscf351")).FullName;
            File.WriteAllBytes(Path.Join(set, "fs_cf351.rom"), new byte[100]);
            missing.Should().Throw<ArgumentException>().WithMessage("The disk interface's ROM * cannot be read: *16K*");
            WriteDiskRom(folder);
            MsxDebugTarget.MissingRoms(args).Should().BeNull();
            using (MsxDebugTarget target = MsxDebugTarget.Launch(args))
            {
                target.Hardware().Single(row => row.Id == "disks").Value.Should().Be("A: first.dsk, B: second.dmk");
                FloppyDrive drive = target.Machine.Devices.OfType<FloppyDrive>().First();
                string bad = Path.Join(folder, "bad.dsk");
                File.WriteAllBytes(bad, new byte[100]);
                Action unreadable = () => target.DeviceAction(drive, "insert", new() { ["path"] = bad });
                unreadable.Should().Throw<InvalidDataException>().WithMessage("An MSX disk image holds*");
                drive.Media?.Label.Should().Be(first, "a disk that can't be read leaves the one that is in");
                target.DeviceAction(drive, "writeProtect", new() { ["writeProtected"] = true });
                drive.Media?.WriteProtected.Should().BeTrue();
                target.DeviceAction(drive, "eject", []);
                drive.Media.Should().BeNull();
                target.DeviceAction(drive, "insert", new() { ["path"] = second });
                drive.Media?.Format.Should().Be("DMK");
            }

            using (MsxDebugTarget empty = Launch(folder, ("diskController", true)))
            {
                empty.Hardware().Single(row => row.Id == "disks").Value.Should().Be("A: empty, B: empty");
            }

            using (MsxDebugTarget gone = Launch(folder, ("disks", new JsonArray((JsonNode?)null))))
            {
                gone.Machine.Bus.DiskInterface.Should().NotBeNull("a place whose disk is gone keeps its drive");
            }

            Action refused = () => Launch(folder, ("disks", new JsonArray(first)), ("diskController", false));
            refused.Should().Throw<ArgumentException>().WithMessage("disks go in the disk interface's drives*");
            Action named = () => Launch(folder, ("diskController", "diskII"));
            named.Should().Throw<ArgumentException>().WithMessage("diskController is true or false on the MSX.");
            Action third = () => Launch(folder, ("disks", new JsonArray(first, null, second)));
            third.Should().Throw<ArgumentException>().WithMessage("The disk interface has 2 drives.");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A tape says what BASIC wrote on it, and a file that isn't an MSX's tape says nothing.
    /// </summary>
    [TestMethod]
    public void TapesTellTheirFirstFile()
    {
        MsxTapeFiles.First(BasicTape()).Should().Be(MsxTapeFile.Basic);
        MsxTapeFiles.First(TextTape()).Should().Be(MsxTapeFile.Text);
        MsxTapeFiles.First(Block(Enumerable.Repeat((byte)0xD0, 10))).Should().Be(MsxTapeFile.Memory);
        MsxTapeFiles.First(Block(data: [1, .. new byte[9]])).Should().BeNull();
        MsxTapeFiles.First(Block(data: [0xD3])).Should().BeNull("it is cut short");
        MsxTapeFiles.IsTape("FUJI"u8).Should().BeFalse();
    }

    /// <summary>
    ///  The Desktop types what loads a tape by its first file, with the function keys' line below the prompt, and BASIC
    ///  loads and runs it.
    /// </summary>
    /// <param name="text">Whether the program is text, as <c>SAVE</c> writes, and not <c>CSAVE</c>'s.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void TheDesktopTypesATapesCommand(bool text)
    {
        MsxRoms roms = MsxMameTraces.LoadRoms();
        string tape = Path.Join(Path.GetTempPath(), $"{Path.GetRandomFileName()}.cas");
        File.WriteAllBytes(tape, text ? TextTape() : BasicTape());
        try
        {
            using MsxDebugTarget target = new(new(roms, Tms9918Model.Tms9918A));
            target.DeviceAction(target.Machine.Bus.CassetteDrive, "insert", new() { ["path"] = tape });
            StartFileChoice choice = StartFile.Best(tape) ?? throw new AssertFailedException("No machine.");
            choice.Machine.Id.Should().Be("msx");
            LoadScript script = LoadScript.For(choice.Machine, choice.Kind, tape) ?? throw new AssertFailedException("No script.");
            script.Command.Should().Be(text ? "RUN\"CAS:\"" : "CLOAD");
            LoadTyping typing = new(script);
            string screen = "";
            for (int tenth = 0; tenth < 400 && !(typing.Done && screen.Contains("\n HELLO", StringComparison.Ordinal)); tenth++)
            {
                target.Boot(0.1);
                screen = string.Join('\n', target.ReadTextSurface("visibleText")?.Rows.Select(line => line.TrimEnd()) ?? []);
                if (typing.Next(screen) is { } typed)
                {
                    foreach (char character in typed) { target.Key(character).Should().BeTrue(); }
                }
            }

            typing.Done.Should().BeTrue(screen);
            screen.Should().Contain("\n HELLO");
        }
        finally
        {
            File.Delete(tape);
        }
    }

    /// <summary>
    ///  A launch names a cartridge's board, and keeps its RAM in a file, which only that cartridge uses.
    /// </summary>
    [TestMethod]
    public void CartridgeBoardAndRam()
    {
        string folder = RomFolder();
        try
        {
            string game = Path.Join(folder, "game.rom");
            File.WriteAllBytes(game, new byte[0x20000]);
            string other = Path.Join(folder, "other.rom");
            File.WriteAllBytes(other, [1, .. new byte[0x1FFFF]]);
            string ram = Path.Join(folder, "game.ram");
            (string, JsonNode)[] options =
                [("cartridge", game), ("cartridgeBoard", "ascii8-ram"), ("cartridgeRam", ram)];

            using (MsxDebugTarget target = Launch(folder, options))
            {
                ICartridgeSlot<MsxCartridge> slot = target.Machine.Bus.CartridgeSlot;
                slot.Board.Should().Be("ascii8-ram");
                Hardware(target, "cartridge").Should().Be("game.rom (ascii8-ram, banks 0 0 0 0)");
                Hardware(target, "cartridgeRam").Should().Be(ram);
                target.Machine.Bus.Cartridge?.Ram.Fill(0x55);
                target.DeviceAction(slot, "insert", new() { ["path"] = other });
                File.ReadAllBytes(ram).Should().HaveCount(0x2000).And.OnlyContain(value => value == 0x55);
                slot.Board.Should().Be("ascii16", "its program writes nowhere");
                target.SaveRecordings();
                target.DeviceAction(slot, "insert", new() { ["path"] = game });
                slot.Board.Should().Be("ascii8-ram");
                target.Machine.Bus.Cartridge?.Ram[0].Should().Be(0x55);
                target.DeviceAction(slot, "eject", []);
                byte[] saved = File.ReadAllBytes(ram);
                File.WriteAllBytes(ram, [1]);
                Action unreadable = () => target.DeviceAction(slot, "insert", new() { ["path"] = game });
                unreadable.Should().Throw<ArgumentException>().WithMessage("*has 1 bytes*");
                target.SaveRecordings();
                File.ReadAllBytes(ram).Should().Equal(1);
                slot.Cartridge.Should().BeNull();
                File.WriteAllBytes(ram, saved);
                target.DeviceAction(slot, "insert", new() { ["path"] = game });
                target.Machine.Bus.Cartridge?.Ram[0].Should().Be(0x55);
                target.Machine.Bus.Cartridge?.Ram.Fill(0x66);
                target.CheckpointRecordings();
            }

            using (MsxDebugTarget target = Launch(folder, options))
            {
                target.Machine.Bus.Cartridge?.Ram[0x1FFF].Should().Be(0x66);
            }

            Action wrong = () => Launch(folder, ("cartridge", game), ("cartridgeBoard", "other"));
            wrong.Should().Throw<ArgumentException>().WithMessage("cartridgeBoard is auto or one of*r-type, not other.");
            Action none = () => Launch(folder, ("cartridge", game), ("cartridgeRam", ram));
            none.Should().Throw<ArgumentException>().WithMessage("*board, ascii16, has none*");
            Action empty = () => Launch(folder, ("cartridgeRam", ram));
            empty.Should().Throw<ArgumentException>().WithMessage("*no cartridge.");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A restored session whose slot has another cartridge, or none, keeps the launch's board and RAM file for the
    ///  launch's own, for when it comes back.
    /// </summary>
    [TestMethod]
    public void RestoredCartridgeKeepsItsBoardAndRam()
    {
        string folder = RomFolder();
        try
        {
            string game = Path.Join(folder, "game.rom");
            string other = Path.Join(folder, "other.rom");
            File.WriteAllBytes(game, new byte[0x20000]);
            File.WriteAllBytes(other, [2]);
            string ram = Path.Join(folder, "game.ram");
            File.WriteAllBytes(ram, [.. Enumerable.Repeat((byte)0x55, 0x2000)]);
            JsonObject launch = new()
            {
                ["machine"] = "msx",
                ["cartridge"] = game,
                ["cartridgeBoard"] = "ascii8-ram",
                ["cartridgeRam"] = ram,
                ["romDirectory"] = folder,
                ["sound"] = "off",
                ["controllers"] = false
            };

            LaunchMedia.WithSaved(launch, Saved(game)).ContainsKey(LaunchMedia.LaunchCartridge).Should().BeFalse();
            foreach (string? saved in (string?[])[other, null])
            {
                JsonObject restored = LaunchMedia.WithSaved(launch, Saved(saved));
                ((string?)restored["cartridge"]).Should().Be(saved);
                using MsxDebugTarget target = MsxDebugTarget.Launch(restored);
                ICartridgeSlot<MsxCartridge> slot = target.Machine.Bus.CartridgeSlot;
                slot.Board.Should().Be(saved is null ? null : "standard");
                target.SaveRecordings();
                target.DeviceAction(slot, "insert", new() { ["path"] = game });
                slot.Board.Should().Be("ascii8-ram");
                target.Machine.Bus.Cartridge?.Ram[0].Should().Be(0x55);
                using MsxDebugTarget again = MsxDebugTarget.Launch(LaunchMedia.WithSaved(restored, Saved(game)));
                again.Machine.Bus.CartridgeSlot.Board.Should().Be("ascii8-ram");
                again.Machine.Bus.Cartridge?.Ram[0].Should().Be(0x55);
            }

            File.Delete(game);
            List<string> problems = [];
            JsonObject without = MachineCatalog.WithoutGoneMedia(LaunchMedia.WithSaved(launch, Saved(game)), problems);
            problems.Should().ContainSingle();
            using MsxDebugTarget empty = MsxDebugTarget.Launch(without);
            empty.Machine.Bus.Cartridge.Should().BeNull();
            launch.Remove("cartridge");
            launch.Remove("cartridgeRam");
            LaunchMedia.WithSaved(launch, Saved(other)).ContainsKey("cartridgeBoard").Should().BeFalse();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        static JsonObject Saved(string? path) => new()
        {
            ["media"] = new JsonObject
            {
                ["cartridge"] = path is null ? null : new JsonObject { ["path"] = path }
            }
        };
    }

    private static string Hardware(MsxDebugTarget target, string id) =>
        target.Hardware().Single(row => row.Id == id).Value;

    /// <summary>
    ///  Makes a folder with a ROM that only loops, where MAME's is looked for.
    /// </summary>
    /// <returns>The folder, for the caller to delete.</returns>
    internal static string RomFolder()
    {
        string folder = Path.Join(Path.GetTempPath(), Path.GetRandomFileName());
        Directory.CreateDirectory(Path.Join(folder, "svi728"));
        byte[] bios = new byte[MsxRoms.BiosSize];
        bios[0] = 0x18;
        bios[1] = 0xFE;
        File.WriteAllBytes(Path.Join(folder, "svi728", BiosName), bios);
        return folder;
    }

    /// <summary>
    ///  Puts a stand-in for the disk interface's ROM where MAME's is looked for.
    /// </summary>
    /// <param name="folder">The folder that holds the machine's ROM.</param>
    internal static void WriteDiskRom(string folder)
    {
        string set = Directory.CreateDirectory(Path.Join(folder, "fscf351")).FullName;
        File.WriteAllBytes(Path.Join(set, "fs_cf351.rom"), new byte[MsxDiskInterface.RomSize]);
    }

    private static MsxDebugTarget Launch() => LaunchWith(new() { ["controllers"] = false });

    /// <summary>
    ///  Launches the machine on the ROM that only loops.
    /// </summary>
    /// <param name="args">The launch's other arguments.</param>
    /// <returns>The target.</returns>
    internal static MsxDebugTarget LaunchWith(JsonObject args)
    {
        string folder = RomFolder();
        try
        {
            args["romDirectory"] = folder;
            return MsxDebugTarget.Launch(args);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    private static MsxDebugTarget Launch(string folder, params (string Name, JsonNode Value)[] options)
    {
        JsonObject args = new() { ["romDirectory"] = folder, ["controllers"] = false };
        foreach ((string name, JsonNode value) in options) { args[name] = value.DeepClone(); }
        return MsxDebugTarget.Launch(args);
    }

    private static byte[] Block(IEnumerable<byte> data) => [0x1F, 0xA6, 0xDE, 0xBA, 0xCC, 0x13, 0x7D, 0x74, .. data];

    // 10 PRINT "HELLO" as CSAVE writes it: the name's block, then the program from $8001 with a line's link, number,
    // PRINT's token and text, the zero link, and zeros to the end. Blocks start at multiples of eight.
    private static byte[] BasicTape()
    {
        byte[] line = [0x0F, 0x80, 10, 0, 0x91, .. "\"HELLO\""u8, 0];
        return
        [
            .. Aligned(Block([.. Enumerable.Repeat((byte)0xD3, 10), .. "HELLO "u8])),
            .. Aligned(Block([.. line, 0, 0, .. new byte[7]]))
        ];
    }

    // The same as text, in a block of 256 bytes with control-Z after the last line.
    private static byte[] TextTape()
    {
        byte[] text = new byte[256];
        text.AsSpan().Fill(0x1A);
        "10 PRINT \"HELLO\"\r\n"u8.CopyTo(text);
        return
        [
            .. Aligned(Block([.. Enumerable.Repeat((byte)0xEA, 10), .. "HELLO "u8])),
            .. Block(text)
        ];
    }

    private static byte[] Aligned(byte[] block) => [.. block, .. new byte[-block.Length & 7]];
}
