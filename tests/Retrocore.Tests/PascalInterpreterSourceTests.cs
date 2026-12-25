// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Debug;
using Retrocore.Debug.Language;
using Retrocore.Hosting;
using Retrocore.Media;
using System.Security.Cryptography;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the SDK's native source for Apple Pascal 1.1's interpreter,
///  <c>Pascal/Interpreter/1.1/SYSTEM.APPLE.asm</c>.
/// </summary>
/// <remarks>
///  <para>
///   A digest pins the build, so no disk is needed. With Apple Pascal 1.1's APPLE1 and APPLE3 (<c>UCSD Pascal
///   1.1_1.dsk</c> and <c>1.1_3.dsk</c> in <c>RETROCORE_APPLE2_PASCAL_DISKS</c>), the build also compares byte for byte
///   with their <c>SYSTEM.APPLE</c>, which names the first difference.
///  </para>
/// </remarks>
[TestClass]
public sealed class PascalInterpreterSourceTests
{
    // The SHA-256 of SYSTEM.APPLE on Apple Pascal 1.1's APPLE1 and APPLE3
    // (SHA-1 b87851c389c5325da55cfbea5f16401c4e881832).
    private const string InterpreterHash = "2443C23E7538EBFC0227525E4A80878DFAE0B96A8A445CB1C4B4332F433A8AE6";

    private const int InterpreterSize = 0x4000;

    /// <summary>
    ///  The source assembles without diagnostics to SYSTEM.APPLE's 16K.
    /// </summary>
    [TestMethod]
    public void InterpreterMatchesItsDigest()
    {
        AssemblyResult result = Assemble();
        result.Diagnostics.Should().BeEmpty();
        ReadOnlySpan<byte> bytes = SourceBuild.OutputBytes(result).Span;
        bytes.Length.Should().Be(InterpreterSize);
        Convert.ToHexString(SHA256.HashData(bytes)).Should().Be(InterpreterHash);
    }

    /// <summary>
    ///  With Apple Pascal 1.1's disks, the source compares byte for byte with SYSTEM.APPLE on APPLE1 and on APPLE3,
    ///  which hold the same file.
    /// </summary>
    /// <param name="volume">The disk's number: 1 for APPLE1, 3 for APPLE3.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(3)]
    public void InterpreterMatchesTheDisk(int volume)
    {
        string disk = Path.Join(PascalMediaTests.Apple2Disks, $"UCSD Pascal 1.1_{volume}.dsk");
        if (!File.Exists(disk))
        {
            Assert.Inconclusive($"Set RETROCORE_APPLE2_PASCAL_DISKS to a folder with {Path.GetFileName(disk)}.");
        }

        byte[] expected = PascalVolume.Read(DiskImageFile.Sectors(disk), proDosOrder: false).ReadFile("SYSTEM.APPLE");
        expected.Should().HaveCount(InterpreterSize);
        ReadOnlySpan<byte> actual = SourceBuild.OutputBytes(Assemble()).Span;
        int first = actual.CommonPrefixLength(expected);
        first.Should().Be(InterpreterSize, $"the first difference is at file offset ${first:X4}");
    }

    /// <summary>
    ///  Opening an interpreter include publishes no problems for the interpreter, including historical-name hints.
    /// </summary>
    /// <returns>The test.</returns>
    [TestMethod]
    public async Task InterpreterDocumentationIsClean()
    {
        string root = SourcePath();
        string folder = Path.GetDirectoryName(root) ?? throw new InvalidOperationException("The interpreter has no directory.");
        string bios = Path.Join(folder, "Bios.asm");
        string text = File.ReadAllText(bios);
        DocumentUri uri = DocumentUri.FromFileSystemPath(bios);
        RecordingLanguageClient client = new();
        LanguageWorkspace workspace = new(client);
        workspace.SetUnlinkedWords([with(StringComparer.OrdinalIgnoreCase), "Clear", "RAM", "Report", "ROM"], []);

        // The first publication can precede SDK indexing. Wait for a documentation diagnostic before checking the
        // unchanged source, so a publication with only assembly diagnostics cannot pass the test.
        const string Probe = "MissingInterpreterLintProbe";
        workspace.Update(bios, text + $"\n\n;; See <{Probe}>.\nInterpreterLintProbe = 0\n");
        (await client.Wait(uri, diagnostics => diagnostics.Any(diagnostic => diagnostic.Message.Contains(Probe))))
            .Should().Contain(diagnostic => diagnostic.Message.Contains(Probe));

        workspace.Update(bios, text);
        await workspace.IdleRootAsync(root, CancellationToken.None);
        (workspace.AnalysisOf(bios)?.Root).Should().Be(root);

        List<string> problems = [];
        foreach (string file in Directory.EnumerateFiles(folder, "*.asm"))
        {
            DocumentUri member = DocumentUri.FromFileSystemPath(file);
            client.HasPublished(member).Should().BeTrue($"{Path.GetFileName(file)} was checked by the language server");
            problems.AddRange((await client.Wait(member, _ => true))
                .Select(problem => $"{Path.GetFileName(file)}:{problem.Range.Start.Line + 1}: {problem.Message}"));
        }

        problems.Should().BeEmpty($"the lint found:{Environment.NewLine}{string.Join(Environment.NewLine, problems)}");
    }

    /// <summary>
    ///  Assembles SYSTEM.APPLE from the SDK's source, with its linker configuration.
    /// </summary>
    /// <returns>The assembly: bank 2, $E000-$FFFF and bank 1, in the file's order.</returns>
    internal static AssemblyResult Assemble()
    {
        string path = SourcePath();
        return SourceBuild.Assemble(
            path,
            AssemblyDialect.Native,
            "Mos6502",
            origin: 0xD000,
            Path.Join(Path.GetDirectoryName(path), "SYSTEM.APPLE.cfg"));
    }

    // The SDK's copy beside the tests.
    private static string SourcePath() =>
        Path.GetFullPath(Path.Join(SdkModules.SdkDirectory, "Pascal", "Interpreter", "1.1", "SYSTEM.APPLE.asm"));
}
