// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Cpc;
using Retrocore.Media.Sinclair;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The Amstrad CPC under the debugger: its launch from a folder holding the ROMs, its tapes, disks, joysticks and
///  programs. ROMs that only loop stand in for Amstrad's, but in the tests that start BASIC.
/// </summary>
[TestClass]
public sealed class CpcDebugTargetTests
{
    private const string DiskRom = "cpcados.rom";

    /// <summary>
    ///  The launch builds each model with its ROMs, from their sets' folders, and lists its hardware. A 464 has drives
    ///  only when it is given the disk interface or a disk.
    /// </summary>
    [TestMethod]
    public void EachModelLaunches()
    {
        string folder = RomFolder();
        try
        {
            string[] tapes = ["model", "rom", "memory", "cassette", "video", "sound", "joysticks", "printer"];
            string[] disks = ["model", "rom", "memory", "disks", "cassette", "video", "sound", "joysticks", "printer"];
            using (CpcDebugTarget target = Launch(folder))
            {
                target.Hardware().Select(row => row.Id).Should().Equal(disks);
                target.Hardware()[0].Name.Should().Be("Amstrad CPC 6128");
                Hardware(target, "rom").Should().Be("Firmware and Locomotive BASIC 1.1 (32K), AMSDOS (16K)");
                Hardware(target, "memory").Should().Be("128 KB of RAM, in arrangement 0");
                target.ThreadName.Should().Be("CPC Z80");
                target.DefaultLoadAddress.Should().Be(0x4000);
                target.VideoSize.Should().Be((768, 544));
                target.Regions.Select(region => region.Name).Should().Equal("Firmware", "RAM block 1", "RAM block 2", "BASIC");
                target.Machine.Bus.Out(0x7F00, 0xC2);
                target.Machine.Bus.Out(0x7F00, 0x8C);
                target.Regions.Select(region => region.Name).Should().Equal(
                    "RAM block 4", "RAM block 5", "RAM block 6", "RAM block 7");

                JsonObject state = target.DisplayState(running: false);
                ((string?)state["machine"]).Should().Be("cpc");
                ((string?)state["sound"]).Should().Be("speaker");
            }

            using (CpcDebugTarget target = Launch(folder, ("model", "664"), ("printer", "mx80")))
            {
                target.Hardware()[0].Name.Should().Be("Amstrad CPC 664");
                Hardware(target, "memory").Should().Be("64 KB of RAM");
                Hardware(target, "printer").Should().Contain("MX-80");
            }

            using (CpcDebugTarget target = Launch(folder, ("model", "464"), ("sound", "off")))
            {
                target.Hardware().Select(row => row.Id).Should().Equal(tapes);
                Hardware(target, "rom").Should().Be("Firmware and Locomotive BASIC 1.0 (32K)");
                Hardware(target, "sound").Should().Be("off");
            }

            using (CpcDebugTarget target = Launch(folder, ("model", "464"), ("diskInterface", true)))
            {
                target.Hardware().Select(row => row.Id).Should().Equal(disks);
            }

            using (CpcDebugTarget target = Launch(folder, ("model", "464"), ("disks", new JsonArray((JsonNode?)null))))
            {
                Hardware(target, "disks").Should().Be("A: empty, B: empty");
            }

            Refused("model must be 464, 664 or 6128, not 128.", ("model", "128"));
            Refused("Only a CPC 464 can be *", ("diskInterface", false));

            JsonObject args = new() { ["romDirectory"] = folder, ["model"] = "464" };
            CpcDebugTarget.MissingRoms(args).Should().BeNull();
            Directory.Delete(Path.Join(folder, "cpc_ddi1"), recursive: true);
            Directory.Delete(Path.Join(folder, "cpc6128"), recursive: true);
            Directory.Delete(Path.Join(folder, "cpc664"), recursive: true);
            CpcDebugTarget.MissingRoms(args).Should().BeNull("it has no disk interface");
            args["diskInterface"] = true;
            args["romDirectory"] = "";
            LaunchRoms.WithFolders(args, [folder]);
            CpcDebugTarget.MissingRoms(args).Should().BeNull("the SDK builds the ROMs");
            args["romDirectory"] = folder;
            CpcDebugTarget.MissingRoms(args).Should().Contain(DiskRom, "a folder that the launch names must have them");
            File.WriteAllBytes(Path.Join(folder, DiskRom), new byte[CpcRoms.RomSize]);
            CpcDebugTarget.MissingRoms(args).Should().BeNull("the ROM may be in the folder itself");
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
    ///  A program goes in RAM, under the ROMs too, and one over the firmware's restarts is refused.
    /// </summary>
    [TestMethod]
    public void ProgramsLoadInRam()
    {
        string folder = RomFolder();
        try
        {
            using CpcDebugTarget target = Launch(folder);
            target.Load(0x4000, [0x3E, 0x05]);
            target.Peek(0x4000).Should().Be(0x3E);
            target.Load(0x0040, [7]);
            target.Load(0xFFFF, [8]);
            target.Machine.Bus.Ram[0x0040].Should().Be(7);
            target.Machine.Bus.Ram[0xFFFF].Should().Be(8);
            foreach ((int address, byte[] bytes) in (ReadOnlySpan<(int, byte[])>)[(0x3F, [1, 2]), (0xFFFF, [1, 2])])
            {
                Action load = () => target.Load(address, bytes);
                load.Should().Throw<ArgumentException>();
            }
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  <c>retro/joystick</c> holds the two joysticks' switches by port: the first button is fire 2, which a joystick
    ///  with one has.
    /// </summary>
    [TestMethod]
    public void JoystickHoldsTheSwitches()
    {
        string folder = RomFolder();
        try
        {
            using CpcDebugTarget target = Launch(folder);
            Func<JsonObject, JsonObject> joystick = target.Requests["retro/joystick"];
            joystick(new() { ["port"] = 1, ["up"] = true, ["fire"] = true });
            joystick(new() { ["port"] = 2, ["left"] = true, ["fire2"] = true });
            CpcKeyboard keyboard = target.Machine.Bus.Keyboard;
            keyboard.Joystick(0).Should().Be(CpcJoystick.Up | CpcJoystick.Fire2);
            keyboard.Joystick(1).Should().Be(CpcJoystick.Left | CpcJoystick.Fire1);
            Hardware(target, "joysticks").Should().Contain("joystick 1 up, fire2").And.EndWith("joystick 2 left, fire1");
            joystick(new() { ["port"] = 1 });
            keyboard.Joystick(0).Should().Be(CpcJoystick.None);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A disk goes in at the launch, and disks and tapes go in and out and are recorded while the machine runs. The
    ///  Desktop starts a CPC with a disk or tape that is one's.
    /// </summary>
    [TestMethod]
    public void MediaChange()
    {
        string folder = RomFolder();
        try
        {
            string disk = Path.Join(folder, "game.dsk");
            File.WriteAllBytes(disk, CpcSoftwareTests.BlankImage());
            StartFile.Best(disk)?.Machine.Id.Should().Be("cpc6128");
            CatalogMachine listed = MachineCatalog.Machines.Single(machine => machine.Id == "cpc464");
            MachineChoice drives = listed.Choices.Single(choice => choice.Option == "diskInterface");
            JsonObject configuration = MachineCatalog.Configuration(listed);
            MachineCatalog.Value(drives, configuration).Should().Be(expected: false);
            configuration["disks"] = new JsonArray(disk);
            MachineCatalog.Value(drives, configuration).Should().Be(expected: true, "a disk brings them");

            // The IBM format's first track has sectors 1 to 8, and a +3's 1 to 9.
            string other = Path.Join(folder, "other.dsk");
            foreach ((int sectors, string machine) in (ReadOnlySpan<(int, string)>)[(8, "cpc6128"), (9, "spectrumplus3")])
            {
                byte[] image = CpcSoftwareTests.BlankImage();
                image[0x100 + 0x15] = (byte)sectors;
                for (int sector = 0; sector < sectors; sector++)
                {
                    image[0x100 + 0x18 + (sector * 8) + 2] = (byte)(sector + 1);
                }

                File.WriteAllBytes(other, image);
                StartFile.Best(other)?.Machine.Id.Should().Be(machine);
            }

            string preserved = Path.Join(folder, "game.ipf");
            File.WriteAllBytes(preserved, IpfFormatTests.Disk(platform: 4));
            StartFile.Best(preserved)?.Machine.Id.Should().Be("cpc6128");
            using CpcDebugTarget target = Launch(folder, ("model", "464"), ("disks", new JsonArray(null, disk)));
            Hardware(target, "disks").Should().Be("A: empty, B: game.dsk");
            FloppyDrive drive = target.Machine.Bus.Drives[0];
            target.DeviceAction(drive, "insert", new() { ["path"] = preserved });
            drive.Media?.Format.Should().Be("IPF");
            target.DeviceAction(drive, "writeProtect", new() { ["writeProtected"] = true });
            (drive.Media?.WriteProtected).Should().BeTrue();
            target.DeviceAction(drive, "eject", []);
            Hardware(target, "disks").Should().StartWith("A: empty");

            CpcCassetteDrive cassette = target.Machine.Bus.CassetteDrive;
            foreach (string format in (string[])["cdt", "tzx"])
            {
                cassette.Info.SaveFormats.Should().Contain(format);
                string blank = Path.Join(folder, $"blank.{format}");
                target.DeviceAction(cassette, "record", new() { ["path"] = blank });
                cassette.Media?.Label.Should().Be(blank);
                cassette.Media?.Format.Should().Be(format.ToUpperInvariant());
                target.DeviceAction(cassette, "insert", new() { ["path"] = blank });
                cassette.Media?.Format.Should().Be(format.ToUpperInvariant());
            }

            string bad = Path.Join(folder, "bad.cdt");
            File.WriteAllBytes(bad, [1, 2, 3]);
            StartFile.Best(bad)?.Machine.Id.Should().Be("cpc464");
            Action damaged = () => target.DeviceAction(cassette, "insert", new() { ["path"] = bad });
            damaged.Should().Throw<InvalidDataException>();
            cassette.Media?.Label.Should().EndWith("blank.tzx", "a tape that can't be read leaves the one that is in");
            target.DeviceAction(cassette, "eject", []);
            cassette.Media.Should().BeNull();

            Refused("disks need the CPC 464's diskInterface.", ("model", "464"), ("diskInterface", false), ("disks", new JsonArray(disk)));
            Refused("*two drives.", ("disks", new JsonArray(disk, disk, disk)));
            Refused("*cannot be loaded: *", ("disks", new JsonArray(bad)));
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
    ///  The firmware leaves BASIC for a program, which finds both ROMs off and the firmware set up, whatever BASIC was
    ///  doing; and the computer restarts when it returns. Before the firmware has started nothing is left.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow(CpcModel.Cpc464)]
    [DataRow(CpcModel.Cpc664)]
    [DataRow(CpcModel.Cpc6128)]
    public void AProgramLeavesBasic(CpcModel model)
    {
        using CpcDebugTarget target = new(new(model, CpcMameTraces.LoadRoms(model)));
        CpcMachine machine = target.Machine;
        target.LeaveBasic();
        machine.Clock.Should().Be(0, "the firmware hasn't run");
        target.Boot(1.5);
        Text(target).Should().Contain("Ready");
        for (int time = 0; time < 5; time++)
        {
            target.Boot(0.0333);
            target.LeaveBasic();
            target.ProgramCounter.Should().Be(0x4000);
            machine.Processor.IsInstructionBoundary.Should().BeTrue();
            machine.Processor.Registers.Iff1.Should().BeTrue();
            machine.Processor.Registers.SP.Should().BeInRange(0xBF00, 0xC000);
            machine.Bus.AreaAt(0).Should().Be(CpcMemoryArea.Ram);
            machine.Bus.AreaAt(0xC000).Should().Be(CpcMemoryArea.Ram);
        }

        // LD A,"A"; CALL TXT OUTPUT; CALL KM WAIT CHAR; RET.
        target.Load(0x4000, [0x3E, 0x41, 0xCD, 0x5A, 0xBB, 0xCD, 0x06, 0xBB, 0xC9]);

        // The firmware's count of interrupts to the next scan of the keyboard starts at 0, so the first scan is 256 later.
        target.Boot(1);
        Text(target).Trim().Should().Be("A");
        target.Key(' ').Should().BeTrue();
        target.Boot(1.5);
        Text(target).Should().Contain("Ready", "the return resets the computer");
    }

    /// <summary>
    ///  The Desktop types what loads a tape once BASIC is ready, with <c>|TAPE</c> before it on a computer with disk
    ///  drives, and presses a key when it is asked to; the machine runs as fast as it can while the tape moves.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="machine">Its name in the list, or null for the one that the tape's file goes to.</param>
    [TestMethod]
    [DataRow(CpcModel.Cpc464, null)]
    [DataRow(CpcModel.Cpc6128, "cpc6128")]
    public void TheDesktopTypesATapesCommands(CpcModel model, string? machine)
    {
        CpcRoms roms = CpcMameTraces.LoadRoms(model);
        CpcMachine recorder = CpcSoftwareTests.Start(CpcModel.Cpc464);
        SpectrumTape recorded = new();
        recorder.Bus.CassetteDrive.Record(recorded, "new.cdt");
        CpcSoftwareTests.Type(recorder, "10 print 6*7\rspeed write 1\rsave\"t\"\r", seconds: 1);
        CpcSoftwareTests.Type(recorder, " ", seconds: 20);
        string tape = Path.Join(Path.GetTempPath(), $"{Path.GetRandomFileName()}.cdt");
        File.WriteAllBytes(tape, new SpectrumTapeCodec(SpectrumTapeCodec.Cdt).Encode(recorded.Snapshot()).Bytes.ToArray());
        try
        {
            using CpcDebugTarget target = new(new(model, roms));
            target.DeviceAction(target.Machine.Bus.CassetteDrive, "insert", new() { ["path"] = tape });
            StartFileChoice choice = StartFile.Best(tape) ?? throw new AssertFailedException("No machine.");
            choice.Machine.Id.Should().Be("cpc464");
            CatalogMachine started = machine is null
                ? choice.Machine
                : MachineCatalog.Machines.Single(listed => listed.Id == machine);

            StartupRun typing = new(LoadScript.For(started, choice.Kind, tape) ?? throw new AssertFailedException("No script."));
            string screen = "";
            bool accelerated = false;
            for (int tenth = 0; tenth < 250 && !(typing.Done && screen.Contains(" 42", StringComparison.Ordinal)); tenth++)
            {
                target.Boot(0.1);
                accelerated |= target.Accelerated;
                screen = Text(target);
                if (typing.Next(screen) is { } typed)
                {
                    foreach (char character in typed) { target.Key(character).Should().BeTrue(); }
                }
            }

            typing.Done.Should().BeTrue(screen);
            screen.Should().Contain("Loading T block 1").And.Contain("\n 42");
            accelerated.Should().BeTrue();
        }
        finally
        {
            File.Delete(tape);
        }
    }

    /// <summary>
    ///  The screen's text is read in each of the modes, in any two pens, and where the firmware has scrolled it to.
    /// </summary>
    /// <param name="mode">The mode.</param>
    /// <param name="columns">Its columns.</param>
    [TestMethod]
    [DataRow(0, 20)]
    [DataRow(1, 40)]
    [DataRow(2, 80)]
    public void TextIsReadFromTheScreen(int mode, int columns)
    {
        CpcMachine machine = CpcSoftwareTests.Start(CpcModel.Cpc464);
        using CpcDebugTarget target = new(machine);
        CpcSoftwareTests.Type(machine, $"mode {mode}:paper 1:pen 0:for i=1 to 30:?i:next:?\"[\u00A3^]\"\r", seconds: 2);
        DebugTextSurface text = target.ReadTextSurface("visibleText") ?? throw new AssertFailedException("No text.");
        text.Columns.Should().Be(columns);
        text.Rows.Should().HaveCount(25);
        text.Rows.Select(row => row.TrimEnd()).Should().ContainInOrder(" 29", " 30", "[\u00A3^]", "Ready");
        target.ReadTextSurface("other").Should().BeNull();
    }

    /// <summary>
    ///  Launches the machine on ROMs that loop.
    /// </summary>
    /// <param name="args">The launch's arguments, to which the ROMs' folder is added.</param>
    /// <returns>The target.</returns>
    internal static CpcDebugTarget LaunchWith(JsonObject args)
    {
        string folder = RomFolder();
        try
        {
            args["romDirectory"] = folder;
            return CpcDebugTarget.Launch(args);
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
        string folder = Directory.CreateTempSubdirectory("retrocore-cpc-").FullName;
        foreach (string set in (ReadOnlySpan<string>)["cpc464", "cpc664", "cpc6128", "cpc_ddi1"])
        {
            string chips = Directory.CreateDirectory(Path.Join(folder, set)).FullName;

            // DI, then JR to itself.
            if (set != "cpc_ddi1")
            {
                File.WriteAllBytes(Path.Join(chips, $"{set}.rom"), [0xF3, 0x18, 0xFE, .. new byte[(2 * CpcRoms.RomSize) - 3]]);
            }

            if (set != "cpc464") { File.WriteAllBytes(Path.Join(chips, DiskRom), new byte[CpcRoms.RomSize]); }
        }

        return folder;
    }

    private static string Text(CpcDebugTarget target) => string.Join(
        '\n',
        target.ReadTextSurface("visibleText")?.Rows.Select(line => line.TrimEnd()) ?? []);

    private static string Hardware(CpcDebugTarget target, string id) =>
        target.Hardware().Single(row => row.Id == id).Value;

    private static CpcDebugTarget Launch(string folder, params (string Option, JsonNode Value)[] options)
    {
        JsonObject args = new() { ["romDirectory"] = folder, ["controllers"] = false };
        foreach ((string option, JsonNode value) in options) { args[option] = value.DeepClone(); }
        return CpcDebugTarget.Launch(args);
    }
}
