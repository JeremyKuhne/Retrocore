// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Apple2;
using System.Security.Cryptography;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the SDK's native sources for the IIe's Monitor and internal firmware, and the IIc's Monitor.
/// </summary>
[TestClass]
public sealed class SystemSourceTests
{
    private const int SystemRomOrigin = 0xC000;

    private static readonly string s_monitor = Path.Join(AppContext.BaseDirectory, "Inputs", "Apple2", "System", "Monitor.asm");

    private static readonly string s_apple2cFirmware =
        SdkModules.Apple2cFirmwarePath(Path.Join(AppContext.BaseDirectory, "Inputs"));

    private static readonly string s_apple2cSecondBank =
        SdkModules.Apple2cSecondBankPath(Path.Join(AppContext.BaseDirectory, "Inputs"));

    /// <summary>
    ///  Each source builds byte-identically to its part of the model's ROM, pinned by digest so no ROM is needed.
    /// </summary>
    /// <param name="model">The IIe model.</param>
    /// <param name="file">The source.</param>
    /// <param name="origin">Its first address.</param>
    /// <param name="size">Its size.</param>
    /// <param name="expectedHash">The SHA-256 of that part of the model's ROM.</param>
    [TestMethod]
    [DataRow(Apple2Model.IIe, "Monitor.asm", 0xF800, 0x800, "1E884887E88F101688096D3C30216C2101529F5B1B39522BB251BDEEFC249CB9")]
    [DataRow(Apple2Model.IIeEnhanced, "Monitor.asm", 0xF800, 0x800, "72C08E57CF834D3BBDC320977B0C412E977363E1CC26B1BCED5B8A66B1D63BD6")]
    [DataRow(Apple2Model.IIe, "Firmware.Original.asm", 0xC100, 0xF00, "16DCFB9A1F17B04CFB35EBEEEF5DB5B5FEE078D81CB42044D211465FCA90121E")]
    [DataRow(
        Apple2Model.IIeEnhanced,
        "Firmware.Enhanced.asm",
        0xC100,
        0xF00,
        "463FC7DDEC0B5A337D1B98873119FDF77C9CA9ECB50F74684C0668D9B9299375")]
    [DataRow(Apple2Model.IIe, "CharacterGenerator.asm", 0, 0x1000, "ED5BDD4AFA509134E85F1D020685AF7FF50E279226EB869A17825B471CC1634C")]
    [DataRow(
        Apple2Model.IIeEnhanced,
        "CharacterGenerator.asm",
        0,
        0x1000,
        "52C3B87900AC939F6525402CAB1CCFD8F8259290FC6DF54DA48FB4C98AE3ED0F")]
    public void SourceMatchesTheModelsRom(Apple2Model model, string file, int origin, int size, string expectedHash)
    {
        AssemblyResult result = Assemble(file, origin, size, model);

        result.Diagnostics.Should().BeEmpty();
        Convert.ToHexString(SHA256.HashData(result.Sections[0].Bytes.Span)).Should().Be(expectedHash);
    }

    /// <summary>
    ///  The Monitor builds byte-identically to $F800-$FFFF of each Apple IIc ROM and the IIc Plus's, pinned by digest
    ///  so no ROM is needed.
    /// </summary>
    /// <param name="romVersion">The ROM's version byte.</param>
    /// <param name="expectedHash">The SHA-256 of that part of the ROM.</param>
    [TestMethod]
    [DataRow((byte)0xFF, "529F35FE985088C22ADE397725436A213B7472A0BE1876496FE471C02BEB681D")]
    [DataRow((byte)0x00, "7392D763A37F5A6EE587793A200D2400B37D68FD87DD11FDBE37E0F6D6318904")]
    [DataRow((byte)0x03, "3D6669FF5131646E65B7F494EDA683E199A6DD9505ED6CB41CA27415857DE9C9")]
    [DataRow((byte)0x04, "5E25306DF7601F1258ADD8B0B7FBCA62F6A4BB55E69FEAEF1D73DB52E840EECC")]
    [DataRow((byte)0x05, "5EC46A7758BFD5AA49C4BFBF05637C0775FEA5BB3013269A6DC466BFE37226A0")]
    public void MonitorMatchesTheApple2cRoms(byte romVersion, string expectedHash)
    {
        AssemblyResult result = SdkModules.AssembleApple2cMonitor(s_monitor, romVersion);

        result.Diagnostics.Should().BeEmpty();
        Convert.ToHexString(SHA256.HashData(result.Sections[0].Bytes.Span)).Should().Be(expectedHash);
    }

