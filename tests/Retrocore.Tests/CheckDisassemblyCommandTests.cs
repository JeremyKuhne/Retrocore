// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Debug;
using NativeAssembler = Retrocore.Assembler.Assembler;

namespace Retrocore.Tests;

/// <summary>
///  <c>--check-disassembly</c>: one verdict on a disassembly, from its bytes, the editor's lint, the <c>Keeps:</c>
///  analysis, its historical names, and the claims a reviewer reads.
/// </summary>
[TestClass]
public class CheckDisassemblyCommandTests
{
    private static readonly string s_inputs = Path.Join(AppContext.BaseDirectory, "Inputs");

    /// <summary>
    ///  MASTER CREATE, the standard's worked example, passes every check.
    /// </summary>
    [TestMethod]
    public void MasterCreatePasses()
    {
        string source = Path.Join(s_inputs, "Software", "MasterCreate.asm");
        AssemblyOptions options = new("Mos6502", origin: 0x0800, imageSize: 0x06FF)
        {
            SourceResolver = new FileAssemblySourceResolver()
        };

        AssemblyResult result = new NativeAssembler().Assemble(new AssemblySource(File.ReadAllText(source), source), options);

        result.Diagnostics.Should().BeEmpty();
        string directory = Directory.CreateTempSubdirectory("retrocore-check").FullName;
        try
        {
            string original = Path.Join(directory, "master.bin");
            File.WriteAllBytes(original, result.Sections[0].Bytes.ToArray());
            StringWriter output = new();
            int exit = CheckDisassemblyCommand.Run([source, original, "--origin", "$0800"], output);
            exit.Should().Be(0, output.ToString());
            output.ToString().Should().Contain("RESULT: PASS");
        }
        finally
        {
            Directory.Delete(directory, recursive: true);
        }
    }

    /// <summary>
    ///  A raw disassembly fails each check its problems belong to, and lists its inferences and unknown ranges.
    /// </summary>
    [TestMethod]
    public void ProblemsAreReportedByCheck()
    {
        const string Source = """
            .cpu Mos6502

            ;; The Monitor's character output.
            ;; Also: COUT (A2RM78)
            CharacterOut = $FDED

            .org $0800

            ;; Prints a character. Inferred from its one caller: the character is a letter.
            ;; Keeps: X
            .proc PrintIt
                JSR CharacterOut
                rts
            .endproc

            L_0804:
                .byte $00, $01 ; purpose unknown
            """;

        string directory = Directory.CreateTempSubdirectory("retrocore-check").FullName;
        try
        {
            string source = Path.Join(directory, "Program.asm");
            File.WriteAllText(source, Source);
            string original = Path.Join(directory, "program.bin");
            File.WriteAllBytes(original, [0x20, 0xED, 0xFD, 0x60, 0x00, 0x02]);
            StringWriter output = new();
            int exit = CheckDisassemblyCommand.Run([source, original, "--origin", "$0800"], output);
            string report = output.ToString();
            exit.Should().Be(1, report);
            report.Should().Contain("BYTES: FAIL").And.Contain("at $0805: the original has $02, the source gives $01");
            report.Should().Contain("style: the first line must be");
            report.Should().Contain("mnemonic-case: write JSR in lowercase");
            report.Should().Contain("undocumented: L_0804 needs a ;; block");
            report.Should().Contain("KEEPS: FAIL (1)").And.Contain("PrintIt ($0800)");
            report.Should().Contain("ALSO: FAIL (1)").And.Contain("COUT (A2RM78) differs from the SDK's");
            report.Should().Contain("INFERRED: 1").And.Contain("UNKNOWN: 1");
            report.Should().EndWith($"RESULT: FAIL (6 problems){Environment.NewLine}");
        }
        finally
        {
            Directory.Delete(directory, recursive: true);
        }
    }

    /// <summary>
    ///  Missing arguments give the usage and exit code 2, checking nothing.
    /// </summary>
    [TestMethod]
    public void MissingOriginIsAUsageError()
    {
        StringWriter output = new();
        CheckDisassemblyCommand.Run(["source.asm", "original.bin"], output).Should().Be(2);
        output.ToString().Should().Contain("Usage: --check-disassembly");
    }
}
