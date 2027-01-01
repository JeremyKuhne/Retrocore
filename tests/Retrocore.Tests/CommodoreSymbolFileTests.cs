// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Debug;
using Retrocore.Debug.Language;
using Retrocore.Documentation;
using Retrocore.Hosting;
using Retrocore.Machines.Commodore.C128;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The symbol files of the 64, VIC-20, PET, 128 and their drives stand in for the ROMs' sources: the names, the
///  documentation, and a listing made from the ROM that is installed.
/// </summary>
[TestClass]
public sealed class CommodoreSymbolFileTests
{
    private const string Remake = "Retrocore.Debug --symbols commodore src/Retrocore.Machines.Commodore/Roms";

    private static readonly string s_roms = Path.Join(SdkModules.RomDirectory, "Commodore");

    // The SDK's Commodore folder with the symbol files, the PET's equates and the character ROMs' sources, which have none.
    private static string s_withoutSources = "";

    // What the debugger looks up to start, step and show BASIC programs, and the PET's to type in them.
    private static readonly string[] s_basicNames =
    [
        "MAIN", "NEWSTT", "GONE", "ERROR", "RUN", "CONT", "STOP", "END", "CHRGET", "CURLIN", "TXTPTR", "TXTTAB", "VARTAB",
        "ARYTAB", "STREND", "FRETOP", "MEMSIZ", "OLDTXT", "SUBFLG", "TEMPPT", "TEMPST", "STKEND", "STKBOT", "TOS",
        "RUNMOD", "TRAPNO", "ERRTAB", "NERROR", "ERR01", "BITS", "CHRRTS", "ZERO", "LOOP3",
        "DFLTN", "NDX", "KEYD"
    ];

    /// <summary>
    ///  Copies the SDK's Commodore sources without those of the ROMs that have symbol files.
    /// </summary>
    /// <param name="context">The test context.</param>
    [ClassInitialize]
    public static void Initialize(TestContext context)
    {
        _ = context;
        s_withoutSources = Directory.CreateTempSubdirectory("retrocore-nosource-").FullName;
        foreach (string file in Directory.EnumerateFiles(s_roms, "*", SearchOption.AllDirectories))
        {
            if (!IsSymbols(file) && Path.GetFileName(file) is not ("PetEquates.asm" or "CharacterGenerator.asm" or "GcrProm.asm"))
            {
                continue;
            }

            string copy = Path.Join(s_withoutSources, Path.GetRelativePath(s_roms, file));
            Directory.CreateDirectory(Path.GetDirectoryName(copy) ?? "");
            File.Copy(file, copy);
        }
    }

    /// <summary>
    ///  Removes the copy.
    /// </summary>
    [ClassCleanup]
    public static void Cleanup() => Directory.Delete(s_withoutSources, recursive: true);