    /// <summary>
    ///  With the user's ROM dumps, the Apple IIc's Monitors also compare byte for byte, which names the first
    ///  difference.
    /// </summary>
    /// <param name="set">The ROM's folder in the dumps.</param>
    [TestMethod]
    [DataRow("apple2c")]
    [DataRow("apple2c0")]
    [DataRow("apple2c3")]
    [DataRow("apple2c4")]
    [DataRow("apple2cp")]
    public void MonitorMatchesTheApple2cDumps(string set)
    {
        Apple2Roms roms = Apple2cRoms.LoadOrSkip(set);
        ReadOnlySpan<byte> expected = roms.System.Slice(SdkModules.MonitorOrigin - SystemRomOrigin, SdkModules.MonitorSize);
        AssemblyResult result = SdkModules.AssembleApple2cMonitor(s_monitor, roms.Version);
        int first = result.Sections[0].Bytes.Span.CommonPrefixLength(expected);
        first.Should().Be(SdkModules.MonitorSize, $"the first difference is at ${SdkModules.MonitorOrigin + first:X4}");
    }

    /// <summary>
    ///  The firmware builds byte-identically to $C100-$CFFF of each Apple IIc ROM and the IIc Plus's, of its first bank
    ///  from the second ROM on, pinned by digest so no ROM is needed.
    /// </summary>
    /// <param name="romVersion">The ROM's version byte.</param>
    /// <param name="expectedHash">The SHA-256 of that part of the ROM.</param>
    [TestMethod]
    [DataRow((byte)0xFF, "9B80A9814BE3F2C49C28F47A4097FB12240005BA0D65D063CB9DF8388B56659B")]
    [DataRow((byte)0x00, "8783A371730F2B1E5A3E290624E4F3F565A698CBF76303A12F48311B148ADEE8")]
    [DataRow((byte)0x03, "9CD394075801343E92E0A2A2A6FF6BA1508B5993D0108FAD0D4D9FC82CEBD253")]
    [DataRow((byte)0x04, "4EDD7860C40D89E2EAA16DB7BFCBE141824D8FB8EFBB30E50DD61D6DF82BD6D0")]
    [DataRow((byte)0x05, "D907D32D3872D182DD96581CA20475C161C4F202BFE61586C1163BFE8E5ED50F")]
    public void FirmwareMatchesTheApple2cRoms(byte romVersion, string expectedHash)
    {
        AssemblyResult result = SdkModules.AssembleApple2cFirmware(s_apple2cFirmware, romVersion);

        result.Diagnostics.Should().BeEmpty();
        Convert.ToHexString(SHA256.HashData(result.Sections[0].Bytes.Span)).Should().Be(expectedHash);
    }

    /// <summary>
    ///  With the user's ROM dumps, the Apple IIc's firmware also compares byte for byte, which names the first
    ///  difference.
    /// </summary>
    /// <param name="set">The ROM's folder in the dumps.</param>
    [TestMethod]
    [DataRow("apple2c")]
    [DataRow("apple2c0")]
    [DataRow("apple2c3")]
    [DataRow("apple2c4")]
    [DataRow("apple2cp")]
    public void FirmwareMatchesTheApple2cDumps(string set)
    {
        Apple2Roms roms = Apple2cRoms.LoadOrSkip(set);
        ReadOnlySpan<byte> expected = roms.System.Slice(SdkModules.FirmwareOrigin - SystemRomOrigin, SdkModules.FirmwareSize);
        AssemblyResult result = SdkModules.AssembleApple2cFirmware(s_apple2cFirmware, roms.Version);
        int first = result.Sections[0].Bytes.Span.CommonPrefixLength(expected);
        first.Should().Be(SdkModules.FirmwareSize, $"the first difference is at ${SdkModules.FirmwareOrigin + first:X4}");
    }

    /// <summary>
    ///  The firmware refuses a version that no ROM has.
    /// </summary>
    [TestMethod]
    public void UnknownApple2cFirmwareIsRefused()
    {
        Action assemble = () => SdkModules.AssembleApple2cFirmware(s_apple2cFirmware, 0x01);

        assemble.Should().Throw<InvalidDataException>().WithMessage("*no such IIc ROM*");
    }

