// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using System.Text.Json.Nodes;
using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Msx;

namespace Retrocore.Tests;

/// <summary>
///  The SDK's MSX sources assemble to every model's BIOS and BASIC, to the extension ROMs of the models that have one, to
///  the ROM of the CX5M's FM unit, to every model's disk interface's ROM, and to the Kanji driver, FM music and characters
///  of the FS-A1WX and the FS-A1ST, and the debugger shows them where the machine runs one of them.
/// </summary>
/// <remarks>
///  <para>
///   The dumps are in <c>RETROCORE_MSX_ROMS</c> (<see cref="MsxMameTraces"/>); the tests that compare them are
///   inconclusive without them.
///  </para>
/// </remarks>
[TestClass]
public sealed class MsxRomSourceTests
{
    private static string Inputs => Path.Join(AppContext.BaseDirectory, "Inputs", "Msx");

    private static AssemblyResult Assemble(MsxModel model, bool pal) =>
        MsxSdkModules.Assemble(Path.Join(Inputs, MsxSdkModules.Source), model, pal);

    private static AssemblyResult AssembleDisk(MsxModel model) =>
        MsxSdkModules.AssembleDiskRom(Path.Join(Inputs, MsxSdkModules.DiskSource), model);

    private static AssemblyResult AssembleExtension(MsxModel model) =>
        MsxSdkModules.AssembleExtensionRom(Path.Join(Inputs, MsxSdkModules.ExtensionSource), model);

    // A ROM's dump. The test is inconclusive without it.
    private static byte[] Dump(string set, string file)
    {
        string? directory = Environment.GetEnvironmentVariable("RETROCORE_MSX_ROMS");
        string? path = directory is null ? null : Path.Join(directory, set, file);
        if (!File.Exists(path))
        {
            Assert.Inconclusive($"Set RETROCORE_MSX_ROMS to a folder with MAME's {set} set unzipped.");
        }

        return File.ReadAllBytes(path);
    }

    /// <summary>
    ///  The source assembles to each computer's 32K, the CX5MU's and the CX5M's among them.
    /// </summary>
    /// <param name="model">The computer.</param>
    /// <param name="pal">Whether it is the PAL one.</param>
    /// <param name="hash">The ROM's SHA-256.</param>
    [TestMethod]
    [DataRow(MsxModel.Svi728, false, "5F3A500F92C2A13FF7CE17F893B110065BD0CABF11AC283C9ACB63E06E2BD008")]
    [DataRow(MsxModel.Cx5m, false, "1C2F4719ADD50AEC8D9173AE638D1D3854671D91FD06514C4B9F7E04FE1043D8")]
    [DataRow(MsxModel.Cx5m, true, "EFB1547EB341B36526243F506D57E651F06C91F45778CC0C0C189A31EAA8BA85")]
    [DataRow(MsxModel.Nms8250, true, "4BC4AE85CA5F28246CD3E7B7E017D298DDD375603657F84EF2C7954BC2D9B919")]
    [DataRow(MsxModel.FsA1wx, false, "CA45B50D49A8199A2B8F74300556367A776DF1BB28BF8AF24D33E65F0FE37A99")]
    [DataRow(MsxModel.FsA1st, false, "D25EC11A437AEC55CCD763CA1BEC83884456ED88B2C1FF0C4D67C8A54239576F")]
    public void SourceMatchesTheRom(MsxModel model, bool pal, string hash)
    {
        AssemblySection section = Assemble(model, pal).Sections[0];
        section.Origin.Should().Be(0);
        section.Bytes.Length.Should().Be(MsxRoms.BiosSize);
        Convert.ToHexString(SHA256.HashData(section.Bytes.Span)).Should().Be(hash);
    }

