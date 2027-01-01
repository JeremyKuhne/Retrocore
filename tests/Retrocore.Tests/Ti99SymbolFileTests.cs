// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Ti99;
using System.Text.RegularExpressions;

namespace Retrocore.Tests;

/// <summary>
///  The TI-99/4A's and 99/4's symbol files stand in for the sources of their ROMs, their cards' and the Extended BASIC
///  cartridge's.
/// </summary>
[TestClass]
public sealed partial class Ti99SymbolFileTests
{
    private static readonly string s_roms = Ti99SdkModules.SourceDirectory(directory: null);

    private static string s_withoutSources = "";

    /// <summary>
    ///  Copies the SDK's sources without those that symbol files stand for.
    /// </summary>
    /// <param name="context">The test context.</param>
    [ClassInitialize]
    public static void Initialize(TestContext context)
    {
        _ = context;
        string[] kept = ["Ti99Pcode", "Ti99Speech"];
        s_withoutSources = SymbolFileChecks.CopyWithoutSources(
            s_roms,
            name => !name.Contains('/')
                && (name == Ti99SdkModules.PcodeInterpreterSource || !kept.Any(start => name.StartsWith(start, StringComparison.Ordinal))));
    }

    /// <summary>
    ///  Removes the copy.
    /// </summary>
    [ClassCleanup]
    public static void Cleanup() => Directory.Delete(s_withoutSources, recursive: true);

    /// <summary>
    ///  The symbol files are what <c>--symbols</c> makes of the sources now, and have no bytes.
    /// </summary>
    [TestMethod]
    public void SymbolFilesFollowTheSources() => SymbolFileChecks.FollowTheSources(
        "ti99",
        Path.Join(s_roms, "Symbols"),
        "src/Retrocore.Machines.Ti99/Roms/Symbols");

    /// <summary>
    ///  The symbol files pass the editor's lint without the sources, and so does what is left of those.
    /// </summary>
    [TestMethod]
    public void DocumentationIsCleanWithoutTheSources() => SymbolFileChecks.AreClean(s_withoutSources, files: 24);

    /// <summary>
    ///  With no source, each console's ROM and GROMs have their names and listings.
    /// </summary>
    /// <param name="console">The console.</param>
    /// <param name="variant">The symbol files' variant.</param>
    /// <param name="monitor">GROM 0's.</param>
    [TestMethod]
    [DataRow(nameof(Ti99Model.Ti994A), "Ti994A", "Ti994A")]
    [DataRow(nameof(Ti99Model.Ti994QI), "Ti994A", "Ti994QI")]
    [DataRow(nameof(Ti99Model.Ti994), "Ti994", "Ti994")]
    public void AConsoleWithoutSourcesHasNamesAndListings(string console, string variant, string monitor)
    {
        Ti99Model model = Enum.Parse<Ti99Model>(console);
        Ti99Roms roms = Ti99SdkModules.BuildConsole(model: model);
        Ti99Machine machine = new(roms);
        using Ti99DebugTarget target = new(machine);
        DebugInfo debug = new();
        target.AddSdkModules(debug, s_withoutSources);

        Ti99Bus bus = machine.Console.Bus;
        string[] rom = SymbolFileChecks.CheckListing(debug, Ti99MemoryArea.Rom, $"Ti99Console.{variant}.asm", bus.Rom, 0);
        rom.Should().Contain("PowerUp:");
        SymbolFileChecks.CheckListing(debug, Ti99GromArea.Grom, $"Ti99Monitor.{monitor}.asm", bus.Groms[0].Contents, 0);
        byte[] basic = Ti99SdkModules.AssembleBasic(Path.Join(s_roms, Ti99SdkModules.BasicSource), model).Sections[0].Bytes.ToArray();
        string[] lines = SymbolFileChecks.CheckListing(debug, Ti99GromArea.Grom, $"Ti99Basic.{variant}.asm", basic, Ti99SdkModules.BasicStart);

        // An instruction of GPL with a name in the scratchpad.
        lines.Should().Contain(line => line.Contains("CurrentToken  ", StringComparison.Ordinal));
    }

