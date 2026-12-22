// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Debug.Language;
using Retrocore.Documentation;
using Retrocore.Machines.Atari;
using System.Security.Cryptography;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the SDK's native source for the 1050's firmware, <c>Atari1050.asm</c>.
/// </summary>
/// <remarks>
///  <para>
///   A digest pins each build, so no ROM is needed. With MAME's <c>atari1050</c> set beside the OS ROMs, each build
///   also compares byte for byte, which names the first difference. <c>RETROCORE_ATARI_1050_SOURCE</c> points the tests
///   at another copy of the source.
///  </para>
/// </remarks>
[TestClass]
public sealed class Atari1050SourceTests
{
    private const int Origin = 0xF000;
    private const int Size = Atari1050.RomSize;

    private const int VersionH = 8;
    private const int VersionJ = 10;
    private const int VersionK = 11;
    private const int VersionL = 12;

    /// <summary>
    ///  Each build assembles without diagnostics to its 4K, whose SHA-256 is its ROM's.
    /// </summary>
    /// <param name="version">The build's <c>VERSION</c>.</param>
    /// <param name="hash">The ROM's SHA-256.</param>
    [TestMethod]
    [DataRow(VersionL, "A4556B0EB2E3719D4E83C6286E2C2D2A2E400F804D8D1DC53295B9C6C60E2EA4")]
    [DataRow(VersionK, "B01C449440652D4A2BD5AA1F6DFFE76404344AF69E5A91B65BA5C87BC916FE16")]
    [DataRow(VersionJ, "8157839145B53B5B235E8F264FA21EEE017236146AC0DDD049842190C37EB179")]
    [DataRow(VersionH, "747A6E2C4C1D445CAA968BBA4B30E5EA8DDBB2CBBF9D665B0E4D60F3CF3F4898")]
    public void BuildMatchesItsDigest(int version, string hash)
    {
        AssemblyResult result = Assemble(version);
        result.Diagnostics.Should().BeEmpty();
        ReadOnlySpan<byte> bytes = result.Sections[0].Bytes.Span;
        bytes.Length.Should().Be(Size);
        Convert.ToHexString(SHA256.HashData(bytes)).Should().Be(hash);
    }

    /// <summary>
    ///  With MAME's <c>atari1050</c> set, each build compares byte for byte.
    /// </summary>
    /// <param name="version">The build's <c>VERSION</c>.</param>
    /// <param name="revision">Its revision.</param>
    [TestMethod]
    [DataRow(VersionL, 'L')]
    [DataRow(VersionK, 'K')]
    [DataRow(VersionJ, 'J')]
    [DataRow(VersionH, 'H')]
    public void BuildMatchesTheRom(int version, char revision)
    {
        string path = Path.Join(Path.GetDirectoryName(AtariMachineTests.RomDirectory), "atari1050", Atari1050Firmware.File(revision));
        if (!File.Exists(path)) { Assert.Inconclusive($"The 1050's firmware isn't at {path}."); }

        byte[] expected = File.ReadAllBytes(path);
        expected.Length.Should().Be(Size);
        ReadOnlySpan<byte> actual = Assemble(version).Sections[0].Bytes.Span;
        int first = actual.CommonPrefixLength(expected);
        first.Should().Be(Size, $"the first difference is at ${Origin + first:X4}");
    }

    /// <summary>
    ///  Each build tells the emulator which revision it is.
    /// </summary>
    /// <param name="version">The build's <c>VERSION</c>.</param>
    /// <param name="revision">Its revision.</param>
    [TestMethod]
    [DataRow(VersionL, 'L')]
    [DataRow(VersionK, 'K')]
    [DataRow(VersionJ, 'J')]
    [DataRow(VersionH, 'H')]
    public void BuildNamesItsRevision(int version, char revision) =>
        Atari1050Firmware.Revision(Assemble(version).Sections[0].Bytes.Span).Should().Be(revision);

    /// <summary>
    ///  Each build of the source passes the documentation lint as the editor runs it.
    /// </summary>
    /// <param name="version">The build's <c>VERSION</c>.</param>
    [TestMethod]
    [DataRow(VersionL)]
    [DataRow(VersionK)]
    [DataRow(VersionJ)]
    [DataRow(VersionH)]
    public void DocumentationIsClean(int version)
    {
        string path = SourcePath();
        string root = path;
        DirectoryInfo? temporary = null;
        if (version != VersionL)
        {
            // The lint reads a build's VERSION from the source, so a wrapper sets it.
            temporary = Directory.CreateTempSubdirectory();
            root = Path.Join(temporary.FullName, "Atari1050.asm");
            File.WriteAllText(root, $"VERSION = {version}\n.include \"{path.Replace('\\', '/')}\"\n");
        }

        SourceAnalysis analysis;
        try
        {
            analysis = SourceAnalysis.Assemble(root, _ => null);
        }
        finally
        {
            temporary?.Delete(recursive: true);
        }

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
    ///  Assembles the 1050's firmware from the SDK's source.
    /// </summary>
    /// <param name="version">
    ///  The build's <c>VERSION</c>: 8, 10, 11 or 12 for revision H, J, K or L (the default).
    /// </param>
    /// <returns>The assembly, its one section the ROM's 4K.</returns>
    internal static AssemblyResult Assemble(int version = VersionL)
    {
        string path = SourcePath();
        return new Assembler.Assembler().Assemble(
            new AssemblySource(File.ReadAllText(path), path),
            new AssemblyOptions(ProcessorVariant.Mos6502, Origin, Size)
            {
                SourceResolver = new FileAssemblySourceResolver(),
                PredefinedSymbols = new Dictionary<string, long> { ["VERSION"] = version }
            });
    }

    // RETROCORE_ATARI_1050_SOURCE, otherwise the repository's.
    private static string SourcePath()
    {
        string? overridden = Environment.GetEnvironmentVariable("RETROCORE_ATARI_1050_SOURCE");
        if (!string.IsNullOrEmpty(overridden)) { return Path.GetFullPath(overridden); }

        string? root = AppContext.BaseDirectory.TrimEnd(Path.DirectorySeparatorChar);
        while (root is not null && !File.Exists(Path.Join(root, "Retrocore.slnx")))
        {
            root = Path.GetDirectoryName(root);
        }

        if (root is null) { Assert.Inconclusive("Atari1050.asm is not in the repository."); }

        return Path.GetFullPath(Path.Join(root, "src", "Retrocore.Machines.Atari", "Roms", "Atari1050.asm"));
    }
}
