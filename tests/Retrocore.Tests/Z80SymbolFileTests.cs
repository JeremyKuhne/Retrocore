// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug;
using Retrocore.Debug.Language;
using Retrocore.Documentation;
using Retrocore.Hosting;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The symbol files of the Z80, 8080 and 8085 machines' ROMs stand in for their sources: the names, the
///  documentation, and a listing made from the ROM that is installed.
/// </summary>
[TestClass]
public sealed class Z80SymbolFileTests
{
    private const string SymbolsFolder = "Symbols";

    // The families: the name --symbols has, and the folder of ROM sources.
    private static readonly (string Name, string Folder)[] s_families =
    [
        ("spectrum", "Spectrum"), ("zx81", "Zx81"), ("jupiterace", "JupiterAce"), ("trs80", "Trs80"),
        ("model100", "Trs80Model100"), ("kaypro", "Kaypro"), ("s100", "S100"), ("sol", "Sol"), ("imsai", "Imsai"),
        ("coleco", "Coleco"), ("msx", "Msx"), ("altair", "Altair"), ("cpc", "Cpc")
    ];

    // ROM folders with the families' symbol files and no source.
    private static string s_withoutSources = "";

    /// <summary>
    ///  Copies the symbol files alone.
    /// </summary>
    /// <param name="context">The test context.</param>
    [ClassInitialize]
    public static void Initialize(TestContext context)
    {
        _ = context;
        s_withoutSources = Directory.CreateTempSubdirectory("retrocore-nosource-").FullName;
        foreach ((_, string folder) in s_families)
        {
            string copy = Path.Join(s_withoutSources, folder, SymbolsFolder);
            Directory.CreateDirectory(copy);
            foreach (string file in Directory.EnumerateFiles(Path.Join(SdkModules.RomDirectory, folder, SymbolsFolder)))
            {
                File.Copy(file, Path.Join(copy, Path.GetFileName(file)));
            }
        }
    }

    /// <summary>
    ///  Removes the copy.
    /// </summary>
    [ClassCleanup]
    public static void Cleanup() => Directory.Delete(s_withoutSources, recursive: true);

    /// <summary>
    ///  Each symbol file is what <c>--symbols</c> makes of the sources now, and assembles to nothing.
    /// </summary>
    /// <param name="family">The family.</param>
    /// <param name="folder">Its folder.</param>
    [TestMethod]
    [DataRow("spectrum", "Spectrum")]
    [DataRow("zx81", "Zx81")]
    [DataRow("jupiterace", "JupiterAce")]
    [DataRow("trs80", "Trs80")]
    [DataRow("model100", "Trs80Model100")]
    [DataRow("kaypro", "Kaypro")]
    [DataRow("s100", "S100")]
    [DataRow("sol", "Sol")]
    [DataRow("imsai", "Imsai")]
    [DataRow("coleco", "Coleco")]
    [DataRow("msx", "Msx")]
    [DataRow("altair", "Altair")]
    [DataRow("cpc", "Cpc")]
    public void SymbolFilesFollowTheSources(string family, string folder)
    {
        string symbols = Path.Join(SdkModules.RomDirectory, folder, SymbolsFolder);
        string made = Directory.CreateTempSubdirectory("retrocore-symbols-").FullName;
        try
        {
            SymbolsCommand.Run([family, made]).Should().Be(0);
            string[] files = [.. Directory.EnumerateFiles(made).Select(file => Path.GetFileName(file)).Order()];
            files.Should().Equal(Directory.EnumerateFiles(symbols).Select(file => Path.GetFileName(file)).Order());
            foreach (string file in files)
            {
                string path = Path.Join(symbols, file);
                File.ReadAllLines(path).SequenceEqual(File.ReadAllLines(Path.Join(made, file))).Should().BeTrue(
                    $"{file} must be made again: Retrocore.Debug --symbols {family} src/Retrocore.Machines.{folder}/Roms/Symbols");

                SourceAnalysis analysis = SourceAnalysis.Assemble(path, _ => null);
                analysis.Result.Success.Should().BeTrue();
                analysis.Result.SourceMap.Sum(entry => entry.Size).Should().Be(0, file);
            }
        }
        finally
        {
            Directory.Delete(made, recursive: true);
        }
    }

