// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Diagnostics;
using System.Security.Cryptography;
using System.Text.Json.Nodes;
using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Pc;

namespace Retrocore.Tests;

/// <summary>
///  The SDK's sources for the IBM PC, the PC XT, the PC AT, the PCjr and three hard disk cards assemble to their ROMs, and the debugger
///  shows a BIOS's and Cassette BASIC's where the machine runs them.
/// </summary>
/// <remarks>
///  <para>
///   The dumps are in <c>RETROCORE_IBMPC_ROMS</c>, <c>RETROCORE_PCJR_ROMS</c> and, for the hard disk card,
///   <c>RETROCORE_TANDY1000_ROMS</c>; the tests that compare them are inconclusive without them.
///  </para>
/// </remarks>
[TestClass]
public sealed class PcRomSourceTests
{
    private static string Inputs => Path.Join(AppContext.BaseDirectory, "Inputs", "Pc");

    /// <summary>
    ///  Each version of the BIOS assembles to its ROM's 8K.
    /// </summary>
    /// <param name="version">The version.</param>
    /// <param name="hash">The ROM's SHA-256.</param>
    [TestMethod]
    [DataRow(1, "A259306C47B43E14EF6378D7BDEFF67331A2519D363BC36B3F354BC91A6874C8")]
    [DataRow(2, "0932D30F91DF12761E05BB0229508B4255329990E76264FDC8F1CDC3BF07C0E4")]
    [DataRow(3, "3700C345F3DCB76039986429ADE9FF0CFFBC2F0CAE535B987B95A5DE8AA0094F")]
    [DataRow(4, "85575936CFF6BF92F74EF175B3C4DFAEF6305B3385296476E96B3B5256EE234A")]
    [DataRow(5, "2798F8A9A7DCAB651EDE40373D35269AD573B75ACF811115C263E034EF80A1F2")]
    public void TheBiosMatchesItsRom(int version, string hash)
    {
        AssemblySection section = PcSdkModules.AssembleBios(Inputs, version).Sections[0];
        section.Origin.Should().Be(0xF_E000);
        Check(section, PcRoms.BiosSize, hash);
    }

    /// <summary>
    ///  Each version of the PC XT's BIOS of 1986 assembles to its ROMs' 64K, but for Cassette BASIC's 32K, and the bytes' sum is 0 with
    ///  that in its place.
    /// </summary>
    /// <param name="version">The version.</param>
    /// <param name="hash">The SHA-256 of the ROMs' first 24K and last 8K.</param>
    [TestMethod]
    [DataRow(1, "3601C44D8AEFFE594F161B115AC5B8599A91DA0599AB43402AE30C35257C44C7")]
    [DataRow(2, "EB8701AC937694051F6A369705BA1272CE5755CE63ED77321F3CA08060FF6BF7")]
    public void TheXtsBiosOf1986MatchesItsRoms(int version, string hash)
    {
        AssemblySection section = PcSdkModules.AssembleXtBios1986(Inputs, version).Sections[0];
        section.Origin.Should().Be(0xF_0000);
        section.Bytes.Length.Should().Be(PcRoms.XtBiosSize);
        byte[] system = section.Bytes.ToArray();
        Convert.ToHexString(SHA256.HashData(WithoutBasic(system))).Should().Be(hash);
        PcSdkModules.AssembleBasic(Inputs).Sections[0].Bytes.CopyTo(system.AsMemory(0x6000));
        byte sum = 0;
        foreach (byte value in system) { sum += value; }
        sum.Should().Be(0);
    }

    /// <summary>
    ///  Each version of the PC AT's BIOS assembles to its ROM's 64K, but for Cassette BASIC's 32K.
    /// </summary>
    /// <param name="version">The version.</param>
    /// <param name="hash">The SHA-256 of the ROM's first 24K and last 8K.</param>
    [TestMethod]
    [DataRow(1, "8B8D60A531ECF12BF40E385D4623613C6B4A351B997003BB89CC9603869AED82")]
    [DataRow(2, "FEE93C9BFD12D84848BC934B0CC7D67446EFCEFB82C58DD8068995257AD26613")]
    [DataRow(3, "19382D0A4929901BD90536B65D5D3FF42B44D7D281D7934FEDF170FF02A795AA")]
    public void TheAtsBiosMatchesItsRom(int version, string hash)
    {
        AssemblySection section = PcSdkModules.AssembleAtBios(Inputs, version).Sections[0];
        section.Origin.Should().Be(0xF_0000);
        section.Bytes.Length.Should().Be(AtRoms.HalfSize * 2);
        Convert.ToHexString(SHA256.HashData(WithoutBasic(section.Bytes.Span))).Should().Be(hash);

        // The build that a machine runs has Cassette BASIC in its place, with which the BIOS's last byte makes the sum 0.
        ReadOnlySpan<byte> built = PcSdkModules.BuildAt(Inputs, version).System.Span;
        WithoutBasic(built).Should().Equal(WithoutBasic(section.Bytes.Span));
        byte sum = 0;
        foreach (byte value in built) { sum += value; }
        sum.Should().Be(0);
    }

