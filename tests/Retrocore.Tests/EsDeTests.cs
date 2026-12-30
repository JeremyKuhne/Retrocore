// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using System.Xml.Linq;

namespace Retrocore.Tests;

/// <summary>
///  Tests how Retrocore is added to ES-DE's emulators and taken out again, and that a person's own systems stay as they
///  were.
/// </summary>
[TestClass]
public sealed class EsDeTests
{
    private const string App = "/apps/retrocore-desktop";

    private const string Bundled = """
        <?xml version="1.0"?>
        <!-- ES-DE's own -->
        <systemList>
            <system>
                <name>apple2</name>
                <fullname>Apple II</fullname>
                <path>%ROMPATH%/apple2</path>
                <extension>.dsk .DSK .7z .7Z</extension>
                <command label="First">%EMULATOR_FIRST% %ROM%</command>
                <command label="Second">%EMULATOR_SECOND% "%ROM%"</command>
                <platform>apple2</platform>
                <theme>apple2</theme>
            </system>
            <system>
                <name>c64</name>
                <fullname>Commodore 64</fullname>
                <path>%ROMPATH%\c64</path>
                <extension>.d64 .D64</extension>
                <command>%EMULATOR_ONLY% %ROM%</command>
                <platform>c64</platform>
                <theme>c64</theme>
            </system>
            <system>
                <name>snes</name>
                <fullname>Super Nintendo</fullname>
                <path>%ROMPATH%/snes</path>
                <extension>.sfc</extension>
                <command>%EMULATOR_ONLY% %ROM%</command>
                <platform>snes</platform>
                <theme>snes</theme>
            </system>
        </systemList>
        """;

    private const string Own = """
        <?xml version="1.0"?>
        <!-- Mine -->
        <systemList>
            <system>
                <name>c64</name>
                <fullname>My 64</fullname>
                <path>%ROMPATH%/c64</path>
                <extension>.d64</extension>
                <command>mine.exe %ROM%</command>
                <theme>c64</theme>
            </system>
        </systemList>
        """;

    private string _root = "";

    private string Program => Path.Join(_root, "ES-DE");

    private string CustomFile => Path.Join(_root, "home", "ES-DE", "custom_systems", "es_systems.xml");

    /// <summary>
    ///  Makes a program folder of ES-DE's.
    /// </summary>
    [TestInitialize]
    public void Initialize()
    {
        _root = Path.Join(Path.GetTempPath(), $"retrocore-esde-{Guid.NewGuid():N}");
        string system = OperatingSystem.IsWindows() ? "windows" : OperatingSystem.IsMacOS() ? "macos" : "linux";
        Write(Path.Join(Program, "resources", "systems", system, "es_systems.xml"), Bundled);
    }

    /// <summary>
    ///  Removes it.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_root, recursive: true);

    /// <summary>
    ///  Each system Retrocore can start is copied with its emulators, which come first unless Retrocore is the default, and
    ///  lists the files Retrocore starts besides its own.
    /// </summary>
    [TestMethod]
    public void AddKeepsEverySystemsEmulators()
    {
        EsDe esDe = Find();
        esDe.Systems().Select(system => (system.Name, system.Added)).Should().Equal(("apple2", false), ("c64", false));
        esDe.Add(App, new HashSet<string> { "c64" });

        XElement list = XElement.Load(CustomFile);
        list.Elements("system").Select(system => system.Element("name")?.Value).Should().Equal("apple2", "c64");
        Labels(list, "apple2").Should().Equal("First", "Second", "Retrocore");
        Labels(list, "c64").Should().StartWith("Retrocore").And.HaveCount(2).And.NotContainNulls("each needs a label once there are two");
        Command(list, "apple2", "Retrocore").Should().Be($"\"{App}\" --launcher --fullscreen --model apple2-iie-enhanced %ROM%");
        string[] extensions = System(list, "apple2").Element("extension")?.Value.Split(' ') ?? [];
        extensions.Should().StartWith([".dsk", ".DSK", ".7z"]).And.Contain([".woz", ".WOZ", ".m3u"]);
        extensions.Should().OnlyHaveUniqueItems().And.NotContain(".raw", "a capture has one for each track");
        esDe.Systems().Select(system => (system.Name, system.Added, system.IsDefault)).Should()
            .Equal(("apple2", true, false), ("c64", true, true));
    }

