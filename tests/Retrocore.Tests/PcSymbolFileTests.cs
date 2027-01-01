// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Pc;
using Retrocore.Machines.Tandy1000;

namespace Retrocore.Tests;

/// <summary>
///  The symbol files of the IBM PC family and the Tandy 1000 stand in for the sources of their ROMs: the names, the
///  documentation, and a listing made from the ROM that is installed.
/// </summary>
[TestClass]
public sealed class PcSymbolFileTests
{
    private const int BasicFirst = 0xF_6000;
    private const int BasicLast = 0xF_DFFF;

    private static readonly string s_roms = PcSdkModules.RomDirectory;
    private static readonly string s_tandyRoms = Tandy1000SdkModules.RomDirectory;

    private static string s_withoutSources = "";
    private static string s_tandyWithoutSources = "";

    /// <summary>
    ///  Copies the SDK's sources without IBM's and Tandy's.
    /// </summary>
    /// <param name="context">The test context.</param>
    [ClassInitialize]
    public static void Initialize(TestContext context)
    {
        _ = context;
        string[] left = ["AtBios", "Bios", "Basic", "Characters", "Ega", "FixedDisk", "FixedDisk1985", "HardDisk", "Pcjr", "Vga", "XtBios"];
        s_withoutSources = SymbolFileChecks.CopyWithoutSources(s_roms, name => left.Contains(FolderOf(name)));
        s_tandyWithoutSources = SymbolFileChecks.CopyWithoutSources(s_tandyRoms, name => FolderOf(name) == "Bios");

        static string FolderOf(string name) => name.Replace('\\', '/').Split('/')[0];
    }

    /// <summary>
    ///  Removes the copies.
    /// </summary>
    [ClassCleanup]
    public static void Cleanup()
    {
        Directory.Delete(s_withoutSources, recursive: true);
        Directory.Delete(s_tandyWithoutSources, recursive: true);
    }

    /// <summary>
    ///  The symbol files are what <c>--symbols</c> makes of the sources now, and have no bytes.
    /// </summary>
    /// <param name="family">What <c>--symbols</c> calls the machines.</param>
    /// <param name="folder">The machines' project.</param>
    [TestMethod]
    [DataRow("pc", "Pc")]
    [DataRow("tandy1000", "Tandy1000")]
    public void SymbolFilesFollowTheSources(string family, string folder) => SymbolFileChecks.FollowTheSources(
        family,
        Path.Join(family == "pc" ? s_roms : s_tandyRoms, "Symbols"),
        $"src/Retrocore.Machines.{folder}/Roms/Symbols");

    /// <summary>
    ///  The symbol files pass the editor's lint without the sources.
    /// </summary>
    [TestMethod]
    public void DocumentationIsCleanWithoutTheSources()
    {
        SymbolFileChecks.AreClean(s_withoutSources, files: 19);
        SymbolFileChecks.AreClean(s_tandyWithoutSources, files: 2);
    }

    /// <summary>
    ///  With no source, each version of the IBM PC's and PC XT's BIOS and of Cassette BASIC has its names and a listing.
    /// </summary>
    /// <param name="bios">The BIOS's version.</param>
    /// <param name="basic">Cassette BASIC's version.</param>
    /// <param name="biosFile">The BIOS's listing.</param>
    /// <param name="basicFile">Cassette BASIC's listing.</param>
    [TestMethod]
    [DataRow(1, 1, "PcBios.Pc2.asm", "CassetteBasic.BasicC100.asm")]
    [DataRow(2, 2, "PcBios.Pc2.asm", "CassetteBasic.BasicC110.asm")]
    [DataRow(3, 3, "PcBios.Pc3.asm", "CassetteBasic.BasicC120.asm")]
    [DataRow(4, 2, "PcBios.Xt1.asm", "CassetteBasic.BasicC110.asm")]
    [DataRow(5, 2, "PcBios.Xt2.asm", "CassetteBasic.BasicC110.asm")]
    public void ThePcsRomsWithoutTheirSourcesHaveNamesAndListings(int bios, int basic, string biosFile, string basicFile)
    {
        byte[] system = Bytes(PcSdkModules.AssembleBios(s_roms, bios));
        byte[] language = Bytes(PcSdkModules.AssembleBasic(s_roms, basic));
        DebugInfo debug = new();
        PcSdkModules.Add(debug, s_withoutSources, system, language);
        SymbolFileChecks.CheckListing(debug, PcMemoryArea.Rom, biosFile, system, 0xF_E000);
        SymbolFileChecks.CheckListing(debug, PcMemoryArea.Rom, basicFile, language, BasicFirst);
    }

