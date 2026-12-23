// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using Retrocore.Cpu.Alto;

namespace Retrocore.Tests;

/// <summary>
///  The SDK's ROM1 source (<see cref="AltoSdkMicrocode"/>) builds the Alto II XM's ROM1 and constant PROMs bit for
///  bit: against committed SHA-256s always, and against the dumped files when <c>RETROCORE_ALTO_ROMS</c> names them.
/// </summary>
[TestClass]
public class AltoRom1SourceTests
{
    // The SHA-256s of the dump's eight ROM1 files and four constant files, each set in AltoProms' bit order.
    private const string Rom1Sha256 = "e9f51526d6fd70cec0705da7354579c197f2fc8b5a1c3f4a3943b429cbf0c5d5";
    private const string ConstantsSha256 = "86af57550db94d05259d7c91ebb22607ff83123eae87509bf9eb9cf342ad08ae";

    private static readonly Lazy<AltoMicroassembly> s_assembly = new(AltoSdkMicrocode.AssembleRom1);

    /// <summary>
    ///  The source assembles without errors.
    /// </summary>
    [TestMethod]
    public void Rom1SourceAssembles()
    {
        s_assembly.Value.Diagnostics.Select(diagnostic => diagnostic.ToString()).Should().BeEmpty();
    }

    /// <summary>
    ///  ROM1's eight PROM images hash to the dump's.
    /// </summary>
    [TestMethod]
    public void Rom1SourceBuildsTheRom1Proms()
    {
        byte[][] chips = AltoProms.MicrocodeToProms(AltoSdkMicrocode.RomImage(s_assembly.Value));
        Sha256(chips).Should().Be(Rom1Sha256);
    }

    /// <summary>
    ///  The constant ROM's four PROM images hash to the dump's.
    /// </summary>
    [TestMethod]
    public void Rom1SourceBuildsTheConstantProms()
    {
        byte[][] chips = AltoProms.ConstantsToProms(AltoSdkMicrocode.ConstantImage(s_assembly.Value));
        Sha256(chips).Should().Be(ConstantsSha256);
    }

    /// <summary>
    ///  Each PROM image equals its dumped file.
    /// </summary>
    [TestMethod]
    public void Rom1SourceMatchesTheDumpedFiles()
    {
        string directory = AltoPromsTests.RomDirectory();
        Compare(AltoProms.MicrocodeToProms(AltoSdkMicrocode.RomImage(s_assembly.Value)), AltoProms.Rom1Files);
        Compare(AltoProms.ConstantsToProms(AltoSdkMicrocode.ConstantImage(s_assembly.Value)), AltoProms.ConstantFiles);

        void Compare(byte[][] chips, IReadOnlyList<string> files)
        {
            for (int i = 0; i < files.Count; i++)
            {
                chips[i].Should().Equal(File.ReadAllBytes(Path.Join(directory, files[i])), files[i]);
            }
        }
    }

    private static string Sha256(byte[][] chips) =>
        Convert.ToHexStringLower(SHA256.HashData(chips.SelectMany(chip => chip).ToArray()));
}
