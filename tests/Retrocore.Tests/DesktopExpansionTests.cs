// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Desktop;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Machines.Devices;

namespace Retrocore.Tests;

/// <summary>
///  What Retrocore Desktop's machine tab can add to each machine, where it says it goes, and the cartridges it puts in
///  machines whose configuration names them.
/// </summary>
[TestClass]
public sealed class DesktopExpansionTests
{
    private static string s_root = "";

    /// <summary>
    ///  Makes the tests' folder.
    /// </summary>
    /// <param name="context">The test context.</param>
    [ClassInitialize]
    public static void Initialize(TestContext context)
    {
        _ = context;
        s_root = Path.Join(Path.GetTempPath(), $"retrocore-desktop-expansions-{Environment.ProcessId}");
        Directory.CreateDirectory(s_root);
    }

    /// <summary>
    ///  Removes the tests' folder.
    /// </summary>
    [ClassCleanup]
    public static void Cleanup() => Directory.Delete(s_root, recursive: true);

    /// <summary>
    ///  Each setting the list of expansions names is one its machine has, with a value that adds nothing, so what is
    ///  added can be taken out again.
    /// </summary>
    [TestMethod]
    public void EachExpansionSettingCanBeTakenOut()
    {
        int found = 0;
        foreach (CatalogMachine machine in MachineCatalog.Machines)
        {
            string family = MachineCatalog.Configuration(machine)["machine"]?.GetValue<string>() ?? "";
            foreach ((ExpansionOption option, MachineChoice choice) in ExpansionCatalog.Options(family, machine.Choices))
            {
                found++;
                choice.Values.Should().Contain(value => ExpansionCatalog.IsNone(value.Value), $"{machine.Id}'s {option.Option}");
                choice.Values.Should().Contain(value => !ExpansionCatalog.IsNone(value.Value), $"{machine.Id}'s {option.Option}");
            }
        }

        found.Should().BePositive();
    }

    /// <summary>
    ///  An SVI-728's drives go on its expansion bus, and a CX5M's in its rear cartridge slot, beside the FM unit in its
    ///  side slot. A ZX Printer goes on the expansion port, and a +2A's printer on its own.
    /// </summary>
    /// <param name="id">The machine's id in the catalog.</param>
    /// <param name="setting">The setting that adds something.</param>
    /// <param name="connector">What it plugs into.</param>
    [TestMethod]
    [DataRow("msx", "diskController", "Expansion bus")]
    [DataRow("cx5m", "diskController", "Rear cartridge slot")]
    [DataRow("cx5m", "fmUnit", "Side slot")]
    [DataRow("zx81", "printer", "Expansion port")]
    [DataRow("spectrum", "printer", "Expansion port")]
    [DataRow("spectrumplus2a", "printer", "Printer port")]
    public void ExpansionsNameTheirPlace(string id, string setting, string connector)
    {
        CatalogMachine machine = MachineCatalog.ById(id) ?? throw new InvalidOperationException($"No {id}.");
        string family = MachineCatalog.Configuration(machine)["machine"]?.GetValue<string>() ?? "";
        ExpansionCatalog.Options(family, machine.Choices).Single(entry => entry.Option.Option == setting)
            .Option.Connector.Should().Be(connector);
    }

    /// <summary>
    ///  A IIe's cards go in while it is off, a Disk II controller in slot 6 as usual; a slot with a card in it is
    ///  shown as holding it, and can't be picked.
    /// </summary>
    [TestMethod]
    public void AnAppleSlotWithACardIsTaken()
    {
        using MachineSession session = Session("apple2-iie");
        Expansion disk = For(session).First(expansion => expansion.Label == "Disk II controller");
        disk.OffOnly.Should().BeTrue();
        disk.OnlyPlace.Should().BeNull();
        disk.Places.Single(place => place.Suggested).Row.Should().Be("slot6");

        session.Hardware("slot6", new JsonObject { ["action"] = "addDiskII", ["sectors"] = 16 });
        disk = For(session).First(expansion => expansion.Label == "Disk II controller");
        ExpansionPlace taken = disk.Places.Single(place => place.Row == "slot6");
        taken.Taken.Should().BeTrue();
        taken.Detail.Should().Be("Holds the Disk II controller, 16-sector");
        disk.Places.Single(place => place.Suggested).Row.Should().NotBe("slot6");
    }