    /// <summary>
    ///  The debugger's hooks in TI BASIC and Extended BASIC are at the same places with the symbol files as with the
    ///  sources.
    /// </summary>
    [TestMethod]
    public void BasicDebugsWithoutTheSources()
    {
        Ti99Machine machine = new(Ti99SdkModules.BuildConsole());
        IReadOnlyList<Tmc0430> groms = machine.Console.Bus.Groms;
        Ti99Cartridge cartridge = Ti99SdkModules.BuildExtendedBasic();
        foreach (string place in (string[])["console", "basic", "cartridge", "extended"])
        {
            AssemblyResult source = Names(place, directory: null), listing = Names(place, s_withoutSources);
            string[] names = [.. Ti99DebugTarget.RomNames.Where(source.Symbols.ContainsKey)];
            names.Should().HaveCountGreaterThan(1, place);
            foreach (string name in names) { listing.Symbols[name].Should().Be(source.Symbols[name], name); }
        }

        using Ti99DebugTarget target = new(machine);
        target.AddSdkModules(new(), s_withoutSources);
        target.HasBasicSource.Should().BeTrue();

        AssemblyResult Names(string place, string? directory)
        {
            DebugInfo debug = new();
            AssemblyResult? result = place switch
            {
                "console" => Ti99SdkModules.AddConsole(debug, directory, machine.Console.Bus.Rom),
                "basic" => Ti99SdkModules.AddBasic(debug, directory, groms[1].Contents, groms[2].Contents, Ti99Model.Ti994A),
                "cartridge" => Ti99SdkModules.AddExtendedBasicRom(debug, directory, cartridge),
                _ => Ti99SdkModules.AddExtendedBasic(debug, directory, cartridge)
            };

            return result ?? throw new AssertFailedException(place);
        }
    }

    /// <summary>
    ///  With no source, each card's ROM has a listing, and one with banks has one for each.
    /// </summary>
    /// <param name="card">The card.</param>
    /// <param name="variant">The symbol files' variant.</param>
    /// <param name="bankSize">A bank's size.</param>
    [TestMethod]
    [DataRow("Ti99Disk", "Ti994A", 0x2000)]
    [DataRow("Ti99CorComp", "CorComp1989", 0x2000)]
    [DataRow("Ti99CorComp", "CorComp1986", 0x2000)]
    [DataRow("Ti99Myarc", "Ti994A", 0x1000)]
    [DataRow("Ti99Hfdc", "Ti994A", 0x1000)]
    public void ADiskControllerWithoutItsSourceHasListings(string card, string variant, int bankSize)
    {
        string source = Path.Join(s_roms, $"{card}.asm");
        AssemblyResult built = card switch
        {
            "Ti99CorComp" => Ti99SdkModules.AssembleCorComp(source, variant == "CorComp1986" ? 1986 : 1989),
            "Ti99Myarc" => Ti99SdkModules.AssembleMyarc(source),
            "Ti99Hfdc" => Ti99SdkModules.AssembleHfdc(source),
            _ => Ti99SdkModules.AssembleDisk(source)
        };

        byte[] rom = built.Sections[0].Bytes.ToArray();
        DebugInfo debug = new();
        Ti99SdkModules.AddDisk(debug, s_withoutSources, card switch
        {
            "Ti99CorComp" => new Ti99CorCompController(rom),
            "Ti99Myarc" => new Ti99MyarcController(rom),
            "Ti99Hfdc" => new Ti99HfdcController(rom),
            _ => new Ti99DiskController(rom)
        });

        int banks = rom.Length / bankSize;
        debug.Modules.Should().HaveCount(banks);
        for (int bank = 0; bank < banks; bank++)
        {
            string name = banks == 1 ? $"{card}.{variant}.asm" : $"{card}.Bank{bank + 1}.{variant}.asm";
            SymbolFileChecks.CheckListing(debug, Ti99MemoryArea.DiskDsr, name, rom.AsSpan(bank * bankSize, bankSize), 0x4000);
        }
    }

