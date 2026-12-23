// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Cpu.M6809;
using Retrocore.Hosting;
using Retrocore.Machines.Coco;
using Retrocore.Machines.Devices;
using Retrocore.Media.Trs80;
using System.IO.Compression;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  A Dragon as a debug session launches it: its options, ROM, cartridges and hardware rows, on a blank ROM, and
///  published tapes, cartridges and disks on its own.
/// </summary>
[TestClass]
public sealed class DragonDebugTargetTests
{
    private readonly string _folder = RomFolder();

    /// <summary>
    ///  Makes a folder with blank ROMs in MAME's folder for each Dragon and each disk controller.
    /// </summary>
    /// <returns>The folder, for the caller to delete.</returns>
    internal static string RomFolder()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-dragon-").FullName;
        foreach (string file in (string[])
        [
            "dragon32/d32.rom",
            "dragon64/d64_1.rom",
            "dragon64/d64_2.rom",
            "tanodr64/tano_1.ic18",
            "tanodr64/tano_2.ic17",
            "dragon200/ic18.rom",
            "dragon200/ic17.rom",
            "dragon200e/ic18_v1.4e.ic34",
            "dragon200e/ic17_v1.4e.ic37",
            "dragon200e/rom26.ic1",
            "dragon_fdc/ddos10.rom",
            "sdtandy_fdc/sdtandy.rom"
        ])
        {
            string path = Path.Join(folder, file);
            Directory.CreateDirectory(Path.GetDirectoryName(path) ?? folder);
            int size = Path.GetFileName(file) switch
            {
                "ddos10.rom" or "sdtandy.rom" => CocoDiskPak.RomSize,
                "rom26.ic1" => CocoRoms.CharacterRomSize,
                _ => CocoRoms.DragonBasicSize
            };

            File.WriteAllBytes(path, new byte[size]);
        }

