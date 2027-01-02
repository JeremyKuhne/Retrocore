// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using System.Text.RegularExpressions;
using Retrocore.Desktop;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Macintosh;
using Retrocore.Media.Tpdd;

namespace Retrocore.Tests;

/// <summary>
///  Retrocore Desktop's Start Machine starts a machine with a disk, a tape, a cartridge or an executable, as the
///  extension's does: each machine offers the files <c>machines.ts</c> lists for it, a chosen file becomes the launch
///  options <c>startFlow.ts</c>'s <c>setupConfiguration</c> makes, and the machine built from them has it in.
/// </summary>
[TestClass]
public sealed partial class DesktopStartMediaTests
{
    private static readonly string s_repository = RepositoryRoot();
    private static string s_root = "";

    /// <summary>
    ///  Makes the tests' folder.
    /// </summary>
    /// <param name="context">The test context.</param>
    [ClassInitialize]
    public static void Initialize(TestContext context)
    {
        _ = context;
        s_root = Path.Join(Path.GetTempPath(), $"retrocore-desktop-start-{Environment.ProcessId}");
        Directory.CreateDirectory(s_root);
    }

    /// <summary>
    ///  Removes the tests' folder.
    /// </summary>
    [ClassCleanup]
    public static void Cleanup() => Directory.Delete(s_root, recursive: true);

    /// <summary>
    ///  Each machine's disk, tape, cartridge and executable formats, and the option its tape goes in, are the
    ///  extension's catalog's, so the two hosts start the same machines with the same files.
    /// </summary>
    [TestMethod]
    public void MediaMatchesTheExtensionsCatalog()
    {
        string machines = File.ReadAllText(Path.Join(s_repository, "extension", "src", "machines.ts"));
        Dictionary<string, string[]> constants = [];
        foreach (Match constant in ListConstant().Matches(machines))
        {
            constants[constant.Groups["name"].Value] = Formats(constant.Groups["list"].Value);
        }

        List<string> ids = [];
        foreach (Match entry in CatalogEntry().Matches(machines))
        {
            string id = entry.Groups["id"].Value;
            string body = entry.Groups["body"].Value;
            ids.Add(id);
            CatalogMachine machine = MachineCatalog.ById(id) ?? throw new AssertFailedException($"The Desktop's catalog has no {id}.");
            MachineMedia media = MachineCatalog.Media(machine);
            media.Disks.Should().Equal(List(body, "diskFormats", constants), id);
            media.Tapes.Should().Equal(List(body, "tapeFormats", constants), id);
            media.Cartridges.Should().Equal(List(body, "cartridgeFormats", constants), id);
            media.Executables.Should().Equal(List(body, "executableFormats", constants), id);
            Match tapeOption = TapeOption().Match(body);
            media.TapeOption.Should().Be(tapeOption.Success ? tapeOption.Groups["option"].Value : "cassette", id);
            Match diskOption = DiskOption().Match(body);
            media.DiskOption.Should().Be(diskOption.Success ? diskOption.Groups["option"].Value : "disks", id);
        }

        ids.Should().Equal(MachineCatalog.Machines.Select(machine => machine.Id));

        // The mapping below is startFlow.ts's, which these lines of it make.
        string startFlow = File.ReadAllText(Path.Join(s_repository, "extension", "src", "startFlow.ts"));
        startFlow.Should().Contain("""const diskOption = machine.diskOption ?? "disks";""");
        startFlow.Should().Contain("""configuration[diskOption] = diskOption === "disks" || diskOption === "microdrives" ? [path] : path;""");
        startFlow.Should().Contain("""if (machine.configuration.machine === "bbc") configuration.boot = true;""");
        startFlow.Should().Contain("""configuration[machine.tapeOption ?? "cassette"] = path;""");
        startFlow.Should().Contain("{ cartridge: path, basicCartridge: \"none\" }");
        startFlow.Should().Contain("Object.assign(configuration, { executable: path });");
    }

