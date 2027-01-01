// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Debug;
using Retrocore.Hosting;
using Retrocore.Machines.Apple2gs;
using Retrocore.Machines.Cpc;
using System.Text.RegularExpressions;

namespace Retrocore.Tests;

/// <summary>
///  A listing of a ROM from its bytes and its symbol file has its instructions and names, and assembles to the bytes, for
///  each kind of CPU.
/// </summary>
[TestClass]
public sealed partial class RomListingTests
{
    /// <summary>
    ///  Writes a ROM's symbol file from its source, makes the listing, and compares the two's statements.
    /// </summary>
    /// <param name="rom">The ROM.</param>
    /// <param name="processor">The CPU.</param>
    /// <param name="names">How many of the source's operands must have the same name in the listing.</param>
    [TestMethod]
    [DataRow("JupiterAce", "Z80", 300)]
    [DataRow("ColorBasic", "M6809", 1900)]
    [DataRow("AltairDbl", "I8080", 20)]
    [DataRow("CpcFirmware", "Z80", 900)]
    [DataRow("MacintoshPlus", "M68000", 5300)]
    [DataRow("LisaBoot", "M68000", 1200)]
    [DataRow("StTos100", "M68000", 2700)]
    [DataRow("StTos206", "M68000", 5500)]
    [DataRow("StKeyboard", "HD6301", 530)]
    [DataRow("PcBios", "I8086", 600)]
    [DataRow("PcAtBios", "I80286", 2430)]
    [DataRow("Ti99", "TMS9900", 650)]
    [DataRow("Ti99Basic", "GPL", 1100)]
    [DataRow("Ti99Monitor", "GPL", 440)]
    [DataRow("CassetteBasic", "I8086", 4600)]
    [DataRow("Apple2gsMonitor", "W65C816", 400)]
    [DataRow("Apple2gsToolbox", "W65C816", 500)]
    public void AListingHasItsSourcesInstructions(string rom, string processor, int names)
    {
        AssemblyResult source = Source(rom);
        AssemblySection section = source.Sections[0];
        int origin = section.Origin, size = section.Bytes.Length;
        string directory = Directory.CreateTempSubdirectory("retrocore-listing-").FullName;
        try
        {
            Directory.CreateDirectory(Path.Join(directory, "Symbols"));
            SymbolFileWriter writer = new(Path.Join(directory, "Symbols"), directory)
            {
                HasGaps = rom == "PcAtBios",
                Keep = ["ROM_BASE"]
            };

            writer.Write(
                rom,
                source,
                origin,
                size,
                $"{rom}.Test.asm",
                bank: processor == "W65C816" ? 0xFF : null,
                banked: rom.StartsWith("Ti99", StringComparison.Ordinal));

            // The file says its CPU, so the editor reads its documents' registers and flags as that one's.
            File.ReadAllLines(Path.Join(directory, "Symbols", $"{rom}.Test.asm")).Should().ContainSingle(line => line == $".cpu {processor}");
            RomSymbolSet set = new("Symbols", ["Other", "Test"], static _ => [], []);
            RomListing.Find(set, directory, rom, new byte[size], origin, processor).Should().BeNull();

            AssemblyResult? found = RomListing.Find(set, directory, rom, section.Bytes.Span, origin, processor);
            if (found is not { } listing)
            {
                Assert.Fail("The ROM's symbol file wasn't found.");
                return;
            }

            listing.Sections[0].Bytes.Span.Slice(origin - listing.Sections[0].Origin, size).SequenceEqual(section.Bytes.Span).Should().BeTrue();

            // A place has the same address as in the source, also in code that runs elsewhere.
            Dictionary<string, long> places = source.SymbolDefinitions
                .Where(symbol => !symbol.IsConstant)
                .DistinctBy(symbol => symbol.Name)
                .ToDictionary(symbol => symbol.Name, symbol => symbol.Value);

            listing.SymbolDefinitions
                .Where(symbol => !symbol.IsConstant && places.TryGetValue(symbol.Name, out long place) && place != symbol.Value)
                .Select(symbol => $"{symbol.Name} = {symbol.Value:X}")
                .Should().BeEmpty();

            Dictionary<int, AssemblySourceMapEntry> made = Instructions(listing);
            Dictionary<int, AssemblySourceMapEntry> written = Instructions(source);
            (string From, string To)[] both =
            [
                .. from entry in written
                   where made.ContainsKey(entry.Key)
                   select (NameIn(entry.Value.Operand), NameIn(made[entry.Key].Operand))
            ];

            both.Length.Should().BeGreaterThan(written.Count * 99 / 100);
            both.Count(pair => pair.To.Length != 0 && pair.From == pair.To).Should().BeGreaterThan(names);

            // A name that an address or a number only happens to have is rare. The Ace's source calls its restarts by number,
            // and the AT's jumps to the next instruction by its distance.
            both.Count(pair => pair.To.Length != 0 && pair.From.Length == 0 && !pair.To.StartsWith("Restart", StringComparison.Ordinal)).Should().BeLessThan(both.Length / 100);
        }
        finally
        {
            Directory.Delete(directory, recursive: true);
        }

        static Dictionary<int, AssemblySourceMapEntry> Instructions(AssemblyResult result) => result.SourceMap
            .Where(entry => entry.Size != 0 && entry.AddressMode.Length != 0)
            .GroupBy(entry => entry.Address)
            .ToDictionary(entries => entries.Key, entries => entries.First());

        // The first name in an operand that isn't a register's, without its scopes.
        static string NameIn(string operand) => operand.StartsWith('*')
            ? "Here"
            : Name().Matches(operand).Select(match => match.Groups[1].Value).FirstOrDefault(name => name.Length > 2 && name is not ("BYTE" or "WORD" or "byte" or "word" or "CCR" or "ccr")) ?? "";
    }

