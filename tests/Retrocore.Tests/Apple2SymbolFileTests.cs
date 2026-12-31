// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Debug;
using Retrocore.Debug.Language;
using Retrocore.Documentation;
using Retrocore.Hosting;
using Retrocore.Machines.Apple2;

namespace Retrocore.Tests;

/// <summary>
///  The IIe's symbol files stand in for its ROMs' sources: the names, the documentation, and a listing made from the
///  ROM that is installed.
/// </summary>
[TestClass]
public sealed class Apple2SymbolFileTests
{
    private const int SystemRomOrigin = 0xC000;

    private static readonly string s_symbols = Path.Join(SdkModules.Apple2Directory(directory: null), "System", "Symbols");

    private static readonly string[] s_sources =
    [
        "System/Monitor", "System/Monitor.asm", "System/Firmware.Original", "System/Firmware.Original.asm",
        "System/Firmware.Enhanced", "System/Firmware.Enhanced.asm", "System/FirmwareFunctions.asm", "AppleSoft"
    ];

    // The SDK's Apple II sources less the IIe's ROMs'.
    private static string s_withoutSources = "";

    /// <summary>
    ///  Copies the SDK's Apple II sources without the IIe's ROMs'.
    /// </summary>
    /// <param name="context">The test context.</param>
    [ClassInitialize]
    public static void Initialize(TestContext context)
    {
        _ = context;
        s_withoutSources = CopyWithoutSources();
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
            SymbolsCommand.Run([folder]).Should().Be(0);
            string[] made = [.. Directory.EnumerateFiles(folder).Select(file => Path.GetFileName(file)).Order()];
            made.Should().Equal(Directory.EnumerateFiles(s_symbols).Select(file => Path.GetFileName(file)).Order());
            foreach (string file in made)
            {
                Lines(Path.Join(s_symbols, file)).SequenceEqual(Lines(Path.Join(folder, file))).Should().BeTrue(
                    $"{file} must be made again: Retrocore.Debug --symbols src/Retrocore.Machines.Apple2/Roms/System/Symbols");
            }
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        static string[] Lines(string path) => File.ReadAllLines(path);
    }

    /// <summary>
    ///  A symbol file has no instruction and no data: it assembles to nothing.
    /// </summary>
    [TestMethod]
    public void SymbolFilesHaveNoBytes()
    {
        foreach (string file in Directory.EnumerateFiles(s_symbols))
        {
            SourceAnalysis analysis = SourceAnalysis.Assemble(file, _ => null);
            analysis.Result.Success.Should().BeTrue();
            analysis.Result.SourceMap.Sum(entry => entry.Size).Should().Be(0, Path.GetFileName(file));
        }
    }

    /// <summary>
    ///  With no source, each part of a model's ROM has its names, its documentation and a listing that assembles to its
    ///  bytes, whose lines the debugger stops at.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="variant">The name its symbol files have.</param>
    [TestMethod]
    [DataRow(Apple2Model.IIe, "Original")]
    [DataRow(Apple2Model.IIeEnhanced, "Enhanced")]
    public void AModelWithoutSourcesHasNamesAndListings(Apple2Model model, string variant)
    {
        byte[] rom = SdkModules.BuildRoms(model).System.ToArray();
        DebugInfo debug = WithoutSources(model, rom);
        IDebugModule[] modules = [.. debug.Modules.Where(module => module is SymbolModule)];
        modules.Should().HaveCount(3);

        Apple2TestMemory memory = new(new Apple2Bus(SdkModules.BuildRoms(model)));
        long home = debug.Resolve("Home");
        home.Should().Be(0xFC58);
        debug.Resolve("HOME").Should().Be(home);
        debug.Knows(memory, (uint)home).Should().BeTrue();
        DebugPosition position = debug.Position(memory, (uint)home) ?? throw new AssertFailedException("HOME has no line.");
        SourceLine line = position.Chain[^1];
        Path.GetFileName(line.Path).Should().Be($"Monitor.{variant}.asm");
        RomListing.Is(line.Path).Should().BeTrue();

        foreach ((string part, int origin, int size) in ((string, int, int)[])
            [("Monitor", 0xF800, 0x800), ("Firmware", 0xC100, 0xF00), ("AppleSoft", 0xD000, 0x2800)])
        {
            string? listing = Enumerable.Range(origin, size)
                .Select(address => debug.Position(memory, (uint)address)?.Chain[^1].Path)
                .FirstOrDefault(path => path is not null);

            Path.GetFileName(listing).Should().Be($"{part}.{variant}.asm");
            AssemblyOptions options = new(ProcessorVariant.Mos6502, 0, 0x10000)
            {
                SourceResolver = new SdkSourceResolver()
            };

            string text = File.ReadAllText(listing ?? "");
            AssemblyResult result = SourceBuild.AssembleForMachine(new AssemblySource(text, listing ?? ""), options);
            result.Diagnostics.Should().BeEmpty();
            ReadOnlySpan<byte> image = result.Sections.First(section => section.Bytes.Length != 0).Bytes.Span;
            image.Slice(origin, size).SequenceEqual(rom.AsSpan(origin - SystemRomOrigin, size)).Should().BeTrue(part);
        }
    }

