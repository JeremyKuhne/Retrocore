// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Documentation;

namespace Retrocore.Tests;

/// <summary>
///  The static analyses as lint diagnostics (<see cref="AnalysisLint"/>): where each is reported, what it names for an
///  exclusion, and what the cache keeps from one check to the next.
/// </summary>
[TestClass]
public class AnalysisLintTests
{
    /// <summary>
    ///  A <c>Keeps:</c> item a path changes is a warning at the instruction that changes it, named for the item, with
    ///  the <c>Keeps:</c> section as its related place.
    /// </summary>
    [TestMethod]
    public void KeepsIsReportedAtTheChange()
    {
        const string Source = """
            .cpu Mos6502
            .org $1000
            ;; Clears A.
            ;; Keeps: X, Y
            ClearA:
                lda #0
                ldx #1
                rts
            """;

        DocumentationDiagnostic diagnostic = Lint(Source).Should().ContainSingle().Subject;
        diagnostic.Rule.Should().Be(DocumentationRules.Keeps);
        diagnostic.Name.Should().Be("X");
        diagnostic.Line.Should().Be(6);
        diagnostic.Severity.Should().Be(DocumentationSeverity.Warning);
        diagnostic.Message.Should().Be("This changes X on a path to a return, but ClearA's Keeps: lists it.");
        diagnostic.Related.Should().ContainSingle().Which.Line.Should().Be(3);
    }

    /// <summary>
    ///  A register changed that <c>Uses:</c>, <c>Out:</c> and <c>Keeps:</c> do not list is a warning at the change,
    ///  named for the register.
    /// </summary>
    [TestMethod]
    public void UsesIsReportedAtTheChange()
    {
        const string Source = """
            .cpu Mos6502
            .org $1000
            ;; Counts.
            ;; Uses: A
            Count:
                lda #0
                ldy #2
                rts
            """;

        DocumentationDiagnostic diagnostic = Lint(Source).Should().ContainSingle().Subject;
        diagnostic.Rule.Should().Be(DocumentationRules.Uses);
        diagnostic.Name.Should().Be("Y");
        diagnostic.Line.Should().Be(6);
        diagnostic.Related.Should().ContainSingle().Which.Line.Should().Be(3);
    }

    /// <summary>
    ///  A branch the flags always decide against is never taken, and the code only it reaches never runs; code the
    ///  routine reaches otherwise does.
    /// </summary>
    [TestMethod]
    public void NeverTakenBranchesAndTheirCode()
    {
        const string Source = """
            .cpu Mos6502
            .org $1000
            ;; Loads one.
            ;; Keeps: X
            LoadOne:
                lda #1
                beq Zero
                rts
            Zero:
                lda #2
                rts
            """;

        List<DocumentationDiagnostic> diagnostics = Lint(Source);
        diagnostics.Select(diagnostic => (diagnostic.Rule, diagnostic.Line, diagnostic.LastLine)).Should().Equal(
            (DocumentationRules.NeverTaken, 6, (int?)null),
            (DocumentationRules.Unreachable, 9, (int?)10));

        diagnostics.Should().AllSatisfy(diagnostic => diagnostic.Unnecessary.Should().BeTrue());
        diagnostics[1].Related.Should().ContainSingle().Which.Line.Should().Be(6);
    }

    /// <summary>
    ///  A branch always taken leaves the code after it unreached; one whose code something else reaches does not,
    ///  as the 6502's <c>bne ... ; always</c> before a label the code jumps to.
    /// </summary>
    [TestMethod]
    public void AlwaysTakenBranchesLeaveCodeBehind()
    {
        const string Source = """
            .cpu Mos6502
            .org $1000
            ;; Loads one.
            ;; Keeps: X
            LoadOne:
                lda #1
                bne Done
                lda #2
            Done:
                rts

            ;; Loads one, then two.
            ;; Keeps: X
            LoadBoth:
                lda #1
                bne Two
            Two:
                lda #2
                rts
            """;

        List<DocumentationDiagnostic> diagnostics = Lint(Source);
        DocumentationDiagnostic diagnostic = diagnostics.Should().ContainSingle().Subject;
        diagnostic.Rule.Should().Be(DocumentationRules.Unreachable);
        diagnostic.Line.Should().Be(7);
        diagnostic.Message.Should().Be("This code never runs: the branch before it is always taken.");
    }

    private static List<DocumentationDiagnostic> Lint(string source, AnalysisLint? lint = null)
    {
        string path = Path.Join(AppContext.BaseDirectory, "AnalysisLint.asm");
        AssemblyResult result = new Retrocore.Assembler.Assembler().Assemble(
            new AssemblySource(source, path),
            new AssemblyOptions("Mos6502", 0x1000, 0x100));

        result.Diagnostics.Should().BeEmpty();
        DocumentationSet documentation = DocumentationSet.Create([DocumentationParser.Parse(source, path)], result);
        return (lint ?? new()).Check(result, documentation);
    }
}