    /// <summary>
    ///  A VIC-20 takes a drive on its serial bus while it runs, and memory only while it is off.
    /// </summary>
    [TestMethod]
    public void AVic20HasAMix()
    {
        using MachineSession session = Session("vic20");
        IReadOnlyList<Expansion> expansions = For(session);
        expansions.First(expansion => expansion.Label == "1541 disk drive").OffOnly.Should().BeFalse();
        expansions.Single(expansion => expansion.Choice?.Option == "ramExpansion").OffOnly.Should().BeTrue();
    }

    /// <summary>
    ///  An expansion there is only one of says it is added once it is.
    /// </summary>
    [TestMethod]
    public void AnAddedExpansionSaysSo()
    {
        using MachineSession session = Session("coco2");
        Expansion disk = For(session).Single(expansion => expansion.Choice?.Option == "diskController");
        disk.Unavailable.Should().BeNull();
        disk.OnlyPlace.Should().NotBeNull();
        session.SetSetting(
            disk.Choice ?? throw new InvalidOperationException("No setting."),
            disk.OnlyPlace?.Value?.Value ?? throw new InvalidOperationException("No value."));

        For(session).Single(expansion => expansion.Choice?.Option == "diskController").Unavailable.Should().Be("added");
    }

    /// <summary>
    ///  A Macintosh's printer port takes an ImageWriter or LocalTalk, and says that it is in use for the other.
    /// </summary>
    [TestMethod]
    public void APrinterPortTakesOneThing()
    {
        using MachineSession session = Session("macplus");
        Of("printer").Unavailable.Should().BeNull();
        Of("localTalk").Unavailable.Should().BeNull();

        Set("printer", "imagewriter2");
        Of("localTalk").Unavailable.Should().Be("port in use");
        Set("printer", "none");
        Set("localTalk", "computer");
        Of("printer").Unavailable.Should().Be("port in use");
        Of("localTalk").Unavailable.Should().BeNull("it can change to the network's");

        // The option that a machine file from before had for the ImageWriter.
        JsonObject former = new() { ["imageWriter"] = true, ["printerSpeed"] = "full" };
        MachineChoice printer = Of("printer").Choice ?? throw new InvalidOperationException("No setting.");
        MachineCatalog.Value(printer, former).Should().Be("imagewriter");
        MachineCatalog.HasPrinter(former).Should().BeTrue();
        MachineCatalog.WithSetting(former, printer, "none").Should().BeEmpty();

        Expansion Of(string option) => For(session).Single(expansion => expansion.Choice?.Option == option);

        void Set(string option, object value) =>
            session.SetSetting(Of(option).Choice ?? throw new InvalidOperationException("No setting."), value);
    }

    /// <summary>
    ///  Each of a machine's printers has its own paper to look at, and one whose card comes out has none.
    /// </summary>
    [TestMethod]
    public void EachPrinterHasItsPaper()
    {
        using MachineSession session = Session("apple2-iie");
        PrinterIds().Should().BeEmpty();
        JsonObject add = new() { ["action"] = "addSuperSerialImageWriter" };
        session.Hardware("slot1", (JsonObject)add.DeepClone());
        session.Hardware("slot2", add);
        PrinterIds().Should().Equal("slot1printer", "slot2printer");

        session.Hardware("slot1", new() { ["action"] = "removeCard" });
        PrinterIds().Should().Equal("slot2printer");

        IEnumerable<string> PrinterIds() => session.Host.PagePrinters.Select(printer => printer.Id);
    }

