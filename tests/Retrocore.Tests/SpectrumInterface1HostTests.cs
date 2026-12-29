// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Spectrum;
using Retrocore.Media.Sinclair;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The ZX Interface 1 as the hosts work it: a launch's options, the Microdrives' cartridges saved by the same rules as
///  other media, and how a machine starts with one. The ROMs are not real ones.
/// </summary>
[TestClass]
public class SpectrumInterface1HostTests
{
    private string _folder = "";

    /// <summary>
    ///  Makes a folder with the ROMs' files.
    /// </summary>
    [TestInitialize]
    public void MakeFolder()
    {
        _folder = Directory.CreateTempSubdirectory("retrocore-if1-").FullName;
        foreach (string file in (ReadOnlySpan<string>)["spectrum.rom", "zx128_0.rom", "zx128_1.rom", "40092.ic7", "40093.ic8"])
        {
            File.WriteAllBytes(Path.Join(_folder, file), new byte[file.StartsWith('4') ? 0x8000 : 0x4000]);
        }

        Directory.CreateDirectory(Path.Join(_folder, "spectrum_intf1"));
        foreach (byte version in (ReadOnlySpan<byte>)[1, 2])
        {
            byte[] rom = new byte[SpectrumInterface1.RomSize];
            rom[0] = version;
            File.WriteAllBytes(Path.Join(_folder, "spectrum_intf1", $"if1-{version}.rom"), rom);
        }
    }

    /// <summary>
    ///  Deletes the folder.
    /// </summary>
    [TestCleanup]
    public void DeleteFolder() => Directory.Delete(_folder, recursive: true);

    /// <summary>
    ///  The launch's <c>interface1</c>, or cartridges for its drives, connects it with the ROM that <c>interface1Rom</c>
    ///  says, and two drives or as many as it has cartridges.
    /// </summary>
    [TestMethod]
    public void ALaunchConnectsIt()
    {
        using (SpectrumDebugTarget without = Launch())
        {
            without.Machine.Bus.Interface1.Should().BeNull();
            without.Hardware().Should().NotContain(row => row.Id == "interface1");
        }

        using (SpectrumDebugTarget target = Launch(("interface1", true)))
        {
            Interface(target).Rom[0].Should().Be(2);
            target.Hardware().Single(row => row.Id == "interface1").Value.Should().Be("1: empty, 2: empty; serial port at 9600 baud");
            target.Devices.Installed.Select(device => device.Id).Should().EndWith(["microdrive1", "microdrive2", "serial"]);
        }

        string cartridge = Cartridge("game.mdr");
        using (SpectrumDebugTarget target = Launch(
            ("model", "128k"),
            ("interface1Rom", 1),
            ("microdrives", new JsonArray(null, cartridge, ""))))
        {
            Interface(target).Rom[0].Should().Be(1);
            target.Hardware().Single(row => row.Id == "interface1").Value.Should().Be("1: empty, 2: game.mdr, 3: empty; serial port at 9600 baud");
        }

        string damaged = Path.Join(_folder, "damaged.mdr");
        File.WriteAllBytes(damaged, new byte[1000]);
        Refused("*don't work on a Spectrum +2A or +3.", ("model", "plus3"), ("cartridge", cartridge));
        Refused("*doesn't work on a Spectrum +2A or +3.", ("model", "plus2a"), ("interface1", true));
        Refused("microdrives need the ZX Interface 1*", ("interface1", false), ("microdrives", new JsonArray(cartridge)));
        Refused("interface1Rom must be 1 or 2.", ("interface1", true), ("interface1Rom", 3));
        Refused("*takes 8 Microdrives.", ("microdrives", new JsonArray([.. Enumerable.Repeat<JsonNode?>(element: null, 9)])));
        Refused("*gone.mdr doesn't exist.", ("microdrives", new JsonArray(Path.Join(_folder, "gone.mdr"))));
        Refused("*cannot be loaded: *1000 bytes.", ("microdrives", new JsonArray(damaged)));

        JsonObject args = new() { ["romDirectory"] = _folder, ["interface1"] = true };
        SpectrumDebugTarget.MissingRoms(args).Should().BeNull();
        File.Move(Path.Join(_folder, "spectrum_intf1", "if1-2.rom"), Path.Join(_folder, "if1-2.rom"));
        SpectrumDebugTarget.MissingRoms(args).Should().BeNull("the ROM may be in the folder itself");
        File.Delete(Path.Join(_folder, "if1-2.rom"));
        SpectrumDebugTarget.MissingRoms(args).Should().BeNull("the SDK builds it");
        args["roms"] = "dumps";
        SpectrumDebugTarget.MissingRoms(args).Should().Contain("if1-2.rom");
        args.Remove("interface1");
        SpectrumDebugTarget.MissingRoms(args).Should().BeNull("only the interface needs it");

        void Refused(string message, params (string Option, JsonNode Value)[] options)
        {
            Action launch = () => Launch(options);
            launch.Should().Throw<ArgumentException>().WithMessage(message);
        }
    }