    /// <summary>
    ///  With no source, each of a machine's ROMs has its names, its documentation and a listing that assembles to its bytes,
    ///  whose lines the debugger stops at.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="options">The launch options besides the SDK's ROMs, as JSON.</param>
    /// <param name="files">The symbol files of its ROMs.</param>
    [TestMethod]
    [DataRow("spectrum", """{"model": "48k"}""", "Spectrum.Spectrum48K")]
    [DataRow("spectrum", """{"model": "128k"}""", "Spectrum128.Spectrum128K", "Spectrum.Spectrum128K")]
    [DataRow("spectrum", """{"model": "plus2"}""", "Spectrum128.SpectrumPlus2", "Spectrum.Spectrum128K")]
    [DataRow("spectrum", """{"model": "plus3"}""", "Plus3Editor.SpectrumPlus3", "Plus3Syntax.SpectrumPlus3", "Plus3Dos.SpectrumPlus3", "Spectrum.SpectrumPlus3")]
    [DataRow("zx81", """{"model": "zx81"}""", "Zx81.Zx81V2")]
    [DataRow("zx81", """{"model": "ts1000"}""", "Zx81.Zx81V2")]
    [DataRow("zx81", """{"model": "ts1500"}""", "Zx81.Zx81V4")]
    [DataRow("zx81", """{"model": "zx80"}""", "Zx80.Zx80Rom")]
    [DataRow("jupiterace", "{}", "JupiterAce.Ace")]
    [DataRow("trs80", """{"rom": "level1"}""", "Level1.Level1Model1")]
    [DataRow("trs80", """{"revision": "1.2"}""", "Level2.Level2Rom12")]
    [DataRow("trs80", "{}", "Level2.Level2Rom13")]
    [DataRow("trs80model3", """{"rom": "level1"}""", "Level1.Level1Model3")]
    [DataRow("trs80model3", "{}", "Model3.Model3RomC")]
    [DataRow("trs80model3", """{"model": "4"}""", "Model3.Model4Rom")]
    [DataRow("trs80model3", """{"model": "4p"}""", "Model4PBoot.Model4PRom")]
    [DataRow("trs80model2", "{}", "Model2Boot.Model2RomV5")]
    [DataRow("model100", "{}", "Model100.Model100Rom")]
    [DataRow("model100", """{"model": "102"}""", "Model100.Tandy102Rom")]
    [DataRow("kaypro", "{}", "Kaypro2.KayproIIRom")]
    [DataRow("kaypro", """{"model": "4"}""", "Kaypro2.Kaypro4Rom")]
    [DataRow("sol", "{}", "Solos.SolosRom")]
    [DataRow("sol", """{"diskController": "northStar"}""", "Solos.SolosRom", "NorthStarBoot.NorthStarMdsA")]
    [DataRow("sol", """{"diskController": "northStarDoubleDensity"}""", "Solos.SolosRom", "NorthStarDoubleDensityBoot.NorthStarMdsAD")]
    [DataRow("altair", """{"diskController": "northStar"}""", "NorthStarBoot.NorthStarMdsA")]
    [DataRow("altair", """{"proms": ["dbl", "mbl", "hdbl"]}""", "Dbl.AltairProm", "Dbl.AltairProm", "Mbl.AltairProm", "Hdbl.AltairProm")]
    [DataRow("altair", """{"diskController": "minidisk"}""", "Mdbl.AltairProm", "Mdbl.AltairProm")]
    [DataRow("altair", """{"startProm": "dbl33", "diskController": true}""", "Dbl33.AltairProm", "Dbl33.AltairProm")]
    [DataRow("cpc", """{"model": "464"}""", "Firmware.Cpc464", "Firmware.Cpc464", "Basic.Cpc464")]
    [DataRow("cpc", """{"model": "464", "diskInterface": true}""", "Firmware.Cpc464", "Firmware.Cpc464", "Basic.Cpc464", "Amsdos.Cpc464")]
    [DataRow("cpc", """{"model": "664"}""", "Firmware.Cpc664", "Firmware.Cpc664", "Basic.Cpc664", "Amsdos.Cpc464")]
    [DataRow("cpc", "{}", "Firmware.Cpc6128", "Firmware.Cpc6128", "Basic.Cpc6128", "Amsdos.Cpc464")]
    [DataRow("imsai", """{"vio": true, "diskController": true}""", "Viorom.ImsaiVio", "Fifware.ImsaiFif")]
    [DataRow("coleco", "{}", "Os7.ColecoRom")]
    [DataRow("coleco", """{"video": "pal"}""", "Os7.ColecoRom")]
    [DataRow("adam", "{}", "Os7.ColecoRom", "Eos.AdamRom", "SmartWriter.AdamRom", "Master.AdamRom", "Keyboard.AdamRom", "DataPack.AdamRom", "Printer.AdamRom", "Disk.AdamRom", "Disk.AdamRom")]
    [DataRow("msx", "{}", "Msx.MsxSvi728")]
    [DataRow("msx", """{"model": "cx5m"}""", "Msx.MsxCx5m", "FmUnit.MsxCx5m")]
    [DataRow("msx", """{"model": "cx5m", "video": "ntsc"}""", "Msx.MsxSvi728", "FmUnit.MsxCx5m")]
    [DataRow("msx", """{"model": "nms8250"}""", "Msx.MsxNms8250", "ExtensionRom.MsxNms8250", "DiskRom.MsxNms8250")]
    [DataRow("msx", """{"model": "fsa1wx"}""", "Msx.MsxFsA1wx", "ExtensionRom.MsxFsA1wx", "KanjiDriver.MsxFsA1wx", "FmMusic.MsxFsA1wx", "DiskRom.MsxFsA1wx")]
    [DataRow("msx", """{"model": "fsa1st"}""", "Msx.MsxFsA1st", "ExtensionRom.MsxFsA1st", "KanjiDriver.MsxFsA1st", "FmMusic.MsxFsA1st", "DiskRom.MsxFsA1st", "MsxDos2.MsxFsA1st")]
    public void AMachineWithoutSourcesHasNamesAndListings(string machine, string options, params string[] files)
    {
        using DebugTargetBase target = Launch(machine, options);
        DebugInfo debug = new();
        target.AddSdkModules(debug, s_withoutSources);
        SourceMapModule[] modules = [.. debug.Modules.OfType<SourceMapModule>()];

        // MSX-DOS2's three banks have a module each, as the Adam's two disk drives do.
        modules.Select(ListingOf).Should().Equal(
            files.SelectMany(file => Enumerable.Repeat($"{file}.asm", file == "MsxDos2.MsxFsA1st" ? 3 : 1)));

        debug.Notices.Should().BeEmpty();

        // BASIC's view finds its routines by the symbol file's names as by the source's. Programs on a machine's disks have
        // sources of their own.
        BasicRom? basic = target.BasicRom;
        DebugInfo full = new();
        target.AddSdkModules(full, directory: null);
        target.BasicRom.Should().BeEquivalentTo(basic);
        string[] parts = [.. files.Select(file => $"{file[..file.IndexOf('.', StringComparison.Ordinal)]}.asm")];
        SourceMapModule[] sources =
        [
            .. full.Modules.OfType<SourceMapModule>()
                .Where(module => module.Documentation.Files.Any(file => parts.Contains(Path.GetFileName(file.Path))))
        ];

        sources.Should().HaveSameCount(modules);
        foreach ((SourceMapModule listing, SourceMapModule source) in modules.Zip(sources))
        {
            listing.Area.Should().Be(source.Area);

            // The routines' names are at the same addresses, but for the code that runs in RAM.
            (string, long)[] missing = [.. source.Labels
                .Where(label => !label.Name.Contains("::", StringComparison.Ordinal) && listing.Covers((uint)label.Value))
                .Except(listing.Labels)];

            missing.Should().BeEmpty(ListingOf(listing));
        }

        // The ROM has a line for its first label. A Sol's is in its place from the first few fetches.
        if (target is SolDebugTarget sol) { sol.Boot(0.01); }
        DebugPosition? start = debug.Position(target, (uint)modules[0].Labels.Min(label => label.Value));
        RomListing.Is(start?.Chain[^1].Path ?? "").Should().BeTrue();
    }

