// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using System.Text.Json.Nodes;
using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Pc;

namespace Retrocore.Tests;

/// <summary>
///  The SDK's sources for the IBM PC, the PC AT, the PCjr and the hard disk card assemble to their ROMs, and the debugger
///  shows a BIOS's where the machine runs it.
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
    public void TheBiosMatchesItsRom(int version, string hash)
    {
        AssemblySection section = PcSdkModules.AssembleBios(Inputs, version).Sections[0];
        section.Origin.Should().Be(0xF_E000);
        Check(section, PcRoms.BiosSize, hash);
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

        // The build that a machine runs differs in Cassette BASIC's place and in the byte that makes the sum right.
        ReadOnlySpan<byte> built = PcSdkModules.BuildAt(Inputs, version).System.Span;
        WithoutBasic(built)[..^1].Should().Equal(WithoutBasic(section.Bytes.Span)[..^1]);
        byte sum = 0;
        foreach (byte value in built) { sum += value; }
        sum.Should().Be(0);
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
    ///  With the dumps present, the PCjr's build is byte for byte its ROMs but for Cassette BASIC, and the card's its ROM.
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
        built.Bios.Span[..0x6000].CommonPrefixLength(bios).Should().Be(0x6000);
        built.Bios.Span[0xE000..].CommonPrefixLength(bios.AsSpan(0xE000)).Should().Be(0x2000);
        byte[] characters = File.ReadAllBytes(Path.Join(pcjr, "ibmpcjr", "cga.chr"));
        built.Characters.Span.CommonPrefixLength(characters).Should().Be(PcjrRoms.CharacterSize);

        byte[] card = File.ReadAllBytes(Path.Join(tandy, "wd1002s-wx2", "wdbios.rom"));
        PcSdkModules.AssembleHardDisk(Inputs).Sections[0].Bytes.Span.CommonPrefixLength(card).Should().Be(card.Length);
    }

    /// <summary>
    ///  A PCjr on the SDK's build shows the source's lines in the ROM, and says that it has no BASIC; one with another
    ///  BIOS doesn't get the source.
    /// </summary>
    [TestMethod]
    public void TheDebuggerShowsThePcjrsSource()
    {
        using (PcjrDebugTarget target = PcjrDebugTarget.Launch(new() { ["roms"] = "sdk", ["sdkRoms"] = Inputs }))
        {
            DebugInfo debug = new();
            target.AddSdkModules(debug, Inputs);
            debug.Modules.Should().ContainSingle();
            DebugPosition? statement = debug.Modules[0].Position(target, 0xF_FFF0);
            Path.GetFileName(statement?.Chain[0].Path).Should().Be("System.asm");
            debug.Modules[0].Position(target, 0x0_FFF0).Should().BeNull("that is RAM");
            target.Hardware().Select(row => row.Value).Should().Contain("BIOS").And.NotContain("BIOS and Cassette BASIC");
        }

        using PcjrDebugTarget other = PcjrDebugTargetTests.LaunchWith([]);
        DebugInfo none = new();
        other.AddSdkModules(none, Inputs);
        none.Modules.Should().BeEmpty("the source is not that BIOS's");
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
    ///  With the dumps present, each source is byte for byte its ROM, or the first address that differs is named.
    /// </summary>
    /// <param name="version">The BIOS's version, 0 for the characters, or -1 for the EGA's BIOS.</param>
    /// <param name="name">The dump.</param>
    [TestMethod]
    [DataRow(1, "ibm5150/5700051.u33")]
    [DataRow(2, "ibm5150/5700671.u33")]
    [DataRow(3, "ibm5150/1501476.u33")]
    [DataRow(0, "cga/5788005.u33")]
    [DataRow(-1, "ega/6277356.u44")]
    public void TheSourceMatchesTheDump(int version, string name)
    {
        string? folder = Environment.GetEnvironmentVariable("RETROCORE_IBMPC_ROMS");
        if (string.IsNullOrEmpty(folder)) { Assert.Inconclusive("RETROCORE_IBMPC_ROMS isn't set."); }
        byte[] dump = File.ReadAllBytes(Path.Join(folder, name));
        AssemblyResult built = version switch
        {
            -1 => PcSdkModules.AssembleEgaBios(Inputs),
            0 => PcSdkModules.AssembleCharacters(Inputs),
            _ => PcSdkModules.AssembleBios(Inputs, version)
        };

        // The adapter inverts its ROM's address.
        if (version == -1) { Array.Reverse(dump); }
        built.Sections[0].Bytes.Span.CommonPrefixLength(dump).Should().Be(dump.Length, "the source is the ROM's");
    }

    /// <summary>
    ///  With the dumps present, each PC AT source is byte for byte its ROM, but for Cassette BASIC's place.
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
        byte[] dump = WithoutBasic(roms.System.Span);
        byte[] built = WithoutBasic(PcSdkModules.AssembleAtBios(Inputs, version).Sections[0].Bytes.Span);
        built.AsSpan().CommonPrefixLength(dump).Should().Be(dump.Length, "the source is the ROM's");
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
        debug.Modules.Should().HaveCount(adapter == "ega" ? 2 : 1);
        DebugPosition? statement = debug.Modules[0].Position(target, (uint)address);
        Path.GetFileName(statement?.Chain[0].Path).Should().Be(file);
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
            debug.Modules.Should().ContainSingle();
            DebugPosition? statement = debug.Modules[0].Position(target, 0xF_E82E);
            Path.GetFileName(statement?.Chain[0].Path).Should().Be("Keyboard.asm");
            debug.Modules[0].Position(target, 0x0_E82E).Should().BeNull("that is RAM");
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
    ///  With an Enhanced Graphics Adapter, a launch with <c>roms: sdk</c> has its BIOS's source beside the PC's.
    /// </summary>
    [TestMethod]
    public void TheDebuggerShowsTheEgaSource()
    {
        using PcDebugTarget target = PcDebugTarget.Launch(new()
        {
            ["roms"] = "sdk",
            ["sdkRoms"] = Inputs,
            ["displayAdapter"] = "ega",
            ["controllers"] = false,
            ["sound"] = "off"
        });

        DebugInfo debug = new();
        target.AddSdkModules(debug, Inputs);
        debug.Modules.Should().HaveCount(2);
        DebugPosition? statement = debug.Modules[1].Position(target, 0xC_0CD7);
        Path.GetFileName(statement?.Chain[0].Path).Should().Be("EgaServices.asm");
        debug.Modules[1].Position(target, 0x0_0CD7).Should().BeNull("that is RAM");
    }

    private static void Check(AssemblySection section, int size, string hash)
    {
        section.Bytes.Length.Should().Be(size);
        Hash(section.Bytes.Span).Should().Be(hash);
    }

    private static string Hash(ReadOnlySpan<byte> bytes) => Convert.ToHexString(SHA256.HashData(bytes));
}