    /// <summary>
    ///  Adding again changes nothing until Retrocore is somewhere else or ES-DE has other emulators, and then takes both,
    ///  with the same defaults.
    /// </summary>
    [TestMethod]
    public void AnUpdateTakesWhatChanged()
    {
        EsDe esDe = Find();
        HashSet<string> defaults = ["apple2"];
        esDe.Add(App, defaults);
        string first = File.ReadAllText(CustomFile);
        esDe.IsCurrent(App).Should().BeTrue();
        esDe.Add(App, defaults);
        File.ReadAllText(CustomFile).Should().Be(first);

        esDe.IsCurrent("/elsewhere/retrocore-desktop").Should().BeFalse();
        string system = Directory.GetFiles(Program, "es_systems.xml", SearchOption.AllDirectories).Single();
        Write(system, Bundled.Replace("label=\"Second\"", "label=\"Newer\"", StringComparison.Ordinal));
        esDe.IsCurrent(App).Should().BeFalse();
        esDe.Add(App, defaults);
        Labels(XElement.Load(CustomFile), "apple2").Should().Equal("Retrocore", "First", "Newer");
        esDe.IsCurrent(App).Should().BeTrue();
    }

    /// <summary>
    ///  Removing Retrocore where a person had no list leaves none.
    /// </summary>
    [TestMethod]
    public void RemoveLeavesNoListWhereThereWasNone()
    {
        EsDe esDe = Find();
        esDe.Remove();
        esDe.Add(App, new HashSet<string>());
        esDe.Remove();
        File.Exists(CustomFile).Should().BeFalse();
    }

    /// <summary>
    ///  A person's own entry has only the command added, and is as it was once Retrocore is removed.
    /// </summary>
    /// <param name="first">Whether Retrocore is the default.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void APersonsOwnSystemIsPutBack(bool first)
    {
        Write(CustomFile, Own);
        EsDe esDe = Find();
        esDe.Add(App, first ? new HashSet<string> { "c64" } : []);
        XElement list = XElement.Load(CustomFile);
        Labels(list, "c64").Should().HaveCount(2).And.NotContainNulls().And.Contain("Retrocore");
        System(list, "c64").Element("fullname")?.Value.Should().Be("My 64");
        System(list, "c64").Element("extension")?.Value.Should().Be(".d64");
        esDe.IsCurrent(App).Should().BeTrue();

        esDe.Remove();
        File.ReadAllText(CustomFile).ReplaceLineEndings("\n").Should().Be(Own.ReplaceLineEndings("\n"));
    }

    /// <summary>
    ///  A copy that the person changed is theirs from then on: an update keeps it, and removing takes only Retrocore out.
    /// </summary>
    [TestMethod]
    public void AChangedCopyIsThePersons()
    {
        EsDe esDe = Find();
        esDe.Add(App, new HashSet<string>());
        Write(CustomFile, File.ReadAllText(CustomFile).Replace("Apple II<", "My Apples<", StringComparison.Ordinal));
        esDe.IsCurrent(App).Should().BeTrue("nothing of ES-DE's or Retrocore's changed");
        esDe.Add(App, new HashSet<string> { "apple2" });
        System(XElement.Load(CustomFile), "apple2").Element("fullname")?.Value.Should().Be("My Apples");
        esDe.IsCurrent(App).Should().BeTrue();

        esDe.Remove();
        XElement list = XElement.Load(CustomFile);
        list.Elements("system").Should().ContainSingle();
        Labels(list, "apple2").Should().Equal("First", "Second");
        File.ReadAllText(CustomFile).Should().NotContain("Retrocore");
    }

    /// <summary>
    ///  A person's list that takes the place of all of ES-DE's gets no systems it doesn't have.
    /// </summary>
    [TestMethod]
    public void AnExclusiveListGetsNoOtherSystems()
    {
        Write(CustomFile, Own.Replace("<systemList>", "<loadExclusive/>\n<systemList>", StringComparison.Ordinal));
        EsDe esDe = Find();
        esDe.Systems().Select(system => system.Name).Should().Equal("c64");
        esDe.Add(App, new HashSet<string>());
        string text = File.ReadAllText(CustomFile);
        text.Should().Contain("<loadExclusive />").And.Contain("Mine").And.Contain("\"Retrocore\"").And.NotContain("apple2");
    }

    /// <summary>
    ///  Copies stay when the person makes the list with them the only one, as ES-DE then has those systems from nowhere else.
    /// </summary>
    [TestMethod]
    public void CopiesStayInAListMadeExclusive()
    {
        EsDe esDe = Find();
        esDe.Add(App, new HashSet<string>());
        Write(CustomFile, File.ReadAllText(CustomFile).Replace("<systemList>", "<loadExclusive/>\n<systemList>", StringComparison.Ordinal));
        esDe.IsCurrent(App).Should().BeTrue();
        esDe.Add(App, new HashSet<string> { "c64" });
        esDe.Systems().Select(system => (system.Name, system.IsDefault)).Should().Equal(("apple2", false), ("c64", true));
        esDe.Remove();
        esDe.Systems().Select(system => (system.Name, system.Added)).Should().Equal(("apple2", false), ("c64", false));
    }