    /// <summary>
    ///  IBM's BIOS for a clone is one of its own whose bytes' sum is 0 too, as its startup checks, and the debugger maps its source.
    /// </summary>
    [TestMethod]
    public void IbmsBiosForACloneTakesAnySpeed()
    {
        byte[] clone = PcSdkModules.BuildAtClone(Inputs, PcAdapter.Cga).System.ToArray();
        byte sum = 0;
        foreach (byte value in clone) { sum += value; }
        sum.Should().Be(0);

        using AtDebugTarget target = AtDebugTarget.Launch(new()
        {
            ["model"] = "clone286",
            ["bios"] = "ibm",
            ["sdkRoms"] = Inputs,
            ["controllers"] = false,
            ["sound"] = "off"
        });

        DebugInfo debug = new();
        target.AddSdkModules(debug, Inputs);
        debug.Modules.Should().HaveCount(2);
        Path.GetFileName(debug.Modules[0].Position(target, 0xF_336E)?.Chain[0].Path).Should().Be("Keyboard.asm");
    }

    /// <summary>
    ///  Retrocore's own BIOS is a whole ROM, with the entry point where a processor starts, and the debugger maps its source.
    /// </summary>
    [TestMethod]
    public void RetrocoresBiosHasItsSource()
    {
        byte[] system = PcSdkModules.BuildRetroClone(Inputs, PcAdapter.Cga).System.ToArray();
        system.Should().HaveCount(0x1_0000);
        system[0xFFF0].Should().Be(0xEA, "it starts with a far jump");
        system[0xFFFE].Should().Be(0xFC, "programs know an AT by its model byte");

        using AtDebugTarget target = AtDebugTarget.Launch(new()
        {
            ["model"] = "clone286",
            ["sdkRoms"] = Inputs,
            ["controllers"] = false,
            ["sound"] = "off"
        });

        DebugInfo debug = new();
        target.AddSdkModules(debug, Inputs);
        debug.Modules.Should().ContainSingle("it has no Cassette BASIC");
        Path.GetFileName(debug.Modules[0].Position(target, 0xF_FFF0)?.Chain[0].Path).Should().Be("EntryPoints.asm");
    }

    /// <summary>
    ///  The characters assemble to their ROM's 8K.
    /// </summary>
    [TestMethod]
    public void TheCharactersMatchTheirRom() => Check(
        PcSdkModules.AssembleCharacters(Inputs).Sections[0],
        PcRoms.CharacterSize,
        "37527F661580E5A09710051CEC67422ABFADF31C61B841537A91E7F27BE19304");

    /// <summary>
    ///  The PCjr's BIOS assembles to its ROMs, all but Cassette BASIC, and its characters are the last set of the PC's.
    /// </summary>
    [TestMethod]
    public void ThePcjrsBiosMatchesItsRoms()
    {
        AssemblySection section = PcSdkModules.AssemblePcjrBios(Inputs).Sections[0];
        section.Origin.Should().Be(0xF_0000);
        ReadOnlySpan<byte> bios = section.Bytes.Span;
        bios.Length.Should().Be(PcjrRoms.BiosSize);
        Hash(bios[..0x6000]).Should().Be("93A14113DBF71A5631BFFFC1BE1BA1A7831A7F1205CA0375CC6F335592437CBB");
        Hash(bios[0xE000..]).Should().Be("AB20417AAB71E3A355862155EBEA7EA21011C5BB201C49ECA3624D86E486C7D1");
        bios[0x6000..0xE000].IndexOfAnyExcept((byte)0).Should().Be(-1, "Cassette BASIC is another ROM");

        // The build of the machine's ROMs has it.
        Hash(PcSdkModules.BuildPcjr(Inputs).Bios.Span).Should().Be(
            "863DF0975A305110A7DA4591B704E8F5DC7302F03C63603AA2DCD03E84C36FF9");
    }