    /// <summary>
    ///  A launch's printer goes on the interface's serial port and brings the interface, but for Sinclair's, which goes on
    ///  the expansion port, and one on a +2A, which has a port for it; <c>serialBaud</c> sets the port's rate.
    /// </summary>
    [TestMethod]
    public void APrinterBringsIt()
    {
        using (SpectrumDebugTarget target = Launch(("model", "128k"), ("printer", "mx80"), ("serialBaud", 1200)))
        {
            Interface(target).Serial.BaudRate.Should().Be(1200);
            target.Hardware().Single(row => row.Id == "interface1").Value.Should().EndWith("; serial port at 1200 baud");
            HardwareRow row = target.Hardware().Single(row => row.Id == "printer");
            (row.Value, row.Description).Should().Be((
                "Epson MX-80",
                $"On the ZX Interface 1's serial port, through a serial interface. {LaunchPrinter.PagesHeld}"));

            row.Devices.Should().Equal("printer");
        }

        using (SpectrumDebugTarget target = Launch(("printer", "zxprinter"), ("interface1", true)))
        {
            Interface(target).Serial.Printer.Should().BeNull();
            target.Machine.Bus.ZxPrinter.Should().NotBeNull();
        }

        foreach ((string message, (string, JsonNode)[] options) in (ReadOnlySpan<(string, (string, JsonNode)[])>)
        [
            ("printer fx80 needs the ZX Interface 1*", [("printer", "fx80"), ("interface1", false)]),
            ("serialBaud must be 50 to 19200.", [("interface1", true), ("serialBaud", 49)]),
            ("printer must be none, mx80*dmp100 or zxprinter.", [("printer", "mps801")]),
        ])
        {
            Action launch = () => Launch(options);
            launch.Should().Throw<ArgumentException>().WithMessage(message);
        }
    }

    /// <summary>
    ///  In the machine's choices a printer but Sinclair's brings the interface and keeps it there, and a ZX Printer has no
    ///  setting but its speed and where its pages start.
    /// </summary>
    [TestMethod]
    public void TheChoicesFollowThePrinter()
    {
        CatalogMachine machine = MachineCatalog.Machines.Single(machine => machine.Id == "spectrum");
        MachineChoice printer = machine.Choices.Single(choice => choice.Option == "printer");
        MachineChoice layout = machine.Choices.Single(choice => choice.Option == "printerLayout");
        MachineChoice speed = machine.Choices.Single(choice => choice.Option == "printerSpeed");
        MachineChoice interface1 = machine.Choices.Single(choice => choice.Option == "interface1");
        JsonObject plain = MachineCatalog.Configuration(machine);
        plain["interface1"] = false;
        JsonObject epson = MachineCatalog.WithSetting(plain, printer, "fx80");
        epson.Should().NotContainKey("interface1");
        MachineCatalog.Value(interface1, epson).Should().Be(expected: true);
        plain["interface1"] = true;
        JsonObject both = MachineCatalog.WithSetting(plain, printer, "fx80");
        MachineCatalog.Value(interface1, MachineCatalog.WithSetting(both, printer, "none"))
            .Should().Be(expected: true, "it was there before the printer");

        MachineCatalog.Refusal("It", epson, interface1, value: false)
            .Should().Be("It has a printer on its ZX Interface 1, so it keeps the interface.");

        MachineCatalog.IsForPrinter(layout, epson).Should().BeTrue();
        epson = MachineCatalog.WithSetting(epson, layout, "printed");
        epson["printerPaper"] = "perforation";
        JsonObject sinclair = MachineCatalog.WithSetting(epson, printer, "zxprinter");
        sinclair.Should().NotContainKey("printerLayout").And.ContainKey("printerPaper");
        MachineCatalog.IsForPrinter(layout, sinclair).Should().BeFalse();
        MachineCatalog.IsForPrinter(speed, sinclair).Should().BeTrue();
        MachineChoice paper = machine.Choices.Single(choice => choice.Option == "printerPaper");
        MachineCatalog.IsForPrinter(paper, sinclair).Should().BeTrue();
        MachineCatalog.Value(interface1, sinclair).Should().Be(expected: false);
        MachineCatalog.Refusal("It", sinclair, interface1, value: false).Should().BeNull();
    }

