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
///   A digest pins each build, so no dump is needed. With the dumps in <c>RETROCORE_LISA_ROMS</c>, in MAME's sets'
///   folders (and Sun Remarketing's ROM in <c>sun800k</c>), each build also compares byte for byte, which names the
///   first difference.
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
    /// <param name="expectedHash">The SHA-256 of the dump.</param>
    [TestMethod]
    [DataRow("VideoStateProm.asm", LisaVideo.StatePromSize, "C019F02A9AAAEB58ED55003D7FB35037DDAE126F5318AE8689381FD57C31FEDD")]
    [DataRow("FloppyStateProm.asm", LisaFloppyController.StatePromSize, "3159EC9BC298ED8D724ECD3A349267CABD88F9761AA8A1DE87670A7424C9D1D0")]
    [DataRow("FloppyRom.asm", LisaFloppyController.RomSize, "F7E6B15F7CA95DDEFDE8FC0854C84734802916F9BFFF1ED420A4F9A2BF106DC4")]
    [DataRow("SunFloppyRom.asm", LisaFloppyController.RomSize, "7B33BF26CC03143D9BE6233B090B4808909024DCC5046C72DB9350B1A2C8F706")]
    [DataRow("CopRom.asm", LisaCops.RomSize, "7F110562335625AE36D2CB4E1B9564F564EED9D2B169A2CDA8DB8A5B7ABEA034")]
    public void SourceMatchesItsDigest(string file, int size, string expectedHash)
    {
        AssemblyResult result = LisaDebugTarget.AssembleChip(SourcePath(file), Origin(file), size);
        result.Diagnostics.Select(d => $"{d.Location?.Path}({d.Location?.Line}): {d.Message}").Should().BeEmpty();
        ReadOnlySpan<byte> bytes = result.Sections[0].Bytes.Span;
        bytes.Length.Should().Be(size);
        Convert.ToHexString(SHA256.HashData(bytes)).Should().Be(expectedHash);
    }

    /// <summary>
    ///  With the dump, each source compares byte for byte.
    /// </summary>
    /// <param name="file">The source.</param>
    /// <param name="size">The chip's size.</param>
    /// <param name="set">The folder holding the dump: MAME's set, or <c>sun800k</c>.</param>
    /// <param name="chip">The dump's name in the set.</param>
    [TestMethod]
    [DataRow("VideoStateProm.asm", LisaVideo.StatePromSize, "lisavideo", "341-0229-a.rom")]
    [DataRow("FloppyStateProm.asm", LisaFloppyController.StatePromSize, "lisa2", "341-0172-a")]
    [DataRow("FloppyRom.asm", LisaFloppyController.RomSize, "lisa2fdc", "341-0290-b")]
    [DataRow("SunFloppyRom.asm", LisaFloppyController.RomSize, "sun800k", "341-8003-b")]
    [DataRow("CopRom.asm", LisaCops.RomSize, "lisa2", "341-0064a.u9f")]
    public void SourceMatchesTheDump(string file, int size, string set, string chip)
    {
        byte[] expected = LisaVideoProms.Load(set, chip);
        ReadOnlySpan<byte> actual = LisaDebugTarget.AssembleChip(SourcePath(file), Origin(file), size).Sections[0].Bytes.Span;
        int first = actual.CommonPrefixLength(expected);
        first.Should().Be(expected.Length, $"the first difference is at ${Origin(file) + first:X4}");
    }

    // Where a chip's first byte is: the floppy disk controller's ROM is at $1000 in its 6504's space, the PROMs at 0.
    private static int Origin(string file) => file.EndsWith("FloppyRom.asm", StringComparison.Ordinal) ? 0x1000 : 0;

    // The test inputs' copy of a source.
    private static string SourcePath(string file)
    {
        string path = Path.Join(AppContext.BaseDirectory, "Inputs", "Lisa", file);
        if (!File.Exists(path)) { Assert.Inconclusive($"{file} is not in the test inputs."); }
        return Path.GetFullPath(path);
    }
}