    /// <summary>
    ///  The entries of a ROM of the +3's have their names there, and only values in the other ROMs.
    /// </summary>
    [TestMethod]
    public void ThePlus3sEntriesAreInTheirOwnRom()
    {
        using DebugTargetBase target = Launch("spectrum", """{"model": "plus3"}""");
        DebugInfo debug = new();
        target.AddSdkModules(debug, s_withoutSources);
        SourceMapModule[] modules = [.. debug.Modules.OfType<SourceMapModule>()];
        foreach ((string name, long address, string file) in ((string, long, string)[])
            [("Dos::OpenFile", 0x0106, "Plus3Dos"), ("SyntaxRomEntry", 0x3D00, "Plus3Syntax")])
        {
            modules.Where(module => module.Labels.Contains((name, address))).Select(ListingOf)
                .Should().Equal($"{file}.SpectrumPlus3.asm");
        }
    }

    /// <summary>
    ///  Each version of the ZX Interface 1's ROM has its names and its listing.
    /// </summary>
    /// <param name="version">The version.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(2)]
    public void AnInterface1WithoutSourcesHasNamesAndAListing(int version)
    {
        using SpectrumDebugTarget target = SpectrumDebugTarget.Launch(new()
        {
            ["roms"] = "sdk",
            ["interface1"] = true,
            ["interface1Rom"] = version
        });

        DebugInfo debug = new();
        target.AddSdkModules(debug, s_withoutSources);
        debug.Modules.OfType<SourceMapModule>().Select(ListingOf)
            .Should().Equal("Spectrum.Spectrum48K.asm", $"Interface1.Interface1V{version}.asm");
    }