    /// <summary>
    ///  The second bank builds byte-identically to $C100-$FFFF of the second bank of each Apple IIc ROM that has two,
    ///  pinned by digest so no ROM is needed.
    /// </summary>
    /// <param name="romVersion">The ROM's version byte.</param>
    /// <param name="expectedHash">The SHA-256 of that part of the ROM.</param>
    [TestMethod]
    [DataRow((byte)0x00, "EDFF74753648F45E915043C6516EDF8F993AE589C635CC55E473D1EE3154F07B")]
    [DataRow((byte)0x03, "5DE39D96E9ED0AA004251F9D622E4C5844EF39AF2FBDDE0F5E6C4A933A02F7D9")]
    [DataRow((byte)0x04, "5A90E648AD7071D08F3154EA9F1E803C85F2D64EFA791BC2FD7683932C04AE46")]
    [DataRow((byte)0x05, "28264BB99DF6DA25DAAF0C495EBEA04A6B1AEF7B54C0C0D8E3C53316F9E2EE6D")]
    public void SecondBankMatchesTheApple2cRoms(byte romVersion, string expectedHash)
    {
        AssemblyResult result = SdkModules.AssembleApple2cSecondBank(s_apple2cSecondBank, romVersion);

        result.Diagnostics.Should().BeEmpty();
        Convert.ToHexString(SHA256.HashData(result.Sections[0].Bytes.Span)).Should().Be(expectedHash);
    }

    /// <summary>
    ///  With the user's ROM dumps, the Apple IIc's second bank also compares byte for byte, which names the first
    ///  difference.
    /// </summary>
    /// <param name="set">The ROM's folder in the dumps.</param>
    [TestMethod]
    [DataRow("apple2c0")]
    [DataRow("apple2c3")]
    [DataRow("apple2c4")]
    [DataRow("apple2cp")]
    public void SecondBankMatchesTheApple2cDumps(string set)
    {
        Apple2Roms roms = Apple2cRoms.LoadOrSkip(set);
        // The second bank is the last of the ROM.
        ReadOnlySpan<byte> expected = roms.System[^SdkModules.Apple2cSecondBankSize..];
        AssemblyResult result = SdkModules.AssembleApple2cSecondBank(s_apple2cSecondBank, roms.Version);
        int first = result.Sections[0].Bytes.Span.CommonPrefixLength(expected);
        first.Should().Be(SdkModules.Apple2cSecondBankSize, $"the first difference is at ${SdkModules.FirmwareOrigin + first:X4}");
    }

    /// <summary>
    ///  With the user's ROM dumps, the SDK's build of each Apple IIc's ROMs is what the chips have, but for the first
    ///  bank's <c>$C000-$C0FF</c>, which no program can read.
    /// </summary>
    /// <param name="set">The ROM's folder in the dumps.</param>
    [TestMethod]
    [DataRow("apple2c")]
    [DataRow("apple2c0")]
    [DataRow("apple2c3")]
    [DataRow("apple2c4")]
    [DataRow("apple2cp")]
    public void BuiltApple2cRomsMatchTheDumps(string set)
    {
        const int Unseen = SdkModules.FirmwareOrigin - SystemRomOrigin;
        Apple2Roms roms = Apple2cRoms.LoadOrSkip(set);
        Apple2Roms built = Apple2cRoms.Build(set);
        built.System.Length.Should().Be(roms.System.Length);
        int first = built.System[Unseen..].CommonPrefixLength(roms.System[Unseen..]);
        (Unseen + first).Should().Be(roms.System.Length, $"the first difference is at ${Unseen + first:X4}");
        built.Characters.SequenceEqual(roms.Characters).Should().BeTrue();
        built.Version.Should().Be(roms.Version);
    }

    /// <summary>
    ///  The second bank refuses a version that no ROM has.
    /// </summary>
    [TestMethod]
    public void MissingApple2cSecondBankIsRefused()
    {
        Action assemble = () => SdkModules.AssembleApple2cSecondBank(s_apple2cSecondBank, 0x01);

        assemble.Should().Throw<InvalidDataException>().WithMessage("*no source of such an IIc ROM's second bank*");
    }

