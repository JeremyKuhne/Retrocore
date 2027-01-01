// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Debug;
using Retrocore.Debug.Language;
using Retrocore.Documentation;
using Retrocore.Hosting;
using Retrocore.Machines.Osi;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The symbol files of the Apple-1's and the OSI Model 400's ROMs stand in for the sources: the names, the documentation,
///  and a listing made from the ROM that is installed.
/// </summary>
[TestClass]
public sealed class FamilySymbolFileTests
{
    // What stays of each family's folder when its ROMs have no source: the symbol files, and what has no code.
    private static readonly Dictionary<string, string[]> s_kept = new()
    {
        ["Apple1"] = ["CharacterGenerator.asm"],
        ["Osi"] = ["Monitor65V.asm", "Hardware.asm"]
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
    [DataRow("osi", "Osi")]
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
    [DataRow("Osi")]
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

    // The ROM's first statement is in the listing, which assembles to the ROM's bytes.
    private static void CheckListing(DebugInfo debug, object target, string name, int origin, int size)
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
        byte[] rom = [.. Enumerable.Range(origin, size).Select(address => memory.Peek((uint)address))];
        InputFirmware.Bytes(result, origin, size).SequenceEqual(rom).Should().BeTrue(name);
    }
}
