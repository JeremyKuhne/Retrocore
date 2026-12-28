// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Debug.Language;
using Retrocore.Documentation;
using System.Security.Cryptography;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the SDK's Business BASIC source, <c>BusinessBasic/BusinessBasic.asm</c>.
/// </summary>
/// <remarks>
///  <para>
///   Digests pin the builds, so no disk is needed. With Apple's Business BASIC 1.23 disk (in
///   <c>RETROCORE_APPLE3_DISKS</c> or <c>apple3-disks</c>, <see cref="TestMedia"/>), the 1.23 build also compares byte
///   for byte with its <c>SOS.INTERP</c>, which names the first difference; the 1.0, 1.1, 1.2 and 1.3 builds
///   do with theirs.
///  </para>
/// </remarks>
[TestClass]
public sealed class BusinessBasicSourceTests
{
    // The SHA-256 of Business BASIC 1.23's SOS.INTERP, 25,963 bytes from its header to the end of the file.
    private const string InterpreterHash = "949D077761942CEDC4EBA053671ABBE8CD8D3C3A3520ED3E469D114F3ECCEC72";
    private const int InterpreterSize = 25963;

    // 1.23 loads at $5200, after the 14-byte header.
    private const int InterpreterOrigin = 0x51F2;

    // The SHA-256 of Business BASIC 1.0's SOS.INTERP, 25,088 bytes, which loads at $5F00.
    private const string OriginalInterpreterHash = "CB7ABD1CDE189BEF3BF40186508CBBC34A0493BFFD89726AC9D0801607E76A3E";
    private const int OriginalInterpreterSize = 25088;
    private const int OriginalInterpreterOrigin = 0x5EF2;

    // The SHA-256 of Business BASIC 1.1's SOS.INTERP, 25,600 bytes, which loads at $5500.
    private const string FirstInterpreterHash = "9FF69244D3D11802E81EC6C8A304059EB6D68F234AE19E5B56C32073E2D3C6BC";
    private const int FirstInterpreterSize = 25600;
    private const int FirstInterpreterOrigin = 0x54F2;

    // The SHA-256 of Business BASIC 1.2's SOS.INTERP, 25,600 bytes, which loads at $5400.
    private const string SecondInterpreterHash = "29E2247B7D8BE97ACB9322CC5E5BD56FDFABC0B148D105F4ED3EC1E167BCF6D6";
    private const int SecondInterpreterSize = 25600;
    private const int SecondInterpreterOrigin = 0x53F2;

    // The SHA-256 of Business BASIC 1.3's SOS.INTERP, 26,461 bytes, which loads at $5000.
    private const string LastInterpreterHash = "4097E29299B11C83F4FCBE2AC7CA923D1505E2D3997A768C01AB67D0596F040C";
    private const int LastInterpreterSize = 26461;
    private const int LastInterpreterOrigin = 0x4FF2;

    // The 1.3 listing's run-time and debugger variants, unchecked against any binary: they pin those builds' paths,
    // from the header up to BASICEND. The debugger build loads at $3A00.
    private const string RunTimeHash = "69D669078F168BC999556B7C74AFFF83047E32E34C364A05F2C9FDD75080BCAB";
    private const string DebugHash = "6D5A41AA86221E7B9EFD752E61467CF49C7D3E455748B95970C19C75F964E4EB";
    private const int DebugOrigin = 0x39F2;

    /// <summary>
    ///  The source assembles without diagnostics to 1.23's SOS.INTERP.
    /// </summary>
    [TestMethod]
    public void InterpreterMatchesItsDigest()
    {
        byte[] bytes = Assemble("", InterpreterOrigin, InterpreterSize);
        Convert.ToHexString(SHA256.HashData(bytes)).Should().Be(InterpreterHash);
    }

    /// <summary>
    ///  With Apple's disk, the source compares byte for byte with 1.23's SOS.INTERP.
    /// </summary>
    [TestMethod]
    public void InterpreterMatchesTheDisk()
    {
        byte[] expected = SosVolumeTests.Volume("Apple3BusBasic1.23.dsk").ReadFile("SOS.INTERP");
        expected.Should().HaveCount(InterpreterSize);
        int first = Assemble("", InterpreterOrigin, InterpreterSize).AsSpan().CommonPrefixLength(expected);
        first.Should().Be(InterpreterSize, $"the first difference is at ${InterpreterOrigin + first:X4}");
    }

    /// <summary>
    ///  With <c>VERSION = 100</c>, the source assembles without diagnostics to 1.0's SOS.INTERP.
    /// </summary>
    [TestMethod]
    public void OriginalInterpreterMatchesItsDigest()
    {
        byte[] bytes = Assemble("VERSION = 100", OriginalInterpreterOrigin, OriginalInterpreterSize);
        Convert.ToHexString(SHA256.HashData(bytes)).Should().Be(OriginalInterpreterHash);
    }