    /// <summary>
    ///  The names are only for the ROM they were made from.
    /// </summary>
    [TestMethod]
    public void AnotherRomHasNoNames()
    {
        byte[] rom = JupiterAceSdkModules.Build(directory: null).Rom.ToArray();
        DebugInfo debug = new();
        JupiterAceSdkModules.Module(s_withoutSources, new(new(rom)), debug).Should().NotBeNull();
        rom[^1] ^= 1;
        JupiterAceSdkModules.Module(s_withoutSources, new(new(rom)), debug).Should().BeNull();
        debug.Notices.Should().BeEmpty();
    }

    /// <summary>
    ///  FORTH's view and its source files need only the symbol file.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void ForthWorksWithoutTheSource()
    {
        string path = Path.GetTempFileName();
        try
        {
            File.WriteAllText(path, ": SQUARE DUP * ;\n: CUBE DUP SQUARE * ;\n3 CUBE .\n");
            using JupiterAceDebugTarget target = JupiterAceDebugTarget.Launch(new() { ["roms"] = "sdk" });
            target.Compile(path, s_withoutSources, static () => { });
            target.Boot(2);
            JupiterAceDebugTargetTests.Text(target).Should().Contain("27");
            DebugInfo debug = new();
            target.AddSdkModules(debug, s_withoutSources);
            target.Forth.Should().NotBeNull();
        }
        finally
        {
            File.Delete(path);
        }
    }

