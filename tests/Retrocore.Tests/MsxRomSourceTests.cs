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
///  The SDK's MSX source assembles to the ROMs of the SVI-728 and the CX5M, and the debugger shows it where the machine
///  runs one of them.
/// </summary>
/// <remarks>
///  <para>
///   The dumps are in <c>RETROCORE_MSX_ROMS</c> (<see cref="MsxMameTraces"/>); the test that compares them is
///   inconclusive without them.
///  </para>
/// </remarks>
[TestClass]
public sealed class MsxRomSourceTests
{
    private static string Inputs => Path.Join(AppContext.BaseDirectory, "Inputs", "Msx");

    private static AssemblyResult Assemble(MsxModel model, bool pal) =>
        MsxSdkModules.Assemble(Path.Join(Inputs, MsxSdkModules.Source), model, pal);

    /// <summary>
    ///  The source assembles to each ROM's 32K: the SVI-728's, the CX5MU's and the CX5M's.
    /// </summary>
    /// <param name="model">The computer.</param>
    /// <param name="pal">Whether it is the PAL one.</param>
    /// <param name="hash">The ROM's SHA-256.</param>
    [TestMethod]
    [DataRow(MsxModel.Svi728, false, "5F3A500F92C2A13FF7CE17F893B110065BD0CABF11AC283C9ACB63E06E2BD008")]
    [DataRow(MsxModel.Cx5m, false, "1C2F4719ADD50AEC8D9173AE638D1D3854671D91FD06514C4B9F7E04FE1043D8")]
    [DataRow(MsxModel.Cx5m, true, "EFB1547EB341B36526243F506D57E651F06C91F45778CC0C0C189A31EAA8BA85")]
    public void SourceMatchesTheRom(MsxModel model, bool pal, string hash)
    {
        AssemblySection section = Assemble(model, pal).Sections[0];
        section.Origin.Should().Be(0);
        section.Bytes.Length.Should().Be(MsxRoms.BiosSize);
        Convert.ToHexString(SHA256.HashData(section.Bytes.Span)).Should().Be(hash);
    }

    /// <summary>
    ///  With the dumps present, the source is byte for byte the ROM, or the first address that differs is named.
    /// </summary>
    /// <param name="model">The computer.</param>
    /// <param name="pal">Whether it is the PAL one.</param>
    /// <param name="set">MAME's set.</param>
    /// <param name="file">The ROM's file in it.</param>
    [TestMethod]
    [DataRow(MsxModel.Svi728, false, "svi728", "728bios.rom")]
    [DataRow(MsxModel.Cx5m, false, "cx5mu", "ym2301-23907.tmm23256p-2011")]
    [DataRow(MsxModel.Cx5m, true, "yis503f", "yis503f.rom")]
    public void SourceMatchesTheDump(MsxModel model, bool pal, string set, string file)
    {
        string? directory = Environment.GetEnvironmentVariable("RETROCORE_MSX_ROMS");
        string? path = directory is null ? null : Path.Join(directory, set, file);
        if (!File.Exists(path))
        {
            Assert.Inconclusive($"Set RETROCORE_MSX_ROMS to a folder with MAME's {set} set unzipped.");
        }

        byte[] dump = File.ReadAllBytes(path);
        Assemble(model, pal).Sections[0].Bytes.Span.CommonPrefixLength(dump).Should().Be(
            dump.Length,
            "the source is the ROM's");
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
