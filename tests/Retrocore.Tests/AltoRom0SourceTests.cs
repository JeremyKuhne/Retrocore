// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using Retrocore.Cpu.Alto;

namespace Retrocore.Tests;

/// <summary>
///  The SDK's ROM0 source (<see cref="AltoSdkMicrocode"/>) builds the Alto II XM's ROM0 and constant PROMs bit for
///  bit: against committed SHA-256s always, and against the dumped files when <c>RETROCORE_ALTO_ROMS</c> names them.
/// </summary>
[TestClass]
public class AltoRom0SourceTests
{
    // The SHA-256s of the dump's eight ROM0 files and four constant files, each set in AltoProms' bit order.
    private const string Rom0Sha256 = "b0d5913d66e5107e204215e3c3628d30be6452043b9e2e4f2b23aa84a594a334";
    private const string ConstantsSha256 = "86af57550db94d05259d7c91ebb22607ff83123eae87509bf9eb9cf342ad08ae";

    private static readonly Lazy<AltoMicroassembly> s_assembly = new(AltoSdkMicrocode.AssembleRom0);

    /// <summary>
    ///  The source assembles without errors.
    /// </summary>
    [TestMethod]
    public void Rom0SourceAssembles()
    {
        s_assembly.Value.Diagnostics.Select(diagnostic => diagnostic.ToString()).Should().BeEmpty();
    }

    /// <summary>
    ///  ROM0's eight PROM images hash to the dump's.
    /// </summary>
    [TestMethod]
    public void Rom0SourceBuildsTheRom0Proms()
    {
        byte[][] chips = AltoProms.MicrocodeToProms(AltoSdkMicrocode.RomImage(s_assembly.Value));
        Sha256(chips).Should().Be(Rom0Sha256);
    }

    /// <summary>
    ///  The constant ROM's four PROM images hash to the dump's.
    /// </summary>
    [TestMethod]
    public void Rom0SourceBuildsTheConstantProms()
    {
        byte[][] chips = AltoProms.ConstantsToProms(AltoSdkMicrocode.ConstantImage(s_assembly.Value));
        Sha256(chips).Should().Be(ConstantsSha256);
    }

    /// <summary>
    ///  Each PROM image equals its dumped file.
    /// </summary>
    [TestMethod]
    public void Rom0SourceMatchesTheDumpedFiles()
    {
        string directory = AltoPromsTests.RomDirectory();
        Compare(AltoProms.MicrocodeToProms(AltoSdkMicrocode.RomImage(s_assembly.Value)), AltoProms.Rom0Files);
        Compare(AltoProms.ConstantsToProms(AltoSdkMicrocode.ConstantImage(s_assembly.Value)), AltoProms.ConstantFiles);

        void Compare(byte[][] chips, IReadOnlyList<string> files)
        {
            for (int i = 0; i < files.Count; i++)
            {
                chips[i].Should().Equal(File.ReadAllBytes(Path.Join(directory, files[i])), files[i]);
            }
        }
    }

    /// <summary>
    ///  A source the SDK doesn't have reads as <see langword="null"/>.
    /// </summary>
    [TestMethod]
    public void MissingSourceReadsAsNull()
    {
        AltoSdkMicrocode.ReadSource("Missing.mu").Should().BeNull();
        AltoSdkMicrocode.ReadSource(AltoSdkMicrocode.Rom0Source).Should().StartWith(";");
    }

    private static string Sha256(byte[][] chips) =>
        Convert.ToHexStringLower(SHA256.HashData(chips.SelectMany(chip => chip).ToArray()));
}