    /// <summary>
    ///  The extension ROM's source assembles to each model's 16K.
    /// </summary>
    /// <param name="model">The computer.</param>
    /// <param name="hash">The ROM's SHA-256.</param>
    [TestMethod]
    [DataRow(MsxModel.Nms8250, "6C6F421A10C428D960B7ECC990F99AF1C638147F747BDDCA7B0BF0E2AB738300")]
    [DataRow(MsxModel.FsA1wx, "36000685128F95FF515A128973F8D439116C1A1A8E38C1777293A428894434A2")]
    [DataRow(MsxModel.FsA1st, "E7F08E020EB2C09D41197750C5BDE62796757E04970114B760B53F7F07745566")]
    public void ExtensionSourceMatchesTheRom(MsxModel model, string hash)
    {
        AssemblySection section = AssembleExtension(model).Sections[0];
        section.Origin.Should().Be(0);
        section.Bytes.Length.Should().Be(MsxRoms.SubRomSize);
        Convert.ToHexString(SHA256.HashData(section.Bytes.Span)).Should().Be(hash);
        MsxSdkModules.BuildExtensionRom(Inputs, model).Should().Equal(section.Bytes.ToArray());
    }

    /// <summary>
    ///  With the dumps present, the extension ROM's source is byte for byte the ROM, or the first address that differs is
    ///  named.
    /// </summary>
    /// <param name="model">The computer.</param>
    /// <param name="set">MAME's set.</param>
    /// <param name="file">The ROM's file in it.</param>
    /// <param name="offset">Where the 16K is in the file.</param>
    [TestMethod]
    [DataRow(MsxModel.Nms8250, "nms8250", "d23128ec.ic118", 0)]
    [DataRow(MsxModel.FsA1wx, "fsa1wx", "a1wxext.rom", 0)]
    [DataRow(MsxModel.FsA1st, "fsa1st", "a1stfirm.rom", 0x7_0000)]
    public void ExtensionSourceMatchesTheDump(MsxModel model, string set, string file, int offset)
    {
        ReadOnlySpan<byte> dump = Dump(set, file).AsSpan(offset, MsxRoms.SubRomSize);
        AssembleExtension(model).Sections[0].Bytes.Span.CommonPrefixLength(dump).Should().Be(
            dump.Length,
            "the source is the ROM's");
    }

    /// <summary>
    ///  With the dumps present, the debugger shows the extension ROM's source while the machine runs it, in its slot
    ///  alone.
    /// </summary>
    /// <param name="model">The launch's <c>model</c>, which is MAME's set too.</param>
    /// <param name="file">A ROM's file in the set.</param>
    [TestMethod]
    [DataRow("nms8250", "d23128ec.ic118")]
    [DataRow("fsa1wx", "a1wxext.rom")]
    [DataRow("fsa1st", "a1stfirm.rom")]
    public void TheDebuggerShowsTheExtensionRom(string model, string file)
    {
        Dump(model, file);
        using MsxDebugTarget target = MsxDebugTarget.Launch(new()
        {
            ["model"] = model,
            ["roms"] = "dumps",
            ["diskController"] = false,
            ["controllers"] = false,
            ["sound"] = "off"
        });

        DebugInfo debug = new();
        target.AddSdkModules(debug, Inputs);
        IDebugModule extension = debug.Modules.Should().ContainSingle(module => Equals(module.Area, MsxMemoryArea.SubRom)).Subject;
        extension.Position(target, 0x0010).Should().BeNull("the BIOS is there");

        // The start calls it, and then its entries' jumps are in the BIOS's place.
        while (extension.Position(target, 0x0010) is null) { target.Machine.StepCycle(); }
        Path.GetFileName(extension.Position(target, 0x0010)?.Chain[0].Path).Should().Be("Entries.asm");
    }