    /// <summary>
    ///  The Monitor refuses a <c>MONITOR</c>, <c>ENHANCED</c> or <c>ROM_VERSION</c> the digests don't check, with its own
    ///  message: the digests here and in <see cref="Apple2SourceTests"/> check the Apple II and Autostart Monitors
    ///  (<c>MONITOR</c> 0 and 1), the original and Enhanced IIe's (2, with <c>ENHANCED</c> 0 and 1) and the IIc's (3,
    ///  with each <c>ROM_VERSION</c>). Without the check, an <c>ENHANCED</c> of 2 builds the Enhanced IIe's bytes, which
    ///  nothing checks for that value, and a <c>MONITOR</c> of 4 fails only on its entry points' addresses, whose
    ///  asserts still fail beside the message, so the message is looked for among the diagnostics. An enhanced model of
    ///  a Monitor other than the IIe's, and a <c>ROM_VERSION</c> of one other than the IIc's, are refused too. The
    ///  options are built here, as <see cref="SdkModules.AssembleSystem"/> builds them, since it throws on the errors
    ///  the test looks for.
    /// </summary>
    /// <param name="monitor">The value given for <c>MONITOR</c>.</param>
    /// <param name="enhanced">The value given for <c>ENHANCED</c>.</param>
    /// <param name="romVersion">The value given for <c>ROM_VERSION</c>.</param>
    /// <param name="message">Part of the message the Monitor stops with.</param>
    [TestMethod]
    [DataRow(4, 0, 0, "MONITOR is")]
    [DataRow(-1, 0, 0, "MONITOR is")]
    [DataRow(2, 2, 0, "ENHANCED is")]
    [DataRow(0, 1, 0, "Only the IIe's Monitor has an enhanced model.")]
    [DataRow(1, 1, 0, "Only the IIe's Monitor has an enhanced model.")]
    [DataRow(3, 1, 0, "Only the IIe's Monitor has an enhanced model.")]
    [DataRow(3, 0, 1, "ROM_VERSION is")]
    [DataRow(3, 0, 6, "ROM_VERSION is")]
    [DataRow(2, 1, 3, "Only the IIc's Monitor has a ROM_VERSION.")]
    public void UncheckedMonitorBuildIsRefused(int monitor, int enhanced, int romVersion, string message)
    {
        string path = Path.GetFullPath(s_monitor);
        AssemblyOptions options = new(ProcessorVariant.Mos6502, SdkModules.MonitorOrigin, SdkModules.MonitorSize)
        {
            SourceResolver = new FileAssemblySourceResolver(),
            PredefinedSymbols = new Dictionary<string, long>
            {
                ["ENHANCED"] = enhanced,
                ["IIBOARD"] = 0,
                ["MONITOR"] = monitor,
                ["ROM_VERSION"] = romVersion
            }
        };

        AssemblyResult result = new Assembler.Assembler().Assemble(new AssemblySource(File.ReadAllText(path), path), options);

        result.Success.Should().BeFalse();
        result.Diagnostics.Should().Contain(diagnostic => diagnostic.Message.Contains(message, StringComparison.Ordinal));
    }

    /// <summary>
    ///  With the user's ROM dumps, each source also compares byte for byte, which names the first difference.
    /// </summary>
    /// <param name="model">The IIe model.</param>
    /// <param name="file">The source.</param>
    /// <param name="origin">Its first address.</param>
    /// <param name="size">Its size.</param>
    [TestMethod]
    [DataRow(Apple2Model.IIe, "Monitor.asm", 0xF800, 0x800)]
    [DataRow(Apple2Model.IIeEnhanced, "Monitor.asm", 0xF800, 0x800)]
    [DataRow(Apple2Model.IIe, "Firmware.Original.asm", 0xC100, 0xF00)]
    [DataRow(Apple2Model.IIeEnhanced, "Firmware.Enhanced.asm", 0xC100, 0xF00)]
    public void SourceMatchesTheDumps(Apple2Model model, string file, int origin, int size)
    {
        string? directory = Environment.GetEnvironmentVariable("RETROCORE_IIE_ROMS");
        if (directory is null)
        {
            Assert.Inconclusive("Set RETROCORE_IIE_ROMS to externally supplied CD/EF/video ROM chips.");
        }

        ReadOnlySpan<byte> expected = Apple2Roms.LoadFromDirectory(model, directory).System.Slice(origin - SystemRomOrigin, size);
        ReadOnlySpan<byte> actual = Assemble(file, origin, size, model).Sections[0].Bytes.Span;
        int first = actual.CommonPrefixLength(expected);
        first.Should().Be(size, $"the first difference is at ${origin + first:X4}");
    }

