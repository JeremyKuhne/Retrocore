// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Apple2gs;
using System.Security.Cryptography;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the SDK's native sources of the parts of the Apple IIgs's ROM 03 that have a source of their own: tool
///  sets, parts of them, and the credits' sound.
///  <see cref="Apple2gsSourceTests"/> has the rest of the ROMs.
/// </summary>
[TestClass]
public sealed class Apple2gsToolSetSourceTests
{
    private const string Sane = "Apple2gsSane";
    private const string Scheduler = "Apple2gsScheduler";
    private const string ToolCalls = "Apple2gsToolCalls";
    private const string ToolLocator = "Apple2gsToolLocator";
    private const string LineEdit = "Apple2gsLineEdit";
    private const string DialogManager = "Apple2gsDialogManager";
    private const string ScrapManager = "Apple2gsScrapManager";
    private const string FontManager = "Apple2gsFontManager";
    private const string ListManager = "Apple2gsListManager";
    private const string ControlManager = "Apple2gsControlManager";
    private const string WindowManager = "Apple2gsWindowManager";
    private const string MenuManager = "Apple2gsMenuManager";
    private const string Samples = "Apple2gsSamples";

    // The first of ROM 03's four banks.
    private const int FirstBank = 0xFC_0000;
    private static readonly string s_inputs = Path.Join(AppContext.BaseDirectory, "Inputs");

    /// <summary>
    ///  Each source builds byte-identically to its part of ROM 03, pinned by digest so no ROM is needed.
    /// </summary>
    /// <param name="module">The source.</param>
    /// <param name="expectedHash">The SHA-256 of the source's part of the ROM.</param>
    [TestMethod]
    [DataRow(Sane, "D78241792551E8828AB67E7F83A2496B9DB8ADE91104AC2996DE403839E6D3A2")]
    [DataRow(Scheduler, "7D5E76B3397511C1E2E6A6713A6E10443205138703C56B4E12BE7D1E977FB06A")]
    [DataRow(ToolCalls, "3DA5D62FE080EFF1951C176BD3CE815E5F1E3D8643B9388EE9A050FBE951F320")]
    [DataRow(ToolLocator, "0531637716A3DB9A38A04BF662EC70BD5AA2EA8241BE644EDFE9983DC9C9DA8F")]
    [DataRow(LineEdit, "5E83373C85FB0B9BF3C6EACDE68C99506A8BB0CA886920CB8BD55860772BEF61")]
    [DataRow(DialogManager, "4ABF9D1371AA0FE0711EE3F40E415AF7F18B494264A2013305DC49E15645A2F5")]
    [DataRow(ScrapManager, "737CD13D82C5EBBCA2E6FF88B242AB9B2B921156E3BCBD7A712CCD2FA7E6F926")]
    [DataRow(FontManager, "57E23F287E54C4370018C365A6D2E48107795B797E22CE84D9D4E240CD013402")]
    [DataRow(ListManager, "577049A0AE5FC99F3461F02310E82F3EF5ED307516E446EBB9346DB35AEAC23B")]
    [DataRow(ControlManager, "179FEED2101DFCB02C32BB00A2FC88590182610BF1F254C990FDB8360B2A125B")]
    [DataRow(WindowManager, "53BE4F52A5D35F7F2078099405340DB7D4E534FF96139E4AC2EDDBFD12D0445C")]
    [DataRow(MenuManager, "9700F7439D5F090FF215CA63EE6C5C5007BF7DD4A2323E1D8DB49C1FC69C8056")]
    [DataRow(Samples, "1896B05F5DA643B4A8665D7C1ACCC3D4EE534C2497F3407E521C67B48D187DDB")]
    public void SourceMatchesTheRom(string module, string expectedHash)
    {
        Apple2gsToolSetSource source = Source(module);
        AssemblyResult result = Assemble(source);

        result.Diagnostics.Should().BeEmpty();
        ReadOnlyMemory<byte> bytes = result.Sections[0].Bytes;
        bytes.Length.Should().Be(source.Size);
        Convert.ToHexString(SHA256.HashData(bytes.Span)).Should().Be(expectedHash);
    }

    /// <summary>
    ///  With the user's ROM dump, each source also compares byte for byte, which names the first difference.
    /// </summary>
    /// <param name="module">The source.</param>
    [TestMethod]
    [DataRow(Sane)]
    [DataRow(Scheduler)]
    [DataRow(ToolCalls)]
    [DataRow(ToolLocator)]
    [DataRow(LineEdit)]
    [DataRow(DialogManager)]
    [DataRow(ScrapManager)]
    [DataRow(FontManager)]
    [DataRow(ListManager)]
    [DataRow(ControlManager)]
    [DataRow(WindowManager)]
    [DataRow(MenuManager)]
    [DataRow(Samples)]
    public void SourceMatchesTheDump(string module)
    {
        Apple2gsToolSetSource source = Source(module);
        ReadOnlySpan<byte> rom = Apple2gsRoms.LoadDumpOrSkip(Apple2gsRomVersion.Rom03);
        ReadOnlySpan<byte> bytes = Assemble(source).Sections[0].Bytes.Span;

        int first = bytes.CommonPrefixLength(rom[(source.Bank - FirstBank + source.Origin)..]);
        first.Should().Be(bytes.Length, $"the first difference is at ${source.Bank + source.Origin + first:X6}");
    }