    /// <summary>
    ///  The disk interface's source assembles to each model's ROM, for the FS-A1ST MSX-DOS 1's bank of it.
    /// </summary>
    /// <param name="model">The computer.</param>
    /// <param name="hash">The 16K's SHA-256.</param>
    [TestMethod]
    [DataRow(MsxModel.Svi728, "E4F954179B7A9C018459A6B7C43696630D0FCE700A4D07AADD1C0484DDCB4F41")]
    [DataRow(MsxModel.Nms8250, "B47B7744552641E39F0292F5A0880FF86ED5B82ECAB7D0AD5AD86ADF3B679C51")]
    [DataRow(MsxModel.FsA1wx, "445E39B2D8644885D9B8CE79566AD3678B60C35E00FB1D6A1C65495AA15A8F73")]
    [DataRow(MsxModel.FsA1st, "949EEC18A3AEF4C39591BCD8DEC5AFEA0F9052E7C7C502ACC92136999F55BEA9")]
    public void DiskSourceMatchesTheRom(MsxModel model, string hash)
    {
        AssemblySection section = AssembleDisk(model).Sections[0];
        section.Origin.Should().Be(0x4000);
        section.Bytes.Length.Should().Be(MsxDiskInterface.RomSize);
        Convert.ToHexString(SHA256.HashData(section.Bytes.Span)).Should().Be(hash);
    }

    /// <summary>
    ///  With the dumps present, the disk interface's source is byte for byte the ROM, or the first address that differs
    ///  is named.
    /// </summary>
    /// <param name="model">The computer.</param>
    /// <param name="set">MAME's set.</param>
    /// <param name="file">The ROM's file in it.</param>
    /// <param name="offset">Where the 16K is in the file.</param>
    [TestMethod]
    [DataRow(MsxModel.Svi728, "fscf351", "fs_cf351.rom", 0)]
    [DataRow(MsxModel.Nms8250, "nms8250", "v1.08.ic117", 0)]
    [DataRow(MsxModel.FsA1wx, "fsa1wx", "a1wxdisk.rom", 0)]
    [DataRow(MsxModel.FsA1st, "fsa1st", "a1stfirm.rom", 0x6_C000)]
    public void DiskSourceMatchesTheDump(MsxModel model, string set, string file, int offset)
    {
        ReadOnlySpan<byte> dump = Dump(set, file).AsSpan(offset, MsxDiskInterface.RomSize);
        AssembleDisk(model).Sections[0].Bytes.Span.CommonPrefixLength(dump).Should().Be(
            dump.Length,
            "the source is the ROM's");
    }

    /// <summary>
    ///  The SVI-728 with <c>roms: sdk</c> runs the source's build of the disk interface's ROM too, which asks for the date
    ///  before Disk BASIC starts, and the debugger shows it in the interface's slot alone.
    /// </summary>
    [TestMethod]
    public void TheDiskInterfaceRunsItsBuild()
    {
        using MsxDebugTarget target = MsxDebugTarget.Launch(new()
        {
            ["roms"] = "sdk",
            ["sdkRoms"] = Inputs,
            ["diskController"] = true,
            ["controllers"] = false,
            ["sound"] = "off"
        });

        DebugInfo debug = new();
        target.AddSdkModules(debug, Inputs);
        debug.Modules.Should().HaveCount(2);
        IDebugModule disk = debug.Modules[1];
        disk.Position(target, 0x4010).Should().BeNull("BASIC is there");
        target.Boot(10);
        string.Join('\n', target.ReadTextSurface("visibleText")?.Rows ?? []).Should().Contain("Enter date");

        // The question waits in the disk ROM's console, with the interface's slot in page 1.
        while (disk.Position(target, target.ProgramCounter) is null) { target.Machine.StepCycle(); }
        Path.GetFileName(disk.Position(target, 0x4010)?.Chain[0].Path).Should().Be("Entries.asm");
    }