    /// <summary>
    ///  Each machine offers itself first, then each kind of file it takes, and only those.
    /// </summary>
    [TestMethod]
    public void EachMachineOffersWhatItTakes()
    {
        foreach (CatalogMachine machine in MachineCatalog.Machines)
        {
            MachineMedia media = MachineCatalog.Media(machine);
            IReadOnlyList<StartChoice> choices = MachineCatalog.StartChoices(machine);
            choices[0].Should().Be(new StartChoice(StartKind.Machine, "Just the machine", "Boots it as it is", []), machine.Id);
            List<StartKind> expected = [StartKind.Machine];
            if (media.Executables.Count != 0) { expected.Add(StartKind.Executable); }
            if (media.Cartridges.Count != 0) { expected.Add(StartKind.Cartridge); }
            if (media.Disks.Count != 0) { expected.Add(StartKind.Disk); }
            string kind = machine.Configuration["machine"];
            if (kind is "macplus" or "macse" or "atarist" or "tandy1000" || machine.Id is "ibmpcxt" or "ibmpcat" or "clone286")
            {
                expected.Add(StartKind.HardDisk);
            }

            if (media.Tapes.Count != 0) { expected.Add(StartKind.Tape); }
            choices.Select(choice => choice.Kind).Should().Equal(expected, machine.Id);
            choices.Where(choice => choice.Kind != StartKind.Machine).Should().OnlyContain(choice => choice.Formats.Count != 0, machine.Id);
        }

        // Every machine but the OSI boards starts with something.
        MachineCatalog.Machines.Where(machine => MachineCatalog.StartChoices(machine).Count == 1).Select(machine => machine.Id)
            .Should().BeEquivalentTo("osi400-6502", "osi400-6800");

        StartChoice Choice(string id, StartKind kind) => MachineCatalog.StartChoices(Machine(id)).Single(choice => choice.Kind == kind);
        Choice("c64", StartKind.Cartridge).Detail.Should().Be("Plugs it into the expansion port; one that starts itself runs at power-on. Cartridges with RAM or freezer state are launch-only");
        Choice("colecovision", StartKind.Cartridge).Detail.Should().Be("Plugs it into the cartridge slot; OS7 starts it after its title screen, or at once");
        Choice("colecovision", StartKind.Cartridge).Detail.Should().NotContain("BASIC");
        Choice("atari800", StartKind.Cartridge).Detail.Should().Be("Plugs it into the left slot in place of BASIC");
        string? tape = MachineCatalog.Configuration(Machine("ti99-4a"), StartKind.Tape, "prog.wav")["cassette1"]?.GetValue<string>();
        tape.Should().Be("prog.wav");
        Choice("ti99-4a", StartKind.Tape).Detail.Should().Be("Puts it in CS1, played once the console reads it with the motor on");
        Choice("ti99-4a", StartKind.Cartridge).Detail.Should().Be("Plugs it in the cartridge port: a .rpk package, or a ROM image, banked when over 8 KB");
        Choice("ti99-4a", StartKind.Disk).Detail.Should().Be("Puts it in DSK1 of the disk controller in the expansion box");
        Choice("ti99-4a", StartKind.Disk).Formats.Should().Equal("dsk", "dmk", "hfe", "a2r", "scp", "raw");
        JsonObject tiDisk = MachineCatalog.Configuration(Machine("ti99-4a"), StartKind.Disk, "volume.dsk");
        tiDisk["disks"]?[0]?.GetValue<string>().Should().Be("volume.dsk");
        MachineChoice tiController = Machine("ti99-4a").Choices.Single(choice => choice.Option == "diskController");
        MachineCatalog.Value(tiController, tiDisk).Should().Be(expected: true, "a disk brings the disk controller");
        MachineCatalog.Refusal("TI-99/4A", tiDisk, tiController, value: false)
            .Should().Be("TI-99/4A starts with disks in its drives, so it keeps its disk controller.");

        // A Tandy 1000's hard disk brings its card, which takes the disk along when it goes.
        JsonObject tandyDisk = MachineCatalog.Configuration(Machine("tandy1000sx"), StartKind.HardDisk, "dos.hda");
        ((string?)tandyDisk["hardDisks"]?[0]).Should().Be("dos.hda");
        Choice("tandy1000", StartKind.HardDisk).Detail.Should().Be("Boots it as fixed disk 0, drive C");
        MachineChoice tandyCard = Machine("tandy1000sx").Choices.Single(choice => choice.Option == "hardDiskCard");
        MachineCatalog.Value(tandyCard, tandyDisk).Should().Be(expected: true);
        JsonObject noCard = MachineCatalog.WithSetting(tandyDisk, tandyCard, value: false);
        noCard.Should().NotContainKey("hardDisks").And.NotContainKey("hardDiskCard");
        MachineCatalog.Value(tandyCard, noCard).Should().Be(expected: false);
        ((bool?)MachineCatalog.WithSetting(noCard, tandyCard, value: true)["hardDiskCard"]).Should().BeTrue();

        // The first 1000's card needs DMA, which it hasn't with 128 KB, and the SX has.
        foreach ((string id, bool isRefused) in new[] { ("tandy1000", true), ("tandy1000sx", false) })
        {
            CatalogMachine tandy = Machine(id);
            MachineChoice memory = tandy.Choices.Single(choice => choice.Option == "ramKilobytes");
            JsonObject small = MachineCatalog.WithSetting(MachineCatalog.Configuration(tandy), memory, value: 128);
            (MachineCatalog.Refusal("Tandy", small, tandyCard, value: true) is not null).Should().Be(isRefused);
            JsonObject carded = MachineCatalog.Configuration(tandy, StartKind.HardDisk, "dos.hda");
            (MachineCatalog.Refusal("Tandy", carded, memory, value: 128) is not null).Should().Be(isRefused);
            MachineCatalog.Refusal("Tandy", carded, memory, value: 256).Should().BeNull();
        }

        // Another maker's card takes the disk too.
        MachineCatalog.Refusal("TI-99/4A", tiDisk, tiController, "myarc").Should().BeNull();
        JsonObject myarc = MachineCatalog.WithSetting(tiDisk, tiController, "myarc");
        myarc["diskController"]?.GetValue<string>().Should().Be("myarc");
        JsonObject hard = new()
        {
            ["machine"] = "ti99-4a",
            ["disks"] = new JsonArray("a.dsk"),
            ["hardDisks"] = new JsonArray("a.img")
        };

        MachineCatalog.Implied(tiController, hard).Should().Be("myarc-hfdc");
        MachineCatalog.Refusal("TI", hard, tiController, "corcomp").Should().Contain("Myarc's hard disk controller");
        MachineCatalog.Refusal("TI", hard, tiController, "myarc-hfdc").Should().BeNull();
        MachineCatalog.Value(tiController, myarc).Should().Be("myarc");

        JsonObject pcode = MachineCatalog.Configuration(Machine("ti99-4a"));
        MachineChoice expansion = Machine("ti99-4a").Choices.Single(choice => choice.Option == "memoryExpansion");
        MachineCatalog.Value(expansion, pcode).Should().Be(expected: false);
        MachineCatalog.Refusal("TI-99/4A", pcode, expansion, value: false).Should().BeNull();
        pcode["pcodeCard"] = true;
        MachineCatalog.Value(expansion, pcode).Should().Be(expected: true, "the P-Code card brings it");
        MachineCatalog.Refusal("TI-99/4A", pcode, expansion, value: false)
            .Should().Be("TI-99/4A has the P-Code card, so it keeps its memory expansion.");

        // A Model I's printer is on its Expansion Interface.
        JsonObject model1 = MachineCatalog.Configuration(Machine("trs80-model1-level2"));
        MachineChoice printer = Machine("trs80-model1-level2").Choices.Single(choice => choice.Option == "printer");
        MachineChoice expansionInterface = Machine("trs80-model1-level2").Choices
            .Single(choice => choice.Option == "expansionInterface");

        MachineCatalog.Refusal("Model I", model1, printer, "mx80").Should().BeNull();
        MachineCatalog.Refusal("Model I", model1, expansionInterface, value: false).Should().BeNull();
        model1["printer"] = "mx80";
        MachineCatalog.Refusal("Model I", model1, expansionInterface, value: false)
            .Should().Be("Model I has a printer, so it keeps its Expansion Interface.");

        model1["printer"] = "none";
        model1["expansionInterface"] = false;
        MachineCatalog.Refusal("Model I", model1, printer, "none").Should().BeNull();
        MachineCatalog.Refusal("Model I", model1, printer, "mx80")
            .Should().Be("Model I has no Expansion Interface, whose port a printer needs.");

        // A Color Computer's serial port has one cable.
        JsonObject coco = MachineCatalog.Configuration(Machine("coco2"));
        MachineChoice cocoPrinter = Machine("coco2").Choices.Single(choice => choice.Option == "printer");
        MachineCatalog.Refusal("CoCo", coco, cocoPrinter, "mx80").Should().BeNull();
        coco["serialCable"] = "line";
        MachineCatalog.Refusal("CoCo", coco, cocoPrinter, "none").Should().BeNull();
        MachineCatalog.Refusal("CoCo", coco, cocoPrinter, "mx80")
            .Should().Be("CoCo has a line's cable on its serial port, and a printer needs a printer's cable.");

        // A TI-99/4A's printer brings the RS232 card, and its own settings go with it.
        CatalogMachine ti = Machine("ti99-4a");
        MachineChoice rs232 = ti.Choices.Single(choice => choice.Option == "rs232Card");
        MachineChoice serialPrinter = ti.Choices.Single(choice => choice.Option == "printer");
        MachineChoice speed = ti.Choices.Single(choice => choice.Option == "printerSpeed");
        JsonObject without = MachineCatalog.Configuration(ti);
        without["rs232Card"] = false;
        JsonObject printing = MachineCatalog.WithSetting(without, serialPrinter, "fx80");
        printing.ContainsKey("rs232Card").Should().BeFalse();
        MachineCatalog.Value(rs232, printing).Should().Be(expected: true);
        MachineCatalog.Refusal("TI", printing, rs232, value: false)
            .Should().Be("TI has a printer, so it keeps its RS232 card.");

        printing = MachineCatalog.WithSetting(printing, speed, "full");
        MachineCatalog.HasPrinter(printing).Should().BeTrue();
        speed.NeedsPrinter.Should().BeTrue();
        printing = MachineCatalog.WithSetting(printing, serialPrinter, "none");
        MachineCatalog.HasPrinter(printing).Should().BeFalse();
        printing.ContainsKey("printerSpeed").Should().BeFalse();

        // A setting that one printer has stays only with that printer.
        MachineChoice density = ti.Choices.Single(choice => choice.Option == "printerDensity");
        MachineCatalog.IsForPrinter(density, printing).Should().BeFalse();
        printing = MachineCatalog.WithSetting(printing, serialPrinter, "centronics779");
        MachineCatalog.IsForPrinter(density, printing).Should().BeTrue();
        printing = MachineCatalog.WithSetting(printing, density, 16.5);
        printing["printerDensity"]?.GetValue<double>().Should().Be(16.5);
        MachineCatalog.Value(density, printing).Should().Be(16.5);
        MachineCatalog.WithSetting(printing, density, 10).ContainsKey("printerDensity").Should().BeFalse();
        printing = MachineCatalog.WithSetting(printing, speed, "full");
        printing = MachineCatalog.WithSetting(printing, serialPrinter, "mx80");
        printing.ContainsKey("printerDensity").Should().BeFalse();
        printing.ContainsKey("printerSpeed").Should().BeTrue();

        // A Grappler+'s own printer keeps them.
        CatalogMachine gs = Machine("apple2gs");
        MachineChoice port = gs.Choices.Single(choice => choice.Option == "printer");
        JsonObject cards = MachineCatalog.Configuration(gs);
        cards["grapplerCards"] = new JsonArray(new JsonObject { ["slot"] = 1, ["printer"] = "mx80" });
        cards["printer"] = "fx80";
        cards["printerSpeed"] = "full";
        cards = MachineCatalog.WithSetting(cards, port, "none");
        cards.ContainsKey("printer").Should().BeFalse();
        cards.ContainsKey("printerSpeed").Should().BeTrue();
        MachineCatalog.HasPrinter(cards).Should().BeTrue();
        MachineCatalog.IsForPrinter(density, cards).Should().BeFalse();
        cards["grapplerCards"] = new JsonArray(new JsonObject { ["slot"] = 1, ["printer"] = "centronics779" });
        cards["printerDensity"] = 12;
        cards = MachineCatalog.WithSetting(cards, port, "fx80");
        cards.ContainsKey("printerDensity").Should().BeTrue();
        MachineCatalog.IsForPrinter(density, cards).Should().BeTrue();

        // The console's own 32K serves the card too.
        MachineCatalog.Refusal("TI-99/4A", pcode, expansion, "16-bit").Should().BeNull();
        JsonObject modified = MachineCatalog.WithSetting(pcode, expansion, "16-bit");
        modified["memoryExpansion"]?.GetValue<string>().Should().Be("16-bit");
        MachineCatalog.Value(expansion, modified).Should().Be("16-bit");
        JsonObject modifiedAlone = new() { ["machine"] = "ti99-4a", ["memoryExpansion"] = "16-bit" };
        MachineChoice added = Machine("ti99-4a").Choices.Single(choice => choice.Option == "pcodeCard");
        MachineCatalog.WithSetting(modifiedAlone, added, value: true)["memoryExpansion"]?.GetValue<string>()
            .Should().Be("16-bit");

        // A launch that rules the memory expansion out takes the card with it.
        JsonObject bare = MachineCatalog.Configuration(Machine("ti99-4a"));
        bare["memoryExpansion"] = false;
        MachineChoice pcodeCard = Machine("ti99-4a").Choices.Single(choice => choice.Option == "pcodeCard");
        MachineCatalog.WithSetting(bare, pcodeCard, value: true).ContainsKey("memoryExpansion").Should().BeFalse();

        Choice("alto", StartKind.Disk).Detail.Should().Be("Boots it from the first drive");
        JsonObject alto = MachineCatalog.Configuration(Machine("alto"), StartKind.Disk, "diags.dsk");
        alto["disks"]?.ToJsonString().Should().Be("""["diags.dsk"]""");
        Choice("adam", StartKind.Cartridge).Detail.Should().Be("Plugs it into the cartridge slot and starts it, as the cartridge reset switch does");
        foreach (string id in (string[])["coco1", "coco2", "coco3"])
        {
            Choice(id, StartKind.Cartridge).Formats.Should().Equal("ccc", "rom");
            Choice(id, StartKind.Cartridge).Detail.Should().Be("Plugs it into the cartridge port at launch; a ROM pack can start itself");
        }

        Choice("vic20", StartKind.Cartridge).Formats.Should().Contain("b0");
        Choice("c64", StartKind.Tape).Detail.Should().Be("Puts it in the Datasette, with PLAY down");
        Choice("coco2", StartKind.Tape).Detail.Should().Be("Puts it in the cassette player");
        Choice("vic20", StartKind.Disk).Detail.Should().Be("Puts it in a 1541 on the serial bus as device 8");
        Choice("vic20", StartKind.Disk).Formats.Should().Equal("d64", "g64", "nib", "nbz", "a2r", "scp", "raw");
        Choice("c64", StartKind.Disk).Formats.Should().Equal("d64", "g64", "d81", "nib", "nbz", "a2r", "scp", "raw");
        Choice("pet4032", StartKind.Disk).Detail.Should().Be("Puts it in drive 0 of the 4040 at device 8");
        Choice("pet4032", StartKind.Disk).Formats.Should().Equal("d64", "d67", "g64", "a2r", "scp", "raw");
        Choice("pet4032-business", StartKind.Disk).Formats.Should().Equal("d64", "d67", "g64", "a2r", "scp", "raw");
        Choice("bbcb", StartKind.Disk).Detail.Should().Be("Boots it from drive 0, as SHIFT-BREAK does");
        Choice("kaypro2", StartKind.Disk).Detail.Should().Be("Boots it from the first drive");
        Choice("trs80-model100", StartKind.Disk).Detail.Should().Be("Puts it in the Portable Disk Drive on the RS-232 port");
        Choice("tandy102", StartKind.Disk).Formats.Should().Equal("pdd1", "pdd2");
    }