    /// <summary>
    ///  An Apple IIe's printers are one entry, under the card each comes on, which goes in the slot it is usually in. One
    ///  taken off leaves its card as it is set, and the next goes on that card.
    /// </summary>
    [TestMethod]
    public void AnApplesPrintersAreOneEntry()
    {
        using MachineSession session = Session("apple2-iie");
        IReadOnlyList<Expansion> expansions = For(session);
        expansions.Any(expansion => expansion.Card?.Printer is not null).Should().BeFalse();
        Expansion printer = expansions.Single(expansion => expansion.Label == "Printer");
        printer.OffOnly.Should().BeTrue();
        printer.OnlyPlace.Should().BeNull();
        printer.Places.Select(place => place.Card).Should().Equal(Card.For("slot1", "apple2").Where(card => card.Printer is not null));
        printer.Places.Select(place => place.Group).Distinct().Should().Equal("On a Super Serial Card, in slot 1", "On a Grappler+, in slot 1");
        printer.Places.Should().OnlyContain(place => place.Row == "slot1" && place.Places.Count == 0);
        foreach (ExpansionPlace place in printer.Places)
        {
            Card card = place.Card ?? throw new InvalidOperationException("No card.");
            Card.All.Count(other => other.Label == card.Alone && other.Printer is null).Should().Be(1);
            session.Hardware("slot1", card.Args());
            session.Host.PagePrinters.Should().ContainSingle();
            HardwareRow row = session.Host.Hardware().Single(row => row.Id == "slot1");
            row.Value.Should().StartWith($"{card.Alone} and {place.Label}");
            For(session)[0].Places.Should().OnlyContain(other => other.Row != "slot1");

            string changed = card.Alone == "Grappler+" ? "switch1" : "interrupts";
            session.Hardware("slot1", new() { ["action"] = "setSetting", ["setting"] = changed, ["value"] = true });
            session.Hardware("slot1", Card.PrinterArgs("none"));
            session.Host.PagePrinters.Should().BeEmpty();
            row = session.Host.Hardware().Single(row => row.Id == "slot1");
            row.Value.Should().StartWith(card.Alone).And.NotContain(" and ");
            row.Settings.Should().Contain(setting => setting.Id == changed && setting.Value);
            ExpansionPlace again = For(session)[0].Places.Single(other => other.Label == place.Label);
            again.HasCard.Should().BeTrue();
            again.Row.Should().Be("slot1");
            again.Group.Should().Be($"On the {card.Alone} in slot 1");
            session.Hardware("slot1", Card.PrinterArgs(card.PrinterId ?? ""));
            session.Host.PagePrinters.Should().ContainSingle().Which.Info.Name.Should().StartWith(place.Label);
            session.Host.Hardware().Single(row => row.Id == "slot1")
                .Settings.Should().Contain(setting => setting.Id == changed && setting.Value);

            session.Hardware("slot1", new JsonObject { ["action"] = "removeCard" });
        }
    }

    /// <summary>
    ///  A Super Serial Card in slot 2 stays set for a printer when its ImageWriter comes off, and the list leaves one
    ///  set for a modem to it, though an ImageWriter connected there sets it for a printer.
    /// </summary>
    /// <param name="id">The machine's id in the catalog.</param>
    [TestMethod]
    [DataRow("apple2-iie")]
    [DataRow("apple2gs")]
    public void ASerialCardKeepsItsUse(string id)
    {
        using MachineSession session = Session(id);
        session.Hardware("slot2", new() { ["action"] = "addSuperSerialImageWriter", ["baud"] = 1200 });
        session.Hardware("slot2", Card.PrinterArgs("none"));
        Row().Value.Should().Be("Super Serial Card, 1200 baud");
        Communicates().Should().BeFalse();
        ImageWriter().HasCard.Should().BeTrue();

        session.Hardware("slot2", new()
        {
            ["action"] = "setSetting",
            ["setting"] = "communications",
            ["value"] = true,
        });

        ImageWriter().HasCard.Should().BeFalse();
        session.Hardware("slot2", Card.PrinterArgs("imagewriter2"));
        Row().Value.Should().Be("Super Serial Card and ImageWriter II, 1200 baud");
        Communicates().Should().BeFalse();
        Action wrong = () => session.Hardware("slot2", Card.PrinterArgs("mx80"));
        wrong.Should().Throw<ArgumentException>();
        session.Host.PagePrinters.Should().ContainSingle();

        HardwareRow Row() => session.Host.Hardware().Single(row => row.Id == "slot2");

        bool Communicates() => Row().Settings?.Single(setting => setting.Id == "communications").Value ?? false;

        ExpansionPlace ImageWriter()
        {
            ExpansionPlace place = For(session)[0].Places.Single(place => place.Label == "ImageWriter");
            return place.Places.Count == 0 ? place : place.Places[1];
        }
    }