    /// <summary>
    ///  The hard disk card's BIOS assembles to its ROM's 8K.
    /// </summary>
    [TestMethod]
    public void TheHardDiskCardsBiosMatchesItsRom()
    {
        AssemblySection section = PcSdkModules.AssembleHardDisk(Inputs).Sections[0];
        section.Origin.Should().Be(0xC_8000);
        Check(section, XtFixedDiskAdapter.RomSize, "C4396566D944C6C5FF8DB8A4ADE6949BAF292C935AED939133B232106AE91A21");
    }

    /// <summary>
    ///  The PC XT's fixed disk adapter's BIOS assembles to its ROM's 8K, and the build of the system board's two ROMs is
    ///  byte for byte theirs, 64K.
    /// </summary>
    [TestMethod]
    public void ThePcXtsSourcesMatchItsRoms()
    {
        AssemblySection section = PcSdkModules.AssembleFixedDisk(Inputs).Sections[0];
        section.Origin.Should().Be(0xC_8000);
        Check(section, XtFixedDiskAdapter.RomSize, "63119BA238F27A602EF893F447FAE96E138D3E59803A298EE678B7B4FBDFE2DB");
        PcRoms built = PcSdkModules.BuildXt(Inputs, hasFixedDisks: true);
        built.Bios.Length.Should().Be(PcRoms.XtBiosSize);
        Hash(built.Bios.Span).Should().Be("4BE76C7388B7FC86354A9BD920C4F0AB44D2CC1CE3AAAC30A20498BC4BEC9A97");
        built.FixedDisk.ToArray().Should().Equal(section.Bytes.ToArray());

        // The XT of 1986 has Cassette BASIC in the middle of its BIOS, and the adapter's 4K twice.
        section = PcSdkModules.AssembleFixedDisk1985(Inputs).Sections[0];
        section.Origin.Should().Be(0xC_8000);
        Check(section, XtFixedDiskAdapter.RomSize / 2, "1C8836FD04E833B353A9214527576A63282891CE0C10745DC5EE91D322FDFB27");
        built = PcSdkModules.BuildXt(Inputs, hasFixedDisks: true, is1986: true);
        Hash(built.Bios.Span).Should().Be("8C46D7F9043A44E1DCC8D38F53B6E485FD497BBED1DADE9C917073831F41B74E");
        built.FixedDisk.ToArray().Should().Equal([.. section.Bytes.ToArray(), .. section.Bytes.ToArray()]);
    }

    /// <summary>
    ///  The debugger shows the lines of the sources of a PC XT's BIOS, Cassette BASIC and fixed disk adapter.
    /// </summary>
    /// <param name="year">The year of its BIOS.</param>
    /// <param name="files">The files of a place in each.</param>
    [TestMethod]
    [DataRow(1982, new[] { "StartupXt.asm", "Initialize.asm", "Install.asm" })]
    [DataRow(1986, new[] { "Startup.asm", "Initialize.asm", "Install.asm" })]
    public void TheDebuggerShowsThePcXtsSources(int year, string[] files)
    {
        using PcDebugTarget target = PcDebugTarget.Launch(new()
        {
            ["model"] = "5160",
            ["biosYear"] = year,
            ["roms"] = "sdk",
            ["sdkRoms"] = Inputs,
            ["hardDiskCard"] = true,
            ["controllers"] = false,
            ["sound"] = "off"
        });

        DebugInfo debug = new();
        target.AddSdkModules(debug, Inputs);
        debug.Modules.Should().HaveCount(3);
        uint[] places = [0xF_E05B, 0xF_DE92, 0xC_8003];
        places.Select(File).Should().Equal(files);

        string? File(uint address) => debug.Modules
            .Select(module => module.Position(target, address))
            .Where(static position => position is not null)
            .Select(static position => Path.GetFileName(position?.Chain[0].Path))
            .SingleOrDefault();
    }

