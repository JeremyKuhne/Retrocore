// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Debug.Language;
using Retrocore.Documentation;
using Retrocore.Hosting;
using System.Security.Cryptography;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the SDK's native source for Apple III Pascal's interpreter,
///  <c>Pascal/Interpreter/apple3/SOS.INTERP.asm</c>, which also builds the SOS System Utilities' interpreter.
/// </summary>
/// <remarks>
///  <para>
///   A digest pins each build, so no disk is needed. With Apple's disks (in <c>RETROCORE_APPLE3_DISKS</c> or
///   <c>apple3-disks</c>, <see cref="TestMedia"/>), each build also compares byte for byte with its disk's
///   <c>SOS.INTERP</c>, which names the first difference.
///  </para>
/// </remarks>
[TestClass]
public sealed class Apple3PascalInterpreterSourceTests
{
    // The interpreter's header, before its code: "SOS NTRP", the optional part's length, the address and the length.
    private const int HeaderSize = 14;

    /// <summary>
    ///  The source assembles without diagnostics to each release's interpreter: its header, and the code whose length
    ///  the header gives.
    /// </summary>
    /// <param name="version">The version, or 0 for the default build.</param>
    /// <param name="utilities">Whether it is the System Utilities' interpreter that leaves things out.</param>
    /// <param name="size">The header's and the code's size.</param>
    /// <param name="hash">The SHA-256 of the header and the code.</param>
    [TestMethod]
    [DataRow(0, false, 16959, "D270017D38B04880738FF638D4F92F1A4A677FFDCE3274ADB9125A024CA458BC")]
    [DataRow(100, false, 16896, "F451F1B3A13232C87F54D3178967223D55C6BB02388BEB93E166B6157A2FC9F5")]
    [DataRow(110, false, 16959, "D270017D38B04880738FF638D4F92F1A4A677FFDCE3274ADB9125A024CA458BC")]
    [DataRow(120, false, 17314, "CD4EB4B96A1756F0284140BF8CAC402B36F99F26C8F6B7E5BEEBBFA9950E52A2")]
    [DataRow(100, true, 13568, "7DC4CED31C47BE60A5814F8343498EA9C691ACB65EF1436ADD70C909AEDFD77F")]
    [DataRow(90, false, 15121, "C0909174FCEF86ECD1740404EA8D4FD7EB17FDF63ED88A5ACB95B561B21156D1")]
    [DataRow(110, true, 13360, "BE9115FA9E27FD0B53A7AD3683ACF07031E5D18D32238086160BCA7121BF1188")]
    public void InterpreterMatchesItsDigest(int version, bool utilities, int size, string hash)
    {
        AssemblyResult result = Assemble(version, utilities);
        result.Diagnostics.Should().BeEmpty();
        ReadOnlySpan<byte> bytes = Bytes(result);
        bytes.Length.Should().Be(size);
        Convert.ToHexString(SHA256.HashData(bytes)).Should().Be(hash);
    }

    /// <summary>
    ///  With Apple's disks, each build compares byte for byte with its disk's SOS.INTERP, up to the length that file's
    ///  header gives: the rest of its last block is not part of the interpreter.
    /// </summary>
    /// <param name="version">The version.</param>
    /// <param name="utilities">Whether it is the System Utilities' interpreter that leaves things out.</param>
    /// <param name="disk">The disk.</param>
    [TestMethod]
    [DataRow(100, false, "Apple3Pascal1.0Disk1BadFiler.dsk")]
    [DataRow(110, false, "Apple3Pascal1.1Disk1.dsk")]
    [DataRow(120, false, "Apple3Pascal1.2UpdateDisk1.dsk")]
    [DataRow(100, true, "Apple3SOS1.1SysUtils.dsk")]
    [DataRow(110, true, "Apple3SOS1.3SysUtils.dsk")]
    [DataRow(90, false, "Apple3SOS1.0SysUtils.dsk")]
    public void InterpreterMatchesTheDisk(int version, bool utilities, string disk)
    {
        ReadOnlySpan<byte> expected = SosVolumeTests.Volume(disk).ReadFile("SOS.INTERP");
        int size = HeaderSize + (expected[HeaderSize - 2] | expected[HeaderSize - 1] << 8);
        expected.Length.Should().BeGreaterThanOrEqualTo(size);
        ReadOnlySpan<byte> actual = Bytes(Assemble(version, utilities));
        actual.Length.Should().Be(size);
        int first = actual.CommonPrefixLength(expected);
        first.Should().Be(size, $"the first difference is at file offset ${first:X4}");
    }

    /// <summary>
    ///  Each build's sources pass the documentation lint as the editor runs it: a link must resolve in every build that
    ///  assembles its comment.
    /// </summary>
    /// <param name="version">The version, or 0 for the default build.</param>
    /// <param name="utilities">Whether it is the System Utilities' interpreter that leaves things out.</param>
    [TestMethod]
    [DataRow(0, false)]
    [DataRow(100, false)]
    [DataRow(120, false)]
    [DataRow(100, true)]
    [DataRow(110, true)]
    [DataRow(90, false)]
    public void InterpreterDocumentationIsClean(int version, bool utilities)
    {
        string source = SourcePath();
        string root = version == 0 ? source : Path.Join(Path.GetDirectoryName(source), $"_VERSION_{version}_{utilities}.asm");
        string build = $"VERSION = {version}\nSYSTEM_UTILITIES = {(utilities ? 1 : 0)}\n.include \"SOS.INTERP.asm\"\n";
        SourceAnalysis analysis = SourceAnalysis.Assemble(root, path => version != 0 && path == root ? build : null);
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

    private static AssemblyResult Assemble(int version, bool utilities)
    {
        Dictionary<string, long> symbols = version == 0
            ? []
            : new() { ["VERSION"] = version, ["SYSTEM_UTILITIES"] = utilities ? 1 : 0 };

        return SourceBuild.Assemble(
            SourcePath(),
            AssemblyDialect.Native,
            "Mos6502",
            Origin(version, utilities),
            linkerConfiguration: null,
            symbols);
    }

    // Where each build's header goes, or the start of the page its code starts in, so that nothing comes before it in
    // the output.
    private static int Origin(int version, bool utilities) => (version, utilities) switch
    {
        (_, true) => 0x8300,
        (90, _) => 0x84EF,
        (100, _) => 0x7600,
        (120, _) => 0x7200,
        _ => 0x7300
    };

    private static ReadOnlySpan<byte> Bytes(AssemblyResult result) =>
        SourceBuild.Emitted(result).Should().ContainSingle().Which.Bytes.Span;

    // The SDK's copy beside the tests.
    private static string SourcePath() =>
        Path.GetFullPath(Path.Join(SdkModules.SdkDirectory, "Pascal", "Interpreter", "apple3", "SOS.INTERP.asm"));
}