    /// <summary>
    ///  With no source, each version of the PC XT's BIOS of 1986 has its names and a listing, and so has the Cassette BASIC in it.
    /// </summary>
    /// <param name="version">The version.</param>
    /// <param name="file">The listing.</param>
    [TestMethod]
    [DataRow(1, "XtBios.Xt3.asm")]
    [DataRow(2, "XtBios.Xt4.asm")]
    public void TheXtsRomsOf1986WithoutTheirSourcesHaveNamesAndListings(int version, string file)
    {
        byte[] rom = WithBasic(PcSdkModules.AssembleXtBios1986(s_roms, version), PcSdkModules.UsualBasic);
        DebugInfo debug = new();
        PcSdkModules.AddXt1986(debug, s_withoutSources, rom);
        CheckAround(debug, PcMemoryArea.Rom, file, "CassetteBasic.BasicC110.asm", rom);
    }

    /// <summary>
    ///  With no source, each version of the PC AT's BIOS has its names and a listing, and so has the Cassette BASIC in it.
    /// </summary>
    /// <param name="version">The version.</param>
    /// <param name="anySpeed">Whether it is the clone's.</param>
    /// <param name="file">The listing.</param>
    [TestMethod]
    [DataRow(1, false, "AtBios.At1.asm")]
    [DataRow(2, false, "AtBios.At2.asm")]
    [DataRow(3, false, "AtBios.At3.asm")]
    [DataRow(3, true, "AtBios.AtClone.asm")]
    public void TheAtsRomWithoutItsSourcesHasNamesAndListings(int version, bool anySpeed, string file)
    {
        byte[] rom = WithBasic(PcSdkModules.AssembleAtBios(s_roms, version, anySpeed), PcSdkModules.UsualBasic);
        DebugInfo debug = new();
        PcSdkModules.AddAt(debug, s_withoutSources, rom);
        CheckAround(debug, PcMemoryArea.Rom, file, "CassetteBasic.BasicC110.asm", rom);
    }

    /// <summary>
    ///  With no source, the PCjr's BIOS and the Cassette BASIC in it have names and listings.
    /// </summary>
    [TestMethod]
    public void ThePcjrsRomWithoutItsSourcesHasNamesAndListings()
    {
        byte[] rom = WithBasic(PcSdkModules.AssemblePcjrBios(s_roms), PcSdkModules.PcjrBasic);
        DebugInfo debug = new();
        PcSdkModules.AddPcjr(debug, s_withoutSources, rom);
        CheckAround(debug, PcjrMemoryArea.Rom, "PcjrBios.Pcjr.asm", "CassetteBasic.BasicC120.asm", rom);
    }

    /// <summary>
    ///  With no source, the display cards' and the hard disk card's ROMs have names and listings.
    /// </summary>
    [TestMethod]
    public void TheCardsRomsWithoutTheirSourcesHaveNamesAndListings()
    {
        byte[] ega = Bytes(PcSdkModules.AssembleEgaBios(s_roms));
        byte[] vga = Bytes(PcSdkModules.AssembleVgaBios(s_roms));
        byte[] disk = Bytes(PcSdkModules.AssembleHardDisk(s_roms));
        byte[] ibmDisk = Bytes(PcSdkModules.AssembleFixedDisk(s_roms));
        byte[] newerIbmDisk = Bytes(PcSdkModules.AssembleFixedDisk1985(s_roms));
        DebugInfo first = new(), second = new(), third = new();
        PcSdkModules.AddEga(first, s_withoutSources, ega);
        PcSdkModules.AddVga(second, s_withoutSources, vga, Tandy1000MemoryArea.DisplayCardRom);
        PcSdkModules.AddHardDisk(second, s_withoutSources, disk, Tandy1000MemoryArea.AdapterRom);
        PcSdkModules.AddFixedDisk(first, s_withoutSources, ibmDisk);
        PcSdkModules.AddFixedDisk(third, s_withoutSources, [.. newerIbmDisk, .. newerIbmDisk]);
        SymbolFileChecks.CheckListing(third, PcMemoryArea.AdapterRom, "FixedDiskBios1985.PcCard.asm", newerIbmDisk, 0xC_8000);
        SymbolFileChecks.CheckListing(first, PcMemoryArea.AdapterRom, "FixedDiskBios.PcCard.asm", ibmDisk, 0xC_8000);
        SymbolFileChecks.CheckListing(first, PcMemoryArea.AdapterRom, "EgaBios.PcCard.asm", ega, 0xC_0000);
        SymbolFileChecks.CheckListing(second, Tandy1000MemoryArea.DisplayCardRom, "VgaBios.PcCard.asm", vga, 0xC_0000);
        SymbolFileChecks.CheckListing(second, Tandy1000MemoryArea.AdapterRom, "HardDiskBios.PcCard.asm", disk, 0xC_8000);
    }

