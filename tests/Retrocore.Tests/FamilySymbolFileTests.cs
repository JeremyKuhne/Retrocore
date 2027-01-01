// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Debug;
using Retrocore.Debug.Language;
using Retrocore.Documentation;
using Retrocore.Hosting;
using Retrocore.Machines.Coco;
using Retrocore.Machines.Osi;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The symbol files of the Apple-1's, the Apple III's, the OSI Model 400's, the BBC Micro's, the 8-bit Atari's, the Color Computer's
///  and the Dragon's ROMs stand in for the sources: the names, the documentation, and a listing made from the ROM that is
///  installed.
/// </summary>
[TestClass]
public sealed class FamilySymbolFileTests
{
    // What stays of each family's folder when its ROMs have no source: the symbol files, and what has no code.
    private static readonly Dictionary<string, string[]> s_kept = new()
    {
        ["Apple1"] = ["CharacterGenerator.asm"],
        ["Apple3"] = ["Apple3Equates.asm"],
        ["Osi"] = ["Monitor65V.asm", "Hardware.asm"],
        ["Acorn"] = ["MosEquates.asm", "MosEntries.asm", "Saa5050.asm"],
        ["Atari"] = ["OsEquates.asm", "OsEntries.asm", "FloatingPointEntries.asm"],
        ["Coco"] = ["Dragon/CharacterGenerator.asm"]
    };

    private static readonly Dictionary<string, string> s_withoutSources = [];

    /// <summary>
    ///  Copies each family's folder without its ROMs' sources.
    /// </summary>
    /// <param name="context">The test context.</param>
    [ClassInitialize]
    public static void Initialize(TestContext context)
    {
        _ = context;
        foreach ((string family, string[] kept) in s_kept)
        {
            string roms = Path.Join(SdkModules.RomDirectory, family);
            string folder = Path.Join(Directory.CreateTempSubdirectory("retrocore-nosource-").FullName, family);
            string[] symbols = [.. Directory.EnumerateFiles(Path.Join(roms, "Symbols")).Select(file => Path.GetRelativePath(roms, file))];
            foreach (string name in (string[])[.. symbols, .. kept])
            {
                string copy = Path.Join(folder, name);
                Directory.CreateDirectory(Path.GetDirectoryName(copy) ?? folder);
                File.Copy(Path.Join(roms, name), copy);
            }

            s_withoutSources[family] = folder;
        }
    }

    /// <summary>
    ///  Removes the copies.
    /// </summary>
    [ClassCleanup]
    public static void Cleanup()
    {
        foreach (string folder in s_withoutSources.Values)
        {
            Directory.Delete(Path.GetDirectoryName(folder) ?? folder, recursive: true);
        }
    }