    /// <summary>
    ///  A cartridge recorded on holds back an eject, says what changed, and saves to its image and as another; its tab is
    ///  in the image; and the drive makes a new one.
    /// </summary>
    [TestMethod]
    public void CartridgesSaveThroughTheHost()
    {
        using SpectrumDebugTarget target = Launch(("interface1", true));
        MicrodriveUnit drive = Interface(target).Drives[0];
        string path = Cartridge("game.mdr");
        target.DeviceAction(drive, "insert", new() { ["path"] = path });
        drive.Media.Should().Be(new MediaState(path, "MDR", WriteProtected: false, Changed: false));

        Record(drive, sector: 3, value: 0x5A);
        (MediaActions.Device(drive, "eject", [])?.String("outcome")).Should().Be("changed");
        (MediaActions.Device(drive, "differences", [])?["differences"]?["summary"]?.GetValue<string>()).Should().Be("sector 3");
        MediaActions.Save(drive, []).String("outcome").Should().Be("saved");
        (drive.Media?.Changed).Should().BeFalse();
        File.ReadAllBytes(path)[(3 * MicrodriveCartridge.SectorSize) + 100].Should().Be(0x5A);

        string copy = Path.Join(_folder, "copy.mdr");
        MediaActions.Save(drive, new() { ["path"] = copy }).String("outcome").Should().Be("saved");
        (drive.Media?.Label).Should().Be(copy);
        File.ReadAllBytes(copy).Should().Equal(File.ReadAllBytes(path));

        target.DeviceAction(drive, "writeProtect", new() { ["writeProtected"] = true });
        (drive.Media?.WriteProtected).Should().BeTrue();
        MediaActions.Save(drive, []).String("outcome").Should().Be("saved");
        File.ReadAllBytes(copy)[^1].Should().Be(1);
        target.DeviceAction(drive, "eject", []);
        drive.Cartridge.Should().BeNull();

        Action wrong = () => target.DeviceAction(drive, "record", []);
        wrong.Should().Throw<ArgumentException>();
        File.WriteAllBytes(path, new byte[7]);
        target.DeviceAction(drive, "insert", new() { ["path"] = copy });
        Action damaged = () => target.DeviceAction(drive, "insert", new() { ["path"] = path });
        damaged.Should().Throw<InvalidDataException>();
        (drive.Media?.Label).Should().Be(copy, "one that can't be read leaves the one in the drive");

        MicrodriveUnit second = Interface(target).Drives[1];
        string blank = Path.Join(_folder, "blank.mdr");
        JsonObject make = new()
        {
            ["blank"] = BlankMedium.TapeId,
            ["path"] = blank,
            ["mountGeneration"] = second.MountGeneration
        };

        MediaActions.Device(second, "createBlank", make, (action, args) => target.DeviceAction(second, action, args));
        (second.Media?.Label).Should().Be(blank);
        File.ReadAllBytes(blank).Should().HaveCount((254 * 543) + 1).And.OnlyContain(value => value == 0);
    }

    /// <summary>
    ///  A changed cartridge kept as the machine stops goes back in its drive in the next machine, changed against its
    ///  image.
    /// </summary>
    [TestMethod]
    public void AKeptCartridgeComesBack()
    {
        string id = $"test-{Guid.NewGuid():N}";
        try
        {
            string path = Cartridge("kept.mdr");
            using (SpectrumDebugTarget target = Launch(("microdrives", new JsonArray(path))))
            {
                Record(Interface(target).Drives[0], sector: 5, value: 0x42);
                RecoveryJournal journal = RecoveryJournal.Open(id, []) ?? throw new InvalidOperationException("Taken.");
                journal.Commit(MediaActions.Journal(target.Devices.Installed, journal));
                journal.Release();
            }

            JsonObject offered = RecoveryJournal.Unclean().OfType<JsonObject>().Single(kept => kept.String("id") == id);
            (offered["tapes"]?.GetValue<int>()).Should().Be(1, "a notice of it says tape");
            using SpectrumDebugTarget next = Launch(("microdrives", new JsonArray(path)));
            RecoveryJournal again = RecoveryJournal.Open(id, []) ?? throw new InvalidOperationException("Taken.");
            again.Kept.Should().HaveCount(1);
            MediaActions.Recover(next.Devices.Installed, again).Should().BeEmpty();
            MicrodriveUnit drive = Interface(next).Drives[0];
            (drive.Media?.Changed).Should().BeTrue("the cartridge is still changed against its image");
            (drive.Cartridge?.ToImage()[(5 * MicrodriveCartridge.SectorSize) + 100]).Should().Be(0x42);
            MediaActions.Save(drive, []).String("outcome").Should().Be("saved");
            again.Commit(MediaActions.Journal(next.Devices.Installed, again), close: true);
        }
        finally
        {
            string kept = Path.Join(RecoveryJournal.Root, id);
            if (Directory.Exists(kept)) { Directory.Delete(kept, recursive: true); }
        }
    }

