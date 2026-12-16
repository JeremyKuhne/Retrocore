// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using System.Text.Json.Nodes;
using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Coleco;

namespace Retrocore.Tests;

/// <summary>
///  The SDK's OS7 source assembles to the NTSC OS7 ROM, the ColecoVision's and the Adam's, its EOS source to the first
///  half of the Adam's EOS chip, and the debugger shows them where the machine runs those ROMs.
/// </summary>
/// <remarks>
///  <para>
///   The dump is in <c>RETROCORE_COLECO_ROMS</c> (MAME's sets unzipped by set); the tests that need it are
///   inconclusive without it.
///  </para>
/// </remarks>
[TestClass]
public sealed class ColecoRomSourceTests
{
    private const string Os7Hash = "990BF1956F10207D8781B619EB74F89B00D921C8D45C95C334C16C8CCECA09AD";

    private const string EosHash = "CD012DB8816FCEBF0790FBC30F16D003ECD9CCFEA844451C04B4A78C631CCED3";

    private static string Inputs => Path.Join(AppContext.BaseDirectory, "Inputs", "Coleco");

    /// <summary>
    ///  OS7's source assembles to the ROM's 8K.
    /// </summary>
    [TestMethod]
    public void Os7SourceMatchesTheRom()
    {
        AssemblyResult result = ColecoSdkModules.AssembleOs7(Path.Join(Inputs, ColecoSdkModules.Os7Source));
        result.Sections[0].Bytes.Length.Should().Be(ColecoRoms.Os7Size);
        Convert.ToHexString(SHA256.HashData(result.Sections[0].Bytes.Span)).Should().Be(Os7Hash);
    }

    /// <summary>
    ///  EOS's source assembles to 8K at $E000, where SmartWriter copies it.
    /// </summary>
    [TestMethod]
    public void EosSourceMatchesTheRom()
    {
        AssemblyResult result = ColecoSdkModules.AssembleEos(Path.Join(Inputs, ColecoSdkModules.EosSource));
        result.Sections[0].Origin.Should().Be(ColecoSdkModules.EosOrigin);
        result.Sections[0].Bytes.Length.Should().Be(ColecoSdkModules.EosSize);
        Convert.ToHexString(SHA256.HashData(result.Sections[0].Bytes.Span)).Should().Be(EosHash);
    }

    /// <summary>
    ///  With the dump present, EOS's source is byte for byte the first half of its chip.
    /// </summary>
    [TestMethod]
    public void EosSourceMatchesTheDump()
    {
        string dump = Path.Join("adam", "eos 6 rev 57 08dd.u22");
        string? path = ColecoMameTraces.Directory is { } directory ? Path.Join(directory, dump) : null;
        if (path is null || !File.Exists(path))
        {
            Assert.Inconclusive($"Set RETROCORE_COLECO_ROMS to a folder with MAME's sets unzipped ({dump}).");
        }

        AssemblyResult result = ColecoSdkModules.AssembleEos(Path.Join(Inputs, ColecoSdkModules.EosSource));
        ReadOnlySpan<byte> built = result.Sections[0].Bytes.Span;
        ReadOnlySpan<byte> chip = File.ReadAllBytes(path).AsSpan(0, ColecoSdkModules.EosSize);
        built.CommonPrefixLength(chip).Should().Be(chip.Length, "the source should assemble to EOS's first half");
        built.Length.Should().Be(chip.Length);
    }

    /// <summary>
    ///  With <c>roms: sdk</c> the ColecoVision runs the SDK's build of OS7, says so, and the debugger shows its source.
    /// </summary>
    [TestMethod]
    public void SdkBuildRunsAndShowsItsSource()
    {
        using ColecoDebugTarget target = ColecoDebugTarget.Launch(new()
        {
            ["roms"] = "sdk",
            ["controllers"] = false
        });

        target.Hardware().Single(row => row.Id == "rom").Value.Should().Be("OS7 (8K), from the SDK's source");
        target.Machine.Bus.Os7.ToArray().Should().Equal(
            ColecoSdkModules.AssembleOs7(Path.Join(Inputs, ColecoSdkModules.Os7Source)).Sections[0].Bytes.ToArray());

        DebugInfo debug = new();
        target.AddSdkModules(debug, directory: null);
        debug.Modules.Count.Should().Be(1);
    }