    /// <summary>
    ///  With no source, the Tandy 1000's and the 1000 SX's BIOS have names and a listing.
    /// </summary>
    /// <param name="version">The version.</param>
    /// <param name="file">The listing.</param>
    [TestMethod]
    [DataRow(1, "Tandy1000Bios.Tandy1000.asm")]
    [DataRow(2, "Tandy1000Bios.Tandy1000Sx.asm")]
    public void TheTandysBiosWithoutItsSourceHasNamesAndAListing(int version, string file)
    {
        byte[] rom = Bytes(Tandy1000SdkModules.AssembleBios(s_tandyRoms, version));
        DebugInfo debug = new();
        Tandy1000SdkModules.Add(debug, s_tandyWithoutSources, rom);
        SymbolFileChecks.CheckListing(debug, Tandy1000MemoryArea.Rom, file, rom, 0xF_C000);
    }

    /// <summary>
    ///  A BIOS with a changed byte is none of these, and gets no names of theirs, while its Cassette BASIC keeps its own.
    /// </summary>
    [TestMethod]
    public void AChangedBiosGetsNoNames()
    {
        byte[] rom = WithBasic(PcSdkModules.AssembleAtBios(s_roms), PcSdkModules.UsualBasic);
        rom[0xFFF0] ^= 0xFF;
        DebugInfo debug = new();
        PcSdkModules.AddAt(debug, s_withoutSources, rom);
        debug.Modules.Should().ContainSingle();
        SymbolFileChecks.CheckListing(debug, PcMemoryArea.Rom, "CassetteBasic.BasicC110.asm", rom[0x6000..0xE000], BasicFirst);
    }

    /// <summary>
    ///  A source in the user's folder of sources is used in place of the SDK's.
    /// </summary>
    [TestMethod]
    [DoNotParallelize]
    public void AUsersSourceTakesTheSdksPlace()
    {
        try
        {
            string root = SymbolFileChecks.PutUsersSource(Path.Join(s_roms, PcSdkModules.BiosSource));
            DebugInfo debug = new();
            PcSdkModules.Add(debug, directory: null, Bytes(PcSdkModules.AssembleBios(s_roms)), []);
            debug.Notices.Should().ContainSingle().Which.Should().Contain(root).And.Contain("It builds exactly this ROM.");
        }
        finally
        {
            Directory.Delete(SdkFiles.UserFolder, recursive: true);
        }
    }

    private static byte[] Bytes(AssemblyResult result) => result.Sections[0].Bytes.ToArray();

    private static byte[] WithBasic(AssemblyResult bios, int version)
    {
        byte[] rom = Bytes(bios);
        Bytes(PcSdkModules.AssembleBasic(s_roms, version)).CopyTo(rom, BasicFirst & 0xFFFF);
        return rom;
    }

    private static void CheckAround(DebugInfo debug, Enum area, string bios, string basic, byte[] rom)
    {
        SymbolFileChecks.CheckListing(debug, area, bios, rom, 0xF_0000, (BasicFirst, BasicLast));
        SymbolFileChecks.CheckListing(
            debug,
            area,
            basic,
            rom[(BasicFirst & 0xFFFF)..((BasicLast & 0xFFFF) + 1)],
            BasicFirst);
    }
}