    /// <summary>
    ///  Each symbol file is what <c>--symbols</c> makes of the sources now, so a change to a source brings its symbols.
    /// </summary>
    [TestMethod]
    public void SymbolFilesFollowTheSources()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-symbols-").FullName;
        try
        {
            SymbolsCommand.Run(["commodore", folder]).Should().Be(0);
            string[] made = [.. Symbols(folder)];
            made.Should().HaveCount(36).And.Equal(Symbols(s_roms));
            foreach (string file in made)
            {
                File.ReadAllLines(Path.Join(s_roms, file)).SequenceEqual(File.ReadAllLines(Path.Join(folder, file))).Should().BeTrue(
                    $"{file} must be made again: {Remake}");
            }
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A symbol file has no instruction and no data: it assembles to nothing.
    /// </summary>
    [TestMethod]
    public void SymbolFilesHaveNoBytes()
    {
        foreach (string file in Symbols(s_roms))
        {
            SourceAnalysis analysis = SourceAnalysis.Assemble(Path.Join(s_roms, file), _ => null);
            analysis.Result.Success.Should().BeTrue(file);
            analysis.Result.SourceMap.Sum(entry => entry.Size).Should().Be(0, file);
        }
    }

    /// <summary>
    ///  With no source, each part of a 64's ROMs has its names and a listing.
    /// </summary>
    /// <param name="revision">The kernal chip's revision.</param>
    /// <param name="basic">The symbol file of BASIC.</param>
    [TestMethod]
    [DataRow(1, "C64R1")]
    [DataRow(2, "C64R3")]
    [DataRow(3, "C64R3")]
    public void ACommodore64WithoutSourcesHasNamesAndListings(int revision, string basic)
    {
        using C64DebugTarget target = C64DebugTarget.Launch(new() { ["roms"] = "sdk", ["kernal"] = revision });
        DebugInfo debug = WithoutSources(target);
        debug.Resolve("CHROUT").Should().Be(0xFFD2);

        // BASIC's second part is at the start of the kernal's chip.
        CheckListing(debug, target, $"Basic.{basic}.asm", (0xA000, 0xBFFF), (0xE000, C64SdkModules.BasicEnd(revision) - 1));
        CheckListing(debug, target, $"Kernal.C64R{revision}.asm", (C64SdkModules.BasicEnd(revision), 0xFFFF));
    }

    /// <summary>
    ///  With no source, each part of a VIC-20's ROMs has its names and a listing.
    /// </summary>
    /// <param name="video">The video standard.</param>
    /// <param name="kernal">The symbol file of the kernal.</param>
    [TestMethod]
    [DataRow("ntsc", "Vic20Ntsc")]
    [DataRow("pal", "Vic20Pal")]
    public void AVic20WithoutSourcesHasNamesAndListings(string video, string kernal)
    {
        using Vic20DebugTarget target = Vic20DebugTarget.Launch(new() { ["roms"] = "sdk", ["video"] = video });
        DebugInfo debug = WithoutSources(target);
        debug.Resolve("CHROUT").Should().Be(0xFFD2);
        CheckListing(debug, target, "Basic.Vic20Ntsc.asm", (Vic20SdkModules.BasicOrigin, Vic20SdkModules.KernalOrigin - 1));
        CheckListing(debug, target, $"Kernal.{kernal}.asm", (Vic20SdkModules.KernalOrigin, 0xFFFF));
    }

    /// <summary>
    ///  With no source, each part of a PET's ROMs has its names and a listing, with BASIC 1's patch among the editor's
    ///  bytes in BASIC's.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="revision">The BASIC chips' revision.</param>
    /// <param name="basic">The symbol file of BASIC.</param>
    /// <param name="editor">The symbol file of the editor.</param>
    /// <param name="editorStart">The address of the editor's own code.</param>
    [TestMethod]
    [DataRow("pet2001", "revised", "Basic1.Pet1", "Editor1.Pet1", 0xE1E1)]
    [DataRow("pet2001", "original", "Basic1.Pet1Original", "Editor1.Pet1", 0xE1E1)]
    [DataRow("pet2001-basic2", "revised", "Basic2.Pet2", "Editor2.Pet2", 0xE1DE)]
    [DataRow("pet4032", "revised", "Basic4.Pet4", "Editor4.Pet4", 0xE000)]
    [DataRow("pet4032", "original", "Basic4.Pet4Original", "Editor4.Pet4", 0xE000)]
    [DataRow("pet4032-business", "revised", "Basic4.Pet4", "Editor4.Pet4Business", 0xE000)]
    public void APetWithoutSourcesHasNamesAndListings(string model, string revision, string basic, string editor, int editorStart)
    {
        using PetDebugTarget target = PetDebugTarget.Launch(new()
        {
            ["roms"] = "sdk",
            ["model"] = model,
            ["basicRevision"] = revision
        });

        DebugInfo debug = WithoutSources(target);
        char version = basic[5];
        int start = version == '4' ? 0xB000 : 0xC000;
        if (version == '1')
        {
            CheckListing(debug, target, $"{basic}.asm", (start, editorStart - 1), (0xE7F3, 0xE7F8));
            CheckListing(debug, target, $"{editor}.asm", (editorStart, 0xE7F2), (0xE7F9, 0xE7FF));
        }
        else
        {
            CheckListing(debug, target, $"{basic}.asm", (start, editorStart - 1));
            CheckListing(debug, target, $"{editor}.asm", (editorStart, 0xE7FF));
        }

        CheckListing(debug, target, $"Kernal{version}.Pet{version}.asm", (0xF000, 0xFFFF));
    }

    /// <summary>
    ///  With no source, each part of a 128's ROMs has its names and a listing, BASIC and the kernal of its 64 mode too.
    /// </summary>
    /// <param name="year">The ROMs' year.</param>
    [TestMethod]
    [DataRow(1985)]
    [DataRow(1986)]
    public void ACommodore128WithoutSourcesHasNamesAndListings(int year)
    {
        using C128DebugTarget target = C128DebugTarget.Launch(new() { ["roms"] = "sdk", ["romYear"] = year });
        DebugInfo debug = WithoutSources(target);
        debug.Resolve("CHROUT").Should().Be(0xFFD2);

        // The Z80 starts, and hands over to the 8502, with the ROMs in its memory.
        target.Boot(3);
        CheckListing(debug, target, $"Basic7.C128Year{year}.asm", (0x4000, 0xAFFF));
        CheckListing(debug, target, "MachineLanguageMonitor.C128Year1986.asm", (0xB000, 0xBFFF));
        CheckListing(debug, target, $"ScreenEditor.C128Year{year}.asm", (0xC000, 0xCFFF));
        CheckListing(debug, target, $"Kernal.C128Year{year}.asm", (0xE000, 0xFEFF));

        // The Z80 has its BIOS at $0000, and the 8502's vectors in RAM at $0314 and on are no places in it.
        target.Machine.Bus.Write(0xFF00, 0x3E);
        StatementAt(0x0313).Should().StartWith("ld A,[");
        StatementAt(0x0A1A).Should().StartWith("ld DE,");
        debug.Label(target.Z80, 0x20).Should().Be("SCREEN_FUNCTION");

        // The 8502's disk code in the BIOS is no code of the Z80's, but what follows it is.
        File.ReadAllLines(Path.Join(s_withoutSources, "C128", "Symbols", "Z80Bios.C128Year1986.asm"))
            .Should().Contain("; data: $0D1A-$0EF4").And.Contain("; data: $0F04-$0FFF");

        target.Machine.Bus.Write(0xD505, (byte)(target.Machine.Mmu.ModeLatches | C128Mmu.McrC64));
        CheckListing(debug, target, "Basic.C64R3.asm", (0xA000, 0xBFFF), (0xE000, C64SdkModules.BasicEnd(3) - 1));
        CheckListing(debug, target, "Kernal.C64R3.asm", (C64SdkModules.BasicEnd(3), 0xFFFF));

        string StatementAt(uint address)
        {
            SourceLine line = debug.Position(target.Z80, address)?.Chain[^1] ?? throw new AssertFailedException($"No line at ${address:X4}.");
            Path.GetFileName(line.Path).Should().Be("Z80Bios.C128Year1986.asm");
            return File.ReadAllLines(line.Path)[line.Line - 1].Trim();
        }
    }

    /// <summary>
    ///  Every name that the debugger looks up in BASIC and the editor is where the source has it.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="model">The PET's model.</param>
    [TestMethod]
    [DataRow("c64", "")]
    [DataRow("vic20", "")]
    [DataRow("pet", "pet2001")]
    [DataRow("pet", "pet2001-basic2")]
    [DataRow("pet", "pet4032")]
    [DataRow("c128", "")]
    public void TheDebuggersNamesAreWhereTheSourceHasThem(string machine, string model)
    {
        JsonObject args = new() { ["roms"] = "sdk" };
        if (model.Length != 0) { args["model"] = model; }
        using DebugTargetBase target = machine switch
        {
            "c64" => C64DebugTarget.Launch(args),
            "vic20" => Vic20DebugTarget.Launch(args),
            "c128" => C128DebugTarget.Launch(args),
            _ => PetDebugTarget.Launch(args)
        };

        DebugInfo sources = new();
        target.AddSdkModules(sources, directory: null);
        Files(sources).Should().NotContain(file => RomListing.Is(file));
        DebugInfo symbols = WithoutSources(target);
        int found = 0;
        foreach (string name in s_basicNames)
        {
            long? expected = Find(sources, name);
            if (expected is null) { continue; }
            found++;
            Find(symbols, name).Should().Be(expected, name);
        }

        found.Should().BeGreaterThan(20);

        static long? Find(DebugInfo debug, string name)
        {
            foreach (IDebugModule module in debug.Modules)
            {
                if (module.TryResolve(name, out long value)) { return value; }
            }

            return null;
        }
    }

    /// <summary>
    ///  The names are only for the ROM they were made from: one byte changed, and the part has none.
    /// </summary>
    [TestMethod]
    public void AnotherRomHasNoNames()
    {
        string folder = Path.Join(s_withoutSources, "Vic20");
using Vic20DebugTarget target = Vic20DebugTarget.Launch(new() { ["roms"] = "sdk" });
        byte[] rom = [.. Enumerable.Range(Vic20SdkModules.BasicOrigin, 0x10000 - Vic20SdkModules.BasicOrigin).Select(address => target.Peek((uint)address))];
        Listing("Kernal").Should().NotBeNull();
        rom[^1] ^= 1;
        Listing("Kernal").Should().BeNull();
        Listing("Basic").Should().NotBeNull();

        AssemblyResult? Listing(string part) =>
            RomListing.Find(CommodoreSymbols.Vic20, folder, part, rom, Vic20SdkModules.BasicOrigin, CommodoreSymbols.Mos6502);
    }

    /// <summary>
    ///  A source the user puts in the data folder's <c>Sdk</c>, at the SDK's path, is used in place of the SDK's, with the
    ///  SDK's files it includes. One that does not assemble leaves the ROM to the SDK's, or to its symbol file, and says so.
    /// </summary>
    [TestMethod]
    [DoNotParallelize]
    public void AUsersSourceTakesTheSdksPlace()
    {
        string users = Path.Join(SdkFiles.UserFolder, Path.GetRelativePath(SdkModules.SdkDirectory, s_roms));
        try
        {
            string kernal = Put("C64/Kernal.asm"), serial = Put("C64/Kernal.Serial.asm");
            using C64DebugTarget c64 = C64DebugTarget.Launch(new() { ["roms"] = "sdk" });
            DebugInfo debug = Sources(c64);
            debug.Notices.Should().ContainSingle().Which.Should().Contain(kernal).And.Contain("It builds exactly this ROM.");
            Files(debug).Should().Contain([kernal, serial, Path.Join(s_roms, "C64", "Kernal.Tape.asm")]);

            string editor = Put("Basic1/Editor1.asm");
            using PetDebugTarget pet = PetDebugTarget.Launch(new() { ["roms"] = "sdk", ["model"] = "pet2001" });
            debug = Sources(pet);
            debug.Notices.Should().ContainSingle().Which.Should().Contain(editor).And.Contain("It builds exactly this ROM.");

            string vic = Put("Vic20/Basic.asm");
            using Vic20DebugTarget vic20 = Vic20DebugTarget.Launch(new() { ["roms"] = "sdk" });
            Sources(vic20).Notices.Should().ContainSingle().Which.Should().Contain(vic).And.Contain("It builds exactly this ROM.");

            string monitor = Put("C128/MachineLanguageMonitor.asm");
            using C128DebugTarget c128 = C128DebugTarget.Launch(new() { ["roms"] = "sdk" });
            debug = Sources(c128);
            debug.Notices.Should().Contain(notice => notice.Contains(monitor) && notice.Contains("It builds exactly this ROM."));

            File.AppendAllText(kernal, "\n    notAnInstruction\n");
            debug = Sources(c64);
            debug.Notices.Should().ContainSingle().Which.Should().Contain(kernal).And.Contain("doesn't assemble");
            Files(debug).Should().Contain(Path.Join(s_roms, "C64", "Kernal.asm"));
        }
        finally
        {
            Directory.Delete(SdkFiles.UserFolder, recursive: true);
        }

        string Put(string name)
        {
            string path = Path.GetFullPath(Path.Join(users, name));
            Directory.CreateDirectory(Path.GetDirectoryName(path) ?? "");
            File.Copy(Path.Join(s_roms, name), path);
            File.SetAttributes(path, FileAttributes.Normal);
            return path;
        }

        static DebugInfo Sources(DebugTargetBase target)
        {
            DebugInfo debug = new();
            target.AddSdkModules(debug, directory: null);
            return debug;
        }
    }

    /// <summary>
    ///  The symbol files pass the editor's lint when they are all there is of the ROMs, and they are no part of the SDK's
    ///  index while the sources are there.
    /// </summary>
    [TestMethod]
    public void DocumentationIsCleanWithoutTheSources()
    {
        SourceAnalysis[] sdk = [.. SourceIncludes.Roots(s_withoutSources)
            .Order(StringComparer.OrdinalIgnoreCase)
            .Select(file => SourceAnalysis.Assemble(file, _ => null))];

        sdk.Count(analysis => IsSymbols(analysis.Root)).Should().Be(36);
        string[] problems = [.. sdk
            .SelectMany(analysis => new DocumentationResolver(
                analysis.Documentation,
                analysis.OtherModules(sdk).Select(other => other.Documentation),
                isDirective: name => DirectiveDocs.Describe(name) is not null,
                isInstruction: InstructionDocs.IsMnemonic).Lint())
            .Select(problem => $"{Path.GetRelativePath(s_withoutSources, problem.Path)}:{problem.Line + 1}: {problem.Text}")
            .Distinct()];

        problems.Should().BeEmpty(string.Join(Environment.NewLine, problems.Take(40)));
        SourceIncludes.Roots(s_roms).Where(IsSymbols).Should().BeEmpty();
    }

    /// <summary>
    ///  A name that several models have is looked up in the project's machine's symbols first, then in the nearest model's.
    /// </summary>
    /// <param name="machine">The project's machine.</param>
    /// <param name="variant">Its variant.</param>
    [TestMethod]
    [DataRow("c64", "C64R3")]
    [DataRow("vic20", "Vic20Ntsc")]
    [DataRow("pet2001", "Pet1")]
    [DataRow("pet4032-business", "Pet4Business")]
    [DataRow("c128", "C128Year1986")]
    public void AProjectsMachineHasItsVariant(string machine, string variant)
    {
        RomSymbolSet.VariantFor(machine).Should().Be(variant);
        string[] models = ["Enhanced", "Pet1", "Pet2", "Pet4Business", "Pet4Original", "Pet4", "C64R1", "C64R3"];
        models.OrderBy(other => RomSymbolSet.Order(other, "Pet4Original")).Take(2).Should().Equal("Pet4Original", "Pet4");
        models.OrderBy(other => RomSymbolSet.Order(other, "Pet4Business")).Take(2).Should().Equal("Pet4Business", "Pet4");
        models.OrderBy(other => RomSymbolSet.Order(other, "C64R2")).First().Should().Be("C64R3");
    }

    /// <summary>
    ///  With its sources here, a PET debugs against them, the MACRO-10 listing of BASIC too, and no symbol file's listing.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="basicSource">The listing of BASIC.</param>
    /// <param name="file">The file of BASIC's source.</param>
    [TestMethod]
    [DataRow("pet2001", "native", "Basic1.asm")]
    [DataRow("pet2001", "macro10", "m6502.asm")]
    [DataRow("pet2001-basic2", "native", "Basic2.asm")]
    [DataRow("pet2001-basic2", "macro10", "m6502.asm")]
    [DataRow("pet4032", "native", "Basic4.asm")]
    [DataRow("pet4032", "macro10", "m6502.asm")]
    public void APetsSourcesComeFirst(string model, string basicSource, string file)
    {
        using PetDebugTarget target = PetDebugTarget.Launch(new()
        {
            ["roms"] = "sdk",
            ["model"] = model,
            ["basicSource"] = basicSource
        });

        DebugInfo debug = new();
        target.AddSdkModules(debug, directory: null);
        string[] files = [.. Files(debug)];
        files.Should().NotContain(path => RomListing.Is(path));
        files.Select(path => Path.GetFileName(path)).Should().Contain([file, $"Editor{PetSdkModules.Version(target.Machine.Model)}.asm"]);
    }

    private static bool IsSymbols(string path) => Path.GetFileName(Path.GetDirectoryName(path)) == "Symbols";

    // The symbol files under a folder, by their paths in it.
    private static IEnumerable<string> Symbols(string folder) => Directory.EnumerateFiles(folder, "*.asm", SearchOption.AllDirectories)
        .Where(IsSymbols)
        .Select(file => Path.GetRelativePath(folder, file))
        .Order(StringComparer.Ordinal);

    // The sources of a session's modules, with the files they include.
    private static IEnumerable<string> Files(DebugInfo debug) =>
        debug.Modules.SelectMany(module => module.Documentation.Files).Select(file => file.Path).Distinct();

    private static DebugInfo WithoutSources(DebugTargetBase target)
    {
        DebugInfo debug = new();
        target.AddSdkModules(debug, s_withoutSources);
        debug.Notices.Should().BeEmpty();
        return debug;
    }

    // Checks that the debugger stops in a part's listing, and that it assembles to the machine's bytes.
    private static void CheckListing(DebugInfo debug, DebugTargetBase target, string name, params (int From, int To)[] ranges)
    {
        string listing = "";
        foreach ((int from, int to) in ranges)
        {
            listing = Enumerable.Range(from, to - from + 1)
                .Select(address => debug.Position(target, (uint)address)?.Chain[^1].Path)
                .FirstOrDefault(path => path is not null) ?? "";

            Path.GetFileName(listing).Should().Be(name);
            RomListing.Is(listing).Should().BeTrue();
        }

        AssemblyOptions options = new(ProcessorVariant.Mos6502, 0, 0x10000)
        {
            SourceResolver = new SdkSourceResolver()
        };

        AssemblyResult result = SourceBuild.AssembleForMachine(new AssemblySource(File.ReadAllText(listing), listing), options);
        result.Diagnostics.Should().BeEmpty();
        ReadOnlySpan<byte> image = result.Sections.First(section => section.Bytes.Length != 0).Bytes.Span;
        foreach ((int from, int to) in ranges)
        {
            for (int address = from; address <= to; address++)
            {
                if (image[address] != target.Peek((uint)address))
                {
                    Assert.Fail($"{name} has another byte at ${address:X4}.");
                }
            }
        }
    }
}
