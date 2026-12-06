// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using Retrocore.Assembler;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the native sources for Ohio Scientific's PROMs: the 6502's 65A serial monitor, 65V video monitor and H/D/M
///  boot PROM, and the 6800's 68A2 serial monitor and the 68A 8K it was moved from.
/// </summary>
/// <remarks>
///  <para>
///   Digests pin each build, so no PROM image is needed. With the images in <c>RETROCORE_OSI_ROMS</c> or the external
///   test data's <c>osi-roms</c> folder (<c>65A_FE00.bin</c>, <c>65V_FE00.bin</c>, <c>65V_mod2_FE00.bin</c>,
///   <c>65A_boot_FF00.bin</c> and <c>68A2.bin</c>, 256 bytes each), each also compares byte for byte, which names the
///   first difference.
///  </para>
/// </remarks>
[TestClass]
public sealed class OsiRomSourceTests
{
    private const int PromSize = 0x100;

    private static string Inputs => Path.Join(AppContext.BaseDirectory, "Inputs", "Osi");

    /// <summary>
    ///  The 65A monitor builds byte-identically at $FE00, with reset at $FE35 in the vectors its last six bytes keep.
    /// </summary>
    [TestMethod]
    public void SerialMonitorMatchesThePromImage()
    {
        byte[] monitor = Build("Monitor65A.asm", "Mos6502", 0xFE00);
        Hash(monitor).Should().Be("A582C2B17CF0CA915F6F048551FA881273B37816DB92373D6C2EE34A12F75F1F");

        // NMI at $0130, RESET at $FE35 and IRQ at $01C0; the boot PROM jumps through the copy of RESET at $FEFC.
        monitor.AsSpan(0xFA).ToArray().Should().Equal(0x30, 0x01, 0x35, 0xFE, 0xC0, 0x01);
        CompareWithImage("65A_FE00.bin", monitor);
    }

    /// <summary>
    ///  The boot PROM builds byte-identically at $FF00, with its prompt at $FF9A and reset at $FFA0.
    /// </summary>
    [TestMethod]
    public void BootPromMatchesThePromImage()
    {
        byte[] boot = Build("Boot.asm", "Mos6502", 0xFF00);
        Hash(boot).Should().Be("4692348893DBE65EAB7E17A7A4CC8E37A4DDDBD8F8C313A56BB701946221C3B5");

        boot.AsSpan(0x9A, 6).ToArray().Should().Equal("H/D/M?"u8.ToArray());
        boot.AsSpan(0xFA).ToArray().Should().Equal(0x30, 0x01, 0xA0, 0xFF, 0xC0, 0x01);
        CompareWithImage("65A_boot_FF00.bin", boot);
    }

    /// <summary>
    ///  The 65V video monitor for the 440 board's ASCII keyboard builds byte-identically at $FE00, the first page of
    ///  OSI's SYNMON1 ROM, with its keyboard read at $FEED.
    /// </summary>
    [TestMethod]
    public void VideoMonitorMatchesThePromImage()
    {
        byte[] monitor = Build("Monitor65V.asm", "Mos6502", 0xFE00);
        Hash(monitor).Should().Be("512DEB76E9F1818CCA93CB1266A4CA975A83EBFFADAB88BA0462F5875346AD6A");

        // LDA $DF01 at $FEED; then NMI at $0130, RESET at $FE00 and IRQ at $01C0.
        monitor.AsSpan(0xED, 3).ToArray().Should().Equal(0xAD, 0x01, 0xDF);
        monitor.AsSpan(0xFA).ToArray().Should().Equal(0x30, 0x01, 0x00, 0xFE, 0xC0, 0x01);
        CompareWithImage("65V_FE00.bin", monitor);
    }

    /// <summary>
    ///  With <c>POLLED_KEYBOARD</c> 1, the same source builds the 65V Mod 2, whose keyboard routine is at $FD00, which
    ///  matches the listing in OSI's 65V operator's manual (OSI65V in the bibliography), appendix H.
    /// </summary>
    [TestMethod]
    public void VideoMonitorMod2MatchesThePromImage()
    {
        Dictionary<string, long> symbols = new()
        {
            ["POLLED_KEYBOARD"] = 1
        };

        byte[] monitor = Build("Monitor65V.asm", "Mos6502", 0xFE00, symbols);
        Hash(monitor).Should().Be("384DB19126D1D48AAB1A276ED3B6024A65FB2E7911D4CCA0CFF73967BC9F310B");

        // JMP $FD00 at $FEED, then KBTEST at $FEF0.
        monitor.AsSpan(0xED, 3).ToArray().Should().Equal(0x4C, 0x00, 0xFD);
        monitor.AsSpan(0xF0, 2).ToArray().Should().Equal(0xA9, 0xFF);
        CompareWithImage("65V_mod2_FE00.bin", monitor);
    }

