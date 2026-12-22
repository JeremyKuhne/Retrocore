// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Debug.Language;
using Retrocore.Documentation;
using Retrocore.Hosting;
using Retrocore.Machines.Atari;
using System.Security.Cryptography;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the SDK's native source for the XL's and XE's OS, <c>OsXl.asm</c>.
/// </summary>
/// <remarks>
///  <para>
///   A digest pins each build, so no ROM is needed. With the dumps (MAME's <c>a600xl</c>, <c>a800xl</c>,
///   <c>a800xe</c> and <c>a1200xl</c> sets, beside <c>a800</c>'s folder), the builds also compare byte for byte, which names the first difference.
///   <c>RETROCORE_ATARI_XL_OS_SOURCE</c> points the tests at another copy of the source. <see cref="AtariXlTests"/> runs
///   the machines on the builds where there are no dumps.
///  </para>
/// </remarks>
[TestClass]
public sealed class AtariXlOsSourceTests
{
    private const int Origin = AtariSdkModules.XlOsOrigin;

    /// <summary>
    ///  Each build assembles without diagnostics to its 16K, whose SHA-256 is that of its chip.
    /// </summary>
    /// <param name="version">The build's <c>VERSION</c>.</param>
    /// <param name="hash">The chip's SHA-256.</param>
    [TestMethod]
    [DataRow(AtariSdkModules.Os600XL, "01FD400F0CB80EB786A219BC637FF7E99B0B227C1CEE1C5E3C7BF2AF7A994A11")]
    [DataRow(AtariSdkModules.Os800XL, "A77050B2D81DB2D11EAA3DBAFD8EC2531B478ABCC3BCC4B0D846B634E885EDB1")]
    [DataRow(AtariSdkModules.Os800XE, "942B8038A8B88F4914BD624CE107835058DDAA7C85CE9D431C667E5813FF4FFB")]
    [DataRow(AtariSdkModules.Os1200XLFirst, "A904CE4B3AA61A0DD32F6BC2350FC3FFB8A98F4FB3C94D37C9DFAA346C62844A")]
    [DataRow(AtariSdkModules.Os1200XL, "FD56422E23F3CB99B5F732A1963FB1518C90B982FAD3E68E2411D550440BEA0D")]
    public void BuildMatchesItsDigest(int version, string hash)
    {
        AssemblyResult result = Assemble(version);
        result.Diagnostics.Should().BeEmpty();
        ReadOnlySpan<byte> bytes = result.Sections[0].Bytes.Span;
        bytes.Length.Should().Be(AtariRoms.XlSize);
        Convert.ToHexString(SHA256.HashData(bytes)).Should().Be(hash);
        AtariSdkModules.XlOsVersionOf(bytes).Should().Be(version);
    }

    /// <summary>
    ///  With the dumps, each build compares byte for byte.
    /// </summary>
    /// <param name="version">The build's <c>VERSION</c>.</param>
    /// <param name="set">The MAME set's folder, beside <c>a800</c>.</param>
    /// <param name="files">The chips, by address.</param>
    [TestMethod]
    [DataRow(AtariSdkModules.Os600XL, "a600xl", "co62024.rom")]
    [DataRow(AtariSdkModules.Os800XL, "a800xl", "co61598b.rom")]
    [DataRow(AtariSdkModules.Os800XE, "a800xe", "c300717.rom")]
    [DataRow(AtariSdkModules.Os1200XLFirst, "a1200xl", "co60616a.rom", "co60617a.rom")]
    [DataRow(AtariSdkModules.Os1200XL, "a1200xl", "co60616b.rom", "co60617b.rom")]
    public void BuildMatchesTheDump(int version, string set, params string[] files)
    {
        string folder = Path.Join(Path.GetDirectoryName(AtariMachineTests.RomDirectory), set);
        List<byte> dump = [];
        foreach (string file in files)
        {
            string path = Path.Join(folder, file);
            if (!File.Exists(path)) { Assert.Inconclusive($"The OS chip {path} is missing."); }
            dump.AddRange(File.ReadAllBytes(path));
        }

        ReadOnlySpan<byte> actual = Assemble(version).Sections[0].Bytes.Span;
        int first = actual.CommonPrefixLength(dump.ToArray());
        first.Should().Be(AtariRoms.XlSize, $"the first difference is at ${Origin + first:X4}");
    }

    /// <summary>
    ///  Each half's checksum in the ROM, which the start-up tests, is the sum of the bytes it covers.
    /// </summary>
    /// <param name="version">The build's <c>VERSION</c>.</param>
    [TestMethod]
    [DataRow(AtariSdkModules.Os600XL)]
    [DataRow(AtariSdkModules.Os800XL)]
    [DataRow(AtariSdkModules.Os800XE)]
    [DataRow(AtariSdkModules.Os1200XLFirst)]
    [DataRow(AtariSdkModules.Os1200XL)]
    public void ChecksumsAreRight(int version)
    {
        ReadOnlySpan<byte> rom = Assemble(version).Sections[0].Bytes.Span;
        (Word(rom, 0x0000), Word(rom, 0x3FF8)).Should().Be(
            (Sum(rom[0x0002..0x2000]), (ushort)(Sum(rom[0x2000..0x3FF8]) + Sum(rom[0x3FFA..]))));

        static ushort Word(ReadOnlySpan<byte> bytes, int at) => (ushort)(bytes[at] | (bytes[at + 1] << 8));

        static ushort Sum(ReadOnlySpan<byte> bytes)
        {
            int sum = 0;
            foreach (byte value in bytes) { sum += value; }
            return (ushort)sum;
        }
    }

