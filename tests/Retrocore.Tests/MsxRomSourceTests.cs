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
///  The SDK's MSX source assembles to the SVI-728's ROM, and the debugger shows it where the machine runs that ROM.
/// </summary>
/// <remarks>
///  <para>
///   The dump is in <c>RETROCORE_MSX_ROMS</c> (<see cref="MsxMameTraces"/>); the test that compares it is inconclusive
///   without it.
///  </para>
/// </remarks>
[TestClass]
public sealed class MsxRomSourceTests
{
    private const string Hash = "5F3A500F92C2A13FF7CE17F893B110065BD0CABF11AC283C9ACB63E06E2BD008";

    private static string Inputs => Path.Join(AppContext.BaseDirectory, "Inputs", "Msx");

    private static AssemblyResult Assemble() => MsxSdkModules.Assemble(Path.Join(Inputs, MsxSdkModules.Source));

    /// <summary>
    ///  The source assembles to the ROM's 32K.
    /// </summary>
    [TestMethod]
    public void SourceMatchesTheRom()
    {
        AssemblySection section = Assemble().Sections[0];
        section.Origin.Should().Be(0);
        section.Bytes.Length.Should().Be(MsxRoms.BiosSize);
        Convert.ToHexString(SHA256.HashData(section.Bytes.Span)).Should().Be(Hash);
    }

    /// <summary>
    ///  With the dump present, the source is byte for byte the ROM, or the first address that differs is named.
    /// </summary>
    [TestMethod]
    public void SourceMatchesTheDump()
    {
        ReadOnlySpan<byte> dump = MsxMameTraces.LoadRomsOrSkip().Bios.Span;
        Assemble().Sections[0].Bytes.Span.CommonPrefixLength(dump).Should().Be(dump.Length, "the source is the ROM's");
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
