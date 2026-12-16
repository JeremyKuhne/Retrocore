// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Lisa;
using System.Security.Cryptography;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the SDK's sources for the Lisa's chips other than the boot ROM, which
///  <see cref="LisaBootRomSourceTests"/> covers.
/// </summary>
/// <remarks>
///  <para>
///   A digest pins each build, so no dump is needed. With MAME's sets in <c>RETROCORE_LISA_ROMS</c>, each build also
///   compares byte for byte, which names the first difference.
///  </para>
/// </remarks>
[TestClass]
public sealed class LisaChipSourceTests
{
    /// <summary>
    ///  Each source assembles without diagnostics to its chip, pinned by digest.
    /// </summary>
    /// <param name="file">The source.</param>
    /// <param name="size">The chip's size.</param>
    /// <param name="expectedHash">The SHA-256 of MAME's dump.</param>
    [TestMethod]
    [DataRow("VideoStateProm.asm", LisaVideo.StatePromSize, "C019F02A9AAAEB58ED55003D7FB35037DDAE126F5318AE8689381FD57C31FEDD")]
    [DataRow("FloppyStateProm.asm", LisaFloppyController.StatePromSize, "3159EC9BC298ED8D724ECD3A349267CABD88F9761AA8A1DE87670A7424C9D1D0")]
    public void SourceMatchesItsDigest(string file, int size, string expectedHash)
    {
        AssemblyResult result = LisaDebugTarget.AssembleChip(SourcePath(file), 0, size);
        result.Diagnostics.Should().BeEmpty();
        ReadOnlySpan<byte> bytes = result.Sections[0].Bytes.Span;
        bytes.Length.Should().Be(size);
        Convert.ToHexString(SHA256.HashData(bytes)).Should().Be(expectedHash);
    }

    /// <summary>
    ///  With MAME's dump, each source compares byte for byte.
    /// </summary>
    /// <param name="file">The source.</param>
    /// <param name="size">The chip's size.</param>
    /// <param name="set">The MAME set holding the dump.</param>
    /// <param name="chip">The dump's name in the set.</param>
    [TestMethod]
    [DataRow("VideoStateProm.asm", LisaVideo.StatePromSize, "lisavideo", "341-0229-a.rom")]
    [DataRow("FloppyStateProm.asm", LisaFloppyController.StatePromSize, "lisa2fdc", "341-0172-a")]
    public void SourceMatchesTheDump(string file, int size, string set, string chip)
    {
        byte[] expected = LisaVideoProms.Load(set, chip);
        ReadOnlySpan<byte> actual = LisaDebugTarget.AssembleChip(SourcePath(file), 0, size).Sections[0].Bytes.Span;
        int first = actual.CommonPrefixLength(expected);
        first.Should().Be(expected.Length, $"the first difference is at ${first:X4}");
    }

    // The test inputs' copy of a source.
    private static string SourcePath(string file)
    {
        string path = Path.Join(AppContext.BaseDirectory, "Inputs", "Lisa", file);
        if (!File.Exists(path)) { Assert.Inconclusive($"{file} is not in the test inputs."); }
        return Path.GetFullPath(path);
    }
}
