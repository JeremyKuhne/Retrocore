// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Debug;
using Retrocore.Debug.Language;
using Retrocore.Documentation;
using Retrocore.Hosting;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Apple2gs;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;

namespace Retrocore.Tests;

/// <summary>
///  The II, II Plus, IIe, IIc and IIgs's symbol files stand in for their ROMs' sources: the names, the documentation, and a listing made from the
///  ROM that is installed.
/// </summary>
[TestClass]
public sealed partial class Apple2SymbolFileTests
{
    private const int SystemRomOrigin = 0xC000;

    private static readonly string s_symbols = Path.Join(SdkModules.Apple2Directory(directory: null), "System", "Symbols");

    private static readonly string[] s_sources =
    [
        "System/Monitor", "System/Monitor.asm", "System/Firmware.Original", "System/Firmware.Original.asm",
        "System/Firmware.Enhanced", "System/Firmware.Enhanced.asm", "System/FirmwareFunctions.asm", "AppleSoft",
        "IntegerBasic", "ProgrammersAid", "System/Apple2cFirmware", "System/Apple2cFirmware.asm", "System/Apple2cPlus",
        "System/Apple2cSecondBank", "System/Apple2cSecondBank.asm",
        .. Apple2gsRomSource.For(Apple2gsRomVersion.Rom03, directory: "").SelectMany(source =>
            (string[])[$"System/{Path.GetFileName(source.Path)}", $"System/{Path.GetFileNameWithoutExtension(source.Path)}"])
    ];

    // The SDK's Apple II sources less those models' ROMs'.
    private static string s_withoutSources = "";