    /// <summary>
    ///  An Apple IIgs asks whether a printer goes on its printer port or a card: the port while it is free, and a card
    ///  that has none once one waits, or once the port has a printer, which another there takes the place of. With every
    ///  slot full, the port is the only place.
    /// </summary>
    [TestMethod]
    public void AnAppleIIgsPrinterGoesOnItsPortOrACard()
    {
        using MachineSession session = Session("apple2gs");
        For(session).Any(expansion => expansion.Choice?.Option == "printer").Should().BeFalse();
        foreach (ExpansionPlace printer in For(session)[0].Places)
        {
            printer.Places.Should().HaveCount(2);
            printer.Places[0].Value?.Value.Should().Be(printer.Places[1].Card?.PrinterId);
            printer.Places[0].Suggested.Should().BeTrue();
            printer.Places[1].Suggested.Should().BeFalse();
        }

        // A Grappler+ without a printer is used first, and with every slot full the others still go on the port.
        session.Hardware("slot1", new JsonObject { ["action"] = "addGrappler" });
        Place("Epson MX-80").Places[1].Suggested.Should().BeTrue();
        Place("Epson MX-80").Places[1].HasCard.Should().BeTrue();
        for (int slot = 2; slot <= 7; slot++)
        {
            session.Hardware($"slot{slot}", new JsonObject { ["action"] = "addMockingboard" });
        }

        For(session)[0].Places.Should().HaveCount(12);
        Place("Epson MX-80").Places.Should().HaveCount(2);
        Place("ImageWriter").Places.Should().BeEmpty();
        Place("ImageWriter").Value?.Value.Should().Be("imagewriter");
        Place("ImageWriter").Choice?.Option.Should().Be("printer");
        for (int slot = 1; slot <= 7; slot++)
        {
            session.Hardware($"slot{slot}", new JsonObject { ["action"] = "removeCard" });
        }

        ExpansionPlace port = Place("Epson MX-80").Places[0];
        session.SetSetting(
            port.Choice ?? throw new InvalidOperationException("No setting."),
            port.Value?.Value ?? throw new InvalidOperationException("No value."));

        session.Host.PagePrinters.Should().ContainSingle();
        Place("Epson MX-80").Places[0].Taken.Should().BeTrue();
        Place("Epson MX-80").Places[1].Suggested.Should().BeTrue();
        Place("Epson MX-80").Places[1].Row.Should().NotBe("slot1", "a card there takes the port's place");
        Place("ImageWriter").Places[0].Taken.Should().BeFalse();
        Place("ImageWriter").Places[0].Detail.Should().Be("In place of the Epson MX-80");

        ExpansionPlace Place(string label) => For(session)[0].Places.Single(place => place.Label == label);
    }

    /// <summary>
    ///  A cartridge goes in and comes out of a machine that is off, and its machine file keeps it.
    /// </summary>
    /// <param name="id">The machine.</param>
    /// <param name="extension">The cartridge file's extension.</param>
    /// <param name="basic">What BASIC is set to once the cartridge is out, or null for the default.</param>
    [TestMethod]
    [DataRow("c64", "bin", null)]
    [DataRow("atari800", "rom", "none")]
    [DataRow("atari800xl", "rom", null)]
    public void ACartridgeGoesInAndOut(string id, string extension, string? basic)
    {
        string cartridge = Path.Join(s_root, $"{id}.{extension}");
        File.WriteAllBytes(cartridge, new byte[8192]);
        using MachineSession session = Session(id);
        string file = session.MachineFile ?? throw new InvalidOperationException("No machine file.");

        session.SetCartridge(cartridge);
        ((string?)session.Configuration["cartridge"]).Should().Be(cartridge);
        MachineFile.Read(file).Options?["cartridge"].Should().NotBeNull();

        session.SetCartridge(path: null);
        session.Configuration.ContainsKey("cartridge").Should().BeFalse();
        ((string?)session.Configuration["basicCartridge"]).Should().Be(basic);
        (MachineFile.Read(file).Options?.ContainsKey("cartridge") ?? false).Should().BeFalse();
    }