        return folder;
    }

    /// <summary>
    ///  Deletes the folder.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_folder, recursive: true);

    private CocoDebugTarget Launch(params (string Name, JsonNode? Value)[] options)
    {
        JsonObject args = new() { ["machine"] = "dragon", ["romDirectory"] = _folder };
        foreach ((string name, JsonNode? value) in options) { args[name] = value; }
        return CocoDebugTarget.Launch(args);
    }

    /// <summary>
    ///  A Dragon 32's rows name its parts and its printer, and it hosts the Dragon's BASIC.
    /// </summary>
    [TestMethod]
    public void LaunchesADragon32()
    {
        using CocoDebugTarget target = Launch(("model", "dragon32"));
        target.Machine.Model.Should().Be(CocoModel.Dragon32);
        target.HostsBasic.Should().BeTrue();
        target.Basic.Should().BeSameAs(BasicDialect.DragonBasicWith(dragonDos: false));
        target.Hardware().Select(row => (row.Id, row.Value)).Should().Equal(
            ("model", "Dragon 32"),
            ("cpu", "6809E at 0.889 MHz"),
            ("rom", "Dragon 32 BASIC"),
            ("memory", "32 KB"),
            ("video", "MC6847 VDG, PAL"),
            ("cassette", "Cassette recorder"),
            ("cartridge", "none"),
            ("disk", "none"),
            ("printer", "Parallel printer"));

        string[] devices = [.. target.Devices.Installed.Select(device => device.Id)];
        target.Hardware().SelectMany(row => row.Devices ?? []).Should().BeSubsetOf(devices);
        target.Regions.Where(region => region.Name.StartsWith("BASIC ROM", StringComparison.Ordinal))
            .Select(region => region.Start).Should().Equal(0x8000, 0xA000);

        (string, JsonNode?)[] options =
        [
            ("model", "dragon32"),
            ("ramKilobytes", 64),
            ("cpu", "6309"),
            ("diskController", false),
            ("artifacts", false)
        ];

        using CocoDebugTarget other = Launch(options);
        other.Machine.Configuration.RamBytes.Should().Be(64 * 1024);
        other.Machine.Configuration.Cpu.Should().Be(M6809Variant.HD6309);
    }

    /// <summary>
    ///  With no model it is a Dragon 64, which has a serial port, as the machines built like it do. The Tano's is NTSC, and
    ///  takes a choice of artifact colors.
    /// </summary>
    /// <param name="model">The model, or null for none.</param>
    /// <param name="name">Its name.</param>
    /// <param name="clock">Its clock's row.</param>
    /// <param name="video">Its video's row.</param>
    [TestMethod]
    [DataRow(null, "Dragon 64", "0.889 MHz", "PAL")]
    [DataRow("dragon64", "Dragon 64", "0.889 MHz", "PAL")]
    [DataRow("tano64", "Tano Dragon 64", "0.895 MHz", "NTSC")]
    [DataRow("dragon200", "Dragon 200", "0.889 MHz", "PAL")]
    [DataRow("dragon200e", "Dragon 200-E", "0.889 MHz", "PAL")]
    public void LaunchesTheDragon64AndItsKin(string? model, string name, string clock, string video)
    {
        using CocoDebugTarget target = Launch(("model", model));
        target.ThreadName.Should().Be($"{name} 6809");
        target.HostsBasic.Should().BeTrue();
        target.Hardware().Select(row => (row.Id, row.Value)).Should().Equal(
            ("model", name),
            ("cpu", $"6809E at {clock}"),
            ("rom", $"{name} BASIC and its 64K mode's"),
            ("memory", "64 KB"),
            ("video", $"MC6847 VDG{(model == "dragon200e" ? " with a character ROM" : "")}, {video}"),
            ("cassette", "Cassette recorder"),
            ("cartridge", "none"),
            ("disk", "none"),
            ("printer", "Parallel printer"),
            ("serial", "RS-232 port, a 6551 ACIA"));

        string[] devices = [.. target.Devices.Installed.Select(device => device.Id)];
        target.Hardware().SelectMany(row => row.Devices ?? []).Should().BeSubsetOf(devices);

        Func<CocoDebugTarget> colors = () => Launch(("model", model), ("artifacts", "red-blue"));
        if (model != "tano64")
        {
            colors.Should().Throw<ArgumentException>();
            return;
        }

        using CocoDebugTarget colored = colors();
        colored.Machine.Configuration.ArtifactColors.Should().Be(CocoArtifactColors.RedBlue);
    }

    /// <summary>
    ///  The ROMs load by either of the names MAME's sets have had, from the folder or the set's own.
    /// </summary>
    [TestMethod]
    public void LoadsEitherSetsNames()
    {
        byte[] first = new byte[CocoRoms.DragonBasicSize];
        byte[] second = new byte[CocoRoms.DragonBasicSize];
        first[0] = 1;
        second[0] = 2;
        string older = Path.Join(_folder, "older");
        Directory.CreateDirectory(older);
        File.WriteAllBytes(Path.Join(older, "d64_1.rom"), first);
        File.WriteAllBytes(Path.Join(older, "d64_2.rom"), second);
        foreach (CocoModel model in (CocoModel[])[CocoModel.Dragon64, CocoModel.Tano64])
        {
            CocoRoms roms = CocoRoms.Load(model, older);
            roms.ExtendedBasic.Span[0].Should().Be(1);
            roms.Basic64.Span[0].Should().Be(2);
        }

        File.WriteAllBytes(Path.Join(older, "dragon_data_ltd_1-0.ic18"), first[..CocoRoms.BasicSize]);
        File.WriteAllBytes(Path.Join(older, "dragon_data_ltd_1-1.ic17"), second[..CocoRoms.BasicSize]);
        CocoRoms halves = CocoRoms.Load(CocoModel.Dragon32, older);
        halves.ExtendedBasic.Span[0].Should().Be(1);
        halves.ColorBasic.Span[0].Should().Be(2);

        ((Action)(() => CocoRoms.Load(CocoModel.Dragon200, older))).Should().Throw<FileNotFoundException>();
    }

    /// <summary>
    ///  The options of the Color Computer's own hardware are refused, as are other models.
    /// </summary>
    /// <param name="name">The option.</param>
    /// <param name="value">Its value, as JSON.</param>
    /// <param name="message">What the refusal says.</param>
    [TestMethod]
    [DataRow("model", "\"coco2\"", "model must be dragon32*")]
    [DataRow("diskBasic", "\"1.1\"", "diskBasic is a Color Computer option*")]
    [DataRow("multiPak", "{}", "multiPak is a Color Computer option*")]
    [DataRow("serialBaud", "600", "serialBaud is a Color Computer option*")]
    [DataRow("artifacts", "\"none\"", "artifacts is a Color Computer option*")]
    [DataRow("dragonDos", "\"rsdos\"", "dragonDos must be dragondos or superdos, not rsdos.")]
    [DataRow("dosRom", "\"nowhere.rom\"", "dosRom cannot be read*")]
    [DataRow("ramKilobytes", "32", "A Dragon 64 has 64 KB of RAM.")]
    public void RefusesWhatADragonLacks(string name, string value, string message)
    {
        Action launch = () => Launch((name, JsonNode.Parse(value))).Dispose();
        launch.Should().Throw<ArgumentException>().WithMessage(message);
    }

    /// <summary>
    ///  A project's test is told when the ROM is not there, and nothing when it is.
    /// </summary>
    [TestMethod]
    public void SaysWhenItsRomIsMissing()
    {
        CocoDebugTarget.MissingDragonRoms(new() { ["romDirectory"] = _folder }).Should().BeNull();
        CocoDebugTarget.MissingDragonRoms(new() { ["roms"] = "sdk" }).Should().BeNull();
        File.Delete(Path.Join(_folder, "dragon32", "d32.rom"));
        CocoDebugTarget.MissingDragonRoms(new() { ["romDirectory"] = _folder }).Should().BeNull();
        CocoDebugTarget.MissingDragonRoms(new() { ["romDirectory"] = _folder, ["model"] = "dragon32" })
            .Should().Contain("dragon32 set");

        // DragonDOS has a build to run without its dump, and SuperDOS has none.
        JsonObject disk = new() { ["romDirectory"] = _folder, ["dragonDos"] = "superdos" };
        CocoDebugTarget.MissingDragonRoms(disk).Should().BeNull();
        File.Delete(Path.Join(_folder, "dragon_fdc", "ddos10.rom"));
        File.Delete(Path.Join(_folder, "sdtandy_fdc", "sdtandy.rom"));
        CocoDebugTarget.MissingDragonRoms(disk).Should().Contain("sdtandy_fdc set");
        disk["dragonDos"] = "dragondos";
        CocoDebugTarget.MissingDragonRoms(disk).Should().BeNull();
    }

    /// <summary>
    ///  A <c>.dgn</c> file goes in without its header, at the launch and later, and one with another header, or for
    ///  another address, is refused with the cartridge that was there kept.
    /// </summary>
    [TestMethod]
    public void TakesACartridgeFile()
    {
        byte[] rom = [.. Enumerable.Range(0, 0x2000).Select(at => (byte)((at >> 5) ^ at))];
        byte[] header = [0xA1, .. "GAME    "u8, 0x02, 0x00, 0x00, 0xC0, 0x00, 0xC0, 0x00];
        string first = Write("first.dgn", [.. header, .. rom]);
        string plain = Write("plain.rom", [.. rom.Reverse()]);
        string wrong = Write("wrong.dgn", rom);
        header[12] = 0x80;
        string elsewhere = Write("elsewhere.dgn", [.. header, .. rom]);

        using CocoDebugTarget target = Launch(("cartridge", first), ("autostart", false));
        CocoBus bus = target.Machine.Bus;
        Enumerable.Range(0, rom.Length).Select(at => bus.Peek((ushort)(0xC000 + at))).Should().Equal(rom);
        target.Hardware().Single(row => row.Id == "cartridge").Value.Should().Be("ROM pack, 8 KB");

        target.Devices.Installed.OfType<ICartridgeSlot>().Single().Info.Formats.Should().Equal("dgn", "rom");

        Insert(plain);
        bus.Peek(0xC000).Should().Be(rom[^1]);
        Insert(first);
        bus.Peek(0xC001).Should().Be(rom[1]);
        foreach (string refused in (string[])[wrong, elsewhere])
        {
            FluentActions.Invoking(() => Insert(refused)).Should().Throw<ArgumentException>();
            bus.Peek(0xC001).Should().Be(rom[1]);
            FluentActions.Invoking(() => Launch(("cartridge", refused)).Dispose()).Should().Throw<ArgumentException>();
        }

        void Insert(string path)
        {
            ICartridgeSlot slot = target.Devices.Installed.OfType<ICartridgeSlot>().Single();
            IDevice device = target.Devices.Installed.Single(candidate => candidate.Id == slot.Id);
            MediaActions.Device(
                device,
                "insert",
                new() { ["path"] = path, ["generation"] = slot.MountGeneration },
                (what, with) => target.Devices.DeviceAction(device, what, with));
        }
    }

    /// <summary>
    ///  Disks fit the controller, whose DOS is the dump in the ROM folder that <c>dragonDos</c> names, DragonDOS's build
    ///  when it is not there, or <c>dosRom</c>'s.
    /// </summary>
    [TestMethod]
    public void FitsADiskController()
    {
        byte[] body = new byte[VdkFormat.Tracks * JvcFormat.SectorsPerTrack * JvcFormat.SectorSize];
        byte[] header = [(byte)'d', (byte)'k', 16, 0, 0x10, 0x10, 2, 0x10, 40, 1, 0, 4 << 3, .. "GAME"u8];
        File.Delete(Path.Join(_folder, "dragon_fdc", "ddos10.rom"));
        File.Delete(Path.Join(_folder, "sdtandy_fdc", "sdtandy.rom"));
        Action missing = () => Launch(("dragonDos", "superdos")).Dispose();
        missing.Should().Throw<ArgumentException>().WithMessage("*sdtandy_fdc set*");
        using (CocoDebugTarget built = Launch(("dragonDos", "dragondos")))
        {
            built.Machine.Bus.DiskController?.Rom.Bytes[..2].ToArray().Should().Equal((byte)'D', (byte)'K');
        }

        string disk = Write("game.vdk", [.. header, .. body]);
        byte[] dos = new byte[CocoDiskPak.RomSize];
        dos[0] = (byte)'D';
        Write("ddos10.rom", dos);
        dos[0] = (byte)'S';
        Write("sdtandy.rom", dos);

        using (CocoDebugTarget target = Launch(("disks", new JsonArray(disk))))
        {
            DragonDiskController controller = target.Machine.Bus.DiskController.Should().BeOfType<DragonDiskController>().Subject;
            controller.Rom.Read(0).Should().Be((byte)'D');
            target.Hardware().Single(row => row.Id == "disk").Value.Should().Be("WD2797, Dragon Data's cartridge");
            target.Hardware().Single(row => row.Id == "cartridge").Value.Should().Be("disk controller");
            controller.Drives[0].Media?.Format.Should().Be("VDK");
            target.Hardware().Single(row => row.Id == "disk").Devices.Should().Equal("disk0", "disk1", "disk2", "disk3");
        }

        using CocoDebugTarget tano = Launch(("model", "tano64"), ("diskController", true));
        tano.Machine.Bus.DiskController.Should().BeOfType<CocoDiskController>().Which.Rom.Read(0).Should().Be((byte)'S');

        byte[] dgn = [0xA1, .. "Generic "u8, 0x02, 0x00, 0x00, 0xC0, 0x00, 0xC0, 0x00, .. dos];
        using CocoDebugTarget other = Launch(("dragonDos", "dragondos"), ("dosRom", Write("other.dgn", dgn)));
        other.Machine.Bus.DiskController.Should().BeOfType<DragonDiskController>().Which.Rom.Read(0).Should().Be((byte)'S');

        Action both = () => Launch(("diskController", true), ("cartridge", disk)).Dispose();
        both.Should().Throw<ArgumentException>().WithMessage("*not both.");
        Action small = () => Launch(("dosRom", Write("small.rom", dos[..0x1000]))).Dispose();
        small.Should().Throw<ArgumentException>().WithMessage("*is 8 KB, not 4096 bytes.");
    }

    /// <summary>
    ///  Published disks list their directories, under DragonDOS and the other DOSes for its controller.
    /// </summary>
    /// <param name="dos">The DOS's name in TOSEC's set, or null for DragonDOS 1.0.</param>
    /// <param name="sign">What it signs on with.</param>
    [TestMethod]
    [DataRow(null, "DRAGONDOS 1.0")]
    [DataRow("Super DOS E6 v6.0 (198x)(-)", "SUPERDOS")]
    [DataRow("Dragon DOS v4.0 (1985)(Eurohard)", "DRAGONDOS")]
    [TestCategory("Conformance")]
    public void ListsAPublishedDisk(string? dos, string sign)
    {
        JsonNode disks = new JsonArray(Published("Applications - [VDK]", "Disk Doctor (198x)(Domino Computing)"));
        string? rom = dos is null ? null : Published("Operating Systems", dos, "dos");
        using CocoDebugTarget target = LaunchDragon32(("disks", disks), ("dosRom", rom));
        CocoMachine machine = target.Machine;
        ulong second = (ulong)machine.Configuration.Board.ClockHertz;
        machine.Run(3 * second);
        CocoMachineTests.Screen(machine).Should().Contain(sign);
        CocoMachineTests.Type(machine, "CLS:DIR\r");
        machine.Run(6 * second);
        Console.WriteLine(CocoMachineTests.Screen(machine));
        CocoMachineTests.Screen(machine).Should().Contain("DOCTOR  .BAS  270").And.Contain("FREE");
    }

    /// <summary>
    ///  A published cartridge starts itself.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void RunsAPublishedCartridge()
    {
        string cartridge = Published("Applications - [DGN]", "6809 Editor Assembler (1983)(Kerry, M.J.)");
        using CocoDebugTarget target = LaunchDragon32(("cartridge", cartridge));
        target.Machine.Run(4 * (ulong)target.Machine.Configuration.Board.ClockHertz);
        CocoMachineTests.Screen(target.Machine).Should().Contain("6809 EDITOR - ASSEMBLER").And.Contain("OLD TEXT ?");
    }

    /// <summary>
    ///  A published tape, whose file has its leaders cut to 15 bytes and none, loads: its first part shows this as it
    ///  loads the next.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void LoadsAPublishedTape()
    {
        using CocoDebugTarget target = LaunchDragon32(("cassette", Published("Games - [CAS]", "Donkey King (1983)(Microdeal)")));
        CocoMachine machine = target.Machine;
        ulong second = (ulong)machine.Configuration.Board.ClockHertz;
        machine.Run(2 * second);
        CocoMachineTests.Type(machine, "CLOADM\r");
        machine.Run(12 * second);
        CocoMachineTests.Screen(machine).Should().Contain("copyright 1983");
    }

    private string Write(string name, byte[] bytes)
    {
        string path = Path.Join(_folder, name);
        File.WriteAllBytes(path, bytes);
        return path;
    }

    private static CocoDebugTarget LaunchDragon32(params (string Name, JsonNode? Value)[] media)
    {
        JsonObject args = new() { ["machine"] = "dragon", ["model"] = "dragon32" };
        foreach ((string name, JsonNode? value) in media) { args[name] = value; }
        return CocoDebugTarget.Launch(args);
    }

    // A file of TOSEC's Dragon set of 2012-04-23, a zip of zips, copied to the test's folder, or inconclusive.
    private string Published(string kind, string name, string to = "published")
    {
        string set = Path.Join(ExternalTestData.Root, "dragon-media", "Dragon_Data_Dragon_TOSEC_2012_04_23.zip");
        if (!File.Exists(set)) { Assert.Inconclusive($"TOSEC's Dragon set isn't at {set}."); }
        using ZipArchive archive = ZipFile.OpenRead(set);
        using Stream inner = archive.Entries.Single(entry =>
            entry.FullName.Contains(kind, StringComparison.Ordinal) && entry.Name == name + ".zip").Open();

        using MemoryStream copy = new();
        inner.CopyTo(copy);
        using ZipArchive one = new(copy);
        ZipArchiveEntry file = one.Entries.Single();
        string path = Path.Join(_folder, to + Path.GetExtension(file.Name));
        file.ExtractToFile(path);
        return path;
    }
}