    /// <summary>
    ///  With the dumps present, the PCjr's build is byte for byte its ROMs, and the card's its ROM.
    /// </summary>
    [TestMethod]
    public void ThePcjrsAndTheCardsSourcesMatchTheDumps()
    {
        string? pcjr = Environment.GetEnvironmentVariable("RETROCORE_PCJR_ROMS");
        string? tandy = Environment.GetEnvironmentVariable("RETROCORE_TANDY1000_ROMS");
        if (string.IsNullOrEmpty(pcjr) || string.IsNullOrEmpty(tandy))
        {
            Assert.Inconclusive("RETROCORE_PCJR_ROMS or RETROCORE_TANDY1000_ROMS isn't set.");
        }

        PcjrRoms built = PcSdkModules.BuildPcjr(Inputs);
        byte[] bios = File.ReadAllBytes(Path.Join(pcjr, "ibmpcjr", "bios.rom"));
        built.Bios.Span.CommonPrefixLength(bios).Should().Be(PcjrRoms.BiosSize);
        byte[] characters = File.ReadAllBytes(Path.Join(pcjr, "ibmpcjr", "cga.chr"));
        built.Characters.Span.CommonPrefixLength(characters).Should().Be(PcjrRoms.CharacterSize);

        byte[] card = File.ReadAllBytes(Path.Join(tandy, "wd1002s-wx2", "wdbios.rom"));
        PcSdkModules.AssembleHardDisk(Inputs).Sections[0].Bytes.Span.CommonPrefixLength(card).Should().Be(card.Length);
    }

    /// <summary>
    ///  A PCjr on the SDK's build shows the lines of the BIOS's and Cassette BASIC's sources in the ROM; one with another
    ///  ROM doesn't get them.
    /// </summary>
    [TestMethod]
    public void TheDebuggerShowsThePcjrsSource()
    {
        using (PcjrDebugTarget target = PcjrDebugTarget.Launch(new() { ["roms"] = "sdk", ["sdkRoms"] = Inputs }))
        {
            DebugInfo debug = new();
            target.AddSdkModules(debug, Inputs);
            debug.Modules.Should().HaveCount(2);
            DebugPosition? statement = debug.Modules[0].Position(target, 0xF_FFF0);
            Path.GetFileName(statement?.Chain[0].Path).Should().Be("System.asm");
            debug.Modules[0].Position(target, 0x0_FFF0).Should().BeNull("that is RAM");
            Path.GetFileName(debug.Modules[1].Position(target, 0xF_DE92)?.Chain[0].Path).Should().Be("Initialize.asm");
            debug.Modules[1].Position(target, 0xF_FFF0).Should().BeNull("that is the BIOS");
        }

        using PcjrDebugTarget other = PcjrDebugTargetTests.LaunchWith([]);
        DebugInfo none = new();
        other.AddSdkModules(none, Inputs);
        none.Modules.Should().BeEmpty("the source is not that BIOS's");
    }

    /// <summary>
    ///  Each version of Cassette BASIC, C1.00, C1.10 and the PCjr's, assembles to its ROMs' 32K.
    /// </summary>
    /// <param name="version">The version.</param>
    /// <param name="hash">The ROMs' SHA-256, together.</param>
    [TestMethod]
    [DataRow(1, "2452B03B4B724B5B81E8CC367809C521144F5FE4E0425CAEE42AC71240B9B102")]
    [DataRow(2, "3033D1A54C99D7E2AA1FC7C8C2E51A56AE1B61BF4E70E8AA580F43C43E37A63E")]
    [DataRow(3, "01125823844D9877564D3365FBE212EFFAA3204004832293335C222672798F02")]
    public void CassetteBasicMatchesItsRoms(int version, string hash)
    {
        AssemblySection section = PcSdkModules.AssembleBasic(Inputs, version).Sections[0];
        section.Origin.Should().Be(0xF_6000);
        Check(section, PcRoms.BasicSize, hash);
    }