    /// <summary>
    ///  The names are only for the ROM they were made from: one byte changed, and the part has none.
    /// </summary>
    [TestMethod]
    public void AnotherRomHasNoNames()
    {
        byte[] rom = SdkModules.BuildRoms(Apple2Model.IIeEnhanced).System.ToArray();
        rom[0xFC58 - SystemRomOrigin] ^= 1;
        DebugInfo debug = WithoutSources(Apple2Model.IIeEnhanced, rom);
        debug.Modules.Count(module => module is SymbolModule).Should().Be(2);
        debug.Modules.Any(module => module is SymbolModule && module.Covers(0xFC58)).Should().BeFalse();
    }

    /// <summary>
    ///  With its sources here, a ROM uses them and no symbol file.
    /// </summary>
    [TestMethod]
    public void SourcesComeFirst()
    {
        DebugInfo debug = new();
        byte[] rom = SdkModules.BuildRoms(Apple2Model.IIeEnhanced).System.ToArray();
        SdkModules.AddTo(debug, Apple2Model.IIeEnhanced, directory: null, out _, out _, out _, systemRom: rom);
        debug.Modules.Should().NotContain(module => module is SymbolModule);
        debug.Notices.Should().BeEmpty();
    }

    /// <summary>
    ///  A source the user puts in the data folder's <c>Sdk</c>, at the SDK's path, is used in place of the SDK's, with the
    ///  SDK's files it includes, by the debugger and the editor. One that does not assemble leaves the ROM to the SDK's, and
    ///  says so. The ROM that is built, and the names other models have in the debugger, are the SDK's all
    ///  along.
    /// </summary>
    [TestMethod]
    [DoNotParallelize]
    public void AUsersSourceTakesTheSdksPlace()
    {
        string roms = SdkModules.Apple2Directory(directory: null);
        string sdk = Path.Join(roms, "System", "Monitor.asm");
        string users = Path.Join(SdkFiles.UserFolder, Path.GetRelativePath(SdkModules.SdkDirectory, roms));
        SdkFiles.Chosen(sdk).Should().Be(sdk);
        byte[] rom = SdkModules.BuildRoms(Apple2Model.IIeEnhanced).System.ToArray();
        Apple2TestMemory memory = new(new Apple2Bus(SdkModules.BuildRoms(Apple2Model.IIeEnhanced)));
        try
        {
            string monitor = Put("System/Monitor.asm"), screen = Put("System/Monitor/Screen.asm"), basic = Put("AppleSoft/AppleSoft.asm");
            DebugInfo debug = Modules(Apple2Model.IIeEnhanced);
            debug.Notices.Should().HaveCount(2).And.OnlyContain(notice => notice.Contains("It builds exactly this ROM."));
            debug.Notices.Should().Contain(notice => notice.Contains(monitor)).And.Contain(notice => notice.Contains(basic));
            debug.Position(memory, 0xFC58)?.Chain[^1].Path.Should().Be(screen);
            SdkIndex.Roots(roms).Should().Contain([monitor, basic]).And.NotContain([sdk, screen]);

            File.AppendAllText(monitor, "\n    notAnInstruction\n");
            debug = Modules(Apple2Model.IIeEnhanced);
            debug.Notices.Should().Contain(notice => notice.Contains(monitor) && notice.Contains("doesn't assemble"));
            debug.Position(memory, 0xFC58)?.Chain[^1].Path.Should().Be(Path.Join(roms, "System", "Monitor", "Screen.asm"));
            SdkModules.BuildRoms(Apple2Model.IIeEnhanced).System.ToArray().Should().Equal(rom);
            Modules(Apple2Model.IIPlus).Notices.Should().BeEmpty();
        }
        finally
        {
            Directory.Delete(SdkFiles.UserFolder, recursive: true);
        }

        string Put(string name)
        {
            string path = Path.GetFullPath(Path.Join(users, name));
            Directory.CreateDirectory(Path.GetDirectoryName(path) ?? "");
            File.Copy(Path.Join(roms, name), path);
            File.SetAttributes(path, FileAttributes.Normal);
            return path;
        }

        DebugInfo Modules(Apple2Model model)
        {
            DebugInfo debug = new();
            byte[] system = model.IsIIe() ? rom : SdkModules.BuildRoms(model).System.ToArray();
            SdkModules.AddTo(debug, model, directory: null, out _, out _, out _, systemRom: system);
            return debug;
        }
    }