    /// <summary>
    ///  With the dumps present, the source is byte for byte the ROM, or the first address that differs is named.
    /// </summary>
    /// <param name="model">The computer.</param>
    /// <param name="pal">Whether it is the PAL one.</param>
    /// <param name="set">MAME's set.</param>
    /// <param name="file">The ROM's file in it.</param>
    /// <param name="offset">Where the 32K is in the file.</param>
    [TestMethod]
    [DataRow(MsxModel.Svi728, false, "svi728", "728bios.rom", 0)]
    [DataRow(MsxModel.Cx5m, false, "cx5mu", "ym2301-23907.tmm23256p-2011", 0)]
    [DataRow(MsxModel.Cx5m, true, "yis503f", "yis503f.rom", 0)]
    [DataRow(MsxModel.Nms8250, true, "nms8250", "d23c256eac.ic119", 0)]
    [DataRow(MsxModel.FsA1wx, false, "fsa1wx", "a1wxbios.rom", 0)]
    [DataRow(MsxModel.FsA1st, false, "fsa1st", "a1stfirm.rom", 0x5_0000)]
    public void SourceMatchesTheDump(MsxModel model, bool pal, string set, string file, int offset)
    {
        ReadOnlySpan<byte> dump = Dump(set, file).AsSpan(offset, MsxRoms.BiosSize);
        Assemble(model, pal).Sections[0].Bytes.Span.CommonPrefixLength(dump).Should().Be(
            dump.Length,
            "the source is the ROM's");
    }

    /// <summary>
    ///  The sources of the Panasonics' Kanji driver and FM music assemble to each computer's ROM.
    /// </summary>
    /// <param name="model">The computer.</param>
    /// <param name="kanjiDriver">The SHA-256 of its Kanji driver.</param>
    /// <param name="music">The SHA-256 of its FM music.</param>
    [TestMethod]
    [DataRow(
        MsxModel.FsA1wx,
        "01F43988D825D48A46915199B6CD42AE1505BDF83D642511204C50ECDF95C741",
        "29325437196EC7FC7B39B25A87F6981805BD8CB302ACF4708F504FB1FB89108B")]
    [DataRow(
        MsxModel.FsA1st,
        "B058AE1A9A5110F089B470BFDA01CA58968DD019DA38551F45D036652E49DEF4",
        "62C287C03695832FA0C7105229274C52E90EA25D8F6ABC301925DE5CA8EAA49D")]
    public void SourcesMatchThePanasonicsRoms(MsxModel model, string kanjiDriver, string music)
    {
        AssemblySection driver = KanjiDriver(model).Sections[0];
        driver.Origin.Should().Be(0x4000);
        driver.Bytes.Length.Should().Be(MsxRoms.KanjiDriverSize);
        Convert.ToHexString(SHA256.HashData(driver.Bytes.Span)).Should().Be(kanjiDriver);

        AssemblySection fm = Music(model).Sections[0];
        fm.Origin.Should().Be(0x4000);
        fm.Bytes.Length.Should().Be(MsxRoms.MusicSize);
        Convert.ToHexString(SHA256.HashData(fm.Bytes.Span)).Should().Be(music);
    }

    /// <summary>
    ///  The source of the Kanji characters assembles to the ROM that both Panasonics have.
    /// </summary>
    [TestMethod]
    public void CharactersMatchTheRom()
    {
        AssemblySection section = MsxSdkModules.AssembleKanjiCharacters(
            Path.Join(Inputs, MsxSdkModules.KanjiCharactersSource)).Sections[0];

        section.Origin.Should().Be(0);
        section.Bytes.Length.Should().Be(MsxKanjiRom.Size);
        Convert.ToHexString(SHA256.HashData(section.Bytes.Span)).Should().Be(
            "D87CE758A7171870A2A3E7893E09CBBA2BD68EE70B4D0F0E49DD2ECD60AAFDD1");
    }

    /// <summary>
    ///  With the dumps present, the Panasonics' sources are byte for byte their ROMs, or the first offset that differs
    ///  is named.
    /// </summary>
    /// <param name="model">The computer.</param>
    [TestMethod]
    [DataRow(MsxModel.FsA1wx)]
    [DataRow(MsxModel.FsA1st)]
    public void SourcesMatchThePanasonicsDumps(MsxModel model)
    {
        MsxRoms roms = model == MsxModel.FsA1wx ? MsxMameTraces.LoadWxOrSkip().Roms : MsxMameTraces.LoadStOrSkip();
        KanjiDriver(model).Sections[0].Bytes.Span.CommonPrefixLength(roms.KanjiDriver.Span).Should().Be(
            roms.KanjiDriver.Length,
            "the source is the Kanji driver's");

        Music(model).Sections[0].Bytes.Span.CommonPrefixLength(roms.Music.Span).Should().Be(
            roms.Music.Length,
            "the source is the FM music's");
    }

