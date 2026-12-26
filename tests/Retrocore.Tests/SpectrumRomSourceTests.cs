// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using System.Text.Json.Nodes;
using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Spectrum;

namespace Retrocore.Tests;

/// <summary>
///  The SDK's Spectrum source assembles to the 48K's ROM, and the debugger shows it where the machine runs that ROM.
/// </summary>
/// <remarks>
///  <para>
///   The dump is in <c>RETROCORE_SPECTRUM_ROMS</c> (<see cref="SpectrumMameTraces"/>); the test that compares it is inconclusive
///   without it.
///  </para>
/// </remarks>
[TestClass]
public sealed class SpectrumRomSourceTests
{
    private const string Hash = "D55DAA439B673B0E3F5897F99AC37ECB45F974D1862B4DADB85DEC34AF99CB42";

    private static string Inputs => Path.Join(AppContext.BaseDirectory, "Inputs", "Spectrum");

    private static AssemblyResult Assemble() => SpectrumSdkModules.Assemble(Path.Join(Inputs, SpectrumSdkModules.Source));

    /// <summary>
    ///  The source assembles to the ROM's 16K.
    /// </summary>
    [TestMethod]
    public void SourceMatchesTheRom()
    {
        AssemblySection section = Assemble().Sections[0];
        section.Origin.Should().Be(0);
        section.Bytes.Length.Should().Be(SpectrumRoms.RomSize);
        Convert.ToHexString(SHA256.HashData(section.Bytes.Span)).Should().Be(Hash);
    }

    /// <summary>
    ///  With the dump present, the source is byte for byte the ROM, or the first address that differs is named.
    /// </summary>
    [TestMethod]
    public void SourceMatchesTheDump()
    {
        ReadOnlySpan<byte> dump = SpectrumMameTraces.LoadRomsOrSkip().Roms[0].Span;
        Assemble().Sections[0].Bytes.Span.CommonPrefixLength(dump).Should().Be(dump.Length, "the source is the ROM's");
    }

    /// <summary>
    ///  A launch with <c>roms: sdk</c> runs the source's build, whose lines the debugger maps in the ROM; a machine with
    ///  another ROM, and a 128, whose BASIC differs, don't get the source.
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

        using (SpectrumDebugTarget target = SpectrumDebugTarget.Launch(launch))
        {
            DebugInfo debug = new();
            target.AddSdkModules(debug, Inputs);
            debug.Modules.Should().ContainSingle();
            DebugPosition? statement = debug.Modules[0].Position(target, 0x1CF0);
            Path.GetFileName(statement?.Chain[0].Path).Should().Be("Statements.asm");
            target.Boot(2);
            debug.Modules[0].Position(target, 0x5CF0).Should().BeNull("that is RAM");
        }

        launch["model"] = "128k";
        SpectrumDebugTarget.MissingRoms(launch).Should().Contain("zx128_1.rom");

        string folder = Directory.CreateTempSubdirectory("retrocore-spectrum").FullName;
        try
        {
            File.WriteAllBytes(Path.Join(folder, "spectrum.rom"), new byte[SpectrumRoms.RomSize]);
            using SpectrumDebugTarget other = SpectrumDebugTarget.Launch(new()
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