    /// <summary>
    ///  The symbol files pass the editor's lint, with links reaching each other and the SDK's other sources, and so do
    ///  those sources when the symbol files are all there is of the IIe's ROMs.
    /// </summary>
    [TestMethod]
    public void DocumentationIsCleanWithoutTheSources()
    {
        SourceAnalysis[] sdk = [.. SourceIncludes.Roots(s_withoutSources)
            .Order(StringComparer.OrdinalIgnoreCase)
            .Select(file => SourceAnalysis.Assemble(file, _ => null))];

        sdk.Count(analysis => IsSymbols(analysis.Root)).Should().Be(6);
        string[] problems = [.. sdk
            .Where(analysis => IsSymbols(analysis.Root) || Path.GetFileName(analysis.Root) is "BlockController.rom.asm" or "Boot16.asm")
            .SelectMany(analysis => new DocumentationResolver(
                analysis.Documentation,
                analysis.OtherModules(sdk).Select(other => other.Documentation),
                isDirective: name => DirectiveDocs.Describe(name) is not null,
                isInstruction: InstructionDocs.IsMnemonic).Lint())
            .Select(problem => $"{Path.GetRelativePath(s_withoutSources, problem.Path)}:{problem.Line + 1}: {problem.Text}")
            .Distinct()];

        problems.Should().BeEmpty(string.Join(Environment.NewLine, problems));

        // With the sources there, the symbol files are no part of the SDK's index.
        SourceIncludes.Roots(SdkModules.Apple2Directory(directory: null)).Any(IsSymbols).Should().BeFalse();

        static bool IsSymbols(string path) => Path.GetFileName(Path.GetDirectoryName(path)) == "Symbols";
    }

    /// <summary>
    ///  A link to a name both models have goes to its own model's file, and to the Enhanced IIe's from elsewhere.
    /// </summary>
    [TestMethod]
    public void LinksFollowTheModel()
    {
        foreach ((string file, string model) in ((string, string)[])
            [("Monitor.Original.asm", "Original"), ("Monitor.Enhanced.asm", "Enhanced"), ("IIeEquates.asm", "Enhanced")])
        {
            string path = Path.GetFullPath(file);
            LanguageWorkspace.ModelFor(SourceAnalysis.Assemble(path, member => member == path ? "A = 1\n" : null)).Should().Be(model);
        }
    }

    /// <summary>
    ///  A source for one model leaves the other's symbol file in the editor's index, and one for both leaves neither.
    /// </summary>
    [TestMethod]
    public void ASourceStandsInForItsOwnModelsSymbols()
    {
        string system = Path.GetFullPath(Path.Join(s_symbols, ".."));
        StandsFor("Firmware.Enhanced.asm", "Firmware.Enhanced.asm").Should().BeTrue();
        StandsFor("Firmware.Original.asm", "Firmware.Enhanced.asm").Should().BeFalse();
        StandsFor("Monitor.Original.asm", "Monitor.asm").Should().BeTrue();
        StandsFor("Monitor.Enhanced.asm", "Monitor.asm").Should().BeTrue();

        bool StandsFor(string symbols, string source) =>
            SourceIncludes.StandsFor(Path.Join(s_symbols, symbols), Path.Join(system, source));
    }

    // The session's modules when only the symbol files are there for a model's ROMs.
    private static DebugInfo WithoutSources(Apple2Model model, byte[] rom)
    {
        DebugInfo debug = new();
        SdkModules.AddTo(debug, model, s_withoutSources, out _, out _, out _, systemRom: rom);
        return debug;
    }

    private static string CopyWithoutSources()
    {
        string roms = SdkModules.Apple2Directory(directory: null);
        string folder = Directory.CreateTempSubdirectory("retrocore-nosource-").FullName;
        string[] left = [.. s_sources.Select(source => Path.GetFullPath(Path.Join(roms, source)))];
        foreach (string file in Directory.EnumerateFiles(roms, "*", SearchOption.AllDirectories))
        {
            string full = Path.GetFullPath(file);
            if (left.Any(source => $"{full}{Path.DirectorySeparatorChar}".StartsWith(source + Path.DirectorySeparatorChar, StringComparison.Ordinal)))
            {
                continue;
            }

            string copy = Path.Join(folder, Path.GetRelativePath(roms, full));
            Directory.CreateDirectory(Path.GetDirectoryName(copy) ?? folder);
            File.Copy(full, copy);
        }

        return folder;
    }
}
