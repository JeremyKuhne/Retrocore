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
    ///  Another CPU's code is not decoded as a store that could patch a routine being checked.
    /// </summary>
    [TestMethod]
    public void MixedCpuInstructionsDoNotSuppressKeepsDiagnostics()
    {
        const string Source = """
            .cpu Z80
            .org $1000
                nop
            ;; Clears A.
            ;; Keeps: A
            ClearA:
                xor a
                ret
            """;

        const string OtherCpu = """
            .cpu M6800
            .logicalorg $2000
            Other:
                pula
                nop
                sba
                rts
            """;

        Lint(Source, cpu: "Z80").Should().Contain(diagnostic => diagnostic.Rule == DocumentationRules.Keeps && diagnostic.Name == "A");
        Lint(Source + "\n" + OtherCpu, cpu: "Z80").Should().Contain(diagnostic => diagnostic.Rule == DocumentationRules.Keeps && diagnostic.Name == "A");
    }

    /// <summary>
    ///  A <c>Keeps:</c> a routine inherits is promised by the routine's own comment, which inherits it, so an exclusion
    ///  above that block covers its findings, and one above the routine it comes from does not; the related
    ///  information names the section where it is written.
    /// </summary>
    [TestMethod]
    public void AnInheritedKeepsIsPromisedByTheRoutine()
    {
        const string Source = """
            .cpu Mos6502
            .org $1000
            ;; Clears A.
            ;; Keeps: X
            ClearA:
                lda #0
                rts

            ;; Clears A another way.
            ;; Inherit: <ClearA>
            ClearAToo:
                ldx #0
                txa
                rts
            """;

        DocumentationDiagnostic diagnostic = Lint(Source).Should().ContainSingle().Subject;
        diagnostic.Line.Should().Be(11);
        diagnostic.Promise.Should().NotBeNull();
        diagnostic.Promise?.Line.Should().Be(8);
        diagnostic.Related.Should().ContainSingle().Which.Line.Should().Be(3);
    }

    /// <summary>
    ///  A <c>Keeps:</c> inherited from another module's file is no place for this build's exclusion, so the promise is
    ///  the routine's own comment, which an exclusion above it covers; the related information still names the section.
    /// </summary>
    [TestMethod]
    public void AKeepsFromAnotherModuleIsPromisedHere()
    {
        const string Other = """
            .cpu Mos6502
            .org $2000
            ;; Clears A.
            ;; Keeps: X
            ClearA:
                lda #0
                rts
            """;

        const string Source = """
            .cpu Mos6502
            .org $1000
            ;; Clears A another way.
            ;; Inherit: <Other:ClearA>
            ClearAToo:
                ldx #0
                txa
                rts
            """;

        string otherPath = Path.Join(AppContext.BaseDirectory, "AnalysisLint.Other.asm");
        AssemblyResult other = new Retrocore.Assembler.Assembler().Assemble(
            new AssemblySource(Other, otherPath),
            new AssemblyOptions("Mos6502", 0x2000, 0x100));

        DocumentationSet otherSet = DocumentationSet.Create([DocumentationParser.Parse(Other, otherPath)], other, "Other");
        string path = Path.Join(AppContext.BaseDirectory, "AnalysisLint.Here.asm");
        AssemblyResult result = new Retrocore.Assembler.Assembler().Assemble(
            new AssemblySource(Source, path),
            new AssemblyOptions("Mos6502", 0x1000, 0x100));

        DocumentationSet documentation = DocumentationSet.Create([DocumentationParser.Parse(Source, path)], result, "Here");
        DocumentationDiagnostic diagnostic = new AnalysisLint().Check(result, documentation, [otherSet]).Should().ContainSingle().Subject;
        diagnostic.Path.Should().Be(path);
        diagnostic.Line.Should().Be(5);
        diagnostic.Promise.Should().Be(new DocumentationRelated("ClearAToo's Keeps:", path, 2));
        diagnostic.Related.Should().ContainSingle().Which.Should().Be(new DocumentationRelated("ClearAToo's Keeps:", otherPath, 3));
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
    ///  SWI can return to the next instruction, so its continuation remains live and may reach a condition with
    ///  different flags from another route.
    /// </summary>
    [TestMethod]
    public void M6800SoftwareInterruptCanResumeAtItsContinuation()
    {
        const string Live = """
            .cpu M6800
            .org $1000
            ;; The branch is never taken.
            ;; Keeps: B
            Branch:
                ldaa #0
                bne Shared
                rts
            ;; May resume at Shared.
            ;; Keeps: B
            Interrupt:
                swi
            Shared:
                inx
                rts
            """;

        List<DocumentationDiagnostic> live = Lint(Live, cpu: "M6800");
        live.Should().Contain(diagnostic => diagnostic.Rule == DocumentationRules.NeverTaken);
        live.Should().NotContain(diagnostic => diagnostic.Rule == DocumentationRules.Unreachable);

        const string Flags = """
            .cpu M6800
            .org $1000
            ;; Reaches Shared with zero set.
            ;; Keeps: B
            Start:
                ldaa #0
                bra Shared

            ;; May resume with different flags.
            ;; Keeps: B
            Interrupt:
                swi
            Shared:
                bne Change
                rts
            Change:
                clrb
                rts
            """;

        Lint(Flags, cpu: "M6800").Should().NotContain(
            diagnostic => diagnostic.Rule == DocumentationRules.NeverTaken && diagnostic.Line == 13);
    }

    /// <summary>
    ///  A computed or byte-emitted jump can reach a branch with flags the documented path did not supply.
    /// </summary>
    /// <param name="transfer">The alternative path to the branch.</param>
    [TestMethod]
    [DataRow("ldx #$0F83\n    jmp $80,x")]
    [DataRow(".byte $7E,$10,$03")]
    [DataRow("jmp $1003")]
    [DataRow("jsr $1003")]
    [DataRow(".byte $BD,$10,$03")]
    public void M6800UnobservedTransfersDoNotFixBranchOutcomes(string transfer)
    {
        string source = $$"""
            .cpu M6800
            .org $1000
            ;; Reaches Shared with zero set.
            ;; Keeps: B
            Start:
                clra
                bra Shared
            Shared:
                bne Change
                rts
            Change:
                clrb
                rts
            Other:
                ldaa #1
                {{transfer}}
            """;

        List<DocumentationDiagnostic> diagnostics = Lint(source, cpu: "M6800");
        diagnostics.Should().NotContain(diagnostic =>
            diagnostic.Rule == DocumentationRules.NeverTaken || diagnostic.Rule == DocumentationRules.Unreachable);

        List<DocumentationDiagnostic> withoutTransfer = Lint(source.Replace(transfer, "rts", StringComparison.Ordinal), cpu: "M6800");
        withoutTransfer.Should().Contain(diagnostic => diagnostic.Rule == DocumentationRules.NeverTaken);
        withoutTransfer.Should().Contain(diagnostic => diagnostic.Rule == DocumentationRules.Unreachable);
    }

    /// <summary>
    ///  An instruction emitted as data can fall into a branch with different flags.
    /// </summary>
    [TestMethod]
    public void M6800ByteCodeFallthroughDoesNotFixBranchOutcomes()
    {
        const string Source = """
            .cpu M6800
            .org $1000
            ;; Reaches Shared with zero set.
            ;; Keeps: B
            Start:
                clra
                bra Shared
            Other:
                nop
                .byte $86,$01
            Shared:
                bne Change
                rts
            Change:
                clrb
                rts
            """;

        List<DocumentationDiagnostic> diagnostics = Lint(Source, cpu: "M6800");
        diagnostics.Should().NotContain(diagnostic =>
            diagnostic.Rule == DocumentationRules.NeverTaken || diagnostic.Rule == DocumentationRules.Unreachable);

        List<DocumentationDiagnostic> withoutTransfer = Lint(
            Source.Replace(".byte $86,$01", "rts", StringComparison.Ordinal), cpu: "M6800");

        withoutTransfer.Should().Contain(diagnostic => diagnostic.Rule == DocumentationRules.NeverTaken);
        withoutTransfer.Should().Contain(diagnostic => diagnostic.Rule == DocumentationRules.Unreachable);
    }

    /// <summary>
    ///  Byte-emitted instructions can fall into code the fixed condition does not reach.
    /// </summary>
    [TestMethod]
    public void M6800ByteCodeFallthroughKeepsAlternateCodeReachable()
    {
        const string Source = """
            .cpu M6800
            .org $1000
            ;; Never takes the branch.
            ;; Keeps: B
            Start:
                clra
                bne Change
                rts
            Other:
                nop
                .byte $86,$01
            Change:
                clrb
                rts
            """;

        List<DocumentationDiagnostic> diagnostics = Lint(Source, cpu: "M6800");
        diagnostics.Should().Contain(diagnostic => diagnostic.Rule == DocumentationRules.NeverTaken);
        diagnostics.Should().NotContain(diagnostic => diagnostic.Rule == DocumentationRules.Unreachable);

        List<DocumentationDiagnostic> withoutTransfer = Lint(Source.Replace(".byte $86,$01", "rts", StringComparison.Ordinal), cpu: "M6800");
        withoutTransfer.Should().Contain(diagnostic => diagnostic.Rule == DocumentationRules.Unreachable);
    }

    /// <summary>
    ///  An interrupt vector can enter a conditional instruction with flags not seen on the documented path.
    /// </summary>
    [TestMethod]
    public void M6800VectorEntryDoesNotFixBranchOutcomes()
    {
        const string Source = """
            .cpu M6800
            .org $1000
            ;; Reaches Shared with zero set.
            ;; Keeps: B
            Start:
                clra
                bra Shared
            Shared:
                bne Change
                rts
            Change:
                clrb
                rts
            .logicalorg $FFF8
                .dbyt $1003
            """;

        List<DocumentationDiagnostic> diagnostics = Lint(Source, cpu: "M6800");
        diagnostics.Should().NotContain(diagnostic =>
            diagnostic.Rule == DocumentationRules.NeverTaken || diagnostic.Rule == DocumentationRules.Unreachable);

        List<DocumentationDiagnostic> withoutTransfer = Lint(Source.Replace("$1003", "$4000", StringComparison.Ordinal), cpu: "M6800");
        withoutTransfer.Should().Contain(diagnostic => diagnostic.Rule == DocumentationRules.NeverTaken);
        withoutTransfer.Should().Contain(diagnostic => diagnostic.Rule == DocumentationRules.Unreachable);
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

    /// <summary>
    ///  Code a skip byte runs into is reached: <c>.byte $2C</c> runs as BIT over the next instruction, so of the code
    ///  a branch never taken goes to, only that instruction is unreached.
    /// </summary>
    [TestMethod]
    public void CodeASkipByteRunsIntoIsReached()
    {
        const string Source = """
            .cpu Mos6502
            .org $1000
            ;; Stores three.
            ;; Keeps: X
            StoreThree:
                lda #1
                beq Skip
                lda #3
                .byte $2C
            Skip:
                lda #2
                sta $0300
                rts
            """;

        // Only the load the BIT skips over is the branch's own.
        Lint(Source).Select(diagnostic => (diagnostic.Rule, diagnostic.Line, diagnostic.LastLine)).Should().Equal(
            (DocumentationRules.NeverTaken, 6, (int?)null),
            (DocumentationRules.Unreachable, 10, (int?)null));
    }

    /// <summary>
    ///  A Z80 conditional return is a return: one never taken is named so, and the code after one always taken is
    ///  unreached.
    /// </summary>
    [TestMethod]
    public void ConditionalReturnsAreReturns()
    {
        const string Source = """
            .cpu Z80
            .org $1000
            ;; Returns at once.
            ;; Keeps: B
            Early:
                xor a
                ret nz
                ret z
                ld b,1
                ret
            """;

        List<DocumentationDiagnostic> diagnostics = Lint(Source, cpu: "Z80");
        diagnostics.Select(diagnostic => (diagnostic.Rule, diagnostic.Line)).Should().Equal(
            (DocumentationRules.NeverTaken, 6),
            (DocumentationRules.Unreachable, 8));

        diagnostics[0].Message.Should().StartWith("This return is never taken");
        diagnostics[1].Message.Should().Be("This code never runs: the return before it is always taken.");
    }

    /// <summary>
    ///  A check again with nothing changed takes every routine's analysis from the cache and finds the same; after an
    ///  edit to one routine, that routine and the one that calls it are analyzed afresh, and the other is not.
    /// </summary>
    [TestMethod]
    public void TheCacheKeepsWhatAnEditLeavesAlone()
    {
        const string Source = """
            .cpu Mos6502
            .org $1000
            ;; Calls Inner.
            ;; Keeps: Y
            Outer:
                jsr Inner
                rts

            ;; Loads A.
            Inner:
                lda #1
                rts

            ;; Stands apart.
            ;; Keeps: Y
            Apart:
                ldx #2
                rts
            """;

        AnalysisLint lint = new();
        List<DocumentationDiagnostic> first = Lint(Source, lint);
        int made = lint.Made;
        made.Should().BePositive();
        Lint(Source, lint).Select(diagnostic => diagnostic.Text).Should().Equal(first.Select(diagnostic => diagnostic.Text));
        lint.Made.Should().Be(0);
        lint.Reused.Should().Be(made);

        // In LF, so the replacement finds its line in a checkout with CRLF endings.
        string edited = Source.ReplaceLineEndings("\n").Replace("lda #1", "ldy #1", StringComparison.Ordinal);
        List<DocumentationDiagnostic> after = Lint(edited, lint);
        after.Should().ContainSingle().Which.Rule.Should().Be(DocumentationRules.Keeps);
        lint.Made.Should().Be(2);
        lint.Reused.Should().Be(made - 2);
    }

    /// <summary>
    ///  A check stops when it is canceled, as by the next edit.
    /// </summary>
    [TestMethod]
    public void ACanceledCheckStops()
    {
        const string Source = """
            .cpu Mos6502
            .org $1000
            ;; Returns.
            ;; Keeps: X
            Plain:
                rts
            """;

        string path = Path.Join(AppContext.BaseDirectory, "AnalysisLint.asm");
        AssemblyResult result = new Retrocore.Assembler.Assembler().Assemble(
            new AssemblySource(Source, path),
            new AssemblyOptions("Mos6502", 0x1000, 0x100));

        DocumentationSet documentation = DocumentationSet.Create([DocumentationParser.Parse(Source, path)], result);
        Action check = () => new AnalysisLint().Check(result, documentation, cancellation: new CancellationToken(canceled: true));
        check.Should().Throw<OperationCanceledException>();
    }

    private static List<DocumentationDiagnostic> Lint(string source, AnalysisLint? lint = null, string cpu = "Mos6502")
    {
        string path = Path.Join(AppContext.BaseDirectory, $"AnalysisLint.{cpu}.asm");
        AssemblyResult result = new Retrocore.Assembler.Assembler().Assemble(
            new AssemblySource(source, path),
            new AssemblyOptions(cpu, 0x1000, 0x100));

        result.Diagnostics.Should().BeEmpty();
        DocumentationSet documentation = DocumentationSet.Create([DocumentationParser.Parse(source, path)], result);
        return (lint ?? new()).Check(result, documentation);
    }
}