    /// <summary>
    ///  A chosen file becomes the launch options the extension's Start Machine gives it, named for the machine and the
    ///  file, and still the catalog's machine.
    /// </summary>
    [TestMethod]
    public void AFileBecomesTheExtensionsLaunchOptions()
    {
        Started("apple2-iie-enhanced", StartKind.Disk, "/disks/game.woz")
            .Should().Be("diskImage=/disks/game.woz");

        Started("kaypro2", StartKind.Disk, "/disks/cpm.img")
            .Should().Be("disks=[\"/disks/cpm.img\"]");

        Started("bbcb", StartKind.Disk, "/disks/elite.ssd")
            .Should().Be("disks=[\"/disks/elite.ssd\"]; boot=true");

        Started("c64", StartKind.Tape, "/tapes/game.tap")
            .Should().Be("cassette=/tapes/game.tap");

        Started("pet2001", StartKind.Tape, "/tapes/game.prg")
            .Should().Be("cassette1=/tapes/game.prg");

        Started("pet4032", StartKind.Disk, "/disks/game.d67")
            .Should().Be("disks=[\"/disks/game.d67\"]");

        Started("pet4032-business", StartKind.Disk, "/disks/game.d67")
            .Should().Be("disks=[\"/disks/game.d67\"]");

        Started("c64", StartKind.Cartridge, "/carts/game.crt")
            .Should().Be("cartridge=/carts/game.crt");

        Started("colecovision", StartKind.Cartridge, "/carts/game.col")
            .Should().Be("cartridge=/carts/game.col");

        Started("vic20", StartKind.Cartridge, "/carts/game.a0")
            .Should().Be("cartridge=/carts/game.a0");

        Started("vic20", StartKind.Cartridge, "/carts/game.b0")
            .Should().Be("cartridge=/carts/game.b0");

        foreach (string id in (string[])["coco1", "coco2", "coco3"])
        {
            Started(id, StartKind.Cartridge, "/carts/game.ccc").Should().Be("cartridge=/carts/game.ccc");
            Started(id, StartKind.Cartridge, "/carts/game.rom").Should().Be("cartridge=/carts/game.rom");
        }

        Started("trs80-model100", StartKind.Disk, "/disks/work.pdd1")
            .Should().Be("tpdd=/disks/work.pdd1");

        Started("tandy102", StartKind.Disk, "/disks/work.pdd2")
            .Should().Be("tpdd=/disks/work.pdd2");

        Started("adam", StartKind.Cartridge, "/carts/game.col")
            .Should().Be("cartridge=/carts/game.col");

        Started("atari400", StartKind.Cartridge, "/carts/star.rom")
            .Should().Be("cartridge=/carts/star.rom; basicCartridge=none");

        Started("atari800", StartKind.Executable, "/games/game.xex")
            .Should().Be("executable=/games/game.xex");

        Started("atari130xe", StartKind.Executable, "/games/game.xex")
            .Should().Be("executable=/games/game.xex");

        // An extension in capitals is the same format: GAME.CRT is a .crt.
        JsonObject named = MachineCatalog.Configuration(Machine("c64"), StartKind.Cartridge, "/carts/GAME.CRT");
        Text(named, "name").Should().Be("Commodore 64: GAME.CRT");
        MachineCatalog.Find(named).Should().Be(Machine("c64"));

        MachineCatalog.Configuration(Machine("colecovision"), StartKind.Cartridge, "/carts/game.col")
            .ContainsKey("basicCartridge").Should().BeFalse("the ColecoVision has no BASIC cartridge slot");

        // The bare machine is the catalog's configuration, with or without a path.
        MachineCatalog.Configuration(Machine("c64"), StartKind.Machine, path: null).ToJsonString()
            .Should().Be(MachineCatalog.Configuration(Machine("c64")).ToJsonString());
    }