    /// <summary>
    ///  With the dump present, the source is byte for byte the chip, the ColecoVision's and the Adam's alike.
    /// </summary>
    [TestMethod]
    public void Os7SourceMatchesTheDumps()
    {
        ReadOnlySpan<byte> built = ColecoSdkModules.AssembleOs7(Path.Join(Inputs, ColecoSdkModules.Os7Source))
            .Sections[0].Bytes.Span;

        string[] dumps = [Path.Join("coleco", "313_10031-4005_73108a.u2"), Path.Join("adam", "os7.u2")];
        foreach (string dump in dumps)
        {
            string? path = ColecoMameTraces.Directory is { } directory ? Path.Join(directory, dump) : null;
            if (path is null || !File.Exists(path))
            {
                Assert.Inconclusive($"Set RETROCORE_COLECO_ROMS to a folder with MAME's sets unzipped ({dump}).");
            }

            byte[] chip = File.ReadAllBytes(path);
            built.CommonPrefixLength(chip).Should().Be(chip.Length, $"the source should assemble to {dump}");
            built.Length.Should().Be(chip.Length);
        }
    }

    /// <summary>
    ///  The debugger adds OS7's source for the ROM it assembles to, on both machines, and not for another; on the Adam
    ///  EOS's source too.
    /// </summary>
    [TestMethod]
    public void DebuggerShowsTheSources()
    {
        string directory = ColecoMameTraces.Directory ?? "";
        if (!File.Exists(Path.Join(directory, "coleco", "313_10031-4005_73108a.u2"))
            || !File.Exists(Path.Join(directory, "adam", "os7.u2"))
            || !File.Exists(Path.Join(directory, "adam_kb", "keyboard.u2")))
        {
            Assert.Inconclusive(
                "Set RETROCORE_COLECO_ROMS to a folder with MAME's coleco, adam and adam_kb sets unzipped.");
        }

        using (ColecoDebugTarget coleco = ColecoDebugTarget.Launch(Args(directory)))
        {
            Modules(coleco).Should().Be(1);
        }

        using (AdamDebugTarget adam = AdamDebugTarget.Launch(Args(directory)))
        {
            Modules(adam).Should().Be(2);

            // EOS's source applies where SmartWriter has copied EOS to RAM, at EOS_START ($F832).
            DebugInfo debug = new();
            adam.AddSdkModules(debug, Inputs);
            debug.Modules[1].Position(adam, 0xF832).Should().BeNull("EOS isn't in RAM yet");
            adam.Machine.Run(ColecoTiming.ClockHertz / 10);
            debug.Modules[1].Position(adam, 0xF832).Should().NotBeNull("SmartWriter has copied EOS to RAM");
        }

        string folder = Directory.CreateTempSubdirectory("retrocore-os7").FullName;
        try
        {
            byte[] changed = File.ReadAllBytes(Path.Join(directory, "coleco", "313_10031-4005_73108a.u2"));
            changed[^1] ^= 0xFF;
            File.WriteAllBytes(Path.Join(folder, "313_10031-4005_73108a.u2"), changed);
            using ColecoDebugTarget other = ColecoDebugTarget.Launch(Args(folder));
            Modules(other).Should().Be(0, "the source is not that ROM's");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        static JsonObject Args(string folder) => new()
        {
            ["romDirectory"] = folder,
            ["controllers"] = false
        };

        static int Modules(IDebugTarget target)
        {
            DebugInfo debug = new();
            target.AddSdkModules(debug, Inputs);
            return debug.Modules.Count;
        }
    }
}