    /// <summary>
    ///  Taking out an expansion says which disks go with it: those in its own drives, though its hardware row names none.
    /// </summary>
    /// <param name="id">The machine's id in the catalog.</param>
    /// <param name="option">The setting that adds the expansion.</param>
    /// <param name="size">The bytes of a disk its drive takes.</param>
    [TestMethod]
    [DataRow("mac512ke", "externalDrive", 819_200)]
    [DataRow("macplus", "externalDrive", 819_200)]
    public void RemovingAnExpansionNamesTheDrivesItTakes(string id, string option, int size)
    {
        using MachineSession session = Session(id);
        CatalogMachine catalog = session.CatalogMachine ?? throw new InvalidOperationException($"No {id}.");
        MachineChoice choice = catalog.Choices.First(candidate => candidate.Option == option);
        object none = choice.Values.First(value => ExpansionCatalog.IsNone(value.Value)).Value;
        session.SetSetting(choice, none);
        string[] before = [.. session.Host.DeviceStates().Select(device => device.Id)];
        session.SetSetting(choice, choice.Values.First(value => !ExpansionCatalog.IsNone(value.Value)).Value);
        DeviceState drive = session.Host.DeviceStates().First(device => device.Can(MediaOperations.Insert) && !before.Contains(device.Id));
        session.DrivesLost(choice, none).Should().BeEmpty();
        string disk = Path.Join(s_root, $"{id}.dsk");
        File.WriteAllBytes(disk, new byte[size]);
        session.Device(drive.Id, "insert", new JsonObject { ["path"] = disk });
        session.DrivesLost(choice, none).Select(device => device.Id).Should().Equal(drive.Id);
    }

    /// <summary>
    ///  What each drive held last is known after it is ejected and the app starts again, and only for its machine.
    /// </summary>
    [TestMethod]
    public void WhatADriveHeldLastIsKept()
    {
        DesktopUser user = DesktopUser.In(Path.Join(s_root, Guid.NewGuid().ToString("N")));
        string disk = Path.Join(s_root, "last.po");
        File.WriteAllBytes(disk, new byte[143_360]);
        string cartridge = Path.Join(s_root, "last.bin");
        File.WriteAllBytes(cartridge, new byte[8192]);
        string apple;
        using (MachineSession session = Session("apple2-iie", user))
        {
            apple = session.MachineFile ?? throw new InvalidOperationException("No machine file.");
            session.Hardware("slot6", new JsonObject { ["action"] = "addDiskII", ["sectors"] = 16 });
            session.Device("disk1", "insert", new JsonObject { ["path"] = disk });
            session.RememberMedia(session.Host.DeviceStates());
            session.Device("disk1", "eject", []);
            session.RememberMedia(session.Host.DeviceStates());
            session.LastIn("disk1").Should().Be(disk);
            session.LastIn("disk2").Should().BeNull();
        }

        using (MachineSession session = Session("c64", user))
        {
            session.LastIn("disk1").Should().BeNull();
            session.SetCartridge(cartridge);
            session.RememberMedia(session.Host.DeviceStates());
            session.SetCartridge(path: null);
            session.LastIn("cartridge").Should().Be(cartridge);
        }

        using MachineSession again = new(user.Settings, user.Machines, open: apple);
        again.Host.SoundOn = false;
        again.LastIn("disk1").Should().Be(disk);
    }

    /// <summary>
    ///  A file that is no cartridge leaves the machine and its file as they were.
    /// </summary>
    [TestMethod]
    public void AFileThatIsNoCartridgeChangesNothing()
    {
        using MachineSession session = Session("c64");
        string file = session.MachineFile ?? throw new InvalidOperationException("No machine file.");
        string bad = Path.Join(s_root, "bad.crt");
        File.WriteAllBytes(bad, [1, 2, 3]);
        Action insert = () => session.SetCartridge(bad);
        insert.Should().Throw<ArgumentException>();
        session.Configuration.ContainsKey("cartridge").Should().BeFalse();
        (MachineFile.Read(file).Options?.ContainsKey("cartridge") ?? false).Should().BeFalse();
    }

