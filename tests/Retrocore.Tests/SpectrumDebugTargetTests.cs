// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Desktop;
using Retrocore.Hosting;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Spectrum;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The ZX Spectrum under the debugger: its launch from a folder holding the ROM, its cartridge, tapes, snapshots,
///  joysticks and programs. A ROM that only loops stands in for Sinclair's, but in the test that loads a tape in BASIC.
/// </summary>
[TestClass]
public sealed class SpectrumDebugTargetTests
{
    private const string RomName = "spectrum.rom";

    /// <summary>
    ///  The launch loads the ROM from the folder or its <c>spectrum</c> folder, the cartridge and the tape, and lists
    ///  its hardware; an option it doesn't know, and a folder without the ROM, are refused.
    /// </summary>
    [TestMethod]
    public void LaunchLoadsTheRomCartridgeAndTape()
    {
        string folder = RomFolder();
        try
        {
            string game = Path.Join(folder, "game.rom");
            File.WriteAllBytes(game, [0xF3, 0xC3, .. new byte[0x3FFE]]);
            string tape = Path.Join(folder, "game.tap");
            File.WriteAllBytes(tape, BasicTape());
            using (SpectrumDebugTarget target = Launch(folder, ("cartridge", game), ("cassette", tape)))
            {
                target.Peek(0x0001).Should().Be(0xC3, "the cartridge's ROM is in place of the Spectrum's");
                target.ThreadName.Should().Be("Spectrum Z80");
                target.DefaultLoadAddress.Should().Be(0x8000);
                target.VideoSize.Should().Be((352, 296));
                target.Hardware().Select(row => row.Id).Should().Equal(
                    "model", "rom", "memory", "cartridge", "cassette", "snapshot", "video", "sound", "joysticks");

                Hardware(target, "cartridge").Should().Be("game.rom");
                Hardware(target, "cassette").Should().Be("game.tap");
                Hardware(target, "joysticks").Should().StartWith("Kempston");
                target.Hardware()[0].Name.Should().Be("ZX Spectrum 48K");
                target.Accelerated.Should().BeFalse("nothing listens to the tape");
                JsonObject state = target.DisplayState(running: false);
                ((string?)state["machine"]).Should().Be("spectrum");
                ((string?)state["sound"]).Should().Be("speaker");
            }

            using (SpectrumDebugTarget small = Launch(folder, ("model", "16k"), ("sound", "off")))
            {
                small.Hardware()[0].Name.Should().Be("ZX Spectrum 16K");
                small.DefaultLoadAddress.Should().Be(0x6000);
                Action high = () => small.Load(0x8000, [1]);
                high.Should().Throw<ArgumentException>().WithMessage("A program goes in RAM, $5B00-$7FFF; it is at $8000-$8000.*");
                ((string?)small.DisplayState(running: false)["sound"]).Should().Be("off");
            }

            Action model = () => Launch(folder, ("model", "ql"));
            model.Should().Throw<ArgumentException>().WithMessage("model must be 48k or 16k, not ql.");
            Action joystick = () => Launch(folder, ("joystickInterface", "atari"));
            joystick.Should().Throw<ArgumentException>().WithMessage("joystickInterface must be * not atari.");

            Directory.Delete(Path.Join(folder, "spectrum"), recursive: true);
            JsonObject args = new() { ["romDirectory"] = folder };
            SpectrumDebugTarget.MissingRoms(args).Should().Contain(RomName);
            File.WriteAllBytes(Path.Join(folder, RomName), Rom());
            SpectrumDebugTarget.MissingRoms(args).Should().BeNull("the ROM may be in the folder itself");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A program goes in RAM after the screen, and one anywhere else is refused.
    /// </summary>
    [TestMethod]
    public void ProgramsLoadInRam()
    {
        using SpectrumDebugTarget target = Launch();
        target.Load(0x8000, [0x3E, 0x05]);
        target.Peek(0x8000).Should().Be(0x3E);
        target.Load(0xFFFF, [7]);
        target.Peek(0xFFFF).Should().Be(7);
        foreach ((int address, byte[] bytes) in (ReadOnlySpan<(int, byte[])>)[(0, [1]), (0x5AFF, [1, 2]), (0xFFFF, [1, 2])])
        {
            Action load = () => target.Load(address, bytes);
            load.Should().Throw<ArgumentException>();
        }
    }

    /// <summary>
    ///  A launch goes on from a snapshot, on the RAM and registers it has.
    /// </summary>
    [TestMethod]
    public void LaunchStartsFromASnapshot()
    {
        string folder = RomFolder();
        try
        {
            // A .sna file's registers, with SP at $8000, where the address to go on at is, and the RAM.
            byte[] file = new byte[27 + 0xC000];
            file[24] = 0x80;
            file[26] = 5;
            file[27 + 0x4000] = 0x34;
            file[28 + 0x4000] = 0x92;
            string snapshot = Path.Join(folder, "game.sna");
            File.WriteAllBytes(snapshot, file);
            using SpectrumDebugTarget target = Launch(folder, ("executable", snapshot));
            target.Machine.Processor.Registers.PC.Should().Be(0x9234);
            target.Machine.Bus.Ula.Border.Should().Be(5);
            Hardware(target, "snapshot").Should().Be("game.sna");

            string game = Path.Join(folder, "game.rom");
            File.WriteAllBytes(game, [1, .. new byte[0x3FFF]]);
            using SpectrumDebugTarget both = Launch(folder, ("executable", snapshot), ("cartridge", game));
            both.Peek(0).Should().Be(0xF3, "the snapshot goes on with the Spectrum's ROM");
            both.Machine.Bus.CartridgeSlot.ResetRequired.Should().BeTrue();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  <c>retro/joystick</c> holds the Sinclair interface's two joysticks by port, and either button fires.
    /// </summary>
    [TestMethod]
    public void JoystickHoldsTheSwitches()
    {
        string folder = RomFolder();
        try
        {
            using SpectrumDebugTarget target = Launch(folder, ("joystickInterface", "sinclair"));
            Func<JsonObject, JsonObject> joystick = target.Requests["retro/joystick"];
            joystick(new() { ["port"] = 1, ["up"] = true, ["fire"] = true });
            SpectrumBus bus = target.Machine.Bus;
            bus.Joystick(0).Should().Be(SpectrumJoystick.Up | SpectrumJoystick.Fire);
            bus.Joystick(1).Should().Be(SpectrumJoystick.None);
            joystick(new() { ["port"] = 2, ["left"] = true, ["fire2"] = true });
            bus.Joystick(1).Should().Be(SpectrumJoystick.Left | SpectrumJoystick.Fire);
            Hardware(target, "joysticks").Should().Contain("joystick 1 up, fire").And.EndWith("joystick 2 left, fire");
            joystick(new() { ["port"] = 1 });
            bus.Joystick(0).Should().Be(SpectrumJoystick.None);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A block instruction with a prefix that does nothing, in the RAM the ULA shares, is one the debugger can run: the
    ///  ULA's holds make it longer than most CPUs' longest.
    /// </summary>
    [TestMethod]
    public void HeldBlockInstructionFitsTheDebuggersSteps()
    {
        using SpectrumDebugTarget target = LaunchWith([]);

        // LD HL,$4000; LD BC,3; a prefix and CPIR; JR to the start.
        target.Load(0x6000, [0x21, 0x00, 0x40, 0x01, 0x03, 0x00, 0xDD, 0xED, 0xB1, 0x18, 0xF5]);
        target.ProgramCounter = 0x6000;
        int longest = 0;
        for (int total = 0, steps = 0; total < 3 * 69888; total++)
        {
            target.StepCycle();
            steps++;
            if (target.IsInstructionBoundary)
            {
                longest = Math.Max(longest, steps);
                steps = 0;
            }
        }

        longest.Should().BeInRange(65, target.InstructionSteps);
    }

    /// <summary>
    ///  While the machine is off, its joysticks row names the interface, and says when there is none.
    /// </summary>
    /// <param name="option">The launch's <c>joystickInterface</c>.</param>
    /// <param name="value">The row's value.</param>
    /// <param name="count">How many joysticks the interface has.</param>
    [TestMethod]
    [DataRow("none", "no interface", 0)]
    [DataRow("cursor", "Cursor; controllers, read while it runs", 1)]
    [DataRow("sinclair", "Sinclair; controllers, read while it runs", 2)]
    public void OffMachineNamesItsJoystickInterface(string option, string value, int count)
    {
        JsonObject args = new()
        {
            ["controllers"] = false,
            ["joystickInterface"] = option
        };

        using SpectrumDebugTarget target = LaunchWith(args);
        target.Joysticks.Should().Be(count);
        OffMachine.Off(target.Hardware(), new() { ["machine"] = "spectrum" })
            .Single(row => row.Id == "joysticks").Value.Should().Be(value);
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
            using SpectrumDebugTarget target = Launch(folder);
            string game = Path.Join(folder, "game.rom");
            File.WriteAllBytes(game, [1, .. new byte[0x3FFF]]);
            CartridgeSlot<SpectrumCartridge> slot = target.Machine.Bus.CartridgeSlot;
            target.DeviceAction(slot, "insert", new() { ["path"] = game });
            Hardware(target, "cartridge").Should().Be("game.rom");
            target.Peek(0).Should().Be(0xF3, "it takes the ROM's place at the next reset");
            target.Machine.Reset();
            target.Peek(0).Should().Be(1);
            target.DeviceAction(slot, "eject", []);
            slot.Cartridge.Should().BeNull();

            SpectrumCassetteDrive drive = target.Machine.Bus.CassetteDrive;
            string tape = Path.Join(folder, "tape.tap");
            File.WriteAllBytes(tape, BasicTape());
            target.DeviceAction(drive, "insert", new() { ["path"] = tape });
            drive.Media?.Label.Should().Be(tape);
            drive.Media?.Format.Should().Be("TAP");
            string bad = Path.Join(folder, "bad.tzx");
            File.WriteAllBytes(bad, [1, 2, 3]);
            Action damaged = () => target.DeviceAction(drive, "insert", new() { ["path"] = bad });
            damaged.Should().Throw<InvalidDataException>();
            drive.Media?.Label.Should().Be(tape, "a tape that can't be read leaves the one that is in");

            foreach (string format in (string[])["tzx", "tap"])
            {
                string blank = Path.Join(folder, $"blank.{format}");
                target.DeviceAction(drive, "record", new() { ["path"] = blank });
                drive.Media?.Label.Should().Be(blank);
                drive.Media?.Format.Should().Be(format.ToUpperInvariant());
                File.Exists(blank).Should().BeTrue();
            }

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
    ///  The Desktop types <c>LOAD ""</c> once the ROM's copyright line shows, and BASIC loads the tape, whose program
    ///  starts itself; the machine runs as fast as it can while the tape moves.
    /// </summary>
    [TestMethod]
    public void TheDesktopTypesATapesCommand()
    {
        SpectrumRoms roms = SpectrumMameTraces.LoadRomsOrSkip();
        string tape = Path.Join(Path.GetTempPath(), $"{Path.GetRandomFileName()}.tap");
        File.WriteAllBytes(tape, BasicTape());
        try
        {
            using SpectrumDebugTarget target = new(new(SpectrumModel.Spectrum48K, roms));
            target.DeviceAction(target.Machine.Bus.CassetteDrive, "insert", new() { ["path"] = tape });
            StartFileChoice choice = StartFile.Best(tape) ?? throw new AssertFailedException("No machine.");
            choice.Machine.Id.Should().Be("spectrum");
            LoadTyping typing = new(LoadScript.For(choice.Machine, choice.Kind, tape) ?? throw new AssertFailedException("No script."));
            string screen = "";
            bool accelerated = false;
            for (int tenth = 0; tenth < 300 && !(typing.Done && screen.Contains("\nHELLO", StringComparison.Ordinal)); tenth++)
            {
                target.Boot(0.1);
                accelerated |= target.Accelerated;
                screen = string.Join('\n', target.ReadTextSurface("visibleText")?.Rows.Select(line => line.TrimEnd()) ?? []);
                if (typing.Next(screen) is { } typed)
                {
                    foreach (char character in typed) { target.Key(character).Should().BeTrue(); }
                }
            }

            typing.Done.Should().BeTrue(screen);
            screen.Should().Contain("\nHELLO").And.EndWith("0 OK, 10:1");
            accelerated.Should().BeTrue();
        }
        finally
        {
            File.Delete(tape);
        }
    }

    /// <summary>
    ///  Launches the machine on a ROM that loops.
    /// </summary>
    /// <param name="args">The launch's arguments, to which the ROM's folder is added.</param>
    /// <returns>The target.</returns>
    internal static SpectrumDebugTarget LaunchWith(JsonObject args)
    {
        string folder = RomFolder();
        try
        {
            args["romDirectory"] = folder;
            return SpectrumDebugTarget.Launch(args);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Makes a folder with a ROM that loops, in its set's folder.
    /// </summary>
    /// <returns>The folder, for the caller to delete.</returns>
    internal static string RomFolder()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-spectrum-").FullName;
        string set = Directory.CreateDirectory(Path.Join(folder, "spectrum")).FullName;
        File.WriteAllBytes(Path.Join(set, RomName), Rom());
        return folder;
    }

    /// <summary>
    ///  Makes a tape of the program <c>10 PRINT "HELLO"</c>, which starts at its line 10.
    /// </summary>
    /// <returns>The <c>.tap</c> file.</returns>
    internal static byte[] BasicTape()
    {
        byte[] program = [0, 10, 9, 0, 0xF5, .. "\"HELLO\""u8, 13];
        byte length = (byte)program.Length;
        return [.. Block(0, [0, .. "HELLO     "u8, length, 0, 10, 0, length, 0]), .. Block(0xFF, program)];

        static byte[] Block(byte flag, byte[] data)
        {
            byte parity = data.Aggregate(flag, (sum, value) => (byte)(sum ^ value));
            return [(byte)(data.Length + 2), 0, flag, .. data, parity];
        }
    }

    // DI, then JR to itself.
    private static byte[] Rom() => [0xF3, 0x18, 0xFE, .. new byte[SpectrumBus.PageSize - 3]];

    private static string Hardware(SpectrumDebugTarget target, string id) =>
        target.Hardware().Single(row => row.Id == id).Value;

    private static SpectrumDebugTarget Launch() => LaunchWith(new() { ["controllers"] = false });

    private static SpectrumDebugTarget Launch(string folder, params (string Option, JsonNode Value)[] options)
    {
        JsonObject args = new() { ["romDirectory"] = folder, ["controllers"] = false };
        foreach ((string option, JsonNode value) in options) { args[option] = value.DeepClone(); }
        return SpectrumDebugTarget.Launch(args);
    }
}