    /// <summary>
    ///  A start selection saved as a machine file keeps its scalar TPDD as a disk run, not an option, and only Atari
    ///  cartridges take BASIC out.
    /// </summary>
    [TestMethod]
    public void StartFilesAreKeptAsMachineFileRuns()
    {
        foreach ((string id, string model, string path) in (ValueTuple<string, string, string>[])
            [("trs80-model100", "100", "/disks/work.pdd1"), ("tandy102", "102", "/disks/work.pdd2")])
        {
            JsonObject setup = LaunchSetup.Of(MachineCatalog.Configuration(Machine(id), StartKind.Disk, path));
            ((string?)setup["run"]?["kind"]).Should().Be("disk");
            ((string?)setup["run"]?["path"]).Should().Be(path);
            (setup["options"] as JsonObject).Should().BeEmpty();

            JsonObject fromLaunch = LaunchSetup.Of(new JsonObject
            {
                ["machine"] = "trs80-model100",
                ["model"] = model,
                ["tpdd"] = path,
            });

            ((string?)fromLaunch["machine"]).Should().Be(id);
            ((string?)fromLaunch["run"]?["kind"]).Should().Be("disk");
            ((string?)fromLaunch["run"]?["path"]).Should().Be(path);
            (fromLaunch["options"] as JsonObject).Should().BeEmpty("tpdd is the run, not a machine option");
        }

        JsonObject coco = LaunchSetup.Of(MachineCatalog.Configuration(Machine("coco2"), StartKind.Cartridge, "/carts/game.ccc"));
        ((string?)coco["run"]?["kind"]).Should().Be("cartridge");
        (coco["options"] as JsonObject).Should().BeEmpty();
        JsonObject stale = MachineCatalog.Configuration(Machine("coco2"), StartKind.Cartridge, "/carts/game.ccc");
        stale["basicCartridge"] = "none";
        (LaunchSetup.Of(stale)["options"] as JsonObject).Should().BeEmpty("the CoCo has no BASIC cartridge to take out");
        JsonObject atari = LaunchSetup.Of(MachineCatalog.Configuration(Machine("atari800"), StartKind.Cartridge, "/carts/game.rom"));
        ((string?)atari["run"]?["kind"]).Should().Be("cartridge");
        (atari["options"] as JsonObject).Should().BeEmpty("the Atari run adds BASIC's removal itself");
    }

    /// <summary>
    ///  The PET's 4040 Add Card names D67 in both hosts; serial drives still do not.
    /// </summary>
    [TestMethod]
    public void PetAddCardWordingMatchesTheExtension()
    {
        string hardware = File.ReadAllText(Path.Join(s_repository, "extension", "src", "hardware.ts"));
        Card drive4040 = Card.For("ieee8", "pet").Single(card => card.Action == "add4040");
        Card drive2040 = Card.For("ieee8", "pet").Single(card => card.Action == "add2040");
        drive4040.Detail.Should().Be("Commodore's DOS 2.0 drive on the IEEE-488 bus; insert .d64, .d67 or .g64 disks");
        drive2040.Detail.Should().Contain(".d67").And.Contain(".d64").And.Contain(".g64");
        hardware.Should().Contain($"label: \"{drive4040.Label}\", detail: \"{drive4040.Detail}\"");
        hardware.Should().Contain($"label: \"{drive2040.Label}\", detail: \"{drive2040.Detail}\"");
        Card.For("serial8", "vic20").Should().NotBeEmpty().And.OnlyContain(card => !card.Detail.Contains(".d67", StringComparison.Ordinal));
        Card.For("serial8", "c64").Should().NotBeEmpty().And.OnlyContain(card => !card.Detail.Contains(".d67", StringComparison.Ordinal));
    }