    /// <summary>
    ///  A source the user puts in the data folder's <c>Sdk</c>, at the SDK's path, is used in place of the SDK's, by the
    ///  debugger and the editor. One that does not assemble leaves the ROM to the SDK's, and says so.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="source">The source, from the folder of ROMs.</param>
    [TestMethod]
    [DoNotParallelize]
    [DataRow("spectrum", "Spectrum/Spectrum.asm")]
    [DataRow("zx81", "Zx81/Zx81.asm")]
    [DataRow("jupiterace", "JupiterAce/JupiterAce.asm")]
    [DataRow("trs80", "Trs80/Level2.asm")]
    [DataRow("model100", "Trs80Model100/Model100.asm")]
    [DataRow("sol", "Sol/Solos.asm")]
    public void AUsersSourceTakesTheSdksPlace(string machine, string source)
    {
        string sdk = Path.GetFullPath(Path.Join(SdkModules.RomDirectory, source));
        string own = Path.GetFullPath(Path.Join(SdkFiles.UserFolder, "Roms", source));
        using DebugTargetBase target = Launch(machine, options: "{}");
        try
        {
            Directory.CreateDirectory(Path.GetDirectoryName(own) ?? "");
            File.WriteAllText(own, File.ReadAllText(sdk));
            Modules().Notices.Should().ContainSingle()
                .Which.Should().Contain(own).And.Contain("It builds exactly this ROM.");

            Files(Modules()).Should().Contain(own).And.NotContain(sdk);
            SdkIndex.Roots(SdkModules.RomDirectory).Should().Contain(own).And.NotContain(sdk);

            File.AppendAllText(own, "\n    notAnInstruction\n");
            DebugInfo debug = Modules();
            debug.Notices.Should().ContainSingle().Which.Should().Contain(own).And.Contain("doesn't assemble");
            debug.Modules.OfType<SourceMapModule>().Should().ContainSingle();
            Files(debug).Should().Contain(sdk).And.NotContain(own);
        }
        finally
        {
            Directory.Delete(SdkFiles.UserFolder, recursive: true);
        }

        DebugInfo Modules()
        {
            DebugInfo debug = new();
            target.AddSdkModules(debug, directory: null);
            return debug;
        }

        static IEnumerable<string> Files(DebugInfo debug) =>
            debug.Modules.OfType<SourceMapModule>().Single().Documentation.Files.Select(file => file.Path);
    }

    /// <summary>
    ///  A source of the user's is built as the version that is installed, or as the nearest one when the user changed it.
    /// </summary>
    /// <param name="change">Whether the source builds no version exactly.</param>
    [TestMethod]
    [DoNotParallelize]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void AUsersSourceIsBuiltAsTheInstalledVersion(bool change)
    {
        const string Source = "Spectrum/Interface1/Interface1.asm";
        string own = Path.GetFullPath(Path.Join(SdkFiles.UserFolder, "Roms", Source));
        using SpectrumDebugTarget target = SpectrumDebugTarget.Launch(new()
        {
            ["roms"] = "sdk",
            ["interface1"] = true,
            ["interface1Rom"] = 2
        });

        try
        {
            Directory.CreateDirectory(Path.GetDirectoryName(own) ?? "");
            File.Copy(Path.Join(SdkModules.RomDirectory, Source), own);
            if (change)
            {
                const string Errors = "Interface1Errors.asm";
                string text = File.ReadAllText(Path.Join(SdkModules.RomDirectory, Path.GetDirectoryName(Source), Errors));
                File.WriteAllText(
                    Path.Join(Path.GetDirectoryName(own), Errors),
                    text.Replace("\"Invalid name\"", "\"Invalid Name\"", StringComparison.Ordinal));
            }

            DebugInfo debug = new();
            target.AddSdkModules(debug, directory: null);
            debug.Notices.Should().ContainSingle()
                .Which.Should().Contain(own).And.Contain(change ? " 13 of its " : "It builds exactly this ROM.");
        }
        finally
        {
            Directory.Delete(SdkFiles.UserFolder, recursive: true);
        }
    }

    /// <summary>
    ///  FORTH is found by the SDK's names, so a source of the user's with others, for another ROM, doesn't stop it.
    /// </summary>
    [TestMethod]
    [DoNotParallelize]
    public void ForthWorksWithAUsersOwnNames()
    {
        string own = Path.GetFullPath(Path.Join(SdkFiles.UserFolder, "Roms", "JupiterAce", "JupiterAce.asm"));
        using JupiterAceDebugTarget target = JupiterAceDebugTarget.Launch(new() { ["roms"] = "sdk" });
        try
        {
            Directory.CreateDirectory(Path.GetDirectoryName(own) ?? "");
            File.WriteAllText(own, ".cpu Z80\n.org 0\nMine:\n    DI\n    JR Mine\n    .res $2000 - 3\n");
            DebugInfo debug = new();
            target.AddSdkModules(debug, directory: null);
            (debug.Position(target, 0)?.Chain[^1].Path).Should().Be(own);
            target.Forth.Should().NotBeNull();
        }
        finally
        {
            Directory.Delete(SdkFiles.UserFolder, recursive: true);
        }
    }