    /// <summary>
    ///  With the user's ROM dumps, the ROMs built from the SDK are the dumps, the video ROM included.
    /// </summary>
    /// <param name="model">The IIe model.</param>
    [TestMethod]
    [DataRow(Apple2Model.IIe)]
    [DataRow(Apple2Model.IIeEnhanced)]
    public void BuiltRomsMatchTheDumps(Apple2Model model)
    {
        string? directory = Environment.GetEnvironmentVariable("RETROCORE_IIE_ROMS");
        if (directory is null)
        {
            Assert.Inconclusive("Set RETROCORE_IIE_ROMS to externally supplied CD/EF/video ROM chips.");
        }

        Apple2Roms dumps = Apple2Roms.LoadFromDirectory(model, directory);
        Apple2Roms built = SdkModules.BuildRoms(model, Path.Join(AppContext.BaseDirectory, "Inputs"));

        // $C000-$C0FF is soft switches, so only the dumps have bytes there.
        int first = built.System[0x100..].CommonPrefixLength(dumps.System[0x100..]);
        first.Should().Be(0x3F00, $"the first difference is at ${0xC100 + first:X4}");
        int glyph = built.Characters.CommonPrefixLength(dumps.Characters);
        glyph.Should().Be(SdkModules.CharacterGeneratorSize, $"the first difference is in glyph ${glyph / 8:X3}");
    }

    /// <summary>
    ///  A IIe built from the SDK's sources draws its text with the source's font: the AppleSoft prompt shows.
    /// </summary>
    [TestMethod]
    public void BuiltRomsDrawThePrompt()
    {
        Apple2Roms roms = SdkModules.BuildRoms(Apple2Model.IIeEnhanced, Path.Join(AppContext.BaseDirectory, "Inputs"));
        Apple2Machine machine = new(Apple2Model.IIeEnhanced, roms);
        machine.Run(BasicMachines.IIeClock * 2);

        // The prompt is at the start of a row: its cell shows the source's picture of "]".
        string[] picture = [".#####.", "....##.", "....##.", "....##.", "....##.", "....##.", ".#####.", "......."];
        int row = Enumerable.Range(0, 24).Last(line => machine.Bus.Peek(TextRow(line)) == (']' | 0x80));
        byte[] pixels = machine.Bus.RenderTextBitmap();
        for (int scanline = 0; scanline < 8; scanline++)
        {
            string dots = string.Concat(Enumerable.Range(0, 7).Select(dot => pixels[(row * 8 + scanline) * 280 + dot] == 1 ? '#' : '.'));
            dots.Should().Be(picture[scanline], $"scanline {scanline}");
        }
    }

    private static ushort TextRow(int row) => (ushort)(0x400 + (row & 7) * 128 + (row >> 3) * 40);

    /// <summary>
    ///  Monitor entry points debug at their own lines, and only while the Monitor's bytes are mapped.
    /// </summary>
    [TestMethod]
    public void MonitorDebugsAtItsEntryPoints()
    {
        AssemblyResult result = SdkModules.AssembleSystem(
            s_monitor,
            SdkModules.MonitorOrigin,
            SdkModules.MonitorSize,
            Apple2Model.IIeEnhanced);

        byte[] system = new byte[16384];
        result.Sections[0].Bytes.Span.CopyTo(system.AsSpan(SdkModules.MonitorOrigin - SystemRomOrigin));
        Apple2Bus bus = new(new Apple2Roms(system, new byte[4096]));
        DebugInfo debug = new();
        debug.Add(new SourceMapModule(result, Apple2MemoryArea.SystemRom));

        debug.Resolve("COUT").Should().Be(0xFDED);
        debug.Resolve("GETLN").Should().Be(0xFD6A);
        DebugPosition? position = debug.Position(new Apple2TestMemory(bus), 0xFDED);
        position.Should().NotBeNull();
        SourceLine line = position?.Chain[0] ?? throw new AssertFailedException("No source for COUT.");
        line.Path.Should().StartWith(Path.Join(Path.GetDirectoryName(Path.GetFullPath(s_monitor)), "Monitor") + Path.DirectorySeparatorChar);
        string[] lines = File.ReadAllLines(line.Path);
        lines[line.Line - 2].Should().StartWith("    .assert * = $FDED");
        lines[line.Line - 3].Should().Be(".proc CharacterOut");

        // Language-card RAM at $F800 is someone else's code.
        bus.Read(0xC080);
        debug.Position(new Apple2TestMemory(bus), 0xFDED).Should().BeNull();
    }

    private static AssemblyResult Assemble(string file, int origin, int size, Apple2Model model) =>
        SdkModules.AssembleSystem(Path.Join(AppContext.BaseDirectory, "Inputs", "Apple2", "System", file), origin, size, model);
}