    /// <summary>
    ///  With the 1.0 disk, the source compares byte for byte with 1.0's SOS.INTERP.
    /// </summary>
    [TestMethod]
    public void OriginalInterpreterMatchesTheDisk()
    {
        byte[] expected = SosVolumeTests.Volume("Apple3BusBasic1.0.dsk").ReadFile("SOS.INTERP");
        expected.Should().HaveCount(OriginalInterpreterSize);
        byte[] built = Assemble("VERSION = 100", OriginalInterpreterOrigin, OriginalInterpreterSize);
        int first = built.AsSpan().CommonPrefixLength(expected);
        first.Should().Be(OriginalInterpreterSize, $"the first difference is at ${OriginalInterpreterOrigin + first:X4}");
    }

    /// <summary>
    ///  With <c>VERSION = 110</c>, the source assembles without diagnostics to 1.1's SOS.INTERP.
    /// </summary>
    [TestMethod]
    public void FirstInterpreterMatchesItsDigest()
    {
        byte[] bytes = Assemble("VERSION = 110", FirstInterpreterOrigin, FirstInterpreterSize);
        Convert.ToHexString(SHA256.HashData(bytes)).Should().Be(FirstInterpreterHash);
    }

    /// <summary>
    ///  With Apple's 1.1 disk, the source compares byte for byte with 1.1's SOS.INTERP.
    /// </summary>
    [TestMethod]
    public void FirstInterpreterMatchesTheDisk()
    {
        byte[] expected = SosVolumeTests.Volume("Apple3BusBasic.dsk").ReadFile("SOS.INTERP");
        expected.Should().HaveCount(FirstInterpreterSize);
        byte[] built = Assemble("VERSION = 110", FirstInterpreterOrigin, FirstInterpreterSize);
        int first = built.AsSpan().CommonPrefixLength(expected);
        first.Should().Be(FirstInterpreterSize, $"the first difference is at ${FirstInterpreterOrigin + first:X4}");
    }

    /// <summary>
    ///  With <c>VERSION = 120</c>, the source assembles without diagnostics to 1.2's SOS.INTERP.
    /// </summary>
    [TestMethod]
    public void SecondInterpreterMatchesItsDigest()
    {
        byte[] bytes = Assemble("VERSION = 120", SecondInterpreterOrigin, SecondInterpreterSize);
        Convert.ToHexString(SHA256.HashData(bytes)).Should().Be(SecondInterpreterHash);
    }

    /// <summary>
    ///  With a 1.2 disk, the source compares byte for byte with 1.2's SOS.INTERP.
    /// </summary>
    [TestMethod]
    public void SecondInterpreterMatchesTheDisk()
    {
        byte[] expected = SosVolumeTests.Volume("APPLE-3-WAP-pcl-06b.dsk").ReadFile("SOS.INTERP");
        expected.Should().HaveCount(SecondInterpreterSize);
        byte[] built = Assemble("VERSION = 120", SecondInterpreterOrigin, SecondInterpreterSize);
        int first = built.AsSpan().CommonPrefixLength(expected);
        first.Should().Be(SecondInterpreterSize, $"the first difference is at ${SecondInterpreterOrigin + first:X4}");
    }

    /// <summary>
    ///  With <c>VERSION = 130</c>, the source assembles without diagnostics to 1.3's SOS.INTERP.
    /// </summary>
    [TestMethod]
    public void LastInterpreterMatchesItsDigest()
    {
        byte[] bytes = Assemble("VERSION = 130", LastInterpreterOrigin, LastInterpreterSize);
        Convert.ToHexString(SHA256.HashData(bytes)).Should().Be(LastInterpreterHash);
    }

    /// <summary>
    ///  With a 1.3 disk, the source compares byte for byte with 1.3's SOS.INTERP.
    /// </summary>
    [TestMethod]
    public void LastInterpreterMatchesTheDisk()
    {
        byte[] expected = SosVolumeTests.Volume("APPLE-3-WAP-bsb-19a.dsk").ReadFile("SOS.INTERP");
        expected.Should().HaveCount(LastInterpreterSize);
        byte[] built = Assemble("VERSION = 130", LastInterpreterOrigin, LastInterpreterSize);
        int first = built.AsSpan().CommonPrefixLength(expected);
        first.Should().Be(LastInterpreterSize, $"the first difference is at ${LastInterpreterOrigin + first:X4}");
    }