    /// <summary>
    ///  A project's names are its own machine's first.
    /// </summary>
    /// <param name="machine">The project's machine.</param>
    /// <param name="variant">Its ROM's variant.</param>
    /// <param name="next">The variant looked in before the others of its family.</param>
    [TestMethod]
    [DataRow("spectrum", "Spectrum48K", "Interface1V2")]
    [DataRow("spectrumplus2", "SpectrumPlus2", "Spectrum128K")]
    [DataRow("spectrumplus2a", "SpectrumPlus3", "Interface1V2")]
    [DataRow("zx81", "Zx81V2", "Zx81V4")]
    [DataRow("zx80", "Zx80Rom", "Zx81V2")]
    [DataRow("jupiterace", "Ace", "Ace")]
    [DataRow("trs80-model4", "Model4Rom", "Model3RomC")]
    [DataRow("tandy102", "Tandy102Rom", "Model100Rom")]
    [DataRow("sol10", "SolosRom", "SolosRom")]
    [DataRow("adam", "AdamRom", "ColecoRom")]
    [DataRow("cx5m", "MsxCx5m", "MsxSvi728")]
    [DataRow("altair", "AltairProm", "AltairProm")]
    [DataRow("cpc664", "Cpc664", "Cpc6128")]
    public void AProjectsNamesAreItsMachines(string machine, string variant, string next)
    {
        RomSymbolSet.VariantFor(machine).Should().Be(variant);
        RomSymbolSet.Order(variant, variant).Should().Be(0);
        RomSymbolSet.Order(next, variant).Should().BeLessThan(RomSymbolSet.Order("Enhanced", variant));
        RomSymbolSet.All.Single(set => set.Variants.Contains(variant)).Variants
            .Should().OnlyContain(other => other == variant || RomSymbolSet.Order(next, variant) <= RomSymbolSet.Order(other, variant));
    }

    /// <summary>
    ///  The symbol files pass the editor's lint when they are all there is of a family's ROMs, and are no part of the SDK's
    ///  index when the sources are there.
    /// </summary>
    /// <param name="folder">The family's folder.</param>
    [TestMethod]
    [DataRow("Spectrum")]
    [DataRow("Zx81")]
    [DataRow("JupiterAce")]
    [DataRow("Trs80")]
    [DataRow("Trs80Model100")]
    [DataRow("Kaypro")]
    [DataRow("S100")]
    [DataRow("Sol")]
    [DataRow("Imsai")]
    [DataRow("Coleco")]
    [DataRow("Msx")]
    [DataRow("Altair")]
    [DataRow("Cpc")]
    public void DocumentationIsCleanWithoutTheSources(string folder)
    {
        string without = Path.Join(s_withoutSources, folder);
        SourceAnalysis[] sdk = [.. SourceIncludes.Roots(without)
            .Order(StringComparer.OrdinalIgnoreCase)
            .Select(file => SourceAnalysis.Assemble(file, _ => null))];

        sdk.Should().HaveCount(Directory.GetFiles(Path.Join(without, SymbolsFolder)).Length);
        string[] problems = [.. sdk
            .SelectMany(analysis => new DocumentationResolver(
                analysis.Documentation,
                analysis.OtherModules(sdk).Select(other => other.Documentation),
                isDirective: name => DirectiveDocs.Describe(name) is not null,
                isInstruction: InstructionDocs.IsMnemonic).Lint())
            .Select(problem => $"{Path.GetFileName(problem.Path)}:{problem.Line + 1}: {problem.Text}")
            .Distinct()];

        problems.Should().BeEmpty(string.Join(Environment.NewLine, problems));
        SourceIncludes.Roots(Path.Join(SdkModules.RomDirectory, folder))
            .Should().NotContain(path => Path.GetFileName(Path.GetDirectoryName(path)) == SymbolsFolder);
    }

