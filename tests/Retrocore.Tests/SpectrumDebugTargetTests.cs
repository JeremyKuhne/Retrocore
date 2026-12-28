// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Desktop;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Spectrum;
using Retrocore.Media.Floppy;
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
                    "model", "rom", "memory", "cartridge", "cassette", "snapshot", "video", "sound", "joysticks", "printer");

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
            model.Should().Throw<ArgumentException>().WithMessage("model must be 48k, 16k, 128k, plus2, plus2a or plus3, not ql.");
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
    ///  A 128 and a +2 have their own ROMs, memory and sound, the +2 its joystick ports, and both run a 48K machine's
    ///  snapshot too. A 128's asks for one of them.
    /// </summary>
    [TestMethod]
    public void The128AndPlus2Launch()
    {
        string folder = RomFolder();
        try
        {
            using (SpectrumDebugTarget target = Launch(folder, ("model", "128k")))
            {
                target.Hardware()[0].Name.Should().Be("ZX Spectrum 128");
                Hardware(target, "memory").Should().Be("128 KB of RAM; page 0 at $C000, ROM 0, the screen in page 5");
                Hardware(target, "sound").Should().Be("Loudspeaker and AY-3-8912");
                Hardware(target, "joysticks").Should().StartWith("Kempston");
                target.Machine.Bus.Out(0x7FFD, 0x3B);
                Hardware(target, "memory").Should().EndWith("page 3 at $C000, ROM 1, the screen in page 7, locked");
            }

            string snapshot = Path.Join(folder, "game.sna");
            byte[] file = SpectrumInstructionProgram.CreateSnapshot(0x3F);
            File.WriteAllBytes(snapshot, file);
            using (SpectrumDebugTarget target = Launch(folder, ("model", "plus2"), ("executable", snapshot)))
            {
                target.Hardware()[0].Name.Should().Be("ZX Spectrum +2");
                Hardware(target, "joysticks").Should().StartWith("Sinclair");
                Hardware(target, "memory").Should().EndWith("ROM 1, the screen in page 5, locked");
            }

            File.WriteAllBytes(snapshot, SpectrumInstructionProgram.To128(file, bank: 0x10));
            StartFile.Best(snapshot)?.Machine.Id.Should().Be("spectrum128");
            using (SpectrumDebugTarget target = Launch(folder, ("model", "128k"), ("executable", snapshot)))
            {
                target.Machine.Bus.BankRegister.Should().Be(0x10);
            }

            Action small = () => Launch(folder, ("executable", snapshot));
            small.Should().Throw<ArgumentException>().WithMessage("*launch it with model 128k or a later one.");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A +2A and a +3 have four ROMs and a printer port, and the +3 its drives; neither takes a cartridge, and their
    ///  snapshot is no other model's.
    /// </summary>
    [TestMethod]
    public void ThePlus2AAndPlus3Launch()
    {
        string folder = RomFolder();
        try
        {
            using (SpectrumDebugTarget target = Launch(folder, ("model", "plus2a"), ("printer", "mx80")))
            {
                target.Hardware().Select(row => row.Id).Should().Equal(
                    "model", "rom", "memory", "cassette", "snapshot", "video", "sound", "joysticks", "printer");

                target.Hardware()[0].Name.Should().Be("ZX Spectrum +2A");
                Hardware(target, "rom").Should().Be("+3 BASIC, +3DOS and 48 BASIC (64K)");
                Hardware(target, "joysticks").Should().StartWith("Sinclair");
                Hardware(target, "printer").Should().Contain("MX-80");
                SpectrumBus bus = target.Machine.Bus;
                for (int rom = 0; rom < 4; rom++)
                {
                    bus.Out(0x7FFD, (byte)((rom & 1) << 4));
                    bus.Out(0x1FFD, (byte)((rom & 2) << 1));
                    target.Peek(3).Should().Be((byte)rom, "each half of a chip is a ROM");
                    Hardware(target, "memory").Should().Contain($"ROM {rom}, the screen in page 5");
                }

                bus.Out(0x1FFD, 0x07);
                Hardware(target, "memory").Should().Be("128 KB of RAM; pages 4, 7, 6, 3 from $0000, the screen in page 5");
            }

            string disk = Path.Join(folder, "game.ipf");
            File.WriteAllBytes(disk, IpfFormatTests.Disk(platform: 5));
            StartFile.Best(disk)?.Machine.Id.Should().Be("spectrumplus3");
            using (SpectrumDebugTarget target = Launch(folder, ("model", "plus3"), ("disks", new JsonArray(null, disk))))
            {
                target.Hardware()[0].Name.Should().Be("ZX Spectrum +3");
                Hardware(target, "disks").Should().Be("A: empty, B: game.ipf");
                FloppyDrive drive = target.Machine.Bus.Drives[0];
                target.DeviceAction(drive, "insert", new() { ["path"] = disk });
                drive.Media?.Format.Should().Be("IPF");
                target.DeviceAction(drive, "writeProtect", new() { ["writeProtected"] = true });
                (drive.Media?.WriteProtected).Should().BeTrue();

                // A .dsk is saved as an extended CPC one, and goes in again.
                string saved = Path.Join(folder, "saved.dsk");
                MediaActions.Device(drive, "save", new() { ["path"] = saved, ["acceptLosses"] = true });
                CpcDskFormat.IsImage(File.ReadAllBytes(saved)).Should().BeTrue();
                target.DeviceAction(drive, "insert", new() { ["path"] = saved });
                drive.Media?.Format.Should().Be("EDSK");
                StartFile.Best(saved)?.Machine.Id.Should().Be("spectrumplus3");
                target.DeviceAction(drive, "eject", []);
                Hardware(target, "disks").Should().StartWith("A: empty");
            }

            string game = Path.Join(folder, "game.rom");
            File.WriteAllBytes(game, new byte[0x4000]);
            Refused("*don't work on a Spectrum +2A or +3.", ("model", "plus3"), ("cartridge", game));
            Refused("*set model to plus3.", ("model", "plus2a"), ("disks", new JsonArray(disk)));
            Refused("*has 2 drives.", ("model", "plus3"), ("disks", new JsonArray(disk, disk, disk)));
            Refused("*cannot be loaded: *", ("model", "plus3"), ("disks", new JsonArray(game)));
            Refused("*set model to plus2a or plus3, or printer to zxprinter.", ("model", "plus2"), ("printer", "mx80"));

            string snapshot = Path.Join(folder, "game.z80");
            File.WriteAllBytes(snapshot, SpectrumPlus3Tests.SnapshotFile(hardware: 7, extra: 55, second: 0x04));
            StartFile.Best(snapshot)?.Machine.Id.Should().Be("spectrumplus3");
            Refused("*launch it with model plus2a or plus3.", ("model", "128k"), ("executable", snapshot));
            using (SpectrumDebugTarget target = Launch(folder, ("model", "plus2a"), ("executable", snapshot)))
            {
                target.Machine.Bus.SecondBankRegister.Should().Be(0x04);
            }
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        void Refused(string message, params (string Option, JsonNode Value)[] options)
        {
            Action launch = () => Launch(folder, options);
            launch.Should().Throw<ArgumentException>().WithMessage(message);
        }
    }

    /// <summary>
    ///  A program loads on a 128 as BASIC's USR would find it, not with the menu's ROM, page and stack in place, and
    ///  the frame's interrupt goes on. The menu may be in the middle of an interrupt, which runs in the other ROM.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="interrupted">Whether the menu is stopped in its interrupt.</param>
    [TestMethod]
    [DataRow(SpectrumModel.Spectrum128, false)]
    [DataRow(SpectrumModel.Spectrum128, true)]
    [DataRow(SpectrumModel.Plus2, false)]
    [DataRow(SpectrumModel.Plus2, true)]
    [DataRow(SpectrumModel.Plus2A, false)]
    [DataRow(SpectrumModel.Plus3, false)]
    [DataRow(SpectrumModel.Plus3, true)]
    public void AProgramLeavesThe128sMenu(SpectrumModel model, bool interrupted)
    {
        using SpectrumDebugTarget target = new(new(model, SpectrumMameTraces.LoadRoms(model)));

        target.LeaveMenu();
        target.Machine.Clock.Should().Be(0, "the ROM hasn't run");

        // A program can be put in the ROM's place as it starts, too.
        for (int tenth = 0; tenth < 12; tenth++)
        {
            target.Boot(0.1);
            target.LeaveMenu();
            target.Machine.Processor.IsInstructionBoundary.Should().BeTrue();
        }

        target.Machine.Reset();
        target.Boot(3);
        (target.ReadTextSurface("visibleText")?.Rows).Should().Contain(row => row.Contains("Loader"));
        SpectrumMachine machine = target.Machine;
        SpectrumMemoryArea basic = model >= SpectrumModel.Plus2A ? SpectrumMemoryArea.Rom3 : SpectrumMemoryArea.Rom1;
        while (interrupted && machine.Bus.AreaAt(0) != basic) { target.StepCycle(); }
        target.LeaveMenu();
        machine.Bus.AreaAt(0).Should().Be(basic);
        machine.Bus.AreaAt(0xC000).Should().Be(SpectrumMemoryArea.Ram);
        machine.Processor.Registers.SP.Should().Be(0xFF58);
        machine.Processor.Registers.Iff1.Should().BeTrue();

        // LD A,2; CALL $1601, which opens the screen; LD A,"A"; RST $10; JR $.
        target.Load(0x8000, [0x3E, 0x02, 0xCD, 0x01, 0x16, 0x3E, 0x41, 0xD7, 0x18, 0xFE]);
        target.ProgramCounter = 0x8000;
        machine.Run(1_000_000);
        machine.Bus.AreaAt(0).Should().Be(basic);
        target.ProgramCounter.Should().BeInRange(0x8008, 0x800A, "the program ends in JR $");
        (target.ReadTextSurface("visibleText")?.Rows).Should().Contain(row => row.Trim() == "A", "it prints after the menu");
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
    ///  The Desktop types <c>LOAD ""</c> once the ROM's copyright line shows, or on a 128 chooses the menu's Tape Loader,
    ///  and BASIC loads the tape, whose program starts itself; the machine runs as fast as it can while the tape moves.
    ///  A +3 with no disk in it tries the drive first, and its report still says so, as MAME's does.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="machine">Its name in the list, or null for the one that the tape's file goes to.</param>
    /// <param name="end">The screen's last line.</param>
    [TestMethod]
    [DataRow(SpectrumModel.Spectrum48K, null, "0 OK, 10:1")]
    [DataRow(SpectrumModel.Spectrum128, "spectrum128", "0 OK, 10:1")]
    [DataRow(SpectrumModel.Plus2, "spectrumplus2", "0 OK, 10:1")]
    [DataRow(SpectrumModel.Plus2A, "spectrumplus2a", "0 OK, 10:1")]
    [DataRow(SpectrumModel.Plus3, "spectrumplus3", "Drive not ready, 10:1")]
    public void TheDesktopTypesATapesCommand(SpectrumModel model, string? machine, string end)
    {
        SpectrumRoms roms = SpectrumMameTraces.LoadRoms(model);
        string tape = Path.Join(Path.GetTempPath(), $"{Path.GetRandomFileName()}.tap");
        File.WriteAllBytes(tape, BasicTape());
        try
        {
            using SpectrumDebugTarget target = new(new(model, roms));
            target.DeviceAction(target.Machine.Bus.CassetteDrive, "insert", new() { ["path"] = tape });
            StartFileChoice choice = StartFile.Best(tape) ?? throw new AssertFailedException("No machine.");
            choice.Machine.Id.Should().Be("spectrum");
            CatalogMachine started = machine is null
                ? choice.Machine
                : MachineCatalog.Machines.Single(listed => listed.Id == machine);

            StartupRun typing = new(LoadScript.For(started, choice.Kind, tape) ?? throw new AssertFailedException("No script."));
            string screen = "";
            bool accelerated = false;
            for (int tenth = 0; tenth < 300 && !(typing.Done && screen.EndsWith(end, StringComparison.Ordinal)); tenth++)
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
            screen.Should().Contain("\nHELLO").And.EndWith(end);
            accelerated.Should().BeTrue();
        }
        finally
        {
            File.Delete(tape);
        }
    }

    /// <summary>
    ///  The Desktop, which types a tape's command when the screen asks for it, reads the text of a machine that has
    ///  only a bitmap.
    /// </summary>
    [TestMethod]
    public void TheDesktopReadsTheScreensText()
    {
        string folder = RomFolder();
        try
        {
            using MachineHost host = new(new() { ["machine"] = "spectrum", ["romDirectory"] = folder });
            host.ScreenText().Split('\n').Should().HaveCount(24);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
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
    ///  Makes a folder with each model's ROMs, which loop, in their sets' folders.
    /// </summary>
    /// <returns>The folder, for the caller to delete.</returns>
    internal static string RomFolder()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-spectrum-").FullName;
        string set = Directory.CreateDirectory(Path.Join(folder, "spectrum")).FullName;
        File.WriteAllBytes(Path.Join(set, RomName), Rom());
        foreach ((string other, string prefix) in (ReadOnlySpan<(string, string)>)[("spec128", "zx128"), ("specpls2", "zxp2")])
        {
            string pair = Directory.CreateDirectory(Path.Join(folder, other)).FullName;
            File.WriteAllBytes(Path.Join(pair, $"{prefix}_0.rom"), Rom());
            File.WriteAllBytes(Path.Join(pair, $"{prefix}_1.rom"), Rom());
        }

        foreach (string other in (ReadOnlySpan<string>)["specpl2a", "specpls3"])
        {
            string chips = Directory.CreateDirectory(Path.Join(folder, other)).FullName;
            File.WriteAllBytes(Path.Join(chips, "40092.ic7"), [.. Rom(0), .. Rom(1)]);
            File.WriteAllBytes(Path.Join(chips, "40093.ic8"), [.. Rom(2), .. Rom(3)]);
        }

        string interface1 = Directory.CreateDirectory(Path.Join(folder, "spectrum_intf1")).FullName;
        File.WriteAllBytes(Path.Join(interface1, "if1-2.rom"), new byte[SpectrumInterface1.RomSize]);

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

    // DI, then JR to itself, and the ROM's number.
    private static byte[] Rom(byte number = 0) => [0xF3, 0x18, 0xFE, number, .. new byte[SpectrumBus.PageSize - 4]];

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
