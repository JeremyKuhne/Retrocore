// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Zx81;

namespace Retrocore.Tests;

/// <summary>
///  The SDK's ZX80 source assembles to the ROM, and its ZX81 source to each version of that ROM, and the debugger shows
///  them where the machine runs one.
/// </summary>
/// <remarks>
///  <para>
///   The dumps are in <c>RETROCORE_ZX81_ROMS</c> (<see cref="Zx81MameTraces"/>); the tests that compare them are
///   inconclusive without them.
///  </para>
/// </remarks>
[TestClass]
public sealed class Zx81RomSourceTests
{
    private static string Inputs => Path.Join(AppContext.BaseDirectory, "Inputs", "Zx81");

    /// <summary>
    ///  The source assembles to each version's 8K.
    /// </summary>
    /// <param name="version">The version.</param>
    /// <param name="hash">The ROM's SHA-256.</param>
    [TestMethod]
    [DataRow(1, "DAE1906D2EF01ACB3FFFD0994B0CD5D551B5B354AE6BEDE0F16C6FB4EE2A2177")]
    [DataRow(2, "14AD84F4243EFCD41587FF46AB932D11087043E8D455A1ED2A227B9657828DFA")]
    [DataRow(3, "EADCBFF4479CD88013286EF3111312333112FCD8895C23138BC2D1CA495269F8")]
    [DataRow(4, "427A70CD996262AF5AABC24AFE0DE75B89237BF561364387CA8FE2D7F4828156")]
    public void SourceMatchesTheRom(int version, string hash)
    {
        AssemblySection section = Assemble(version).Sections[0];
        section.Origin.Should().Be(0);
        section.Bytes.Length.Should().Be(Zx81Roms.Zx81Size);
        Convert.ToHexString(SHA256.HashData(section.Bytes.Span)).Should().Be(hash);
    }

    /// <summary>
    ///  The ZX80's source assembles to its 4K.
    /// </summary>
    [TestMethod]
    public void Zx80SourceMatchesTheRom()
    {
        AssemblySection section = AssembleZx80().Sections[0];
        section.Origin.Should().Be(0);
        section.Bytes.Length.Should().Be(Zx81Roms.Zx80Size);
        Convert.ToHexString(SHA256.HashData(section.Bytes.Span))
            .Should().Be("9374711CB6A5FD53C1C98D1D20ECB444D01D621A322F3D066EF216D515AC5161");
    }

    /// <summary>
    ///  With the dump present, the ZX80's source is byte for byte the ROM, or the first address that differs is named.
    /// </summary>
    [TestMethod]
    public void Zx80SourceMatchesTheDump() =>
        AssembleZx80().Sections[0].Bytes.Span
            .CommonPrefixLength(Zx81MameTraces.LoadRomsOrSkip(Zx81Model.Zx80).Rom.Span)
            .Should().Be(Zx81Roms.Zx80Size, "the source is the ROM's");

    /// <summary>
    ///  With the dumps present, the source is byte for byte the ROM, or the first address that differs is named.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="rom">The ROM's file.</param>
    /// <param name="version">The version.</param>
    [TestMethod]
    [DataRow(Zx81Model.Zx81, "zx81.rom", 1)]
    [DataRow(Zx81Model.Zx81, "zx81a.rom", 2)]
    [DataRow(Zx81Model.Ts1000, "zx81a.rom", 2)]
    [DataRow(Zx81Model.Zx81, "zx81b.rom", 3)]
    [DataRow(Zx81Model.Ts1500, "d2364c_649.u2", 4)]
    public void SourceMatchesTheDump(Zx81Model model, string rom, int version) =>
        Assemble(version).Sections[0].Bytes.Span
            .CommonPrefixLength(Zx81MameTraces.LoadRomsOrSkip(model, rom).Rom.Span)
            .Should().Be(Zx81Roms.Zx81Size, "the source is the ROM's");

    /// <summary>
    ///  A launch with <c>roms: sdk</c> runs the source's build of the model's ROM, whose lines the debugger maps in the
    ///  ROM, and BASIC starts.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="version">The version of its ROM, or null for the ZX80's.</param>
    [TestMethod]
    [DataRow("zx80", null)]
    [DataRow("zx81", 3)]
    [DataRow("ts1000", 2)]
    [DataRow("ts1500", 4)]
    public void TheDebuggerShowsTheSource(string model, int? version)
    {
        using Zx81DebugTarget target = Zx81DebugTarget.Launch(new()
        {
            ["model"] = model,
            ["roms"] = "sdk",
            ["sdkRoms"] = Inputs
        });

        AssemblyResult source = version is { } number ? Assemble(number) : AssembleZx80();
        target.Machine.Bus.Rom.SequenceEqual(source.Sections[0].Bytes.Span).Should().BeTrue();
        DebugInfo debug = new();
        target.AddSdkModules(debug, Inputs);
        debug.Modules.Should().ContainSingle();
        DebugPosition? picture = debug.Modules[0].Position(target, version is null ? 0x013Cu : 0x0066u);
        Path.GetFileName(picture?.Chain[0].Path).Should().Be(version is null ? "Display.asm" : "Nmi.asm");
        target.Boot(5);
        debug.Modules[0].Position(target, 0x4066).Should().BeNull("that is RAM");
        Zx81DebugTargetTests.Text(target).Should().EndWith("K", "BASIC waits for a line");
    }

    /// <summary>
    ///  An older ROM in a ZX81 gets the source as its own version, and one that is none of them doesn't get it.
    /// </summary>
    [TestMethod]
    public void OtherRomsGetTheirOwnSource()
    {
        DebugInfo first = new();
        Zx81SdkModules.Add(first, Inputs, new(Zx81Model.Zx81, Zx81SdkModules.Build(Inputs, 1)));
        first.Modules.Should().ContainSingle("the first version is the source's too");

        DebugInfo other = new();
        Zx81SdkModules.Add(other, Inputs, new(Zx81Model.Zx81, new(new byte[Zx81Roms.Zx81Size])));
        Zx81SdkModules.Add(other, Inputs, new(Zx81Model.Zx80, new(new byte[Zx81Roms.Zx80Size])));
        other.Modules.Should().BeEmpty("the source is not those ROMs'");
    }

    private static AssemblyResult AssembleZx80() =>
        Zx81SdkModules.AssembleZx80(Path.Join(Inputs, Zx81SdkModules.Zx80Source));

    private static AssemblyResult Assemble(int version) =>
        Zx81SdkModules.Assemble(Path.Join(Inputs, Zx81SdkModules.Source), version);
}