    /// <summary>
    ///  Each symbol file is what <c>--symbols</c> makes of the sources now, and assembles to nothing.
    /// </summary>
    /// <param name="command">The family, as <c>--symbols</c> has it.</param>
    /// <param name="family">The folder of its sources.</param>
    [TestMethod]
    [DataRow("apple1", "Apple1")]
    [DataRow("apple3", "Apple3")]
    [DataRow("osi", "Osi")]
    [DataRow("bbc", "Acorn")]
    [DataRow("atari", "Atari")]
    [DataRow("coco", "Coco")]
    public void SymbolFilesFollowTheSources(string command, string family)
    {
        string symbols = Path.Join(SdkModules.RomDirectory, family, "Symbols");
        string folder = Directory.CreateTempSubdirectory("retrocore-symbols-").FullName;
        try
        {
            SymbolsCommand.Run([command, folder]).Should().Be(0);
            string[] made = [.. Directory.EnumerateFiles(folder).Select(file => Path.GetFileName(file)).Order()];
            made.Should().Equal(Directory.EnumerateFiles(symbols).Select(file => Path.GetFileName(file)).Order());
            foreach (string file in made)
            {
                File.ReadAllLines(Path.Join(symbols, file)).SequenceEqual(File.ReadAllLines(Path.Join(folder, file))).Should().BeTrue(
                    $"{file} must be made again: Retrocore.Debug --symbols {command} src/Retrocore.Machines.{family}/Roms/Symbols");

                SourceAnalysis analysis = SourceAnalysis.Assemble(Path.Join(symbols, file), _ => null);
                analysis.Result.Success.Should().BeTrue(file);
                analysis.Result.SourceMap.Sum(entry => entry.Size).Should().Be(0, file);
            }
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  The symbol files pass the editor's lint when they are all there is of the ROMs, and are no part of the SDK's index
    ///  while the sources are there.
    /// </summary>
    /// <param name="family">The folder of the family's sources.</param>
    [TestMethod]
    [DataRow("Apple1")]
    [DataRow("Apple3")]
    [DataRow("Osi")]
    [DataRow("Acorn")]
    [DataRow("Atari")]
    [DataRow("Coco")]
    public void DocumentationIsCleanWithoutTheSources(string family)
    {
        SourceAnalysis[] sdk = [.. SourceIncludes.Roots(s_withoutSources[family])
            .Order(StringComparer.OrdinalIgnoreCase)
            .Select(file => SourceAnalysis.Assemble(file, _ => null))];

        string[] symbols = [.. sdk.Select(analysis => analysis.Root).Where(IsSymbols)];
        symbols.Should().HaveSameCount(Directory.GetFiles(Path.Join(s_withoutSources[family], "Symbols")));
        string[] problems = [.. sdk
            .SelectMany(analysis => new DocumentationResolver(
                analysis.Documentation,
                analysis.OtherModules(sdk).Select(other => other.Documentation),
                isDirective: name => DirectiveDocs.Describe(name) is not null,
                isInstruction: InstructionDocs.IsMnemonic).Lint())
            .Select(problem => $"{Path.GetFileName(problem.Path)}:{problem.Line + 1}: {problem.Text}")
            .Distinct()];

        problems.Should().BeEmpty(string.Join(Environment.NewLine, problems));
        SourceIncludes.Roots(Path.Join(SdkModules.RomDirectory, family)).Any(IsSymbols).Should().BeFalse();

        static bool IsSymbols(string path) => Path.GetFileName(Path.GetDirectoryName(path)) == "Symbols";
    }

    /// <summary>
    ///  Without sources, the Apple-1's Monitor, cassette PROM and BASIC have their names and a listing each, and BASIC's
    ///  programs can be debugged.
    /// </summary>
    [TestMethod]
    public void AnApple1WithoutSourcesHasNamesAndListings()
    {
        // BASIC as a tape loads it, with no source to take the names from.
        JsonObject args = new() { ["roms"] = "sdk", ["loadBasic"] = false };
        using Apple1DebugTarget target = Apple1DebugTarget.Launch(args);
        AssemblyResult basic = Apple1SdkModules.AssembleBasic(Apple1SdkModules.BasicPath(Apple1SdkModules.SdkDirectory(directory: null)));
        target.Machine.Bus.Load(0xE000, InputFirmware.Bytes(basic, 0xE000, 0x1000));
        DebugInfo debug = new();
        target.AddSdkModules(debug, s_withoutSources["Apple1"]);
        CheckListing(debug, target, "WozMonitor.Apple1.asm", 0xFF00, 0x100);
        CheckListing(debug, target, "Aci.Apple1.asm", 0xC100, 0x100);
        CheckListing(debug, target, "Basic.Apple1.asm", 0xE000, 0x1000);
        debug.Resolve("ECHO").Should().Be(0xFFEF);
        target.SupportsGuestInput.Should().BeTrue();
        using Apple1DebugTarget usual = Apple1DebugTarget.Launch(new JsonObject { ["roms"] = "sdk" });
        target.BasicRom.Should().NotBeNull().And.BeEquivalentTo(usual.BasicRom);
        Apple1SdkModules.BasicNames.Should().OnlyContain(name => debug.Resolve(name) >= 0xE000);
    }

    /// <summary>
    ///  With the PROMs' dumps and neither BASIC's source nor its dump, an Apple-1 starts without BASIC; a launch that
    ///  asks for it is refused.
    /// </summary>
    [TestMethod]
    public void AnApple1WithoutBasicStarts()
    {
        string dumps = Directory.CreateTempSubdirectory("retrocore-dumps-").FullName;
        try
        {
            string sources = Apple1SdkModules.SdkDirectory(directory: null);
            AssemblyResult monitor = Apple1SdkModules.AssembleMonitor(Path.Join(sources, "WozMonitor.asm"));
            AssemblyResult cassette = Apple1SdkModules.AssembleCassette(Path.Join(sources, "Aci.asm"));
            File.WriteAllBytes(Path.Join(dumps, "wozmon.bin"), monitor.Sections[0].Bytes.ToArray());
            File.WriteAllBytes(Path.Join(dumps, "aci.bin"), cassette.Sections[0].Bytes.ToArray());
            JsonObject args = new() { ["romDirectory"] = dumps, ["sdkRoms"] = s_withoutSources["Apple1"] };
            using Apple1DebugTarget target = Apple1DebugTarget.Launch(args);
            target.BasicActive.Should().BeFalse();
            target.Invoking(target => target.StartBasic()).Should().Throw<InvalidOperationException>();
            args["loadBasic"] = true;
            FluentActions.Invoking(() => Apple1DebugTarget.Launch(args)).Should().Throw<InvalidOperationException>();
        }
        finally
        {
            Directory.Delete(dumps, recursive: true);
        }
    }

    /// <summary>
    ///  Without sources, each of the Model 400's PROMs has its names and a listing.
    /// </summary>
    /// <param name="model">The CPU.</param>
    /// <param name="monitor">The monitor.</param>
    /// <param name="bootProm">Whether the boot PROM is in.</param>
    /// <param name="listing">The monitor's symbol file.</param>
    /// <param name="origin">The monitor's first address.</param>
    [TestMethod]
    [DataRow("6502", "65a", true, "Monitor65A.Osi65A.asm", 0xFE00)]
    [DataRow("6800", "68a", false, "Monitor68A2.Osi68A.asm", 0xFE00)]
    [DataRow("6800", "68a2", false, "Monitor68A2.Osi68A2.asm", 0xFF00)]
    public void AnOsi400WithoutSourcesHasNamesAndListings(string model, string monitor, bool bootProm, string listing, int origin)
    {
        JsonObject args = new() { ["model"] = model, ["monitor"] = monitor, ["bootProm"] = bootProm };
        IDebugTarget target = Osi400Launch.Launch(args);
        DebugInfo debug = new();
        target.Program.AddSdkModules(debug, s_withoutSources["Osi"]);
        CheckListing(debug, target, listing, origin, 0x100);
        if (bootProm) { CheckListing(debug, target, "Boot.Osi65A.asm", 0xFF00, 0x100); }
    }

    /// <summary>
    ///  Without sources, a BBC Micro's MOS, BASIC and DNFS have their names and a listing each, and what the debugger knows of
    ///  the MOS's keyboard wait and of BASIC is the same.
    /// </summary>
    [TestMethod]
    public void ABbcMicroWithoutSourcesHasNamesAndListings()
    {
        JsonObject args = new() { ["model"] = "bbcb", ["roms"] = "sdk" };
        using BbcDebugTarget target = BbcDebugTarget.Launch(args), usual = BbcDebugTarget.Launch(args);
        DebugInfo debug = new(), sources = new();
        target.AddSdkModules(debug, s_withoutSources["Acorn"]);
        usual.AddSdkModules(sources, directory: null);
        target.BasicRom.Should().NotBeNull().And.BeEquivalentTo(usual.BasicRom);
        string[] names = [.. BbcSdkModules.BasicNames, .. BbcSdkModules.InputNames, "OSWRCH", "OSBYTE"];
        names.Should().OnlyContain(name => debug.Resolve(name) == sources.Resolve(name));
        debug.Modules.OfType<SourceMapModule>().Should().HaveCount(3);

        // BASIC starts, at its prompt and with its ROM in.
        target.Machine.Run(4_000_000);
        for (int step = 0; step < 100_000 && target.WaitingForInput() is null; step++) { target.Machine.StepCycle(); }
        target.WaitingForInput().Should().NotBeNull();
        CheckListing(debug, target, "Mos.Bbc.asm", 0xC000, 0x4000, [.. target.Machine.Bus.MosRom]);
        CheckListing(debug, target, "BbcBasic.Bbc.asm", 0x8000, 0x4000);
    }

    /// <summary>
    ///  Without sources, an Atari's OS, BASIC, floating point package and drive have their names and a listing each, and what
    ///  the debugger knows of BASIC is the same.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="version">The version of its OS, or null for the usual one.</param>
    /// <param name="os">The OS's symbol file.</param>
    /// <param name="basic">BASIC's.</param>
    /// <param name="modules">How many parts have names.</param>
    [TestMethod]
    [DataRow("atari800", "b", "Os.AtariB.asm", "AtariBasic.AtariB.asm", 4)]
    [DataRow("atari800", "a", "Os.AtariA.asm", "AtariBasic.AtariB.asm", 4)]
    [DataRow("atari600xl", null, "OsXl.AtariXl1.asm", "AtariBasic.AtariB.asm", 3)]
    [DataRow("atari800xl", null, "OsXl.AtariXl2.asm", "AtariBasic.AtariB.asm", 3)]
    [DataRow("atari65xe", "3", "OsXl.AtariXl3.asm", "AtariBasic.AtariB.asm", 3)]
    public void AnAtariWithoutSourcesHasNamesAndListings(string model, string? version, string os, string basic, int modules)
    {
        JsonObject args = new() { ["model"] = model, ["roms"] = "sdk", ["basicCartridge"] = "b", ["diskDrives"] = 1 };
        if (version is not null) { args["os"] = version; }
        using AtariDebugTarget target = AtariDebugTarget.Launch(args), usual = AtariDebugTarget.Launch(args);
        DebugInfo debug = new(), sources = new();
        target.AddSdkModules(debug, s_withoutSources["Atari"]);
        usual.AddSdkModules(sources, directory: null);
        string[] names = [.. AtariSdkModules.BasicNames, "CIOV", "SIOV", "AFP", "RTCLOK"];
        names.Should().OnlyContain(name => debug.Resolve(name) == sources.Resolve(name));
        target.Basic.Should().NotBeNull();
        target.BasicRom.Should().NotBeNull().And.BeEquivalentTo(usual.BasicRom);
        debug.Modules.OfType<SourceMapModule>().Should().HaveCount(modules);
        string listing = CheckListing(debug, target, os, 0xE000, 0x2000);
        if (target.Machine.Bus.Roms.Image.Length == Machines.Atari.AtariRoms.XlSize)
        {
            // BASIC isn't mapped until the OS runs.
            AtariMachineTests.RunToReady(target.Machine);
            debug.Resolve("SELF_TEST_MENU").Should().Be(sources.Resolve("SELF_TEST_MENU")).And.NotBe(0);

            // A zero-page address in two bytes, hardware by its name, and code that runs elsewhere.
            listing.Should().Contain("    stx a:APPMHI ").And.Contain("    lda PORTB ").And.Contain(".logicalorg $5000");
        }

        CheckListing(debug, target, basic, 0xA000, 0x2000);
    }

    /// <summary>
    ///  Without its source, or with a dump whose copyright notice differs, an Apple III's boot ROM has its names and a
    ///  listing. A ROM that differs elsewhere has neither.
    /// </summary>
    /// <param name="hasSource">Whether the source is there.</param>
    /// <param name="change">The address of a byte of the ROM that is changed, or 0 for none.</param>
    [TestMethod]
    [DataRow(false, 0)]
    [DataRow(false, 0xFFD5)]
    [DataRow(true, 0xFFD5)]
    [DataRow(false, 0xF800)]
    public void AnAppleIIIWithoutSourcesHasNamesAndAListing(bool hasSource, int change)
    {
        string sources = Apple3SdkModules.Directory(directory: null);
        byte[] rom = Apple3SdkModules.AssembleBootRom(Path.Join(sources, Apple3SdkModules.BootRomSource)).Sections[0].Bytes.ToArray();
        if (change != 0) { rom[change - Apple3SdkModules.BootRomOrigin] ^= 1; }
        byte[] sequencer = SdkModules.AssembleDiskII(SdkModules.DiskIIPath("Sequencer16.asm"), origin: 0).Sections[0].Bytes.ToArray();
        Apple3DebugTarget target = new(new(new(rom, sequencer)));
        DebugInfo debug = new();
        target.AddSdkModules(debug, hasSource ? sources : s_withoutSources["Apple3"]);
        if (change == 0xF800)
        {
            debug.Position(target, 0xF901).Should().BeNull();
            return;
        }

        debug.Resolve("REGRWTS").Should().Be(0xF000);

        // The listing leaves the notice out.
        rom.AsSpan(0xFC0, 0x30).Clear();
        string listing = CheckListing(debug, target, "BootRom.Apple3.asm", 0xF000, 0x1000, rom);
        listing.Should().Contain("sta ENVIRON ").And.Contain("lda MOTOROFF,X ");
    }

    /// <summary>
    ///  Without sources, a Color Computer's, a clone's and a Dragon's ROMs have their names and a listing each, and what the
    ///  debugger knows of BASIC is the same.
    /// </summary>
    /// <param name="model">The model, with the version of its BASICs where it isn't the usual one.</param>
    /// <param name="modules">How many parts have names.</param>
    /// <param name="listings">The symbol files of the ROMs that are mapped after a reset, with their addresses.</param>
    [TestMethod]
    [DataRow("coco1 1.0", 3, "ColorBasic.Coco10.asm A000", "ExtendedBasic.Coco10.asm 8000", "DiskBasic.Coco11.asm C000")]
    [DataRow("coco1 1.1", 3, "ColorBasic.Coco11.asm A000", "ExtendedBasic.Coco11.asm 8000", "DiskBasic.Coco11.asm C000")]
    [DataRow("coco2", 3, "ColorBasic.Coco12.asm A000", "ExtendedBasic.Coco11.asm 8000", "DiskBasic.Coco11.asm C000")]
    [DataRow("coco2 1.3", 3, "ColorBasic.Coco12.asm A000", "ExtendedBasic.Coco11.asm 8000", "DiskBasic.Coco11.asm C000")]
    [DataRow("coco3", 4, "ColorBasic.Coco3.asm A000", "ExtendedBasic.Coco3.asm 8000", "DiskBasic.Coco11.asm C000")]
    [DataRow("microsep3", 4, "ColorBasic.Coco3.asm A000", "ExtendedBasic.Coco3.asm 8000", "DiskBasic.Coco11.asm C000")]
    [DataRow("color64", 3, "ColorBasic.Coco11.asm A000", "ExtendedBasic.Coco10.asm 8000", "DiskBasic.Coco11.asm C000")]
    [DataRow("cp400", 3, "ColorBasic.Coco11.asm A000", "ExtendedBasic.Coco11.asm 8000", "DiskBasic.Cp400.asm C000")]
    [DataRow("mx1600", 3, "ColorBasic.Mx1600.asm A000", "ExtendedBasic.Coco11.asm 8000", "DiskBasic.Coco11.asm C000")]
    [DataRow("cd6809", 3, "ColorBasic.Coco11.asm A000", "ExtendedBasic.Coco10.asm 8000", "DiskBasic.Cd6809.asm C000")]
    [DataRow("microsep1600", 4, "ColorBasic.Microsep1600.asm A000", "ExtendedBasic.Microsep1600.asm 8000", "SpanishBasic.Microsep1600.asm F000")]
    [DataRow("dragon32", 2, "DragonBasic.Dragon32.asm 8000", "DragonDos.DragonDos10.asm C000")]
    [DataRow("dragon64", 3, "DragonBasic.Dragon64.asm 8000", "DragonDos.DragonDos10.asm C000")]
    [DataRow("tano64", 3, "DragonBasic.Dragon64.asm 8000", "DragonDos.SuperDosE7T.asm C000")]
    [DataRow("dragon200e", 3, "DragonBasic.Dragon200E.asm 8000", "DragonDos.DragonDos10.asm C000")]
    public void AColorComputerWithoutSourcesHasNamesAndListings(string model, int modules, params string[] listings)
    {
        bool dragon = listings[0].StartsWith("Dragon", StringComparison.Ordinal);
        string[] parts = model.Split(' ');
        JsonObject args = new()
        {
            ["machine"] = dragon ? "dragon" : "coco",
            ["model"] = parts[0],
            ["roms"] = "sdk",
            ["diskController"] = true
        };

        if (parts.Length > 1)
        {
            args["colorBasic"] = parts[1];
            args["extendedBasic"] = parts[1] == "1.0" ? "1.0" : "1.1";
        }

        using CocoDebugTarget target = CocoDebugTarget.Launch(args), usual = CocoDebugTarget.Launch(args);
        DebugInfo debug = new(), sources = new();
        target.AddSdkModules(debug, s_withoutSources["Coco"]);
        usual.AddSdkModules(sources, directory: null);
        if (!dragon) { target.BasicRom.Should().NotBeNull(); }
        target.BasicRom.Should().BeEquivalentTo(usual.BasicRom);
        string[] names = [.. dragon ? [] : CocoSdkModules.BasicNames, "TXTTAB", "FRMEVL", "NEWSTT"];
        names.Should().OnlyContain(name => debug.Resolve(name) == sources.Resolve(name));
        debug.Modules.OfType<SourceMapModule>().Should().HaveCount(modules);
        sources.Modules.OfType<SourceMapModule>().Should().HaveCount(modules);
        foreach (string listing in listings)
        {
            string[] entry = listing.Split(' ');
            CheckListing(debug, target, entry[0], Convert.ToInt32(entry[1], 16), entry[0].StartsWith("SpanishBasic", StringComparison.Ordinal) ? 0xF00 : 0x2000);
        }
    }

    /// <summary>
    ///  A clone with a disk ROM that is neither Tandy's nor its maker's still has its BASIC's names, and no lines for that ROM.
    /// </summary>
    /// <param name="model">The clone.</param>
    [TestMethod]
    [DataRow(CocoModel.Mx1600)]
    [DataRow(CocoModel.Microsep1600)]
    [DataRow(CocoModel.Cd6809)]
    public void ACloneWithAnotherDiskRomHasItsBasicsNames(CocoModel model)
    {
        CocoConfiguration configuration = new() { Model = model };
        CocoDebugTarget target = new(new(configuration, CocoTestRoms.Load(model), new CocoDiskController(new byte[0x2000])));
        DebugInfo debug = new();
        target.AddSdkModules(debug, directory: null);
        target.BasicRom.Should().NotBeNull();
        debug.Position(target, 0xC100).Should().BeNull();
    }

    /// <summary>
    ///  Without sources, the CoCo 3's start-up, which copies its ROM to RAM and patches it there, and the RS-232 Pak's ROM
    ///  have their names and a listing each, and the debugger knows where a missing line raises its error past the hook.
    /// </summary>
    [TestMethod]
    public void ACoCo3sRomWithoutSourcesHasNamesInRam()
    {
        JsonObject args = new() { ["machine"] = "coco", ["model"] = "coco3", ["roms"] = "sdk", ["rs232Pak"] = true };
        using CocoDebugTarget target = CocoDebugTarget.Launch(args), usual = CocoDebugTarget.Launch(args);
        DebugInfo debug = new(), sources = new();
        target.AddSdkModules(debug, s_withoutSources["Coco"]);
        usual.AddSdkModules(sources, directory: null);
        target.BasicRom.Should().NotBeNull().And.BeEquivalentTo(usual.BasicRom);
        (target.BasicRom?.Stops.Keys).Should().Contain((ushort)sources.Resolve(CocoSdkModules.UnhookedErrorName));
        CheckListing(debug, target, "Rs232Pak.CocoPak.asm", 0xC000, 0x1000);
        target.Machine.Run(4 * (ulong)CocoTiming.ClockHertz);
        int[] known = [.. Enumerable.Range(0x8000, 0x7F00).Where(address => Place(address) is not null)];
        known.Length.Should().BeGreaterThan(9_000);
        Path.GetFileName(Place(0xE429)).Should().Be("Coco3.Coco3.asm");

        string? Place(int address) => debug.Position(target, (uint)address)?.Chain[^1].Path;
    }

    /// <summary>
    ///  A source the user puts in the data folder's <c>Sdk</c>, at the SDK's path, is used in place of the SDK's source and
    ///  in place of the symbol file.
    /// </summary>
    [TestMethod]
    [DoNotParallelize]
    public void AUsersSourceComesFirst()
    {
        try
        {
            using Apple1DebugTarget apple1 = Apple1DebugTarget.Launch(new JsonObject { ["roms"] = "sdk" });
            Check(apple1, "Apple1", "WozMonitor.asm", 0xFF00);
            Check(Osi400Launch.Launch([]), "Osi", "Monitor65A.asm", 0xFE00);
        }
        finally
        {
            Directory.Delete(SdkFiles.UserFolder, recursive: true);
        }

        static void Check(IDebugTarget target, string family, string name, int origin)
        {
            string sdk = Path.Join(SdkModules.RomDirectory, family, name);
            string path = Path.Join(SdkFiles.UserFolder, Path.GetRelativePath(SdkModules.SdkDirectory, sdk));
            Directory.CreateDirectory(Path.GetDirectoryName(path) ?? "");
            File.Copy(sdk, path);
            DebugInfo debug = new();
            target.Program.AddSdkModules(debug, directory: null);
            debug.Notices.Should().ContainSingle().Which.Should().Contain(path).And.Contain("It builds exactly this ROM.");
            (debug.Position((IDebugMemory)target, (uint)origin)?.Chain[^1].Path).Should().Be(path);

            File.AppendAllText(path, "\n    notAnInstruction\n");
            debug = new();
            target.Program.AddSdkModules(debug, directory: null);
            debug.Notices.Should().ContainSingle().Which.Should().Contain("doesn't assemble");
            (debug.Position((IDebugMemory)target, (uint)origin)?.Chain[^1].Path).Should().Be(sdk);
        }
    }

    /// <summary>
    ///  A source of the user's own that builds something else changes names only: what the debugger knows of the BASIC and the
    ///  Monitor that run stays. With an image of another version, a source that doesn't assemble doesn't bring in the SDK's.
    /// </summary>
    [TestMethod]
    [DoNotParallelize]
    public void AnEditedSourceLeavesTheMachineAsItIs()
    {
        try
        {
            using Apple1DebugTarget target = Apple1DebugTarget.Launch(new JsonObject { ["roms"] = "sdk" });
            BasicRom? basic = target.BasicRom;
            const string Program = ".include \"Program.asm\"\n", Interpreter = ".include \"Interpreter.asm\"\n";
            Put("Apple1/Basic/Basic.asm", source => source.Replace(Program + Interpreter, Interpreter + Program));
            Put("Apple1/WozMonitor.asm", source => source.Replace("CMP #$9B", "CMP #$9C"));
            DebugInfo debug = new();
            target.AddSdkModules(debug, directory: null);
            debug.Notices.Should().HaveCount(2);
            debug.Notices.Should().OnlyContain(notice => notice.Contains("bytes differ from this ROM"));
            target.BasicRom.Should().BeEquivalentTo(basic);
            target.SupportsGuestInput.Should().BeTrue();

            byte[] image = new byte[0x100];
            image[0x35] = 0xD8;
            image[0xFC] = 0x35;
            image[0xFD] = 0xFE;
            Put("Osi/Monitor65A.asm", source => $"{source}\n    notAnInstruction\n");
            Osi400M6502DebugTarget osi = new(new Osi400M6502Machine(new(), new(image)));
            debug = new();
            osi.AddSdkModules(debug, directory: null);
            debug.Notices.Should().ContainSingle();
            debug.Modules.Should().BeEmpty();
        }
        finally
        {
            Directory.Delete(SdkFiles.UserFolder, recursive: true);
        }

        static void Put(string name, Func<string, string> edit)
        {
            string sdk = Path.Join(SdkModules.RomDirectory, name);
            string path = Path.Join(SdkFiles.UserFolder, Path.GetRelativePath(SdkModules.SdkDirectory, sdk));
            Directory.CreateDirectory(Path.GetDirectoryName(path) ?? "");
            string source = File.ReadAllText(sdk);
            string edited = edit(source);
            edited.Should().NotBe(source);
            File.WriteAllText(path, edited);
        }
    }

    /// <summary>
    ///  A ROM that Retrocore doesn't know has the lines and names of a source of the user's own that builds it, and only then.
    /// </summary>
    [TestMethod]
    [DoNotParallelize]
    public void AUsersOwnRomHasItsSource()
    {
        string acorn = Path.Join(SdkFiles.UserFolder, "Roms", "Acorn"), atari = Path.Join(SdkFiles.UserFolder, "Roms", "Atari");
        try
        {
            string mos = Own(acorn, "Acorn", "Mos.asm", "Mos/Vdu.asm", "CR, \"BBC", "CR, \"ABC");
            byte[] characters = BbcSdkModules.AssembleCharacters(BbcSdkModules.RomDirectory).Sections[0].Bytes.ToArray();
            byte[] image = BbcSdkModules.AssembleRom(mos, BbcSdkModules.MosOrigin).Sections[0].Bytes.ToArray();
            BbcSdkModules.IsMos(image).Should().BeFalse();
            BbcDebugTarget bbc = new(new(new(image, characters)));
            Check(bbc, mos, 0xFFEE);
            bbc.SupportsGuestInput.Should().BeTrue();

            string os = Own(atari, "Atari", "Os.asm", "Os/Editor.asm", "lda #$FF", "lda #$FE");
            image = [.. new byte[0x800], .. AtariSdkModules.Assemble(os, 0xE000, 0x2000, AtariSdkModules.OsRevisionA).Sections[0].Bytes.Span];
            AtariSdkModules.OsVersionOf(image.AsSpan(0x800)).Should().BeNull();
            AtariDebugTarget target = new(new(new(image)));
            Check(target, os, 0xE456);

            // Another image is not that source's.
            image[0x1000] ^= 1;
            DebugInfo debug = new();
            new AtariDebugTarget(new(new(image))).AddSdkModules(debug, directory: null);
            debug.Position(target, 0xE456).Should().BeNull();
        }
        finally
        {
            Directory.Delete(SdkFiles.UserFolder, recursive: true);
        }

        static void Check(IDebugTarget target, string path, uint address)
        {
            DebugInfo debug = new();
            target.Program.AddSdkModules(debug, directory: null);
            debug.Notices.Should().ContainSingle().Which.Should().Contain(path).And.Contain("It builds exactly this ROM.");
            debug.Position((IDebugMemory)target, address).Should().NotBeNull();
        }

        // Copies a source and a changed file that it includes.
        static string Own(string folder, string family, string name, string part, string text, string other)
        {
            string sdk = Path.Join(SdkModules.RomDirectory, family);
            Directory.CreateDirectory(Path.GetDirectoryName(Path.Join(folder, part)) ?? "");
            File.Copy(Path.Join(sdk, name), Path.Join(folder, name));
            string source = File.ReadAllText(Path.Join(sdk, part));
            int at = source.IndexOf(text, StringComparison.Ordinal);
            at.Should().BePositive();
            File.WriteAllText(Path.Join(folder, part), $"{source[..at]}{other}{source[(at + text.Length)..]}");
            return Path.Join(folder, name);
        }
    }

    // The ROM's first statement is in the listing, which assembles to the ROM's bytes.
    private static string CheckListing(DebugInfo debug, object target, string name, int origin, int size, byte[]? rom = null)
    {
        IDebugMemory memory = (IDebugMemory)target;
        string path = Enumerable.Range(origin, size)
            .Select(address => debug.Position(memory, (uint)address)?.Chain[^1].Path)
            .FirstOrDefault(path => path is not null) ?? "";

        Path.GetFileName(path).Should().Be(name);
        RomListing.Is(path).Should().BeTrue();
        AssemblyOptions options = new(((IDebugProcessor)target).Cpu, 0, 0x10000)
        {
            SourceResolver = new SdkSourceResolver()
        };

        AssemblyResult result = SdkModules.AssembleAnyCpu(new AssemblySource(File.ReadAllText(path), path), options);
        result.Diagnostics.Should().BeEmpty();
        rom ??= [.. Enumerable.Range(origin, size).Select(address => memory.Peek((uint)address))];
        InputFirmware.Bytes(result, origin, size).SequenceEqual(rom).Should().BeTrue(name);
        return File.ReadAllText(path);
    }
}