    private static string ListingOf(SourceMapModule module) => Path.GetFileName(module.Documentation.Files.Select(file => file.Path).FirstOrDefault(RomListing.Is) ?? "");

    /// <summary>
    ///  A folder with some of a machine's sources, such as one that someone edits, has those used, with its symbol files or
    ///  not; an Altair's others are the SDK's.
    /// </summary>
    /// <param name="hasSymbols">Whether the folder has the symbol files too.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void AFolderWithSomeSourcesHasThoseUsed(bool hasSymbols)
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-partial-").FullName;
        try
        {
            string basic = Path.Join(SdkModules.RomDirectory, "Cpc", "Basic");
            string amsdos = Path.Join(folder, "Amsdos");
            Copy(basic, Path.Join(folder, "Cpc", "Basic"));
            Copy(Path.Join(SdkModules.RomDirectory, "Cpc", "Amsdos"), amsdos);
            string mbl = Path.Join(folder, "Altair", AltairSdkModules.MblSource);
            Directory.CreateDirectory(Path.GetDirectoryName(mbl) ?? "");
            File.Copy(Path.Join(AltairSdkModules.RomDirectory, AltairSdkModules.MblSource), mbl);
            if (hasSymbols)
            {
                Copy(Path.Join(s_withoutSources, "Cpc", SymbolsFolder), Path.Join(folder, "Cpc", SymbolsFolder));
                Copy(Path.Join(s_withoutSources, "Altair", SymbolsFolder), Path.Join(folder, "Altair", SymbolsFolder));
            }

            Sources("cpc", "{}").Should().Contain(Path.Join(folder, "Cpc", "Basic", CpcSdkModules.Basic))
                .And.Contain(Path.Join(amsdos, CpcSdkModules.Amsdos));

            Sources("altair", """{"proms": ["dbl", "mbl"]}""").Should().Contain(mbl)
                .And.Contain(Path.Join(AltairSdkModules.RomDirectory, AltairSdkModules.DblSource));
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        string[] Sources(string machine, string options)
        {
            using DebugTargetBase target = Launch(machine, options);
            DebugInfo debug = new();
            target.AddSdkModules(debug, folder);
            return [.. debug.Modules.OfType<SourceMapModule>().SelectMany(module => module.Documentation.Files).Select(file => file.Path)];
        }

        static void Copy(string from, string to)
        {
            Directory.CreateDirectory(to);
            foreach (string file in Directory.EnumerateFiles(from))
            {
                File.Copy(file, Path.Join(to, Path.GetFileName(file)));
            }
        }
    }

    private static DebugTargetBase Launch(string machine, string options)
    {
        JsonObject args = JsonNode.Parse(options)?.AsObject() ?? [];
        args["roms"] = "sdk";
        return machine switch
        {
            "spectrum" => SpectrumDebugTarget.Launch(args),
            "zx81" => Zx81DebugTarget.Launch(args),
            "trs80" => Trs80DebugTarget.Launch(args),
            "trs80model3" => Trs80Model3DebugTarget.Launch(args),
            "trs80model2" => Trs80Model2DebugTarget.Launch(args),
            "model100" => Trs80Model100DebugTarget.Launch(args),
            "kaypro" => KayproDebugTarget.Launch(args),
            "sol" => SolDebugTarget.Launch(args),
            "altair" => AltairDebugTarget.Launch(args),
            "cpc" => CpcDebugTarget.Launch(args),
            "imsai" => ImsaiDebugTarget.Launch(args),
            "coleco" => ColecoDebugTarget.Launch(args),
            "adam" => AdamDebugTarget.Launch(args),
            "msx" => MsxDebugTarget.Launch(args),
            _ => JupiterAceDebugTarget.Launch(args)
        };
    }
}