    /// <summary>
    ///  With no source, the RS232 card's ROM, the P-Code card's interpreter and the Extended BASIC cartridge have listings.
    /// </summary>
    [TestMethod]
    public void OtherRomsWithoutTheirSourcesHaveListings()
    {
        DebugInfo debug = new();
        byte[] rs232 = Ti99SdkModules.BuildRs232();
        Ti99SdkModules.AddRs232(debug, s_withoutSources, rs232);
        SymbolFileChecks.CheckListing(debug, Ti99MemoryArea.Rs232Dsr, "Ti99Rs232.Ti994A.asm", rs232, 0x4000);

        debug = new();
        Ti99PcodeCard pcode = Ti99SdkModules.BuildPcodeCard();
        Ti99SdkModules.AddPcodeCard(debug, s_withoutSources, pcode);
        ReadOnlySpan<byte> paged = pcode.PagedRom.Span;
        byte[] first = [.. pcode.DsrRom.Span, .. paged[..0x1000]];
        SymbolFileChecks.CheckListing(debug, Ti99MemoryArea.PcodeDsr, "Ti99PcodeInterpreter.Bank1.Ti994A.asm", first, 0x4000);
        SymbolFileChecks.CheckListing(debug, Ti99MemoryArea.PcodeDsr, "Ti99PcodeInterpreter.Bank2.Ti994A.asm", paged[0x1000..], 0x5000);

        debug = new();
        Ti99Cartridge cartridge = Ti99SdkModules.BuildExtendedBasic();
        Ti99SdkModules.AddExtendedBasicRom(debug, s_withoutSources, cartridge).Should().NotBeNull();
        Ti99SdkModules.AddExtendedBasic(debug, s_withoutSources, cartridge).Should().NotBeNull();
        SymbolFileChecks.CheckListing(debug, Ti99MemoryArea.Cartridge, "Ti99ExtendedBasicRom.Bank1.Ti994A.asm", cartridge.Rom.Span, 0x6000);
        SymbolFileChecks.CheckListing(debug, Ti99MemoryArea.Cartridge, "Ti99ExtendedBasicRom.Bank2.Ti994A.asm", cartridge.Rom2.Span[0x1000..], 0x7000);
        byte[] groms = [.. cartridge.Groms.SelectMany(grom => (byte[])[.. grom.Contents[..0x1800], .. new byte[0x800]])];
        SymbolFileChecks.CheckListing(debug, Ti99GromArea.Grom, "Ti99ExtendedBasic.Ti994A.asm", groms.AsSpan(..^0x800), 0x6000);
    }

    /// <summary>
    ///  A source in the user's folder of sources is used in place of the SDK's. One for another ROM shows its lines where
    ///  the two agree, and the addresses the debugger needs are still the installed ROM's.
    /// </summary>
    [TestMethod]
    [DoNotParallelize]
    public void AUsersSourceTakesTheSdksPlace()
    {
        byte[] rom = Ti99SdkModules.BuildConsole().Rom.ToArray();
        byte[] myarc = Ti99SdkModules.BuildMyarc();
        try
        {
            string console = SymbolFileChecks.PutUsersSource(Path.Join(s_roms, Ti99SdkModules.ConsoleSource));
            string card = SymbolFileChecks.PutUsersSource(Path.Join(s_roms, Ti99SdkModules.MyarcSource));
            DebugInfo debug = new();
            AssemblyResult? names = Ti99SdkModules.AddConsole(debug, directory: null, rom);
            names?.SourceMap[0].Location?.Path.Should().Be(console);
            Ti99SdkModules.AddDisk(debug, directory: null, new Ti99MyarcController(myarc));
            debug.Modules.Should().HaveCount(2);
            debug.Notices.Should().HaveCount(2).And.OnlyContain(notice => notice.Contains("It builds exactly this ROM."));
            debug.Notices[1].Should().Contain(card);

            // One that builds the ROM, but with another name for what the debugger looks up, leaves that to the SDK's.
            File.WriteAllText(console, Interpreter().Replace(File.ReadAllText(console), "Gpl"));
            debug = new();
            names = Ti99SdkModules.AddConsole(debug, directory: null, rom);
            debug.Notices.Should().ContainSingle().Which.Should().Contain("It builds exactly this ROM.");
            debug.Modules.Should().ContainSingle();
            (names?.Symbols.ContainsKey("Interpreter::Fetch")).Should().BeTrue();
            names?.SourceMap[0].Location?.Path.Should().NotBe(console);
            File.Copy(Path.Join(s_roms, Ti99SdkModules.ConsoleSource), console, overwrite: true);
            File.SetAttributes(console, FileAttributes.Normal);

            rom[^1] ^= 1;
            debug = new();
            Ti99SdkModules.AddConsole(debug, directory: null, rom).Should().BeNull("no source here is for that ROM");
            debug.Modules.Should().ContainSingle();
            debug.Notices.Should().ContainSingle().Which.Should().Contain(" of its 8192 bytes differ from this ROM");
        }
        finally
        {
            Directory.Delete(SdkFiles.UserFolder, recursive: true);
        }
    }

    [GeneratedRegex(@"\bInterpreter\b")]
    private static partial Regex Interpreter();
}