    /// <summary>
    ///  With the dumps present, Cassette BASIC's source is byte for byte its four ROMs.
    /// </summary>
    /// <param name="version">The version.</param>
    /// <param name="names">The dumps.</param>
    [TestMethod]
    [DataRow(1, new[] { "5700019.u29", "5700027.u30", "5700035.u31", "5700043.u32" })]
    [DataRow(2, new[] { "5000019.u29", "5000021.u30", "5000022.u31", "5000023.u32" })]
    public void CassetteBasicMatchesTheDumps(int version, string[] names)
    {
        string? folder = Environment.GetEnvironmentVariable("RETROCORE_IBMPC_ROMS");
        if (string.IsNullOrEmpty(folder)) { Assert.Inconclusive("RETROCORE_IBMPC_ROMS isn't set."); }
        byte[] dump = [.. names.SelectMany(name => File.ReadAllBytes(Path.Join(folder, "ibm5150", name)))];
        PcSdkModules.AssembleBasic(Inputs, version).Sections[0].Bytes.Span.CommonPrefixLength(dump)
            .Should().Be(dump.Length, "the source is the ROMs'");
    }

    /// <summary>
    ///  The Enhanced Graphics Adapter's BIOS assembles to its ROM's 16K, whose bytes add up to 0 as the PC's BIOS wants.
    /// </summary>
    [TestMethod]
    public void TheEgaBiosMatchesItsRom()
    {
        AssemblySection section = PcSdkModules.AssembleEgaBios(Inputs).Sections[0];
        section.Origin.Should().Be(0xC_0000);
        Check(section, PcRoms.EgaBiosSize, "BF1583DD387D6E078AB3F5039BCB3F7020A66A63D5F0E57039883C5081DBBF9C");
        section.Bytes.ToArray().Sum(static value => value).Should().Match(sum => sum % 256 == 0);
    }

    /// <summary>
    ///  The BIOS of the VGA card assembles to its ROM's 24K, whose bytes add up to 0 as the PC's BIOS wants.
    /// </summary>
    [TestMethod]
    public void TheVgaBiosMatchesItsRom()
    {
        AssemblySection section = PcSdkModules.AssembleVgaBios(Inputs).Sections[0];
        section.Origin.Should().Be(0xC_0000);
        Check(section, PcRoms.VgaBiosSize, "14B8506381837CAA7B1B99BE671FA5FAC650CC74CF1DE28B2D13AD1101F51A3D");
        section.Bytes.ToArray().Sum(static value => value).Should().Match(sum => sum % 256 == 0);
    }

    /// <summary>
    ///  With the dumps present, each source is byte for byte its ROM, or the first address that differs is named.
    /// </summary>
    /// <param name="version">
    ///  The BIOS's version, 0 for the characters, -1 for the EGA's BIOS, or -2 for the VGA's.
    /// </param>
    /// <param name="name">The dump.</param>
    [TestMethod]
    [DataRow(1, "ibm5150/5700051.u33")]
    [DataRow(2, "ibm5150/5700671.u33")]
    [DataRow(3, "ibm5150/1501476.u33")]
    [DataRow(0, "cga/5788005.u33")]
    [DataRow(-1, "ega/6277356.u44")]
    [DataRow(-2, "ibm_vga/ibm-vga.bin")]
    public void TheSourceMatchesTheDump(int version, string name)
    {
        string? folder = Environment.GetEnvironmentVariable("RETROCORE_IBMPC_ROMS");
        if (string.IsNullOrEmpty(folder)) { Assert.Inconclusive("RETROCORE_IBMPC_ROMS isn't set."); }
        byte[] dump = File.ReadAllBytes(Path.Join(folder, name));
        AssemblyResult built = version switch
        {
            -2 => PcSdkModules.AssembleVgaBios(Inputs),
            -1 => PcSdkModules.AssembleEgaBios(Inputs),
            0 => PcSdkModules.AssembleCharacters(Inputs),
            _ => PcSdkModules.AssembleBios(Inputs, version)
        };

        // The EGA inverts its ROM's address, and the VGA's file can have 8K of zeros at its end.
        if (version == -1) { Array.Reverse(dump); }
        if (version == -2) { dump = dump[..PcRoms.VgaBiosSize]; }
        built.Sections[0].Bytes.Span.CommonPrefixLength(dump).Should().Be(dump.Length, "the source is the ROM's");
    }