    /// <summary>
    ///  The variant that the editor takes for a project machine has a symbol file.
    /// </summary>
    [TestMethod]
    public void AProjectMachinesVariantHasASymbolFile()
    {
        HashSet<string> files =
        [
            .. from file in Directory.EnumerateFiles(SdkModules.RomDirectory, "*.asm", SearchOption.AllDirectories)
               where Path.GetFileName(Path.GetDirectoryName(file)) == "Symbols"
               select RomSymbolSet.VariantOf(file)
        ];

        files.Should().Contain(RomSymbolSet.All.SelectMany(set => set.Machines.Values));
    }

    [GeneratedRegex(@"(?<![$#\w])(?:::)?(?:[A-Za-z_]\w*::)*([A-Za-z_]\w*)")]
    private static partial Regex Name();

    private static AssemblyResult Source(string rom)
    {
        string roms = SdkModules.RomDirectory;
        return rom switch
        {
            "StTos100" => StSdkModules.AssembleTos(Path.Join(roms, "AtariST", StSdkModules.TosSource), "1.00"),
            "StTos206" => StSdkModules.AssembleTos(Path.Join(roms, "AtariST", StSdkModules.TosSource), "2.06"),
            "StKeyboard" => StSdkModules.AssembleKeyboard(Path.Join(roms, "AtariST", StSdkModules.KeyboardSource)),
            "JupiterAce" => JupiterAceSdkModules.Assemble(Path.Join(roms, "JupiterAce", "JupiterAce.asm")),
            "ColorBasic" => CocoSdkModules.AssembleColorBasic(Path.Join(roms, "Coco", "ColorBasic.asm"), 12),
            "AltairDbl" => AltairSdkModules.Assemble(Path.Join(roms, "Altair", "Dbl.asm"), 0xFF00, 0x100),
            "CpcFirmware" => CpcSdkModules.AssembleFirmware(Path.Join(roms, "Cpc", "Firmware", "Firmware.asm"), CpcModel.Cpc6128),
            "MacintoshPlus" => MacDebugTarget.AssemblePlusRom(Path.Join(roms, "Macintosh", "PlusRom.asm")),
            "LisaBoot" => LisaDebugTarget.AssembleBootRom(Path.Join(roms, "Lisa", "BootRom.asm")),
            "PcAtBios" => PcSdkModules.AssembleAtBios(Path.Join(roms, "Pc")),
            "Ti99Basic" => Ti99SdkModules.AssembleBasic(Path.Join(roms, "Ti99", "Ti99Basic.asm")),
            "Ti99Monitor" => Ti99SdkModules.AssembleMonitor(Path.Join(roms, "Ti99", "Ti99Monitor.asm")),
            "CassetteBasic" => PcSdkModules.AssembleBasic(Path.Join(roms, "Pc")),
            "PcBios" => PcSdkModules.AssembleBios(Path.Join(roms, "Pc")),
            "Ti99" => Ti99SdkModules.AssembleConsole(Path.Join(roms, "Ti99", "Ti99Console.asm")),
            "Apple2gsMonitor" or "Apple2gsToolbox" => Apple2gs(),
            _ => throw new ArgumentOutOfRangeException(nameof(rom))
        };

        AssemblyResult Apple2gs()
        {
            Apple2gsRomSource source = Apple2gsRomSource.For(Apple2gsRomVersion.Rom03, directory: null)
                .First(part => Path.GetFileNameWithoutExtension(part.Path) == rom);

            return source.Assemble(source.Path, Apple2gsRomVersion.Rom03);
        }
    }
}