    /// <summary>
    ///  The source, its parts and its equates pass the documentation lint, by default as the editor runs it and in each
    ///  build.
    /// </summary>
    /// <param name="version">The build's <c>VERSION</c>, or 0 for the default.</param>
    [TestMethod]
    [DataRow(0)]
    [DataRow(AtariSdkModules.Os600XL)]
    [DataRow(AtariSdkModules.Os800XE)]
    [DataRow(AtariSdkModules.Os1200XLFirst)]
    [DataRow(AtariSdkModules.Os1200XL)]
    public void OsDocumentationIsClean(int version)
    {
        // VERSION goes on a line before the root's default, so its problems' lines after that are one more.
        string root = Path.GetFullPath(SourcePath());
        SourceAnalysis analysis = SourceAnalysis.Assemble(
            root,
            path => version != 0 && Path.GetFullPath(path) == root
                ? File.ReadAllText(root).Replace(".ifndef VERSION", $"VERSION = {version}\n.ifndef VERSION", StringComparison.Ordinal)
                : null);

        DocumentationResolver resolver = new(
            analysis.Documentation,
            [],
            isDirective: name => DirectiveDocs.Describe(name) is not null,
            isInstruction: InstructionDocs.IsMnemonic);

        List<string> problems = [.. resolver.Check()
            .Select(problem => $"{Path.GetFileName(problem.Path)}:{problem.Line + 1}: {problem.Message}")
            .Order()];

        problems.Should().BeEmpty($"the lint found:{Environment.NewLine}{string.Join(Environment.NewLine, problems)}");
    }

    /// <summary>
    ///  Each of <c>OsEntries.asm</c>'s and <c>FloatingPointEntries.asm</c>'s equates has the address of the XL OS's label
    ///  of the same name too, so a program that uses them runs on both.
    /// </summary>
    /// <param name="version">The build's <c>VERSION</c>.</param>
    /// <param name="file">The entry file.</param>
    [TestMethod]
    [DataRow(AtariSdkModules.Os600XL, "OsEntries.asm")]
    [DataRow(AtariSdkModules.Os800XL, "OsEntries.asm")]
    [DataRow(AtariSdkModules.Os800XE, "OsEntries.asm")]
    [DataRow(AtariSdkModules.Os1200XLFirst, "OsEntries.asm")]
    [DataRow(AtariSdkModules.Os1200XL, "OsEntries.asm")]
    [DataRow(AtariSdkModules.Os600XL, "FloatingPointEntries.asm")]
    [DataRow(AtariSdkModules.Os800XL, "FloatingPointEntries.asm")]
    [DataRow(AtariSdkModules.Os800XE, "FloatingPointEntries.asm")]
    [DataRow(AtariSdkModules.Os1200XLFirst, "FloatingPointEntries.asm")]
    [DataRow(AtariSdkModules.Os1200XL, "FloatingPointEntries.asm")]
    public void EntriesMatchTheSource(int version, string file)
    {
        string entries = Path.Join(Path.GetDirectoryName(SourcePath()), file);
        AtariOsSourceTests.EntryMismatches(entries, Assemble(version).Symbols).Should().BeEmpty();
    }

    /// <summary>
    ///  Assembles the XL's OS from the SDK's source.
    /// </summary>
    /// <param name="version">The build's <c>VERSION</c>.</param>
    /// <returns>The assembly, its one section the OS's 16K.</returns>
    private static AssemblyResult Assemble(int version) =>
        AtariSdkModules.AssembleXlOs(Path.GetDirectoryName(SourcePath()) ?? "", version);

    // RETROCORE_ATARI_XL_OS_SOURCE, otherwise the repository's.
    private static string SourcePath()
    {
        string? overridden = Environment.GetEnvironmentVariable("RETROCORE_ATARI_XL_OS_SOURCE");
        if (!string.IsNullOrEmpty(overridden)) { return Path.GetFullPath(overridden); }

        string? root = AppContext.BaseDirectory.TrimEnd(Path.DirectorySeparatorChar);
        while (root is not null && !File.Exists(Path.Join(root, "Retrocore.slnx")))
        {
            root = Path.GetDirectoryName(root);
        }

        if (root is null) { Assert.Inconclusive("OsXl.asm is not in the repository."); }

        return Path.GetFullPath(Path.Join(root, "src", "Retrocore.Machines.Atari", "Roms", "OsXl.asm"));
    }
}