    /// <summary>
    ///  A cartridge's file starts a 48K Spectrum with it in Microdrive 1, and types <c>RUN</c> for one with a program of
    ///  that name; the machine keeps its interface while it does.
    /// </summary>
    [TestMethod]
    public void ACartridgeStartsASpectrum()
    {
        string path = Cartridge("game.mdr");
        StartFileChoice choice = StartFile.Best(path) ?? throw new InvalidOperationException("Nothing starts with it.");
        choice.Machine.Id.Should().Be("spectrum");
        choice.Kind.Should().Be(StartKind.Disk);
        JsonObject configuration = StartFile.Configuration(choice, path);
        ((string?)configuration["microdrives"]?[0]).Should().Be(path);
        LoadScript.Of(configuration).Should().BeNull("it has no program named run");
        MachineChoice setting = choice.Machine.Choices.Single(candidate => candidate.Option == "interface1");
        MachineCatalog.Value(setting, configuration).Should().Be(expected: true);
        MachineCatalog.Refusal("It", configuration, setting, value: false).Should().Contain("Microdrive cartridge");
        MachineCatalog.WithSetting(configuration, setting, value: false).Should().NotContainKey("microdrives");
        JsonObject setup = LaunchSetup.Of(configuration);
        ((string?)setup["run"]?["path"]).Should().Be(path);

        byte[] image = File.ReadAllBytes(path);
        for (int sector = 0; sector < image.Length / MicrodriveCartridge.SectorSize; sector++)
        {
            Span<byte> record = image.AsSpan((sector * MicrodriveCartridge.SectorSize) + 15, 15);
            record.Clear();
            record[0] = 2;
            "run       "u8.CopyTo(record[4..]);
            int sum = 0;
            foreach (byte value in record) { sum += value; }
            record[14] = (byte)(sum % 255);
        }

        File.WriteAllBytes(path, image);
        (LoadScript.Of(configuration)?.Script.Command).Should().Be("RUN");
        configuration["model"] = "128k";
        LoadScript.Of(configuration).Should().BeNull("its menu comes first");
    }

    // Records in a sector's data, as the ROM writes over its record.
    private static void Record(MicrodriveUnit drive, int sector, byte value)
    {
        MicrodriveCartridge cartridge = drive.Cartridge ?? throw new InvalidOperationException("The drive is empty.");
        int length = cartridge.Length / (cartridge.ToImage().Length / MicrodriveCartridge.SectorSize);

        // The header's 15 bytes and the gap are between the two preambles of 12.
        int cell = (sector * length) + 12 + 75 + 12 + 100;
        cartridge.ReadCell(cell, out _).Should().NotBe(MicrodriveCartridge.Blank);
        cartridge.WriteCell(cell, value, starts: false);
    }

    private static SpectrumInterface1 Interface(SpectrumDebugTarget target) =>
        target.Machine.Bus.Interface1 ?? throw new InvalidOperationException("The machine has no ZX Interface 1.");

    private string Cartridge(string name)
    {
        string path = Path.Join(_folder, name);
        byte[] image = SpectrumInterface1Tests.Image(sectors: 20, first: 0, recorded: 20);
        image[^1] = 0;
        File.WriteAllBytes(path, image);
        return path;
    }

    private SpectrumDebugTarget Launch(params (string Option, JsonNode Value)[] options)
    {
        JsonObject args = new() { ["romDirectory"] = _folder, ["controllers"] = false };
        foreach ((string option, JsonNode value) in options) { args[option] = value.DeepClone(); }
        return SpectrumDebugTarget.Launch(args);
    }
}