    /// <summary>
    ///  Each source refuses a <c>ROM_VERSION</c> that no digest checks.
    /// </summary>
    /// <param name="module">The source.</param>
    [TestMethod]
    [DataRow(Sane)]
    [DataRow(Scheduler)]
    [DataRow(ToolCalls)]
    [DataRow(ToolLocator)]
    [DataRow(LineEdit)]
    [DataRow(DialogManager)]
    [DataRow(ScrapManager)]
    [DataRow(FontManager)]
    [DataRow(ListManager)]
    [DataRow(ControlManager)]
    [DataRow(WindowManager)]
    [DataRow(MenuManager)]
    [DataRow(Samples)]
    public void UncheckedBuildIsRefused(string module)
    {
        Apple2gsToolSetSource source = Source(module);
        foreach (Apple2gsRomVersion version in (ReadOnlySpan<Apple2gsRomVersion>)[Apple2gsRomVersion.Rom00, Apple2gsRomVersion.Rom01])
        {
            Action assemble = () => source.Assemble(source.SourcePath(s_inputs), version);
            assemble.Should().Throw<InvalidDataException>().WithMessage("*ROM_VERSION is 3.*");
        }
    }

    /// <summary>
    ///  Each source's links reach what it assembles.
    /// </summary>
    /// <param name="module">The source.</param>
    [TestMethod]
    [DataRow(Sane)]
    [DataRow(Scheduler)]
    [DataRow(ToolCalls)]
    [DataRow(ToolLocator)]
    [DataRow(LineEdit)]
    [DataRow(DialogManager)]
    [DataRow(ScrapManager)]
    [DataRow(FontManager)]
    [DataRow(ListManager)]
    [DataRow(ControlManager)]
    [DataRow(WindowManager)]
    [DataRow(MenuManager)]
    [DataRow(Samples)]
    public void LinksOnlyWhatItsBuildAssembles(string module) =>
        BuildLinkTests.AssertLinksAssembled(Assemble(Source(module)), module, sdkBuild: true);

    /// <summary>
    ///  The debugger shows the sources in ROM 03's banks, and in no other ROM. The ROM here is the SDK's own, so no dump
    ///  is needed.
    /// </summary>
    [TestMethod]
    public void SourcesDebugInTheirBanks()
    {
        byte[] rom = new byte[4 * Apple2gsBus.BankSize];
        rom.AsSpan().Fill(0xEA);
        foreach (Apple2gsToolSetSource source in Apple2gsToolSetSource.All)
        {
            Assemble(source).Sections[0].Bytes.Span.CopyTo(rom.AsSpan(source.Bank - FirstBank + source.Origin));
        }

        (uint Address, string Name)[] expected =
        [
            (0xFC_1AE7, "SaneFunctions"),
            (0xFC_E5A1, "CheckPatches"),
            (0xFC_FAEB, "QuickDrawFunctions"),
            (0xFD_C8D6, "SaveTextState"),
            (0xFC_6742, "DialogBootInit"),
            (0xFC_90D8, "ScrollItem"),
            (0xFC_8C95, "LongTextDefinition"),
            (0xFF_1C06, "PrepareNetworkEntry")
        ];

        using (Apple2gsDebugTarget target = new(new Apple2gsMachine(Apple2gsRomVersion.Rom03, rom), Apple2gsRomVersion.Rom03))
        {
            DebugInfo debug = new() { AddressMask = target.InstructionSet.AddressMask };
            target.AddSdkModules(debug, s_inputs);
            foreach ((uint address, string name) in expected)
            {
                debug.Label(target, address).Should().Be(name);
                debug.Position(target, address).Should().NotBeNull();
                debug.Label(target, address & 0xFFFF).Should().NotBe(name);
            }
        }

        using Apple2gsDebugTarget other = new(new Apple2gsMachine(Apple2gsRomVersion.Rom01, rom[^(2 * Apple2gsBus.BankSize)..]), Apple2gsRomVersion.Rom01);
        DebugInfo otherDebug = new() { AddressMask = other.InstructionSet.AddressMask };
        other.AddSdkModules(otherDebug, s_inputs);
        otherDebug.Label(other, 0xFC_6742).Should().BeNull();
    }

    private static Apple2gsToolSetSource Source(string module) =>
        Apple2gsToolSetSource.All.Single(source => source.Name == module);

    private static AssemblyResult Assemble(Apple2gsToolSetSource source) =>
        source.Assemble(Path.GetFullPath(source.SourcePath(s_inputs)), Apple2gsRomVersion.Rom03);
}