    /// <summary>
    ///  With <c>VERSION = 130</c> and <c>RUNTIME = 1</c>, the source assembles Apple's run-time variant of the 1.3
    ///  listing (its <c>BASIC.RT</c>), unchecked against any binary: the digest pins the run-time paths.
    /// </summary>
    [TestMethod]
    public void RunTimeBuildMatchesItsDigest()
    {
        byte[] bytes = AssembleToEnd("VERSION = 130\nRUNTIME = 1", LastInterpreterOrigin);
        Convert.ToHexString(SHA256.HashData(bytes)).Should().Be(RunTimeHash);
    }

    /// <summary>
    ///  With <c>VERSION = 130</c> and <c>DEBUG = 1</c>, the source assembles Apple's debugger variant of the 1.3
    ///  listing (its <c>BASIC.D</c>), loading at $3A00, unchecked against any binary: the digest pins the debugger
    ///  paths.
    /// </summary>
    [TestMethod]
    public void DebugBuildMatchesItsDigest()
    {
        byte[] bytes = AssembleToEnd("VERSION = 130\nDEBUG = 1", DebugOrigin);
        Convert.ToHexString(SHA256.HashData(bytes)).Should().Be(DebugHash);
    }

    /// <summary>
    ///  The source passes the documentation lint as the editor runs it, in each version.
    /// </summary>
    /// <param name="definitions">The build's definitions; none for the default, 1.23.</param>
    [TestMethod]
    [DataRow("")]
    [DataRow("\nVERSION = 100")]
    [DataRow("\nVERSION = 110")]
    [DataRow("\nVERSION = 120")]
    [DataRow("\nVERSION = 130")]
    public void InterpreterDocumentationIsClean(string definitions)
    {
        // The lint reads the root's default build, so another build's definitions go first in its text.
        string root = SourcePath("BusinessBasic.asm");
        SourceAnalysis analysis = SourceAnalysis.Assemble(
            root,
            path => path == root ? File.ReadAllText(root).Replace(".cpu Mos6502", $".cpu Mos6502{definitions}") : null);

        DocumentationResolver resolver = new(
            analysis.Documentation,
            [],
            isDirective: name => DirectiveDocs.Describe(name) is not null,
            isInstruction: InstructionDocs.IsMnemonic);

        List<string> problems = [.. resolver.Lint()
            .Select(problem => $"{Path.GetFileName(problem.Path)}:{problem.Line + 1}: {problem.Text}")
            .Order()];

        problems.Should().BeEmpty($"the lint found:{Environment.NewLine}{string.Join(Environment.NewLine, problems)}");
    }

    // Assembles the source with a definition ahead of it, as a build of another VERSION does.
    private static byte[] Assemble(string definition, int origin, int size)
    {
        string root = SourcePath("BusinessBasic.asm");
        string text = definition.Length != 0 ? $"{definition}\n.include \"BusinessBasic.asm\"\n" : File.ReadAllText(root);
        string path = definition.Length != 0 ? Path.Join(Path.GetDirectoryName(root), "_Build.asm") : root;
        AssemblyResult result = new Assembler.Assembler().Assemble(
            new AssemblySource(text, path),
            new AssemblyOptions(ProcessorVariant.Mos6502, origin, size)
            {
                SourceResolver = new FileAssemblySourceResolver()
            });

        result.Diagnostics.Should().BeEmpty();
        return result.Sections[0].Bytes[..size].ToArray();
    }

    // Assembles a build from its header up to BASICEND, the end its header's length gives.
    private static byte[] AssembleToEnd(string definition, int origin)
    {
        string root = SourcePath("BusinessBasic.asm");
        AssemblyResult result = new Assembler.Assembler().Assemble(
            new AssemblySource($"{definition}\n.include \"BusinessBasic.asm\"\n", Path.Join(Path.GetDirectoryName(root), "_Build.asm")),
            new AssemblyOptions(ProcessorVariant.Mos6502, origin, 0x10000 - origin)
            {
                SourceResolver = new FileAssemblySourceResolver()
            });

        result.Diagnostics.Should().BeEmpty();
        int end = (int)result.SymbolsWithHistoricalNames["BASICEND"];
        return result.Sections[0].Bytes[..(end - origin)].ToArray();
    }

    // The test inputs' copy when the project links one, otherwise the repository's.
    private static string SourcePath(string file)
    {
        string input = Path.Join(AppContext.BaseDirectory, "Inputs", "Apple3", "BusinessBasic", file);
        if (File.Exists(input)) { return Path.GetFullPath(input); }

        string? root = AppContext.BaseDirectory.TrimEnd(Path.DirectorySeparatorChar);
        while (root is not null && !File.Exists(Path.Join(root, "Retrocore.slnx")))
        {
            root = Path.GetDirectoryName(root);
        }

        if (root is null) { Assert.Inconclusive($"{file} is not in the test inputs or the repository."); }

        return Path.GetFullPath(Path.Join(root, "src", "Retrocore.Machines.Apple3", "Roms", "BusinessBasic", file));
    }
}