    /// <summary>
    ///  A file the machine does not take that way, a kind it does not take, or no file, is refused with a reason.
    /// </summary>
    [TestMethod]
    public void AFileTheMachineDoesNotTakeIsRefused()
    {
        Action wrongFormat = () => MachineCatalog.Configuration(Machine("c64"), StartKind.Cartridge, "/carts/game.rom");
        wrongFormat.Should().Throw<ArgumentException>().WithMessage("Commodore 64 does not take game.rom as a cartridge; it takes .crt, .bin.*");
        Action noTapes = () => MachineCatalog.Configuration(Machine("apple2-iie"), StartKind.Tape, "/tapes/game.wav");
        noTapes.Should().Throw<ArgumentException>().WithMessage("Apple IIe does not start with a tape.*");
        Action noDisks = () => MachineCatalog.Configuration(Machine("trs80-model1-level1"), StartKind.Disk, "/disks/game.dsk");
        noDisks.Should().Throw<ArgumentException>().WithMessage("TRS-80 Model I (Level I) does not start with a disk image.*");
        Action noFile = () => MachineCatalog.Configuration(Machine("coco2"), StartKind.Disk, path: null);
        noFile.Should().Throw<ArgumentException>().WithMessage("Choose a disk image for TRS-80 Color Computer 2.*");
        Action noExtension = () => MachineCatalog.Configuration(Machine("coco2"), StartKind.Disk, "/disks/game");
        noExtension.Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  A machine started with a cartridge in BASIC's slot keeps BASIC out, and one started with disks keeps its
    ///  drives, as the extension refuses those settings.
    /// </summary>
    [TestMethod]
    public void SettingsKeepWhatTheFileNeeds()
    {
        JsonObject basic8K = MachineCatalog.Configuration(Machine("imsai"));
        MachineChoice capsLock = Machine("imsai").Choices.Single(choice => choice.Option == "upperCase");
        MachineCatalog.Value(capsLock, basic8K).Should().Be(expected: false);
        basic8K["software"] = "basic8k";
        MachineCatalog.Value(capsLock, basic8K).Should().Be(expected: true, "an IMSAI's software turns caps lock on");
        ((bool?)MachineCatalog.WithSetting(basic8K, capsLock, value: false)["upperCase"]).Should().BeFalse("off reaches the debug host");

        JsonObject atari = MachineCatalog.Configuration(Machine("atari800"), StartKind.Cartridge, "/carts/star.rom");
        MachineChoice basic = Machine("atari800").Choices.Single(choice => choice.Option == "basicCartridge");
        MachineCatalog.Refusal("Atari 800", atari, basic, value: "c").Should().Be("Atari 800 starts with a cartridge in BASIC's slot, so BASIC stays out.");
        MachineCatalog.Refusal("Atari 800", atari, basic, value: "none").Should().BeNull();
        MachineCatalog.Refusal("Atari 800", MachineCatalog.Configuration(Machine("atari800")), basic, value: "c").Should().BeNull();

        JsonObject xe = MachineCatalog.Configuration(Machine("atari65xe"), StartKind.Executable, "/games/game.xex");
        MachineChoice builtIn = Machine("atari65xe").Choices.Single(choice => choice.Option == "basicCartridge");
        MachineCatalog.Value(builtIn, xe).Should().Be("none", "an executable leaves the built-in BASIC off");
        JsonObject on = MachineCatalog.WithSetting(xe, builtIn, "c");
        ((string?)on["basicCartridge"]).Should().Be("c", "turning it on is not the executable's default");
        MachineCatalog.WithSetting(on, builtIn, "none").ContainsKey("basicCartridge").Should().BeFalse();
        xe = MachineCatalog.Configuration(Machine("atari65xe"), StartKind.Cartridge, "/carts/star.rom");
        MachineCatalog.Refusal("Atari 65XE", xe, builtIn, value: "c").Should().Contain("covers the built-in BASIC");
        MachineCatalog.Refusal("Atari 65XE", xe, builtIn, value: "none").Should().BeNull();

        // The 64's cartridge goes in the expansion port, beside BASIC, so its settings are its own.
        JsonObject c64 = MachineCatalog.Configuration(Machine("c64"), StartKind.Cartridge, "/carts/game.crt");
        foreach (MachineChoice choice in Machine("c64").Choices)
        {
            MachineCatalog.Refusal("Commodore 64", c64, choice, choice.Values[^1].Value).Should().BeNull();
        }

        JsonObject coco = MachineCatalog.Configuration(Machine("coco2"), StartKind.Disk, "/disks/game.dsk");
        MachineChoice controller = Machine("coco2").Choices.Single(choice => choice.Option == "diskController");
        MachineCatalog.Value(controller, coco).Should().Be(expected: true, "disks bring their controller");
        MachineCatalog.Refusal("TRS-80 Color Computer 2", coco, controller, value: false)
            .Should().Be("TRS-80 Color Computer 2 starts with disks in its drives, so it keeps its disk controller.");

        MachineCatalog.Refusal("TRS-80 Color Computer 2", MachineCatalog.Configuration(Machine("coco2"), StartKind.Tape, "/t.cas"), controller, value: false)
            .Should().BeNull();

        JsonObject northStar = MachineCatalog.Configuration(Machine("altair"), StartKind.Disk, "/disks/dos.nsi");
        MachineChoice altairDisk = Machine("altair").Choices.Single(choice => choice.Option == "diskController");
        MachineCatalog.Value(altairDisk, northStar).Should().Be("northStar", "a North Star disk brings its controller");
        MachineCatalog.Refusal("Altair", northStar, altairDisk, value: true).Should().Contain("keeps the North Star MDS-A");
        MachineCatalog.Refusal("Altair", northStar, altairDisk, "northStar").Should().BeNull();
        JsonObject eightInch = MachineCatalog.Configuration(Machine("altair"), StartKind.Disk, "/disks/cpm.dsk");
        MachineCatalog.Value(altairDisk, eightInch).Should().Be(expected: true);
        MachineCatalog.Refusal("Altair", eightInch, altairDisk, "northStar").Should().Contain("a disk of MITS's");

        // A Dragon's DOS brings its controller too, which false still takes out; a cartridge has the one port.
        JsonObject dragon = MachineCatalog.Configuration(Machine("dragon64"));
        MachineChoice dragonDisk = Machine("dragon64").Choices.Single(choice => choice.Option == "diskController");
        MachineCatalog.Refusal("Dragon 64", dragon, dragonDisk, value: true).Should().BeNull();
        MachineCatalog.Value(dragonDisk, dragon).Should().Be(expected: false);
        dragon["dragonDos"] = "superdos";
        MachineCatalog.Value(dragonDisk, dragon).Should().Be(expected: true, "its DOS brings its controller");
        MachineCatalog.Refusal("Dragon 64", dragon, dragonDisk, value: false).Should().BeNull();
        MachineCatalog.Refusal("Dragon 64", MachineCatalog.Configuration(Machine("dragon64"), StartKind.Cartridge, "/carts/game.dgn"), dragonDisk, value: true)
            .Should().Be("Dragon 64 starts with a cartridge in its one port, so it takes no disk controller.");

        // A 1541 cannot read a .d71 or an MFM disk, so a 128 started with one keeps its 1571; a .d64 goes in either.
        MachineChoice drives = Machine("c128").Choices.Single(choice => choice.Option == "diskModel");
        MachineCatalog.Refusal("Commodore 128", MachineCatalog.Configuration(Machine("c128"), StartKind.Disk, "/disks/cpm.D71"), drives, value: "1541")
            .Should().Be("Commodore 128 starts with a disk that a 1541 cannot read.");

        JsonObject mfm = new() { ["disks"] = new JsonArray("/disks/game.d64", "/disks/kaypro.IMD.gz") };
        MachineCatalog.Refusal("Commodore 128", mfm, drives, value: "1541")
            .Should().Be("Commodore 128 starts with a disk that a 1541 cannot read.");

        MachineCatalog.Refusal("Commodore 128", MachineCatalog.Configuration(Machine("c128"), StartKind.Disk, "/disks/game.d64"), drives, value: "1541")
            .Should().BeNull();
    }

    /// <summary>
    ///  Each machine, built with its drives, has drives that take every disk and tape format the catalog offers it, so
    ///  the file chooser offers nothing the machine cannot load.
    /// </summary>
    [TestMethod]
    public void TheMachinesDrivesTakeTheOfferedFormats()
    {
        foreach (CatalogMachine machine in MachineCatalog.Machines)
        {
            MachineMedia media = MachineCatalog.Media(machine);
            if (media.Disks.Count == 0 && media.Tapes.Count == 0) { continue; }
            JsonObject configuration = MachineCatalog.Configuration(machine);

            // Drives the machine has only with a disk, which a disk it starts with brings.
            string family = machine.Configuration["machine"];
            if (media.Disks.Count != 0)
            {
                // The Commodores' drives are units on their buses, and an Apple II's are its Disk II's; the others
                // have a drive for each of the launch's disks, an empty one too, and the controller they bring.
                if (family is "pet" or "vic20" or "c64")
                {
                    configuration["diskUnits"] = new JsonArray(8);
                }
                else if (machine.Id is "apple2-iic" or "apple2-iic-plus")
                {
                    // Its drives are always there.
                }
                else if (family == "apple2")
                {
                    configuration["diskController"] = "diskII";
                }
                else if (family == "trs80-model100")
                {
                    configuration["roms"] = "sdk";
                }
                else
                {
                    configuration[media.DiskOption is "microdrives" ? media.DiskOption : "disks"] = new JsonArray((JsonNode?)null);
                    if (family is "coco" or "dragon" or "ti99-4a") { configuration["diskController"] = true; }
                }
            }

            // The debugger tests' synthetic chips stand in for these machines' ROMs, as CI has no dumps: the SDK can't build
            // some of them, and the others' keep their launches quick.
            string? romFolder = family switch
            {
                "apple2" when machine.Id is "apple2-iic" or "apple2-iic-plus" => Apple2cDebugTargetTests.RomFolder(),
                "apple2gs" => Apple2gsDebugTargetTests.RomFolder(),
                "lisa" => LisaDebugTargetTests.RomFolder(),
                "colecovision" => ColecoDebugTargetTests.RomFolder("", "313_10031-4005_73108a.u2"),
                "adam" => AdamDebugTargetTests.RomFolder(),
                "atarist" => StDebugTargetTests.RomFolder(machine.Id),
                "dragon" => DragonDebugTargetTests.RomFolder(),
                "coco" when machine.Id is not ("coco1" or "coco2" or "coco3") => CocoCloneTests.RomFolder(),
                "ti99-4a" => Ti99DebugTargetTests.RomFolder(subfolder: null),
                "msx" => MsxDebugTargetTests.RomFolder(),
                "spectrum" => SpectrumDebugTargetTests.RomFolder(),
                "zx81" => Zx81DebugTargetTests.RomFolder(),
                "jupiterace" => JupiterAceDebugTargetTests.RomFolder(),
                "cpc" => CpcDebugTargetTests.RomFolder(),
                "ibmpc" => PcDebugTargetTests.RomFolder(),
                "pcjr" => PcjrDebugTargetTests.RomFolder(),
                "tandy1000" => Tandy1000DebugTargetTests.RomFolder(),
                "sol" => SolDebugTargetTests.RomFolder(),
                "mac128k" or "mac512k" or "macplus" or "macse" => MacDebugTargetTests.RomFolder(),
                _ => null
            };

            if (romFolder is not null) { configuration["romDirectory"] = romFolder; }

            // The ROMs of the Macintosh SE FDHD and Classic have other names than the SE's.
            if (machine.Id is "macsefdhd" or "macclassic" && romFolder is not null)
            {
                MacDebugTargetTests.RenameSeRom(
                    romFolder,
                    machine.Id == "macclassic" ? MacModel.MacClassic : MacModel.MacSEFdhd);
            }

            if (family == "msx" && romFolder is not null)
            {
                MsxDebugTargetTests.WriteDiskRom(romFolder);
                MsxDebugTargetTests.WriteCx5mRoms(romFolder);
                MsxDebugTargetTests.WriteNmsRoms(romFolder);
                MsxDebugTargetTests.WriteWxRoms(romFolder);
                MsxDebugTargetTests.WriteStRoms(romFolder);
            }

            // Stand-ins for the TI-99/4A's disk controller's DSR ROM, so that it isn't built, the 99/4QI's GROM 0 and the
            // 99/4's ROMs.
            if (family == "ti99-4a" && romFolder is not null)
            {
                Ti99DebugTargetTests.WriteDiskDsr(romFolder);
                File.WriteAllBytes(Path.Join(romFolder, "994qi_grom0.u29"), new byte[0x1800]);
                Ti99DebugTargetTests.WriteOriginalRoms(romFolder);
            }

            IReadOnlyList<DeviceState> devices;
            try
            {
                devices = Devices(configuration);
            }
            finally
            {
                if (romFolder is not null) { Directory.Delete(romFolder, recursive: true); }
            }

            HashSet<string> disks = Taken(devices, DeviceKind.FloppyDrive, DeviceKind.BlockStorage);
            HashSet<string> tapes = Taken(devices, DeviceKind.TapeDrive);

            // A Microdrive is a drive of tape.
            if (media.DiskOption == "microdrives") { disks.UnionWith(tapes); }

            // An Apple II's larger images go in slot 7's block drive, which such an image brings; the IIc and IIc Plus have no slots.
            if (family == "apple2" && machine.Id is not ("apple2-iic" or "apple2-iic-plus"))
            {
                configuration["diskController"] = "blockController";
                disks.UnionWith(Taken(Devices(configuration), DeviceKind.BlockStorage));
            }

            // An Altair's .nsi images go in North Star's drives, which such an image brings, with the controller's PROM.
            if (family == "altair")
            {
                string prom = Path.Join(Path.GetTempPath(), $"retrocore-north-star-{Guid.NewGuid():N}");
                Directory.CreateDirectory(prom);
                File.WriteAllBytes(Path.Join(prom, AltairDebugTarget.NorthStarDump), new byte[256]);
                try
                {
                    configuration["diskController"] = "northStar";
                    configuration["romDirectory"] = prom;
                    disks.UnionWith(Taken(Devices(configuration), DeviceKind.FloppyDrive));
                }
                finally
                {
                    Directory.Delete(prom, recursive: true);
                }
            }

            // A Sol-20's .raw images go in Helios II's drives, which such an image brings.
            if (machine.Id == "sol20")
            {
                configuration.Remove("romDirectory");
                configuration["diskController"] = SolDebugTarget.Helios;
                disks.UnionWith(Taken(Devices(configuration), DeviceKind.FloppyDrive));
            }

            // A .d81 goes in a 1581, which such an image brings.
            if (family is "c64" or "c128")
            {
                configuration["diskUnits"] = new JsonArray(8);
                configuration["diskModel"] = "1581";
                disks.UnionWith(Taken(Devices(configuration), DeviceKind.FloppyDrive));
            }

            media.Disks.Except(disks).Should().BeEmpty($"{machine.Id}'s drives take {string.Join(", ", disks)}");
            media.Tapes.Except(tapes).Should().BeEmpty($"{machine.Id}'s decks take {string.Join(", ", tapes)}");
        }
    }

    /// <summary>
    ///  Start Machine mounts either TPDD image in the Model 100 and Tandy 102 using the SDK ROM, and keeps a folder
    ///  that exists when another start file is gone.
    /// </summary>
    [TestMethod]
    public void Model100StartsWithTpddImagesAndKeepsFolders()
    {
        string pdd1 = Write("work.pdd1", TpddDisk.Create(TpddModel.Tpdd1).ToImage());
        string pdd2 = Write("work.pdd2", TpddDisk.Create(TpddModel.Tpdd2).ToImage());
        foreach ((string id, string path, string format) in (ValueTuple<string, string, string>[])
            [("trs80-model100", pdd1, "PDD1"), ("tandy102", pdd2, "PDD2")])
        {
            JsonObject configuration = MachineCatalog.Configuration(Machine(id), StartKind.Disk, path);
            configuration["roms"] = "sdk";
            using MachineHost host = new(configuration);
            DeviceState tpdd = host.DeviceStates().Single(device => device.Id == "tpdd");
            MediaState media = tpdd.Media ?? throw new AssertFailedException("The TPDD is empty.");
            media.Label.Should().Be(path);
            media.Format.Should().Be(format);
            tpdd.Info.Formats.Should().Equal("pdd1", "pdd2");
        }

        string folder = Path.Join(s_root, Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(folder);
        JsonObject withFolder = MachineCatalog.Configuration(Machine("trs80-model100"));
        withFolder["tpdd"] = folder;
        withFolder["cassette"] = Path.Join(folder, "gone.wav");
        List<string> problems = [];
        MachineCatalog.WithoutGoneMedia(withFolder, problems)["tpdd"]?.GetValue<string>().Should().Be(folder);
        problems.Should().ContainSingle();
    }

    /// <summary>
    ///  A machine built from what Start Machine makes of a file has it in: a disk in its drive, a tape in its deck and a
    ///  cartridge plugged in.
    /// </summary>
    [TestMethod]
    public void TheMachineStartsWithTheFile()
    {
        string disk = Write("game.dsk", new byte[35 * 16 * 256]);
        using (MachineHost apple = new(MachineCatalog.Configuration(Machine("apple2-iie-enhanced"), StartKind.Disk, disk)))
        {
            Mounted(apple, DeviceKind.FloppyDrive).Should().Contain(Path.GetFileName(disk));
        }

        string thirteen = Write("dos32.d13", new byte[35 * 13 * 256]);
        using (MachineHost apple = new(MachineCatalog.Configuration(Machine("apple2-iiplus"), StartKind.Disk, thirteen)))
        {
            Mounted(apple, DeviceKind.FloppyDrive).Should().Contain(Path.GetFileName(thirteen));
        }

        // A .prg's first two bytes are its load address, $0801 for a BASIC program.
        string program = Write("hello.prg", [0x01, 0x08, 0x00, 0x00, 0x00]);
        using (MachineHost c64 = new(MachineCatalog.Configuration(Machine("c64"), StartKind.Tape, program)))
        {
            Mounted(c64, DeviceKind.TapeDrive).Should().Contain(Path.GetFileName(program));
        }

        string ssd = Write("blank.ssd", new byte[80 * 10 * 256]);
        using (MachineHost bbc = new(MachineCatalog.Configuration(Machine("bbcb"), StartKind.Disk, ssd)))
        {
            Mounted(bbc, DeviceKind.FloppyDrive).Should().Contain(Path.GetFileName(ssd));
            bbc.Configuration["boot"].Should().BeAssignableTo<JsonValue>().Which.GetValue<bool>().Should().BeTrue();
        }

        string cocoDisk = Write("game.dsk", new byte[35 * 18 * 256]);
        using (MachineHost coco = new(MachineCatalog.Configuration(Machine("coco2"), StartKind.Disk, cocoDisk)))
        {
            Mounted(coco, DeviceKind.FloppyDrive).Should().Contain(Path.GetFileName(cocoDisk));
        }

        string cocoCartridge = Write("game.ccc", new byte[8192]);
        using (MachineHost coco = new(MachineCatalog.Configuration(Machine("coco2"), StartKind.Cartridge, cocoCartridge)))
        {
            Row(coco, "cartridge").Should().Be("ROM pack, 8 KB");
            coco.Configuration.ContainsKey("basicCartridge").Should().BeFalse("the CoCo's BASIC is in its own ROM");
        }

        string vicCartridge = Write("game.b0", new byte[4096]);
        using (MachineHost vic = new(MachineCatalog.Configuration(Machine("vic20"), StartKind.Cartridge, vicCartridge)))
        {
            Row(vic, "cartridge").Should().Contain(Path.GetFileName(vicCartridge), "the picker accepts a $B000 chip");
        }

        // An 8 KB cartridge: the 64's at $8000 and the Atari's in the left slot, in place of BASIC.
        string c64Cartridge = Write("game.bin", new byte[8192]);
        using (MachineHost c64 = new(MachineCatalog.Configuration(Machine("c64"), StartKind.Cartridge, c64Cartridge)))
        {
            Row(c64, "cartridge").Should().Contain(Path.GetFileName(c64Cartridge), "the expansion port has the file's cartridge");
        }

        string atariCartridge = Write("star.rom", new byte[8192]);
        using (MachineHost atari = new(MachineCatalog.Configuration(Machine("atari800"), StartKind.Cartridge, atariCartridge)))
        {
            Row(atari, "rom").Should().Contain("left cartridge, 8 KB").And.NotContain("Atari BASIC", "the cartridge takes BASIC's slot");
        }

        // Without basicCartridge none, the Atari's BASIC and the cartridge would both want the left slot.
        JsonObject crowded = MachineCatalog.Configuration(Machine("atari800"), StartKind.Cartridge, atariCartridge);
        crowded["basicCartridge"] = "c";
        Action both = () => new MachineHost(crowded).Dispose();
        both.Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  An Apple II's drive offers DOS 3.2's <c>.d13</c> for Insert, as a launch's <c>diskImage</c> takes it, though
    ///  Insert keeps the card that is there. It goes in, unlocked from a writable file, and the drive lists <c>.d13</c>
    ///  among what it saves; the Apple III's drives, which the catalog gives no <c>.d13</c>, do neither.
    /// </summary>
    [TestMethod]
    public void AnAppleIIDriveTakesAThirteenSectorImage()
    {
        JsonObject configuration = MachineCatalog.Configuration(Machine("apple2-iiplus"));
        configuration["diskController"] = "diskII";
        using MachineSession session = new(configuration, DesktopSettings.Load(path: null));
        DeviceState drive = session.Host.DeviceStates().First(device => device.Kind == DeviceKind.FloppyDrive);
        drive.Info.Formats.Should().Contain("d13");
        drive.Info.SaveFormats.Should().Contain("d13");

        string image = Write("dos32.d13", new byte[35 * 13 * 256]);
        session.Device(drive.Id, "insert", new JsonObject { ["path"] = image });
        MediaState media = session.Host.DeviceStates().Single(device => device.Id == drive.Id).Media
            ?? throw new AssertFailedException("The drive is empty.");

        media.Label.Should().Be(image);
        media.Format.Should().Be("D13");
        media.WriteProtected.Should().BeFalse("a sector image keeps no lock, and loads unlocked from a writable file");

        using MachineHost apple3 = new(MachineCatalog.Configuration(Machine("apple3")));
        apple3.DeviceStates().Where(device => device.Kind == DeviceKind.FloppyDrive)
            .Should().NotBeEmpty().And.AllSatisfy(device => device.Info.Formats.Concat(device.Info.SaveFormats).Should().NotContain("d13"));
    }

    /// <summary>
    ///  A machine kept with a start file that has since gone is still built, without it, saying which file is gone,
    ///  and its configuration still names the file, so the app starts and the file is used again once it is back.
    /// </summary>
    [TestMethod]
    public void AGoneStartFileLeavesTheMachineWithoutIt()
    {
        string folder = Path.Join(s_root, Guid.NewGuid().ToString("N"));
        foreach ((string id, StartKind kind, string name) in (List<(string, StartKind, string)>)
        [
            ("c64", StartKind.Cartridge, "gone.crt"),
            ("pet2001", StartKind.Tape, "gone.tap"),
            ("apple2-iie-enhanced", StartKind.Disk, "gone.woz"),
            ("coco2", StartKind.Disk, "gone.dsk"),
            ("atari800", StartKind.Executable, "gone.xex"),
        ])
        {
            string path = Path.Join(folder, name);
            JsonObject configuration = MachineCatalog.Configuration(Machine(id), kind, path);
            using MachineSession session = new(configuration, DesktopSettings.Load(path: null));
            session.Problems.Should().Contain($"{path} is gone, so the machine is built without it.", id);
            session.Configuration.ToJsonString().Should().Be(configuration.ToJsonString(), "the kept configuration still names the file");
        }

        // A disk's drive stays, empty, for the disk once it is back: the Apple II's Disk II, the Color Computer's controller.
        JsonObject apple = MachineCatalog.Configuration(Machine("apple2-iie"), StartKind.Disk, Path.Join(folder, "gone.dsk"));
        using MachineHost host = new(apple);
        host.DeviceStates().Where(device => device.Kind == DeviceKind.FloppyDrive && device.Media is null).Should().NotBeEmpty();

        // A disk image for a card the launch names itself goes too, rather than failing the build.
        JsonObject block = MachineCatalog.Configuration(Machine("apple2-iie"), StartKind.Disk, Path.Join(folder, "named.dsk"));
        block["diskController"] = "blockController";
        List<string> said = [];
        MachineCatalog.WithoutGoneMedia(block, said).ContainsKey("diskImage").Should().BeFalse();
        said.Should().Equal($"{Path.Join(folder, "named.dsk")} is gone, so the machine is built without it.");

        // A Macintosh Plus's hard disk leaves its place empty.
        string hard = Path.Join(folder, "gone.hda");
        JsonObject plus = new() { ["machine"] = "macplus", ["hardDisks"] = new JsonArray(null, hard) };
        said.Clear();
        MachineCatalog.WithoutGoneMedia(plus, said)["hardDisks"]?.ToJsonString().Should().Be("[null,null]");
        said.Should().Equal($"{hard} is gone, so the machine is built without it.");
        said.Clear();

        // An Atari's first disk beside its executable is the launch's to refuse, so it is not said to be left out.
        JsonObject shared = MachineCatalog.Configuration(Machine("atari800"), StartKind.Executable, Write("here.xex", new byte[16]));
        shared["disks"] = new JsonArray(Path.Join(folder, "first.atr"));
        said.Clear();
        Text(MachineCatalog.WithoutGoneMedia(shared, said)["disks"]?[0]).Should().Be(Path.Join(folder, "first.atr"));
        said.Should().BeEmpty();

        // A file that is there is not touched.
        List<string> problems = [];
        string tape = Write("here.tap", new byte[32]);
        JsonObject kept = MachineCatalog.Configuration(Machine("c64"), StartKind.Tape, tape);
        MachineCatalog.WithoutGoneMedia(kept, problems).Should().BeSameAs(kept);
        problems.Should().BeEmpty();
    }

    // The options a file adds to the machine's own, as key=value, once the configuration is checked to be named for both.
    private static string Started(string id, StartKind kind, string path)
    {
        CatalogMachine machine = Machine(id);
        JsonObject configuration = MachineCatalog.Configuration(machine, kind, path);
        Text(configuration, "name").Should().Be($"{machine.Label}: {Path.GetFileName(path)}");
        MachineCatalog.Find(configuration).Should().Be(machine, "the configuration still starts the catalog's machine");
        JsonObject bare = MachineCatalog.Configuration(machine);
        return string.Join("; ", configuration
            .Where(pair => !bare.ContainsKey(pair.Key))
            .Select(pair => $"{pair.Key}={(pair.Value is JsonValue value && value.TryGetValue(out string? text) ? text : pair.Value?.ToJsonString())}"));
    }

    private static string? Text(JsonObject configuration, string key) => Text(configuration[key]);

    private static string? Text(JsonNode? node) => node is JsonValue value && value.TryGetValue(out string? text) ? text : null;

    private static CatalogMachine Machine(string id) => MachineCatalog.ById(id) ?? throw new AssertFailedException($"No machine {id}.");

    private static HashSet<string> Taken(IEnumerable<DeviceState> devices, params DeviceKind[] kinds) =>
        [.. devices.Where(device => kinds.Contains(device.Kind)).SelectMany(device => device.Info.Formats).Select(format => format.TrimStart('.').ToLowerInvariant())];

    // A hardware row's value, as the Machine view shows it.
    private static string Row(MachineHost host, string id) =>
        host.Hardware().SingleOrDefault(row => row.Id == id)?.Value ?? throw new AssertFailedException($"No {id} row.");

    private static IReadOnlyList<DeviceState> Devices(JsonObject configuration)
    {
        using MachineHost host = new(configuration);
        return host.DeviceStates();
    }

    private static IEnumerable<string> Mounted(MachineHost host, DeviceKind kind) =>
        host.DeviceStates().Where(device => device.Kind == kind && device.Media is not null).Select(device => Path.GetFileName(device.Media?.Label ?? ""));

    private static string Write(string name, byte[] bytes)
    {
        string folder = Path.Join(s_root, Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(folder);
        string path = Path.Join(folder, name);
        File.WriteAllBytes(path, bytes);
        return path;
    }

    private static string[] List(string body, string property, Dictionary<string, string[]> constants)
    {
        Match match = Regex.Match(body, $@"\b{property}: (?:\[(?<list>[^\]]*)\]|(?<name>[A-Za-z0-9]+))");
        if (!match.Success)
        {
            return [];
        }

        return match.Groups["name"].Success ? constants[match.Groups["name"].Value] : Formats(match.Groups["list"].Value);
    }

    private static string[] Formats(string list) => [.. FormatName().Matches(list).Select(format => format.Groups["format"].Value)];

    private static string RepositoryRoot()
    {
        string? root = AppContext.BaseDirectory;
        while (root is not null && !File.Exists(Path.Join(root, "Retrocore.slnx")))
        {
            root = Path.GetDirectoryName(root);
        }

        return root ?? throw new InvalidOperationException("The repository root was not found.");
    }

    // A machine's entry, from its id to its choices, which come last.
    [GeneratedRegex("""\bid: "(?<id>[^"]+)",(?<body>.*?)\bchoices:""", RegexOptions.Singleline)]
    private static partial Regex CatalogEntry();

    [GeneratedRegex("""^const (?<name>[A-Za-z0-9]+) = \[(?<list>[^\]]*)\];""", RegexOptions.Multiline)]
    private static partial Regex ListConstant();

    [GeneratedRegex("\"(?<format>[^\"]+)\"")]
    private static partial Regex FormatName();

    [GeneratedRegex("\\btapeOption: \"(?<option>[^\"]+)\"")]
    private static partial Regex TapeOption();

    [GeneratedRegex("\\bdiskOption: \"(?<option>[^\"]+)\"")]
    private static partial Regex DiskOption();

    /// <summary>
    ///  The window shows one of a machine's displays: a 128 started on 80 columns shows the VDC's screen first, and
    ///  the key bar's switch moves to the 40-column screen.
    /// </summary>
    [TestMethod]
    public void TheWindowShowsTheDisplayTheMachineStartsOn()
    {
        using MachineHost host = new(new JsonObject { ["machine"] = "c128", ["display"] = "80", ["sound"] = "off" });
        host.Displays.Should().Equal("40 columns", "80 columns");
        host.ShownDisplay.Should().Be(1);
        host.ShownDisplay = 0;
        host.ShownDisplay.Should().Be(0);
        host.ShownDisplay = 5;
        host.ShownDisplay.Should().Be(1, "a switch past the last display stays on it");

        using MachineHost forty = new(new JsonObject { ["machine"] = "c128", ["sound"] = "off" });
        forty.ShownDisplay.Should().Be(0);
    }
}