    /// <summary>
    ///  A command that the person wrote for Retrocore, with other options, stays as they wrote it.
    /// </summary>
    [TestMethod]
    public void APersonsOwnRetrocoreStays()
    {
        string own = Own.Replace("<command>mine.exe", "<command label=\"Retrocore\">retrocore --scale fit", StringComparison.Ordinal);
        Write(CustomFile, own);
        EsDe esDe = Find();
        esDe.Systems().Select(system => system.Name).Should().Equal("apple2");
        esDe.Add(App, new HashSet<string> { "c64" });
        Command(XElement.Load(CustomFile), "c64", "Retrocore").Should().Be("retrocore --scale fit %ROM%");
        esDe.Remove();
        File.ReadAllText(CustomFile).ReplaceLineEndings("\n").Should().Be(own.ReplaceLineEndings("\n"));
    }

    /// <summary>
    ///  A list that is not XML is refused and stays as it is.
    /// </summary>
    [TestMethod]
    public void ABrokenListIsLeftAlone()
    {
        Write(CustomFile, "<systemList><system>");
        EsDe esDe = Find();
        FluentActions.Invoking(() => esDe.Add(App, new HashSet<string>())).Should().Throw<InvalidDataException>();
        FluentActions.Invoking(esDe.Remove).Should().Throw<InvalidDataException>();
        File.ReadAllText(CustomFile).Should().Be("<systemList><system>");
    }

    /// <summary>
    ///  Games are counted in ES-DE's folder for them, which its settings can name, by whether Retrocore starts them.
    /// </summary>
    [TestMethod]
    public void GamesAreCountedWhereTheSettingsSay()
    {
        string games = Path.Join(_root, "My Games");
        Write(Path.Join(games, "apple2", "one.dsk"), "");
        Write(Path.Join(games, "apple2", "more", "two.WOZ"), "");
        Write(Path.Join(games, "apple2", "systeminfo.txt"), "");
        Write(Path.Join(games, "apple2", "track00.0.raw"), "");
        Write(Path.Join(games, "apple2", "not listed.zip"), "");
        Write(Path.Join(games, "c64", "three.d64"), "");
        Write(Path.Join(_root, "home", "ES-DE", "settings", "es_settings.xml"), $"""
            <?xml version="1.0"?>
            <bool name="Other" value="true" />
            <string name="ROMDirectory" value="{games}" />
            """);

        Find().Systems().Select(system => (system.Name, EsDe.Games(system))).Should().Equal(("apple2", 2), ("c64", 1));
    }

    /// <summary>
    ///  A portable ES-DE's data is in its own folder, or where its file says, and not in the person's.
    /// </summary>
    /// <param name="text">What portable.txt holds.</param>
    /// <param name="data">Where the data is, from the folder both are in.</param>
    [TestMethod]
    [DataRow("", "ES-DE/ES-DE")]
    [DataRow("..\n", "ES-DE")]
    public void APortableOneKeepsItsDataWithIt(string text, string data)
    {
        Write(Path.Join(Program, "portable.txt"), text);
        Path.GetFullPath(Find().CustomFile).Should().Be(Path.GetFullPath(Path.Join(_root, data, "custom_systems", "es_systems.xml")));
    }

    /// <summary>
    ///  A folder without ES-DE's own list has no ES-DE.
    /// </summary>
    [TestMethod]
    public void AnotherFolderHasNone() => EsDe.At(_root, Path.Join(_root, "home")).Should().BeNull();

    /// <summary>
    ///  With several machines named, a file goes to the one its contents say, and else to the first that takes it.
    /// </summary>
    [TestMethod]
    public void OneOfSeveralMachinesTakesAFile()
    {
        string[] ids = ["cpc6128", "cpc464"];
        CatalogMachine[] machines = [.. ids.Select(MachineCatalog.ById).OfType<CatalogMachine>()];
        string tape = Path.Join(_root, "game.cdt");
        string disk = Path.Join(_root, "game.dsk");
        Write(tape, "");
        Write(disk, "");
        Write(Path.Join(_root, "game.d64"), "");
        StartFile.On(tape, machines)?.Machine.Id.Should().Be("cpc464");
        StartFile.On(disk, machines)?.Machine.Id.Should().Be("cpc6128");
        StartFile.On(Path.Join(_root, "game.d64"), machines).Should().BeNull();
    }

    private EsDe Find() => EsDe.At(Program, Path.Join(_root, "home")) ?? throw new AssertFailedException("ES-DE was not found.");

    private static XElement System(XElement list, string name) =>
        list.Elements("system").Single(system => system.Element("name")?.Value == name);

    private static IEnumerable<string?> Labels(XElement list, string name) =>
        System(list, name).Elements("command").Select(command => command.Attribute("label")?.Value);

    private static string? Command(XElement list, string name, string label) =>
        System(list, name).Elements("command").Single(command => command.Attribute("label")?.Value == label).Value;

    private static void Write(string path, string text)
    {
        Directory.CreateDirectory(Path.GetDirectoryName(path) ?? "");
        File.WriteAllText(path, text);
    }
}