    /// <summary>
    ///  The printer settings of an Apple IIgs count for a Grappler+'s own printer, also after a switch of the card was
    ///  changed, which stays; and a printer in another's place is another one.
    /// </summary>
    [TestMethod]
    public void PrinterSettingsReachAGrapplersPrinter()
    {
        DesktopUser user = DesktopUser.In(Path.Join(s_root, Guid.NewGuid().ToString("N")));
        JsonObject configuration = MachineCatalog.Configuration(
            MachineCatalog.ById("apple2gs") ?? throw new InvalidOperationException("No apple2gs."));

        configuration["roms"] = "sdk";
        configuration["grapplerCards"] = new JsonArray(new JsonObject { ["slot"] = 1, ["printer"] = "mx80" });
        using MachineSession session = new(user.Settings, user.Machines, named: configuration);
        session.Host.SoundOn = false;
        Set("switch4", value: false);
        MachineChoice speed = session.CatalogMachine?.Choices.Single(choice => choice.Option == "printerSpeed")
            ?? throw new InvalidOperationException("No printerSpeed.");

        session.SetSetting(speed, "full");
        Settings().Should().Equal(false, true, true, false, true, false, false, false);
        Set("keepsLines", value: true);
        session.SetSetting(speed, "real");
        Settings().Should().Equal(false, true, true, false, false, true, false, false);
        MachineChoice paper = session.CatalogMachine.Choices.Single(choice => choice.Option == "printerPaper");
        session.SetSetting(paper, "perforation");
        Settings().Should().Equal(false, true, true, false, false, true, false, true);

        OutputDevice printer = session.Host.PagePrinters.Should().ContainSingle().Which;
        session.Hardware("slot1", new JsonObject { ["action"] = "removeCard" });
        session.Host.PagePrinters.Should().BeEmpty();
        session.Hardware("slot1", new JsonObject { ["action"] = "addGrappler", ["printer"] = "fx80" });
        OutputDevice other = session.Host.PagePrinters.Should().ContainSingle().Which;
        other.Id.Should().Be(printer.Id);
        other.Should().NotBeSameAs(printer);

        void Set(string setting, bool value) => session.Hardware("slot1", new JsonObject
        {
            ["action"] = "setSetting",
            ["setting"] = setting,
            ["value"] = value
        });

        IEnumerable<bool>? Settings() =>
            session.Host.Hardware().Single(row => row.Id == "slot1").Settings?.Select(setting => setting.Value);
    }

    /// <summary>
    ///  A 64 changed to PAL goes to PAL's own default monitor, but keeps another one picked for it.
    /// </summary>
    [TestMethod]
    public void AnotherVideoStandardHasItsOwnScreen()
    {
        DesktopUser user = DesktopUser.In(Path.Join(s_root, Guid.NewGuid().ToString("N")));
        using MachineSession session = new(user.Settings, user.Machines, named: new() { ["machine"] = "c64" });
        session.Host.SoundOn = false;
        session.Host.Screen.Should().Be("color");
        MachineChoice video = (session.CatalogMachine?.Choices ?? []).Single(choice => choice.Option == "video");
        session.SetSetting(video, "pal");
        session.Host.Screen.Should().Be("composite");
        session.SetSetting(video, "ntsc");
        session.Host.Screen.Should().Be("color");

        session.Host.Screen = "green";
        session.SetSetting(video, "pal");
        session.Host.Screen.Should().Be("green");
    }

    /// <summary>
    ///  A VGA whose monochrome monitor is changed for a color one is in color, and not on the white screen it had.
    /// </summary>
    [TestMethod]
    public void AnotherVgaMonitorHasItsOwnScreen()
    {
        string folder = PcDebugTargetTests.RomFolder();
        try
        {
            DesktopUser user = DesktopUser.In(Path.Join(s_root, Guid.NewGuid().ToString("N")));
            using MachineSession session = new(user.Settings, user.Machines, named: new()
            {
                ["machine"] = "ibmpc",
                ["displayAdapter"] = "vga",
                ["vgaMonitor"] = "monochrome",
                ["romDirectory"] = folder
            });

            session.Host.SoundOn = false;
            session.Host.Screen.Should().Be("white");
            MachineChoice monitor = (session.CatalogMachine?.Choices ?? []).Single(choice => choice.Option == "vgaMonitor");
            session.SetSetting(monitor, "color");
            session.Host.Screen.Should().Be("color");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    private static IReadOnlyList<Expansion> For(MachineSession session) => ExpansionCatalog.For(
        session.Host.KeyMapName,
        session.CatalogMachine?.Choices ?? [],
        session.Configuration,
        session.Host.Hardware());

    // An off machine with the SDK's ROMs, kept in a file of its own.
    private static MachineSession Session(string id, DesktopUser? given = null)
    {
        DesktopUser user = given ?? DesktopUser.In(Path.Join(s_root, Guid.NewGuid().ToString("N")));
        JsonObject configuration = MachineCatalog.Configuration(
            MachineCatalog.ById(id) ?? throw new InvalidOperationException($"No {id}."));

        configuration["roms"] = "sdk";
        MachineSession session = new(user.Settings, user.Machines, named: configuration);
        session.Host.SoundOn = false;
        return session;
    }
}