    /// <summary>
    ///  With the dumps present, each PC AT's build is byte for byte its two ROMs, Cassette BASIC with the BIOS.
    /// </summary>
    /// <param name="version">The BIOS's version.</param>
    /// <param name="even">The dump of the even addresses.</param>
    /// <param name="odd">The dump of the odd addresses.</param>
    [TestMethod]
    [DataRow(1, "ibm5170/6181028.u27", "ibm5170/6181029.u47")]
    [DataRow(2, "ibm5170/6480090.u27", "ibm5170/6480091.u47")]
    [DataRow(3, "ibm5170a/62x0820.u27", "ibm5170a/62x0821.u47")]
    public void TheAtsSourceMatchesTheDumps(int version, string even, string odd)
    {
        string? folder = Environment.GetEnvironmentVariable("RETROCORE_IBMPC_ROMS");
        if (string.IsNullOrEmpty(folder)) { Assert.Inconclusive("RETROCORE_IBMPC_ROMS isn't set."); }
        AtRoms roms = new(File.ReadAllBytes(Path.Join(folder, even)), File.ReadAllBytes(Path.Join(folder, odd)), []);
        ReadOnlySpan<byte> dump = roms.System.Span;
        PcSdkModules.BuildAt(Inputs, version).System.Span.CommonPrefixLength(dump)
            .Should().Be(dump.Length, "the sources are the ROMs'");
    }

    /// <summary>
    ///  A PC AT's launch with <c>roms: sdk</c> runs the version of its clock, whose lines the debugger maps.
    /// </summary>
    /// <param name="megahertz">The processor's clock.</param>
    /// <param name="adapter">The display adapter: an EGA brings the source of its own BIOS.</param>
    /// <param name="date">The BIOS's date.</param>
    /// <param name="address">Where the keyboard's services are.</param>
    /// <param name="file">The file that has them.</param>
    [TestMethod]
    [DataRow(6, "cga", "06/10/85", 0xF_3172, "KeyboardEarly.asm")]
    [DataRow(8, "ega", "11/15/85", 0xF_3366, "Keyboard.asm")]
    public void TheDebuggerShowsTheAtsSource(int megahertz, string adapter, string date, int address, string file)
    {
        using AtDebugTarget target = AtDebugTarget.Launch(new()
        {
            ["roms"] = "sdk",
            ["sdkRoms"] = Inputs,
            ["processorMegahertz"] = megahertz,
            ["displayAdapter"] = adapter,
            ["controllers"] = false,
            ["sound"] = "off"
        });

        target.Hardware().Single(row => row.Id == "rom").Value.Should().Be($"BIOS {date}");
        DebugInfo debug = new();
        target.AddSdkModules(debug, Inputs);
        debug.Modules.Should().HaveCount(adapter == "ega" ? 3 : 2);
        DebugPosition? statement = debug.Modules[0].Position(target, (uint)address);
        Path.GetFileName(statement?.Chain[0].Path).Should().Be(file);
        Path.GetFileName(debug.Modules[1].Position(target, 0xF_DE92)?.Chain[0].Path).Should().Be("Initialize.asm");
    }

    /// <summary>
    ///  A launch with <c>roms: sdk</c> runs the source's build, whose lines the debugger maps in the ROM; a machine with
    ///  another BIOS doesn't get the source.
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

        using (PcDebugTarget target = PcDebugTarget.Launch(launch))
        {
            DebugInfo debug = new();
            target.AddSdkModules(debug, Inputs);
            debug.Modules.Should().HaveCount(2);
            DebugPosition? statement = debug.Modules[0].Position(target, 0xF_E82E);
            Path.GetFileName(statement?.Chain[0].Path).Should().Be("Keyboard.asm");
            debug.Modules[0].Position(target, 0x0_E82E).Should().BeNull("that is RAM");
            Path.GetFileName(debug.Modules[1].Position(target, 0xF_DE92)?.Chain[0].Path).Should().Be("Initialize.asm");
        }

