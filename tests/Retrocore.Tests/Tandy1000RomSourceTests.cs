// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using System.Text.Json.Nodes;
using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Tandy1000;

namespace Retrocore.Tests;

/// <summary>
///  The SDK's Tandy 1000 and 1000 SX sources assemble to their ROMs, and the debugger shows the BIOS's and the hard disk
///  card's where the machine runs them.
/// </summary>
/// <remarks>
///  <para>
///   The dumps are in <c>RETROCORE_TANDY1000_ROMS</c>; the tests that compare them are inconclusive without it.
///  </para>
/// </remarks>
[TestClass]
public sealed class Tandy1000RomSourceTests
{
    private static string Inputs => Path.Join(AppContext.BaseDirectory, "Inputs", "Tandy1000");

    /// <summary>
    ///  Each version of the BIOS builds its whole chip: the 1000's of 64K and the SX's of 32K.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="hash">The ROM's SHA-256.</param>
    [TestMethod]
    [DataRow(Tandy1000Model.Tandy1000, "84E8239770B0350D85C6D70DC5462D1D5C214FD7F6FC2949147EC4C5770D79E9")]
    [DataRow(Tandy1000Model.Tandy1000Sx, "4EFE075DCED3E39616327A0E61B2C59CC48F9D1C0AC2E1EF236BB7CB9F070F46")]
    public void TheBiosMatchesItsRom(Tandy1000Model model, string hash)
    {
        bool isSx = model == Tandy1000Model.Tandy1000Sx;
        AssemblySection section = Tandy1000SdkModules.AssembleBios(Inputs, isSx ? 2 : 1).Sections[0];
        section.Origin.Should().Be(0xF_C000);
        section.Bytes.Length.Should().Be(Tandy1000SdkModules.BiosSize);

        Hash(Tandy1000SdkModules.Build(Inputs, model, hasCard: false).Bios.Span).Should().Be(hash);
    }

    /// <summary>
    ///  The characters assemble to their ROM's 16K.
    /// </summary>
    [TestMethod]
    public void TheCharactersMatchTheirRom()
    {
        ReadOnlySpan<byte> characters = Tandy1000SdkModules.AssembleCharacters(Inputs).Sections[0].Bytes.Span;
        characters.Length.Should().Be(Tandy1000SdkModules.CharacterSize);
        Hash(characters).Should().Be("95481817E59795ADF6BC25F817CBBF96B8BC3DA7949517638A185C0AD9B5481F");
    }

    /// <summary>
    ///  With the dumps present, each source is byte for byte its ROM, or the first address that differs is named.
    /// </summary>
    /// <param name="version">The BIOS's version, or 0 for the characters.</param>
    /// <param name="name">The dump.</param>
    [TestMethod]
    [DataRow(1, "t1000/v010100.f0")]
    [DataRow(2, "t1000sx/8040328.u41")]
    [DataRow(0, "t1000/video-array.chr")]
    public void TheSourceMatchesTheDump(int version, string name)
    {
        string? folder = Environment.GetEnvironmentVariable("RETROCORE_TANDY1000_ROMS");
        if (string.IsNullOrEmpty(folder)) { Assert.Inconclusive("RETROCORE_TANDY1000_ROMS isn't set."); }
        ReadOnlySpan<byte> dump = File.ReadAllBytes(Path.Join(folder, name)).AsSpan()[^0x4000..];
        AssemblyResult built = version == 0
            ? Tandy1000SdkModules.AssembleCharacters(Inputs)
            : Tandy1000SdkModules.AssembleBios(Inputs, version);

        built.Sections[0].Bytes.Span.CommonPrefixLength(dump).Should().Be(dump.Length, "the source is the ROM's");
    }

    /// <summary>
    ///  A launch with <c>roms: sdk</c> runs the source's build, whose lines the debugger maps in the ROMs; a machine with
    ///  another BIOS doesn't get the source. The Tandy's own folder has no source for the card, whose is then the host's.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow("1000")]
    [DataRow("1000sx")]
    public void TheDebuggerShowsTheSource(string model)
    {
        JsonObject launch = new()
        {
            ["model"] = model,
            ["roms"] = "sdk",
            ["sdkRoms"] = Inputs,
            ["hardDiskCard"] = true,
            ["controllers"] = false
        };

        using (Tandy1000DebugTarget target = Tandy1000DebugTarget.Launch(launch))
        {
            DebugInfo debug = new();
            target.AddSdkModules(debug, Inputs);
            debug.Modules.Count.Should().Be(2);
            Source(debug.Modules[0], 0xF_FFF0).Should().Be("System.asm");
            Source(debug.Modules[1], 0xC_8268).Should().Be("Services.asm");
            debug.Modules[0].Position(target, 0x0_FFF0).Should().BeNull("that is RAM");

            string? Source(IDebugModule module, uint address) =>
                Path.GetFileName(module.Position(target, address)?.Chain[0].Path);
        }

        using Tandy1000DebugTarget other = Tandy1000DebugTargetTests.LaunchWith(new() { ["controllers"] = false });
        DebugInfo none = new();
        other.AddSdkModules(none, Inputs);
        none.Modules.Should().BeEmpty("the source is not that BIOS's");
    }

    /// <summary>
    ///  With a VGA the launch has the card's BIOS and its source too.
    /// </summary>
    [TestMethod]
    public void TheDebuggerShowsTheVgasSource()
    {
        using Tandy1000DebugTarget target = Tandy1000DebugTarget.Launch(new()
        {
            ["model"] = "1000sx",
            ["roms"] = "sdk",
            ["displayAdapter"] = "vga",
            ["controllers"] = false
        });

        DebugInfo debug = new();
        target.AddSdkModules(debug, directory: null);
        debug.Modules.Should().HaveCount(2);
        Path.GetFileName(debug.Modules[1].Position(target, 0xC_06E1)?.Chain[0].Path).Should().Be("VgaServices.asm");
    }

    private static string Hash(ReadOnlySpan<byte> bytes) => Convert.ToHexString(SHA256.HashData(bytes));
}