    /// <summary>
    ///  The 6800's 68A2 monitor builds byte-identically at $FF00, with its vectors high byte first and the IRQ vector
    ///  shared with the address of the jump before it.
    /// </summary>
    [TestMethod]
    public void M6800MonitorMatchesThePromImage()
    {
        byte[] monitor = Build("Monitor68A2.asm", "M6800", 0xFF00);
        Hash(monitor).Should().Be("8F72DBD51987BCC68AF3E249F612C47CEEE9887AAA9BAD2E27963DFAF6EE49FA");

        // JMP $FFA8 at $FFF7, whose address is IRQ; then SWI at $FFA8, NMI at $1FE0 and RESET at $FFE7.
        monitor.AsSpan(0xF7).ToArray().Should().Equal(0x7E, 0xFF, 0xA8, 0xFF, 0xA8, 0x1F, 0xE0, 0xFF, 0xE7);
        CompareWithImage("68A2.bin", monitor);
    }

    /// <summary>
    ///  With <c>MONITOR_PAGE</c> $FE, the same source builds the 68A 8K at $FE00, which the 68A2 moves to $FF00. The
    ///  digest is of the build that matches, byte for byte, the listing in OSI's <i>OSI 68A 8K PROM Monitor</i>
    ///  (OSI68A in the bibliography), page 4.
    /// </summary>
    [TestMethod]
    public void M6800MonitorAtFE00MatchesOsi68AListing()
    {
        Dictionary<string, long> symbols = new()
        {
            ["MONITOR_PAGE"] = 0xFE
        };

        byte[] monitor = Build("Monitor68A2.asm", "M6800", 0xFE00, symbols);
        Hash(monitor).Should().Be("068C3DFE70EDD31CEE80844066A72B37C0098298FCDCB552EBC19E326B7B4E29");

        // The listing's first and last rows.
        monitor.AsSpan(0, 8).ToArray().Should().Equal(0x7E, 0xFE, 0xD3, 0x47, 0x24, 0xFA, 0xB6, 0xFC);
        monitor.AsSpan(0xF8).ToArray().Should().Equal(0xFE, 0xA8, 0xFE, 0xA8, 0x1F, 0xE0, 0xFE, 0xE7);
    }

    /// <summary>
    ///  Assembles one of the PROM sources.
    /// </summary>
    /// <param name="name">The source's file name.</param>
    /// <param name="cpu">The CPU the source is for.</param>
    /// <param name="origin">The PROM's address.</param>
    /// <param name="symbols">Symbols to define, such as the 68A's <c>MONITOR_PAGE</c>.</param>
    /// <returns>The PROM's bytes.</returns>
    internal static byte[] Build(string name, string cpu, int origin, IReadOnlyDictionary<string, long>? symbols = null)
    {
        string path = Path.GetFullPath(Path.Join(Inputs, name));
        AssemblyOptions options = new(cpu, origin, PromSize)
        {
            SourceResolver = new FileAssemblySourceResolver(),
            PredefinedSymbols = symbols ?? new Dictionary<string, long>()
        };

        AssemblyResult result = new Assembler.Assembler().Assemble(new AssemblySource(File.ReadAllText(path), path), options);
        result.Success.Should().BeTrue(string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
        result.Diagnostics.Should().BeEmpty();

        byte[] image = result.Sections[0].Bytes.ToArray();
        image.Should().HaveCount(PromSize);
        return image;
    }

    private static string Hash(byte[] bytes) => Convert.ToHexString(SHA256.HashData(bytes));

    private static void CompareWithImage(string name, byte[] built)
    {
        string directory = Environment.GetEnvironmentVariable("RETROCORE_OSI_ROMS") is { Length: > 0 } configured
            ? configured
            : Path.Join(ExternalTestData.Root, "osi-roms");

        string path = Path.Join(directory, name);
        if (!File.Exists(path)) { return; }
        byte[] image = File.ReadAllBytes(path);
        int difference = Enumerable.Range(0, Math.Min(image.Length, built.Length)).FirstOrDefault(index => image[index] != built[index], -1);
        difference.Should().Be(-1, "{0} should match the build", name);
        image.Should().HaveCount(built.Length);
    }
}