    /// <summary>
    ///  The debugger maps the Panasonics' Kanji driver and FM music where each ROM shows, which is at the same
    ///  addresses in different slots, and maps neither when the machine has another ROM.
    /// </summary>
    /// <param name="model">The computer.</param>
    [TestMethod]
    [DataRow(MsxModel.FsA1wx)]
    [DataRow(MsxModel.FsA1st)]
    public void TheDebuggerShowsThePanasonicsSources(MsxModel model)
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-msx").FullName;
        try
        {
            ReadOnlySpan<byte> driver = KanjiDriver(model).Sections[0].Bytes.Span;
            ReadOnlySpan<byte> music = Music(model).Sections[0].Bytes.Span;
            if (model == MsxModel.FsA1wx)
            {
                MsxDebugTargetTests.WriteWxRoms(folder);
                File.WriteAllBytes(Path.Join(folder, "fsa1wx", "a1wxkdr.rom"), driver);
                File.WriteAllBytes(Path.Join(folder, "fsa1wx", "a1wxmusp.rom"), music);
            }
            else
            {
                MsxDebugTargetTests.WriteStRoms(folder);
                string path = Path.Join(folder, "fsa1st", "a1stfirm.rom");
                byte[] firmware = File.ReadAllBytes(path);
                driver.CopyTo(firmware.AsSpan(0x7_4000));
                music.CopyTo(firmware.AsSpan(0x7_C000));
                File.WriteAllBytes(path, firmware);
            }

            using (MsxDebugTarget target = LaunchPanasonic(model, folder))
            {
                DebugInfo debug = new();
                target.AddSdkModules(debug, Inputs);
                debug.Modules.Should().HaveCount(2);

                // The FM BIOS's first entry in slot 0-2, where slot 3-1 has other code of the driver.
                const ushort Entry = 0x4110;
                MsxBus bus = target.Machine.Bus;
                bus.Out(0xAB, 0x82);
                bus.Out(0xA8, 0b00_00_00_00);
                bus.Write(0xFFFF, 0b00_00_10_00);
                bus.AreaAt(Entry).Should().Be(MsxMemoryArea.Music);
                debug.Modules[0].Position(target, Entry).Should().BeNull();
                FileAt(debug.Modules[1], target, Entry).Should().Be("Start.asm");

                bus.Out(0xA8, 0b11_11_11_00);
                bus.Write(0xFFFF, 0b00_01_01_00);
                bus.AreaAt(0x4737).Should().Be(MsxMemoryArea.KanjiDriver);
                debug.Modules[1].Position(target, 0x4737).Should().BeNull();
                FileAt(debug.Modules[0], target, 0x4737).Should().NotBeNull();
                FileAt(debug.Modules[0], target, 0x8000).Should().Be("Converter.asm");
            }

            if (model == MsxModel.FsA1wx) { MsxDebugTargetTests.WriteWxRoms(folder); }
            else { MsxDebugTargetTests.WriteStRoms(folder); }
            using MsxDebugTarget other = LaunchPanasonic(model, folder);
            DebugInfo none = new();
            other.AddSdkModules(none, Inputs);
            none.Modules.Should().BeEmpty("the sources are not those ROMs'");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    private static MsxDebugTarget LaunchPanasonic(MsxModel model, string folder) => MsxDebugTarget.Launch(new()
    {
        ["model"] = model == MsxModel.FsA1wx ? "fsa1wx" : "fsa1st",
        ["romDirectory"] = folder,
        ["controllers"] = false,
        ["sound"] = "off"
    });

    private static string? FileAt(IDebugModule module, MsxDebugTarget target, ushort address) =>
        Path.GetFileName(module.Position(target, address)?.Chain[0].Path);

    private static AssemblyResult KanjiDriver(MsxModel model) =>
        MsxSdkModules.AssembleKanjiDriver(Path.Join(Inputs, MsxSdkModules.KanjiDriverSource), model);

    private static AssemblyResult Music(MsxModel model) =>
        MsxSdkModules.AssembleMusic(Path.Join(Inputs, MsxSdkModules.MusicSource), model);

    /// <summary>
    ///  With the dumps present, the debugger shows the source in the BIOS and BASIC that the MSX2 and later run.
    /// </summary>
    /// <param name="model">The launch's <c>model</c>, and MAME's set.</param>
    [TestMethod]
    [DataRow("nms8250")]
    [DataRow("fsa1wx")]
    [DataRow("fsa1st")]
    public void TheDebuggerShowsTheLaterComputersSource(string model)
    {
        string? directory = Environment.GetEnvironmentVariable("RETROCORE_MSX_ROMS");
        if (directory is null || !Directory.Exists(Path.Join(directory, model)))
        {
            Assert.Inconclusive($"Set RETROCORE_MSX_ROMS to a folder with MAME's {model} set unzipped.");
        }

        using MsxDebugTarget target = MsxDebugTarget.Launch(new()
        {
            ["model"] = model,
            ["romDirectory"] = directory,
            ["controllers"] = false,
            ["sound"] = "off"
        });

        DebugInfo debug = new();
        target.AddSdkModules(debug, Inputs);

        // Each has its extension ROM's, the Panasonics the Kanji driver's and the FM music's too, and the FS-A1ST's disk
        // interface MSX-DOS2's three banks.
        debug.Modules.Should().HaveCount(model switch { "fsa1st" => 8, "fsa1wx" => 5, _ => 3 });
        target.Boot(1);
        while ((target.ProgramCounter & 0xC000) != 0) { target.Machine.StepCycle(); }
        Path.GetFileName(debug.Modules[0].Position(target, 0x01B6)?.Chain[0].Path).Should().Be("Msx2Slots.asm");
    }

    /// <summary>
    ///  The FM unit's source assembles to the SFG-05's 32K, by its hash, and with the dump present byte for byte.
    /// </summary>
    [TestMethod]
    public void TheFmUnitsSourceMatchesItsRom()
    {
        AssemblySection section = MsxSdkModules.AssembleFmUnit(Path.Join(Inputs, MsxSdkModules.FmUnitSource)).Sections[0];
        section.Origin.Should().Be(0);
        section.Bytes.Length.Should().Be(MsxFmUnit.LargeRomSize);
        string? directory = Environment.GetEnvironmentVariable("RETROCORE_MSX_ROMS");
        string? path = directory is null ? null : Path.Join(directory, "msx_cart_sfg05", "sfg05a.rom");
        if (File.Exists(path))
        {
            byte[] dump = File.ReadAllBytes(path);
            section.Bytes.Span.CommonPrefixLength(dump).Should().Be(dump.Length, "the source is the ROM's");
        }

        Convert.ToHexString(SHA256.HashData(section.Bytes.Span)).Should()
            .Be("105CA92803E6AF70483D5A205B3880FC663449C802C0401885423D01999207CB");
    }

    /// <summary>
    ///  The debugger shows the FM unit's source while its ROM is in a page, and <c>CALL MUSIC</c> runs it.
    /// </summary>
    [TestMethod]
    public void TheDebuggerShowsTheFmUnitsSource()
    {
        using MsxDebugTarget target = MsxDebugTarget.Launch(new()
        {
            ["model"] = "cx5m",
            ["roms"] = "sdk",
            ["sdkRoms"] = Inputs,
            ["controllers"] = false,
            ["sound"] = "off"
        });

        DebugInfo debug = new();
        target.AddSdkModules(debug, Inputs);
        debug.Modules.Should().HaveCount(2);
        IDebugModule unit = debug.Modules[1];
        target.Boot(6);
        unit.Position(target, 0x4100).Should().BeNull("BASIC's ROM is there");

        MsxMachine machine = target.Machine;
        foreach (char character in "call music\r") { machine.Bus.Typing.Type(character).Should().BeTrue(); }
        machine.Run(4UL * MsxTiming.ClockHertz);
        HashSet<string> files = [];
        for (int i = 0; i < 20_000; i++)
        {
            machine.Run(20);
            if (unit.Position(target, machine.Processor.Registers.PC) is { Chain: [var statement, ..] })
            {
                files.Add(Path.GetFileName(Path.GetDirectoryName(statement.Path)) ?? "");
            }
        }

        files.Should().Equal("FmUnit");
    }

    /// <summary>
    ///  The CX5M runs the source's build of its own ROM, which the debugger shows, and starts BASIC on it, with 37
    ///  characters to a line on PAL.
    /// </summary>
    /// <param name="video">The launch's <c>video</c>.</param>
    /// <param name="version">The BIOS's first version byte.</param>
    /// <param name="width">The characters to a line.</param>
    [TestMethod]
    [DataRow("pal", 0xA1, 37)]
    [DataRow("ntsc", 0x11, 39)]
    public void TheCx5mRunsItsBuild(string video, int version, int width)
    {
        using MsxDebugTarget target = MsxDebugTarget.Launch(new()
        {
            ["model"] = "cx5m",
            ["video"] = video,
            ["fmUnit"] = false,
            ["roms"] = "sdk",
            ["sdkRoms"] = Inputs,
            ["controllers"] = false,
            ["sound"] = "off"
        });

        target.Machine.Bus.Bios[0x2B].Should().Be((byte)version);
        target.Hardware().Single(row => row.Id == "rom").Value.Should().Contain("SDK");
        DebugInfo debug = new();
        target.AddSdkModules(debug, Inputs);
        debug.Modules.Should().ContainSingle();
        target.Boot(6);

        // The CX5M's 32K of RAM starts at $8000. BASIC puts its slot routines at $F380, and the length of a line at $F3AE.
        target.Machine.Bus.Ram[0xF380 - 0x8000].Should().Be(0xD3);
        target.Machine.Bus.Ram[0xF3AE - 0x8000].Should().Be((byte)width);
    }

    /// <summary>
    ///  A launch with <c>roms: sdk</c> runs the source's build, whose lines the debugger maps in the ROM, and at
    ///  <c>$8000</c> only while the ROM shows there; a machine with another ROM doesn't get the source.
    /// </summary>
    [TestMethod]
    public void TheDebuggerShowsTheSource()
    {
        JsonObject launch = new()
        {
            ["roms"] = "sdk",
            ["sdkRoms"] = Inputs,
            ["controllers"] = false,
            ["sound"] = "off"
        };

        using (MsxDebugTarget target = MsxDebugTarget.Launch(launch))
        {
            DebugInfo debug = new();
            target.AddSdkModules(debug, Inputs);
            debug.Modules.Should().ContainSingle();
            DebugPosition? statement = debug.Modules[0].Position(target, 0x4601);
            Path.GetFileName(statement?.Chain[0].Path).Should().Be("Statements.asm");

            // BASIC puts RAM at $8000.
            target.Boot(6);
            debug.Modules[0].Position(target, 0x4601).Should().NotBeNull();
            debug.Modules[0].Position(target, 0xC601).Should().BeNull();
        }

        string folder = Directory.CreateTempSubdirectory("retrocore-msx").FullName;
        try
        {
            File.WriteAllBytes(Path.Join(folder, "728bios.rom"), new byte[MsxRoms.BiosSize]);
            using MsxDebugTarget other = MsxDebugTarget.Launch(new()
            {
                ["romDirectory"] = folder,
                ["controllers"] = false
            });

            DebugInfo debug = new();
            other.AddSdkModules(debug, Inputs);
            debug.Modules.Should().BeEmpty("the source is not that ROM's");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }
}
