// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Debug.Language;
using Retrocore.Documentation;
using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  Exactness, edge-case, and zero-allocation regression tests for the optimized <see cref="AnalysisRoutineEngine"/>,
///  <see cref="AnalysisRoutineState"/>, <see cref="SourceAnalysis"/>, <see cref="SourceText"/>,
///  <see cref="SymbolReferences"/>, <see cref="CompletionHandler"/>, and <see cref="SdkIndex"/> hot paths.
/// </summary>
[TestClass]
public sealed class AnalysisAndLanguagePerfTests
{
    /// <summary>
    ///  Verifies <see cref="AnalysisRoutineEngine"/> stack-allocated register result tracking, back-edge
    ///  <c>StripMemory</c> and indirect-write <c>Forget</c> across more than 64 tracked RAM addresses (exercising the
    ///  <see cref="System.Buffers.ArrayPool{T}"/> path), and stack push/pull restoration via <see cref="AnalysisLint"/>.
    /// </summary>
    [TestMethod]
    public void AnalysisRoutineEngineHandlesLargeTrackedMemoryLoopsCopiesAndPulls()
    {
        List<string> sourceLines =
        [
            ".cpu Mos6502",
            ".org $2000",
            ";; Stores 72 zero-page cells across a loop and indirect store, preserving X and Y.",
            ";; Inputs:",
            ";;   A - fill byte",
            ";; Outputs:",
            ";;   A - changed",
            ";; Preserves: X, Y",
            "FillAndRestore:",
            "    txa",
            "    pha",
            "    tya",
            "    pha",
            "    ldx #$02",
            "@loop:",
        ];

        for (int addr = 0x10; addr < 0x58; addr++)
        {
            sourceLines.Add($"    lda #${addr:X2}");
            sourceLines.Add($"    sta ${addr:X2}");
        }

        // Load back one stored cell, perform an indirect pointer write (Forget across >64 cells), and loop (StripMemory).
        sourceLines.AddRange(
        [
            "    lda $10",
            "    ldy #$00",
            "    sta ($80),y",
            "    dex",
            "    beq @done",
            "    jmp @loop",
            "@done:",
            "    pla",
            "    tay",
            "    pla",
            "    tax",
            "    rts",
            "",
        ]);

        string folder = Directory.CreateTempSubdirectory("retrocore-analysis-perf").FullName;
        try
        {
            string path = Path.Join(folder, "LargeMemoryRoutine.asm");
            string text = string.Join('\n', sourceLines);
            File.WriteAllText(path, text);

            SourceAnalysis analysis = SourceAnalysis.Assemble(path, _ => null);
            analysis.Result.Success.Should().BeTrue();

            List<DocumentationDiagnostic> diagnostics = new AnalysisLint().Check(analysis.Result, analysis.Documentation);
            diagnostics.Should().BeEmpty("X and Y are saved, restored via PLA/TAY/PLA/TAX, and verified across >64 cells");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Verifies <see cref="SourceAnalysis.Find(string, bool?)"/> and <see cref="SourceAnalysis.UsedNames"/> secondary
    ///  scope/suffix indexes across plain names, multi-segment nested scope suffixes, and shadowed <c>.using</c>
    ///  bindings, plus <see cref="SourceText"/> zero-allocation helpers.
    /// </summary>
    [TestMethod]
    public void SourceAnalysisSecondaryIndexesAndSourceTextHelpersPreserveExactSemanticsAndZeroAllocations()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-scope-index").FullName;
        try
        {
            string path = Path.Join(folder, "ScopedModule.asm");
            string text = """
                .cpu Mos6502
                .org $3000
                .scope Outer
                    OuterOnly = $11
                    Shared = $22
                    .scope Inner
                        DeepTarget = $33
                        Shared = $44
                    .endscope
                .endscope
                .scope Other
                    OtherOnly = $55
                .endscope
                .using Outer, Outer::Inner, Other
                Entry:
                    lda OuterOnly
                    ldx DeepTarget
                    ldy OtherOnly
                    rts
                """.ReplaceLineEndings("\n");

            File.WriteAllText(path, text);
            SourceAnalysis analysis = SourceAnalysis.Assemble(path, _ => null);
            analysis.Result.Success.Should().BeTrue();

            // Unqualified lookup of nested scoped symbol via ByPlainName index.
            IReadOnlyList<SymbolSite> deep = analysis.Find("DeepTarget");
            deep.Should().ContainSingle().Which.Name.Should().Be("Outer::Inner::DeepTarget");

            // Partial multi-segment scope suffix lookup ("Inner::DeepTarget" -> "Outer::Inner::DeepTarget").
            IReadOnlyList<SymbolSite> partial = analysis.Find("Inner::DeepTarget");
            partial.Should().ContainSingle().Which.Name.Should().Be("Outer::Inner::DeepTarget");

            // Ambiguous plain lookup ("Shared" exists in both Outer and Outer::Inner).
            IReadOnlyList<SymbolSite> shared = analysis.Find("Shared");
            shared.Select(site => site.Name).Should().Equal("Outer::Shared", "Outer::Inner::Shared");

            // UsedNames at Entry (line 15): brings in OuterOnly, DeepTarget, OtherOnly, while Shared is ambiguous across
            // two used scopes and therefore omitted.
            string[] usedAtEntry = [.. analysis.UsedNames(path, line: 15).Select(pair => $"{pair.Name}={pair.Site.Name}")];
            usedAtEntry.Should().Contain("OuterOnly=Outer::OuterOnly");
            usedAtEntry.Should().Contain("DeepTarget=Outer::Inner::DeepTarget");
            usedAtEntry.Should().Contain("OtherOnly=Other::OtherOnly");
            usedAtEntry.Should().NotContain(entry => entry.StartsWith("Shared=", StringComparison.Ordinal));

            // SourceText.IsOperation & LocalDefinition non-short-circuiting assertions and tie-breaking.
            string[] localLines =
            [
                "above: nop",
                "    lda #1",
                "@here:",
                "    bne @here",
                "below: rts",
            ];

            (SourceText.LocalDefinition(localLines, "@here", from: 2)?.Line).Should().Be(2);
            (SourceText.LocalDefinition(localLines, "@here", from: 3)?.Line).Should().Be(2);
            (SourceText.LocalDefinition(localLines, "above", from: 2)?.Line).Should().Be(0);
            (SourceText.LocalDefinition(localLines, "below", from: 2)?.Line).Should().Be(4);
            (SourceText.LocalDefinition(localLines, "above", from: -1)?.Line).Should().Be(0);
            (SourceText.LocalDefinition(localLines, "below", from: 5)?.Line).Should().Be(4);
            SourceText.LocalDefinition(localLines, "below", from: 10).Should().BeNull();

            // Tie-break: when equidistant (from = 2, above at 0, below at 4), above (from - distance) wins.
            string[] tieLines = ["target: nop", "    nop", "    jmp target", "    nop", "target: rts"];
            (SourceText.LocalDefinition(tieLines, "target", from: 2)?.Line).Should().Be(0);

            void RunZeroAllocHelpers()
            {
                for (int i = 0; i < 200; i++)
                {
                    _ = SourceText.IsOperation("    lda");
                    _ = SourceText.IsOperation("label:  .if(");
                    _ = SourceText.IsOperation("label:  .proc");
                    _ = SourceText.LocalDefinition(localLines, "@missing", from: 3);
                }
            }

            RunZeroAllocHelpers();
            Allocations.During(RunZeroAllocHelpers).Should().Be(0);

            // SourceText.CodeNames handles mixed-case .STRUCT/.UNION/.ENUM/.SCOPE/.PROC directives cleanly.
            string[] codeLines =
            [
                "Point .STRUCT",
                "    x .byte 1",
                ".ENDSTRUCT",
                "MyLabel: .PROC Worker: near",
                "    lda UsedSymbol",
                ".endproc",
            ];

            string[] names = [.. SourceText.CodeNames(codeLines).Select(item => item.Name)];
            names.Should().Contain("UsedSymbol");
            names.Should().NotContain("x");
            names.Should().NotContain("Worker");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Verifies <see cref="SymbolReferences.Find"/> shared-line deduplication across multiple roots sharing an
    ///  included header under different enclosing scopes via <see cref="SourceFileCache"/> (including Z80 <c>AF'</c>
    ///  register syntax), <see cref="CompletionHandler"/> static item caching with dynamic <c>Include:</c> updates on
    ///  both macro and symbol completions, and <see cref="SdkIndex.Analyses"/> zero-allocation snapshot reads.
    /// </summary>
    /// <returns>The test task.</returns>
    [TestMethod]
    public async Task SymbolReferencesCompletionCacheAndSdkIndexSnapshotPreserveExactResults()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-refs-perf").FullName;
        try
        {
            string sharedHeader = Path.Join(folder, "Shared.inc");
            string scopedHeader = Path.Join(folder, "Scoped.inc");
            string sharedDoc = Path.Join(folder, "notes.txt");
            string rootA = Path.Join(folder, "RootA.asm");
            string rootB = Path.Join(folder, "RootB.asm");

            File.WriteAllText(
                sharedHeader,
                """
                ;; Shared port register.
                SharedPort = $FE
                """.ReplaceLineEndings("\n"));

            File.WriteAllText(
                scopedHeader,
                """
                ;; Scoped register.
                ScopedPort = $7F
                """.ReplaceLineEndings("\n"));

            File.WriteAllText(
                sharedDoc,
                "Topic: MacroDoc\n\nInitial macro doc.\n\nTopic: SymbolDoc\n\nInitial symbol doc.\n");

            File.WriteAllText(
                rootA,
                """
                .cpu Z80
                .include "Shared.inc"
                .scope ScopeA
                .include "Scoped.inc"
                .endscope
                .org $0100
                ;; Include: notes.txt#MacroDoc
                .macro EmitPulse
                    nop
                .endmacro
                ;; Include: notes.txt#SymbolDoc
                DynamicTarget:
                    ret
                ;; Reads <SharedPort> after exchanging AF'.
                StartA:
                    ex af, af'
                    in a, (SharedPort)
                    in a, (ScopeA::ScopedPort)
                    EmitPulse
                    ret
                """.ReplaceLineEndings("\n"));

            File.WriteAllText(
                rootB,
                """
                .cpu Z80
                .include "Shared.inc"
                .scope ScopeB
                .include "Scoped.inc"
                SharedPort = $11
                    out (SharedPort), a
                .endscope
                .org $0200
                StartB:
                    out (SharedPort), a
                    out (ScopeB::ScopedPort), a
                    ret
                """.ReplaceLineEndings("\n"));

            SourceFileCache cache = new();
            SourceAnalysis analysisA = SourceAnalysis.Assemble(rootA, _ => null, cache);
            SourceAnalysis analysisB = SourceAnalysis.Assemble(rootB, _ => null, cache);
            analysisA.LinesOf(sharedHeader).Should().BeSameAs(analysisB.LinesOf(sharedHeader));
            analysisA.LinesOf(scopedHeader).Should().BeSameAs(analysisB.LinesOf(scopedHeader));

            // ScopeB's inner `out (SharedPort), a` resolves to ScopeB::SharedPort in RootB.asm, not Shared.inc!
            IReadOnlyList<SymbolSite> targets = analysisA.Find("SharedPort");
            List<SymbolSite> withDecl = SymbolReferences.Find(
                "SharedPort",
                targets,
                [analysisA, analysisB],
                sdk: [],
                includeDeclaration: true);

            List<SymbolSite> withoutDecl = SymbolReferences.Find(
                "SharedPort",
                targets,
                [analysisA, analysisB],
                sdk: [],
                includeDeclaration: false);

            withDecl.Should().HaveCount(4, "1 declaration in Shared.inc + 1 doc link + 1 use in RootA + 1 root use in RootB");
            withoutDecl.Should().HaveCount(3);

            // Both ScopeA::ScopedPort and ScopeB::ScopedPort come from the same physical line in Scoped.inc.
            IReadOnlyList<SymbolSite> scopedTargetsA = analysisA.Find("ScopeA::ScopedPort");
            List<SymbolSite> scopedRefs = SymbolReferences.Find(
                "ScopeA::ScopedPort",
                scopedTargetsA,
                [analysisA, analysisB],
                sdk: [],
                includeDeclaration: false);

            scopedRefs.Should().HaveCount(2);

            // Verify CompletionHandler caches static items while updating dynamic Include: summaries across both
            // operation (macro) and operand (symbol) completion requests, and SdkIndex.Analyses() is zero-alloc.
            RecordingLanguageClient client = new();
            LanguageWorkspace workspace = new(client);
            await workspace.StartSdkIndexing();

            SdkIndex sdk = SdkIndex.For(SdkModules.RomDirectory);
            await sdk.Completion;
            SourceAnalysis[] firstSnapshot = sdk.Analyses();
            firstSnapshot.Should().NotBeEmpty();
            Allocations.During(() => _ = sdk.Analyses()).Should().Be(0);
            sdk.Analyses().Should().BeSameAs(firstSnapshot);

            string openText = File.ReadAllText(rootA);
            workspace.Update(rootA, openText);
            await workspace.IdleAsync(rootA, CancellationToken.None);

            CompletionHandler completion = new(workspace, new BasicDocuments(client));
            DocumentUri uri = DocumentUri.FromFileSystemPath(rootA);
            ReferenceContext refCtx = new(IncludeDeclaration: false);
            TextDocumentItem docItem = new(uri, "retrocore-asm", "");
            LspParams operandReq = new(docItem, new Position(16, 11), refCtx, "", []);
            LspParams operationReq = new(docItem, new Position(18, 6), refCtx, "", []);

            List<CompletionItem> firstOperand = await completion.Handle(operandReq);
            List<CompletionItem> firstOperation = await completion.Handle(operationReq);
            firstOperand.Single(item => item.Label == "SharedPort").Documentation?.Value.Should().Be("Shared port register.");
            firstOperand.Single(item => item.Label == "DynamicTarget").Documentation?.Value.Should().Be("Initial symbol doc.");
            firstOperation.Single(item => item.Label == "EmitPulse").Documentation?.Value.Should().Be("Initial macro doc.");

            // Edit notes.txt without reassembling RootA.asm -> dynamic items update, static item keeps its cached summary.
            File.WriteAllText(
                sharedDoc,
                "Topic: MacroDoc\n\nUpdated macro doc.\n\nTopic: SymbolDoc\n\nUpdated symbol doc.\n");

            List<CompletionItem> secondOperand = await completion.Handle(operandReq);
            List<CompletionItem> secondOperation = await completion.Handle(operationReq);
            secondOperand.Single(item => item.Label == "SharedPort").Documentation?.Value.Should().Be("Shared port register.");
            secondOperand.Single(item => item.Label == "DynamicTarget").Documentation?.Value.Should().Be("Updated symbol doc.");
            secondOperation.Single(item => item.Label == "EmitPulse").Documentation?.Value.Should().Be("Updated macro doc.");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }
}