    /// <summary>
    ///  Copies the SDK's Apple II sources without those models' ROMs'.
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
            SymbolsCommand.Run(["apple2", folder]).Should().Be(0);
            string[] made = [.. Directory.EnumerateFiles(folder).Select(file => Path.GetFileName(file)).Order()];
            made.Should().Equal(Directory.EnumerateFiles(s_symbols).Select(file => Path.GetFileName(file)).Order());
            foreach (string file in made)
            {
                Lines(Path.Join(s_symbols, file)).SequenceEqual(Lines(Path.Join(folder, file))).Should().BeTrue(
                    $"{file} must be made again: Retrocore.Debug --symbols apple2 src/Retrocore.Machines.Apple2/Roms/System/Symbols");
            }
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        static string[] Lines(string path) => File.ReadAllLines(path);
    }

    /// <summary>
    ///  What a part of an IIgs's ROM calls in another has the address it has there, in each version.
    /// </summary>
    [TestMethod]
    public void TheIIgsPartsAgree()
    {
        Dictionary<string, Dictionary<string, long>> files = [];
        string[] problems = [.. from version in (string[])["IIgs0", "IIgs1", "IIgs3"]
            from file in Directory.EnumerateFiles(s_symbols, $"*.{version}.asm")
            from Match equate in Inherited().Matches(File.ReadAllText(file))
            let other = Path.Join(s_symbols, $"{equate.Groups[1].Value}.{version}.asm")
            where File.Exists(other)
            let name = equate.Groups[2].Value

            // ROM 03's Toolbox calls these through AppleTalk's table of jumps.
            where name is not ("PrepareNetwork" or "ResetNetwork")
            let wanted = Value(other, name)
            where wanted is not null && (wanted & 0xFFFF) != (Convert.ToInt32(equate.Groups[3].Value, 16) & 0xFFFF)
            select $"{Path.GetFileName(file)}: {name} is ${equate.Groups[3].Value}, not ${wanted:X}"];

        problems.Should().BeEmpty(string.Join(Environment.NewLine, problems));

        long? Value(string file, string name)
        {
            if (!files.TryGetValue(file, out Dictionary<string, long>? values))
            {
                files[file] = values = SourceAnalysis.Assemble(file, _ => null).Result.SymbolDefinitions
                    .DistinctBy(symbol => symbol.Name)
                    .ToDictionary(symbol => symbol.Name, symbol => symbol.Value);
            }

            return values.TryGetValue(name, out long value) ? value : null;
        }
    }

    [GeneratedRegex(@"^;; Inherit: <(Apple2gs\w+):([\w:]+)>\n(?:;;.*\n)*\w+ = \$([0-9A-F]+)", RegexOptions.Multiline)]
    private static partial Regex Inherited();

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
    /// <param name="autostart">For the II, whether its Monitor is the Autostart ROM.</param>
    /// <param name="monitor">The Monitor's symbol file.</param>
    /// <param name="parts">The other parts' symbol files.</param>
    [TestMethod]
    [DataRow(Apple2Model.II, false, "Monitor.II", "IntegerBasic.II")]
    [DataRow(Apple2Model.II, true, "Monitor.IIPlus", "IntegerBasic.II")]
    [DataRow(Apple2Model.IIPlus, false, "Monitor.IIPlus", "AppleSoft.Original")]
    [DataRow(Apple2Model.IIe, false, "Monitor.Original", "Firmware.Original", "AppleSoft.Original")]
    [DataRow(Apple2Model.IIeEnhanced, false, "Monitor.Enhanced", "Firmware.Enhanced", "AppleSoft.Enhanced")]
    public void AModelWithoutSourcesHasNamesAndListings(Apple2Model model, bool autostart, string monitor, params string[] parts)
    {
        Apple2Roms roms = SdkModules.BuildRoms(model, autostart: autostart);
        byte[] rom = roms.System.ToArray();
        DebugInfo debug = WithoutSources(model, rom);
        debug.Modules.Count(module => module is SymbolModule).Should().Be(parts.Length + 1);

        Apple2TestMemory memory = new(new Apple2Bus(model, roms));
        long home = debug.Resolve("Home");
        home.Should().Be(0xFC58);
        debug.Resolve("HOME").Should().Be(home);
        debug.Knows(memory, (uint)home).Should().BeTrue();
        DebugPosition position = debug.Position(memory, (uint)home) ?? throw new AssertFailedException("HOME has no line.");
        RomListing.Is(position.Chain[^1].Path).Should().BeTrue();

        // A location with two names, such as AppleSoft's LineNumber and PokeAddress at $50, keeps them, and a machine has no
        // name for firmware or switches that it doesn't have.
        long[] locations = [.. debug.Modules.SelectMany(module => module.AddressConstants).Select(name => name.Value)];
        locations.Should().Contain([0x24, 0x2C]);
        if (model != Apple2Model.II) { locations.Should().Contain([0x50, 0x9D]); }
        if (!model.IsIIe())
        {
            locations.Should().NotContain(value => value == 0xC006 || (value >= 0xC100 && value < 0xCFFF));
        }

        foreach (string part in (string[])[monitor, .. parts])
        {
            (int origin, int size) = part.Split('.')[0] switch
            {
                "Monitor" => (0xF800, 0x800),
                "Firmware" => (0xC100, 0xF00),
                "IntegerBasic" => (0xE000, 0x1800),
                _ => (0xD000, 0x2800)
            };

            CheckListing(debug, memory, $"{part}.asm", rom.AsSpan(origin - SystemRomOrigin, size), origin);
        }
    }

    /// <summary>
    ///  A firmware card's ROM has its names while it is the one that is read, and the board's has them otherwise.
    /// </summary>
    [TestMethod]
    public void AFirmwareCardsRomHasItsNames()
    {
        byte[] card = SdkModules.BuildBoardSystem(Apple2Model.II, autostart: false, programmersAid: true);
        Apple2Bus bus = new(Apple2Model.IIPlus, SdkModules.BuildRoms(Apple2Model.IIPlus));
        bus.InstallFirmwareCard(card, active: false);
        DebugInfo debug = new();
        SdkModules.AddTo(
            debug,
            Apple2Model.IIPlus,
            s_withoutSources,
            out AssemblyResult? integer,
            out _,
            out _,
            systemRom: bus.Roms.System.ToArray(),
            cardRom: bus.FirmwareCardRom);

        integer.Should().NotBeNull();
        Apple2TestMemory memory = new(bus);
        ListingAt(debug, memory, 0xE000).Should().Be("AppleSoft.Original.asm");
        string? board = debug.Label(memory, 0xE003);

        // Both Monitors have the same code here.
        ListingAt(debug, memory, 0xFDED).Should().Be("Monitor.IIPlus.asm");
        bus.Read(0xC080);
        bus.FirmwareCardActive.Should().BeTrue();
        CheckListing(debug, memory, "IntegerBasic.II.asm", card.AsSpan(0x1000, 0x1800), 0xE000);
        CheckListing(debug, memory, "ProgrammersAid.II.asm", card.AsSpan(0, 0x800), 0xD000);
        ListingAt(debug, memory, 0xFDED).Should().Be("Monitor.II.asm");
        debug.Modules.Where(module => module is SymbolModule && module.DocumentsAt(memory, 0xE003) && module.Covers(0xE003))
            .Should().ContainSingle();

        debug.Label(memory, 0xE003).Should().NotBeNull().And.NotBe(board);
    }

    // The file of the first line from an address on.
    private static string? ListingAt(DebugInfo debug, Apple2TestMemory memory, int origin) => Path.GetFileName(ListingPath(debug, memory, origin));

    private static string? ListingPath(DebugInfo debug, Apple2TestMemory memory, int origin) => Enumerable.Range(origin, 0x800)
        .Select(address => debug.Position(memory, (uint)address)?.Chain[^1].Path)
        .FirstOrDefault(path => path is not null);

    private static void CheckListing(DebugInfo debug, Apple2TestMemory memory, string name, ReadOnlySpan<byte> rom, int origin)
    {
        string listing = ListingPath(debug, memory, origin) ?? "";
        Path.GetFileName(listing).Should().Be(name);
        AssemblyOptions options = new(ProcessorVariant.Wdc65C02, 0, 0x10000)
        {
            SourceResolver = new SdkSourceResolver()
        };

        AssemblyResult result = SourceBuild.AssembleForMachine(new AssemblySource(File.ReadAllText(listing), listing), options);
        result.Diagnostics.Should().BeEmpty();
        ReadOnlySpan<byte> image = result.Sections.First(section => section.Bytes.Length != 0).Bytes.Span;
        image.Slice(origin, rom.Length).SequenceEqual(rom).Should().BeTrue(name);
    }

    /// <summary>
    ///  Each of the IIc's ROMs has its names and listings, its second bank's while that is the one that is read.
    /// </summary>
    /// <param name="romVersion">The ROM's version, 5 being the IIc Plus's.</param>
    /// <param name="firmware">The variant of the firmware's and the second bank's symbol files.</param>
    /// <param name="monitor">The variant of the Monitor's.</param>
    [TestMethod]
    [DataRow("255", "IIc255", "IIc255")]
    [DataRow("0", "IIc0", "IIc0")]
    [DataRow("3", "IIc3", "IIc4")]
    [DataRow("4", "IIc4", "IIc4")]
    [DataRow("5", "IIcPlus", "IIcPlus")]
    public void AnAppleIIcWithoutSourcesHasNamesAndListings(string romVersion, string firmware, string monitor)
    {
        // Where both banks have the same code.
        const int BankCalls = 0xC784;
        bool plus = romVersion == "5";
        JsonObject args = new()
        {
            ["model"] = plus ? "iic-plus" : "iic",
            ["roms"] = "sdk",
            ["controllers"] = false
        };

        if (!plus) { args["romVersion"] = romVersion; }
        using Apple2DebugTarget target = Apple2DebugTarget.Launch(args);
        DebugInfo debug = new();
        target.AddSdkModules(debug, s_withoutSources);
        debug.Modules.Count(module => module is SymbolModule).Should().Be(romVersion == "255" ? 3 : 4);
        debug.Resolve("Home").Should().Be(0xFC58);

        Apple2TestMemory memory = new(target.Machine.Bus);
        byte[] rom = target.Machine.Bus.Roms.System.ToArray();
        CheckListing(debug, memory, $"Apple2cFirmware.{firmware}.asm", rom.AsSpan(0x100, 0xF00), 0xC100);
        CheckListing(debug, memory, "AppleSoft.IIcPlus.asm", rom.AsSpan(0x1000, 0x2800), 0xD000);
        CheckListing(debug, memory, $"Monitor.{monitor}.asm", rom.AsSpan(0x3800, 0x800), 0xF800);
        if (romVersion == "255") { return; }

        ListingAt(debug, memory, BankCalls).Should().Be($"Apple2cFirmware.{firmware}.asm");

        // The names of the second bank's routines are no places in the first, where they would cut its instructions.
        string[] first = File.ReadAllLines(ListingPath(debug, memory, 0xC100) ?? "");
        bool isOther = false;
        foreach (string line in first)
        {
            if (line.StartsWith(".scope ", StringComparison.Ordinal)) { isOther = line.Split(' ')[1] == "SecondBank"; }
            (isOther && line.EndsWith(':') && !line.StartsWith(';')).Should().BeFalse(line);
        }

        first.Should().Contain("HandleInterrupt = $C100");
        if (romVersion == "4")
        {
            first.Should().Contain(line => line.EndsWith("; C80C  AE 66 C0", StringComparison.Ordinal));
        }

        target.Machine.Bus.Read(0xC028);
        target.Machine.Bus.IsSecondRomBank.Should().BeTrue();
        CheckListing(debug, memory, $"Apple2cSecondBank.{firmware}.asm", rom.AsSpan(0x4100, 0x3F00), 0xC100);
        ListingAt(debug, memory, BankCalls).Should().Be($"Apple2cSecondBank.{firmware}.asm");
        string[] second = File.ReadAllLines(ListingPath(debug, memory, 0xC100) ?? "");
        second.Should().Contain("ResetEntry = $FA62").And.NotContain("ResetEntry:");

        // Its calls of its own routines and its operands from a table's start less an index have their names.
        second.Should().Contain("SwitchRomIn:").And.Contain(line => line.Contains("ChipIndex,X  ", StringComparison.Ordinal));
        second.Should().NotContain(line => line.Contains("jsr $", StringComparison.Ordinal));

        // The memory card's test, which versions 3 and up have, is copied to RAM: it is listed at the address it runs at.
        if (romVersion != "0")
        {
            second.Should().Contain(".logicalorg $2000").And.Contain("TestRegisters:").And.Contain(".logicalorg");
            debug.Modules.SelectMany(module => module.AddressConstants).Should().NotContain(name => name.Name == "MemoryCardTest::Run");

            // The IIc Plus's ROM test runs in page 0: its names are for its own operands, and not for the disk code's.
            if (romVersion == "5")
            {
                second.Should().Contain("SumRom:").And.NotContain(line => line.Contains("SumRom),Y", StringComparison.Ordinal));
                second.Should().Contain(line => line.Contains("BootCode,Y", StringComparison.Ordinal));
            }
        }
    }

    /// <summary>
    ///  Each part of the IIgs's ROMs has its names and its listing in its bank, and the places that have one are the same
    ///  as with the sources.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="version">Its ROM.</param>
    [TestMethod]
    [DataRow("rom00", Apple2gsRomVersion.Rom00)]
    [DataRow("rom01", Apple2gsRomVersion.Rom01)]
    [DataRow("rom03", Apple2gsRomVersion.Rom03)]
    public void AnAppleIIgsWithoutSourcesHasNamesAndListings(string model, Apple2gsRomVersion version)
    {
        JsonObject args = new() { ["roms"] = "sdk", ["model"] = model, ["controllers"] = false };
        using Apple2gsDebugTarget target = Apple2gsDebugTarget.Launch(args);
        DebugInfo symbols = new() { AddressMask = target.InstructionSet.AddressMask };
        target.AddSdkModules(symbols, s_withoutSources);
        DebugInfo sources = new() { AddressMask = target.InstructionSet.AddressMask };
        target.AddSdkModules(sources, directory: null);
        symbols.Modules.Should().HaveSameCount(sources.Modules);
        symbols.Notices.Should().BeEmpty();
        symbols.Resolve("COUT", target).Should().Be(0xFDED);
        symbols.Label(target, 0x00_FDED).Should().Be("CharacterOut");
        symbols.Label(target, 0xFF_FDED).Should().Be("CharacterOut");

        foreach (Apple2gsRomSource source in Apple2gsRomSource.For(version, directory: null))
        {
            string part = Path.GetFileNameWithoutExtension(source.Path);
            AssemblyResult result = source.Assemble(source.Path, version);
            uint[] places =
            [
                .. from entry in result.SourceMap
                   where entry.Size != 0 && entry.AddressMode.Length != 0
                   select (uint)(source.Bank + entry.Address)
            ];

            string[] listings = [.. places
                .Select(place => Path.GetFileName(symbols.Position(target, place)?.Chain[^1].Path) ?? "")
                .CountBy(name => name)
                .OrderByDescending(name => name.Value)
                .Select(name => name.Key)];

            // The firmware of ROMs 00 and 01 has the same bytes, and each has its own file.
            listings[0].Should().Be($"{part}.IIgs{model[^1]}.asm");
            (string? From, string? To)[] named = [.. places
                .Select(place => (sources.Label(target, place), symbols.Label(target, place)))
                .Where(pair => pair.Item2 is not null && !pair.Item2.StartsWith("L_", StringComparison.Ordinal))];

            // An inner label that no document links to has no name of its own, and its place then has the routine's.
            named.Should().NotBeEmpty(part);
            named.Where(pair => pair.From != pair.To).Distinct().Should().HaveCountLessThan(2 + named.Length / 50, part);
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
    ///  says so. The ROM that is built is the SDK's all along.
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

            string firmware = Put("System/Apple2cFirmware.asm"), entries = Put("System/Apple2cFirmware/SerialPages.asm");
            debug = new();
            JsonObject args = new() { ["model"] = "iic", ["roms"] = "sdk", ["controllers"] = false };
            using (Apple2DebugTarget target = Apple2DebugTarget.Launch(args))
            {
                target.AddSdkModules(debug, directory: null);
                debug.Position(target, 0xC100)?.Chain[^1].Path.Should().Be(entries);
            }

            debug.Notices.Should().HaveCount(3).And.OnlyContain(notice => notice.Contains("It builds exactly this ROM."));
            debug.Notices.Should().Contain(notice => notice.Contains(firmware));

            // The IIgs's firmware has a gap that other parts fill, whose bytes don't count.
            string gapped = Put("System/Apple2gsFirmware.asm"), screenFirmware = Put("System/Apple2gsFirmware/Screen.asm");
            debug = new();
            args = new() { ["model"] = "rom01", ["roms"] = "sdk", ["controllers"] = false };
            using (Apple2gsDebugTarget target = Apple2gsDebugTarget.Launch(args))
            {
                target.AddSdkModules(debug, directory: null);
                debug.Position(target, 0xFF_CDAD)?.Chain[0].Path.Should().Be(screenFirmware);
            }

            debug.Notices.Should().HaveCount(2).And.OnlyContain(notice => notice.Contains("It builds exactly this ROM."));
            debug.Notices.Should().Contain(notice => notice.Contains(gapped)).And.Contain(notice => notice.Contains(basic));

            File.AppendAllText(monitor, "\n    notAnInstruction\n");
            debug = Modules(Apple2Model.IIeEnhanced);
            debug.Notices.Should().Contain(notice => notice.Contains(monitor) && notice.Contains("doesn't assemble"));
            debug.Position(memory, 0xFC58)?.Chain[^1].Path.Should().Be(Path.Join(roms, "System", "Monitor", "Screen.asm"));
            SdkModules.BuildRoms(Apple2Model.IIeEnhanced).System.ToArray().Should().Equal(rom);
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
    ///  those sources when the symbol files are all there is of the ROMs.
    /// </summary>
    [TestMethod]
    public void DocumentationIsCleanWithoutTheSources()
    {
        SourceAnalysis[] sdk = [.. SourceIncludes.Roots(s_withoutSources)
            .Order(StringComparer.OrdinalIgnoreCase)
            .Select(file => SourceAnalysis.Assemble(file, _ => null))];

        sdk.Count(analysis => IsSymbols(analysis.Root)).Should().Be(77);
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
    ///  A name that several models have is looked up in its own model's file first, and in the Enhanced IIe's elsewhere.
    /// </summary>
    [TestMethod]
    public void LinksFollowTheModel()
    {
        foreach ((string file, string model) in ((string, string)[])
            [("Monitor.Original.asm", "Original"), ("Monitor.Enhanced.asm", "Enhanced"), ("Monitor.IIPlus.asm", "IIPlus"), ("Monitor.IIc4.asm", "IIc4"), ("IIeEquates.asm", "Enhanced")])
        {
            string path = Path.GetFullPath(file);
            LanguageWorkspace.ModelFor(SourceAnalysis.Assemble(path, member => member == path ? "A = 1\n" : null)).Should().Be(model);
        }

        // Version 3 of the IIc's ROM has version 4's Monitor.
        string[] models = ["Enhanced", "IIc0", "IIc4", "IIc3"];
        models.OrderBy(other => RomSymbolSet.Order(other, "IIc3")).Should().Equal("IIc3", "IIc4", "IIc0", "Enhanced");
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
        StandsFor("Apple2cFirmware.IIc4.asm", "Apple2cFirmware.asm").Should().BeTrue();
        StandsFor("Apple2cSecondBank.IIcPlus.asm", "Apple2cFirmware.asm").Should().BeFalse();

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