        string folder = PcDebugTargetTests.RomFolder();
        try
        {
            using PcDebugTarget other = PcDebugTarget.Launch(new()
            {
                ["romDirectory"] = folder,
                ["controllers"] = false
            });

            DebugInfo debug = new();
            other.AddSdkModules(debug, Inputs);
            debug.Modules.Should().BeEmpty("the source is not that BIOS's");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    private static byte[] WithoutBasic(ReadOnlySpan<byte> system) => [.. system[..0x6000], .. system[0xE000..]];

    /// <summary>
    ///  Cassette BASIC's routines keep the registers that their comments say they keep, while a program and commands run
    ///  through its statements, its functions and its screens.
    /// </summary>
    /// <param name="machine">The machine, whose version of BASIC runs.</param>
    [TestMethod]
    [DataRow("ibmpc")]
    [DataRow("pcjr")]
    public void CassetteBasicsRoutinesKeepWhatTheySay(string machine)
    {
        const string Program = """
            5 REM
            10 DEFINT I:DIM A(2,2),S$(3):D#=1#/3:FOR I=0 TO 2:A(I,1)=I/7:S$(I)=CHR$(65+I)+"X":NEXT
            20 PRINT D#*D#;D#/7;D#-1;SQR(2);SIN(1);LOG(2)^3;ATN(1);EXP(1);RND(-1);7\2;7 MOD 3;NOT 5 AND 3;INT(-1.5)
            30 PRINT USING "##,###.## !";12345.6;S$(1):PRINT MID$(S$(1)+S$(2),2,2);VAL("&HFF");HEX$(255);INSTR("AB","B")
            40 ON ERROR GOTO 90:X=1/0:ERROR 200
            50 READ A,B$:WHILE I>0:I=I-1:WEND:GOSUB 80:SWAP S$(0),S$(1):DEF FNA(X)=X*2:PRINT FNA(4);FRE("")
            60 SCREEN 1:LINE(0,0)-(50,50),2,BF:PSET(9,9),1:PRINT POINT(9,9):SCREEN 0:WIDTH 80:LOCATE 5,5:COLOR 7,0
            70 OPEN "SCRN:" FOR OUTPUT AS #1:PRINT #1,"FILE";1:CLOSE:PRINT "DO";"NE":END
            80 DATA 5,HELLO
            85 RETURN
            90 RESUME NEXT
            LIST 10-20
            RENUM 100
            DELETE 100
            RUN

            """;

        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", new()
        {
            ["machine"] = machine,
            ["roms"] = "sdk",
            ["sdkRoms"] = Inputs,
            ["ramKilobytes"] = 64,
            ["floppyDrives"] = "none",
            ["sound"] = "off",
            ["speed"] = "max",
            ["stopOnEntry"] = false,
            ["checkContracts"] = "stop"
        });

        client.Request("configurationDone", []);
        WaitFor("Ok");
        client.Request("retro/type", new() { ["text"] = Program.ReplaceLineEndings("\n") });
        WaitFor("DONE");

        void WaitFor(string text)
        {
            Stopwatch time = Stopwatch.StartNew();
            while (!Shown().Contains(text, StringComparison.Ordinal))
            {
                time.Elapsed.Should().BeLessThan(TimeSpan.FromMinutes(2), Shown());
                client.NoStop(TimeSpan.FromMilliseconds(100), "every routine keeps what its comment says");
            }
        }

        string Shown() => client.Request("retro/text", []).ToJsonString();
    }

    /// <summary>
    ///  With an Enhanced Graphics Adapter or a VGA, a launch with <c>roms: sdk</c> has its BIOS's source beside the PC's.
    /// </summary>
    /// <param name="adapter">The adapter.</param>
    /// <param name="offset">An offset in its BIOS's interrupt $10.</param>
    /// <param name="file">The file that has it.</param>
    [TestMethod]
    [DataRow("ega", 0x0CD7, "EgaServices.asm")]
    [DataRow("vga", 0x06E1, "VgaServices.asm")]
    public void TheDebuggerShowsTheAdaptersSource(string adapter, int offset, string file)
    {
        using PcDebugTarget target = PcDebugTarget.Launch(new()
        {
            ["roms"] = "sdk",
            ["sdkRoms"] = Inputs,
            ["displayAdapter"] = adapter,
            ["controllers"] = false,
            ["sound"] = "off"
        });

        DebugInfo debug = new();
        target.AddSdkModules(debug, Inputs);
        debug.Modules.Should().HaveCount(3);
        DebugPosition? statement = debug.Modules[2].Position(target, (uint)(0xC_0000 + offset));
        Path.GetFileName(statement?.Chain[0].Path).Should().Be(file);
        debug.Modules[2].Position(target, (uint)offset).Should().BeNull("that is RAM");
    }

    private static void Check(AssemblySection section, int size, string hash)
    {
        section.Bytes.Length.Should().Be(size);
        Hash(section.Bytes.Span).Should().Be(hash);
    }

    private static string Hash(ReadOnlySpan<byte> bytes) => Convert.ToHexString(SHA256.HashData(bytes));
}
