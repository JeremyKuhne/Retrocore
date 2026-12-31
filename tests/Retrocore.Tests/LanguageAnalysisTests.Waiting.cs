// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug.Language;
using Retrocore.Debug.Project;
using Retrocore.Documentation;
using Retrocore.Hosting;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

// How a request waits for a document's first analysis, the SDK index the workspaces share, and an analysis's one
// documentation set.
public sealed partial class LanguageAnalysisTests
{
    /// <summary>
    ///  Native width directives resolve in documentation lint, not just hover.
    /// </summary>
    [TestMethod]
    public void NativeWidthDirectiveLinksResolveInDocumentationLint()
    {
        string path = Path.GetFullPath("width-directive-link.asm");
        const string Text = ".cpu W65C816\n.a8\n;; Uses <.a8> for a one-byte operand. Compare <MissingModule:.a8>.\nExample:\n    lda #$12\n";
        SourceAnalysis analysis = SourceAnalysis.Assemble(path, member => member == path ? Text : null);
        analysis.Result.Diagnostics.Should().BeEmpty();

        LanguageWorkspace workspace = new(new RecordingLanguageClient());
        workspace.ResolverFor(analysis).Lint()
            .Where(diagnostic => diagnostic.Path == path && diagnostic.Rule == DocumentationRules.Link)
            .Select(diagnostic => diagnostic.Name).Should().Equal("MissingModule:.a8");
    }

    /// <summary>
    ///  An analysis is current from when its diagnostics are sent, while the static analyses still run, and stays so while
    ///  it is analyzed again only for its documentation's checks. An edit ends that, even one that changes nothing.
    /// </summary>
    /// <returns>A task.</returns>
    [TestMethod]
    public async Task AnAnalysisIsCurrentOnceItsDiagnosticsAreSent()
    {
        string path = Path.GetFullPath("current-when-sent.asm");
        List<bool> current = [];
        LanguageWorkspace? workspace = null;
        RecordingLanguageClient client = new(() => current.Add(
            workspace?.AnalysisOf(path) is { } analysis && workspace.IsCurrent(analysis, path)));

        workspace = new(client);
        workspace.Update(path, ".cpu W65C816\n    nop\n");
        await workspace.StartSdkIndexing();
        await workspace.IdleAsync(path, CancellationToken.None);
        SourceAnalysis earlier = workspace.AnalysisOf(path) ?? throw new AssertFailedException("The file has no analysis.");
        workspace.SetUnlinkedWords([], []);
        (workspace.IsCurrent(earlier, path) || workspace.AnalysisOf(path) != earlier).Should().BeTrue("its text is the same");
        await workspace.IdleAsync(path, CancellationToken.None);
        current.Should().NotBeEmpty().And.AllSatisfy(isCurrent => isCurrent.Should().BeTrue());

        earlier = workspace.AnalysisOf(path) ?? throw new AssertFailedException("The file has no analysis.");
        workspace.Update(path, ".cpu W65C816\n    nop\n");
        workspace.IsCurrent(earlier, path).Should().BeFalse("the edit has yet to be analyzed");
        await workspace.IdleAsync(path, CancellationToken.None);
    }

    /// <summary>
    ///  Width links use all selected include dialects, even for an include that emitted no statements.
    /// </summary>
    /// <param name="shared">Whether both selected dialects support width assertions.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void WidthLinksRespectTheSelectedIncludeDialects(bool shared)
    {
        string directory = Directory.CreateTempSubdirectory("retrocore-width-dialect-").FullName;
        try
        {
            string path = Path.Join(directory, "root.asm");
            string include = Path.Join(directory, "macros.inc");
            string root = shared
                ? ".cpu W65C816\n.include \"macros.inc\" dialect=native\n.include \"macros.inc\" dialect=ca65\nnop\n"
                : ".include \"macros.inc\" dialect=macro10\nnop\n";

            File.WriteAllText(path, root);
            File.WriteAllText(include, shared ? ".a8\n" : "DEFINE .A8 <NOP>\n");
            SourceAnalysis analysis = SourceAnalysis.Assemble(path, _ => null);
            analysis.Result.Diagnostics.Should().BeEmpty();

            DocumentationComment comment = new()
            {
                Name = ".A8", Kind = DocumentationKind.Macro, Path = include, Line = 0, TargetLine = 0
            };

            DocumentationTopic from = new()
            {
                Name = ".A8",
                Kind = DocumentationKind.Macro,
                Set = analysis.Documentation,
                Comments = [comment]
            };

            LanguageWorkspace workspace = new(new RecordingLanguageClient());
            bool resolvesDirective = workspace.ResolverFor(analysis).Resolve(from, ".a8", comment).Kind == DocumentationTargetKind.Directive;
            resolvesDirective.Should().Be(shared);
        }
        finally
        {
            Directory.Delete(directory, recursive: true);
        }
    }

    /// <summary>
    ///  The dialect that emitted a definition still supplies its symbol spelling.
    /// </summary>
    /// <param name="text">A line that has different meanings in Native and Merlin.</param>
    /// <param name="name">The original Merlin label.</param>
    [TestMethod]
    [DataRow(".out NOP", ".out")]
    [DataRow(".a8", ".a8")]
    public void MixedIncludeKeepsTheDefiningDialectsSymbolSpelling(string text, string name)
    {
        string directory = Directory.CreateTempSubdirectory("retrocore-symbol-dialect-").FullName;
        try
        {
            string path = Path.Join(directory, "root.asm");
            string include = Path.Join(directory, "shared.inc");
            File.WriteAllText(path, """
                .cpu W65C816
                .scope Outer
                .include "shared.inc" dialect=native
                .include "shared.inc" dialect=merlin
                .endscope
                nop
                """);

            File.WriteAllText(include, text + "\n");
            SourceAnalysis analysis = SourceAnalysis.Assemble(path, _ => null);
            analysis.Result.Diagnostics.Should().BeEmpty();
            analysis.Definitions.Should().Contain(site => site.Name == $"Outer::{name}");
        }
        finally
        {
            Directory.Delete(directory, recursive: true);
        }
    }

    /// <summary>
    ///  A stock header's documentation links resolve with the shipped ROM index, even outside a target build.
    /// </summary>
    /// <param name="section">The kind of header.</param>
    /// <param name="name">The header's directory.</param>
    /// <param name="file">The header's file name.</param>
    /// <returns>The test.</returns>
    [TestMethod]
    [DataRow("environments", "dfs", "environment.inc")]
    [DataRow("environments", "dos33", "environment.inc")]
    [DataRow("environments", "trsdos", "environment.inc")]
    [DataRow("machines", "trs80", "machine.inc")]
    public async Task StandaloneSdkHeaderLinksResolve(string section, string name, string file)
    {
        string sdk = SdkModules.SdkDirectory;
        string header = Path.Join(sdk, "1", section, name, file);
        await SdkIndex.For(SdkModules.RomDirectory).Completion;
        LanguageWorkspace workspace = new(new RecordingLanguageClient());
        workspace.SetEnabledRules(DocumentationRules.StyleRules);
        SourceAnalysis analysis = SourceAnalysis.Assemble(header, _ => null, headerMarker: TargetDefines.HeaderMarker(header, sdk));
        workspace.ResolverFor(analysis).Lint()
            .Where(diagnostic => string.Equals(diagnostic.Path, header, StringComparison.OrdinalIgnoreCase))
            .Select(diagnostic => diagnostic.Text).Should().BeEmpty();
    }

    /// <summary>
    ///  Browsing shared Color BASIC equates resolves links in the ROM that defines their routines, even when
    ///  another ROM that borrows those equates is opened afterward.
    /// </summary>
    /// <returns>The test.</returns>
    [TestMethod]
    public async Task ColorBasicEquatesResolveLinksWhenOpenedAlone()
    {
        string folder = Path.Join(SdkModules.RomDirectory, "Coco");
        string equates = Path.Join(folder, "ColorBasicEquates.asm");
        string owner = Path.Join(folder, "ColorBasic.asm");
        string extended = Path.Join(folder, "ExtendedBasic.asm");
        string coco3 = Path.Join(folder, "Coco3.asm");
        await SdkIndex.For(SdkModules.RomDirectory).Completion;
        RecordingLanguageClient client = new();
        LanguageWorkspace workspace = new(client);
        DocumentUri uri = DocumentUri.FromFileSystemPath(equates);
        workspace.Update(equates, File.ReadAllText(equates) + "\n;; See <MissingEquatesLink>.\nLintProbe = 0\n");
        List<Diagnostic> initial = await client.Wait(uri, diagnostics => diagnostics.Any(diagnostic =>
            diagnostic.Code == DocumentationRules.Link && diagnostic.Message.Contains("MissingEquatesLink")));

        initial.Where(IsLink).Should().ContainSingle().Which.Message.Should().Contain("MissingEquatesLink");
        (workspace.AnalysisOf(equates)?.Root).Should().Be(owner);

        foreach (string consumer in new[] { extended, coco3 })
        {
            workspace.Update(consumer, File.ReadAllText(consumer));
            await workspace.IdleRootAsync(consumer, CancellationToken.None);
            (workspace.AnalysisOf(equates)?.Root).Should().Be(owner);
            (await client.Wait(uri, _ => true)).Where(IsLink)
                .Should().ContainSingle().Which.Message.Should().Contain("MissingEquatesLink");
        }

        workspace.Update(equates, File.ReadAllText(equates)
            + "\n.if .defined(LINT_BORROWER)\n    .byte MissingBorrowedByte\n.endif\n");

        workspace.Update(extended, "LINT_BORROWER = 1\n" + File.ReadAllText(extended));
        List<Diagnostic> errors = await client.Wait(DocumentUri.FromFileSystemPath(extended), diagnostics =>
            diagnostics.Any(diagnostic => diagnostic.Code == "RETROCOREASM001"));

        Diagnostic error = errors.Should().ContainSingle(diagnostic => diagnostic.Message.Contains("MissingBorrowedByte")).Which;
        error.RelatedInformation.Should().Contain(item => item.Location.Uri.GetFileSystemPath() == equates);

        static bool IsLink(Diagnostic diagnostic) => diagnostic.Code is DocumentationRules.Link or DocumentationRules.AmbiguousLink;
    }

    /// <summary>
    ///  Browsing a stock SDK header supplies its own target marker. Real assembly errors and documentation problems
    ///  still show when browsing; the marker is not supplied to a source that includes the header.
    /// </summary>
    /// <param name="kind">The SDK header's category.</param>
    /// <param name="id">The CPU, machine, or environment's id.</param>
    /// <param name="name">The header's file name.</param>
    /// <returns>The test.</returns>
    [TestMethod]
    [DataRow("environments", "sos", "environment.inc")]
    [DataRow("cpus", "z80", "cpu.inc")]
    [DataRow("machines", "trs80", "machine.inc")]
    public async Task SdkHeaderBrowsingSuppliesOnlyItsTargetMarker(string kind, string id, string name)
    {
        string header = Path.Join(SdkModules.SdkDirectory, "1", kind, id, name);
        DocumentUri uri = DocumentUri.FromFileSystemPath(header);
        RecordingLanguageClient client = new();
        LanguageWorkspace workspace = new(client);
        workspace.Update(header, File.ReadAllText(header) + "\n\n;; See <MissingSdkHeaderDocTarget>.\nLintProbe = 0\n");

        (await client.Wait(uri, _ => true)).Should().NotContain(diagnostic => diagnostic.Code == "RETROCOREASM001");
        List<Diagnostic> standalone = await client.Wait(uri, items => items.Any(diagnostic => diagnostic.Code == "link"));
        standalone.Should().Contain(diagnostic => diagnostic.Code == "link"
            && diagnostic.Message.Contains("MissingSdkHeaderDocTarget"));

        standalone.Should().NotContain(diagnostic => diagnostic.Code == "RETROCOREASM001");

        workspace.Update(header, File.ReadAllText(header) + "\n    .byte MissingHeaderSymbol\n");
        await workspace.IdleAsync(header, CancellationToken.None);
        List<Diagnostic> errors = await client.Wait(uri, _ => true);
        errors.Should().Contain(diagnostic => diagnostic.Code == "RETROCOREASM001"
            && diagnostic.Message.Contains("MissingHeaderSymbol"));

        errors.Should().NotContain(diagnostic => diagnostic.Message.StartsWith("Assembly assertion failed:", StringComparison.Ordinal));
    }

    /// <summary>
    ///  The including assembly owns the header while it includes it, even when a standalone recheck was scheduled.
    ///  Removing the include hands the header back to another including assembly, or to browsing if none remain.
    /// </summary>
    /// <returns>The test.</returns>
    [TestMethod]
    public async Task SdkHeaderOwnershipReturnsToBrowsingAfterIncludeRemoval()
    {
        string header = Path.Join(SdkModules.SdkDirectory, "1", "environments", "sos", "environment.inc");
        DocumentUri uri = DocumentUri.FromFileSystemPath(header);
        RecordingLanguageClient client = new();
        LanguageWorkspace workspace = new(client);
        workspace.Update(header, File.ReadAllText(header));
        await workspace.IdleAsync(header, CancellationToken.None);

        string directory = Directory.CreateTempSubdirectory("retrocore-sdk-header").FullName;
        try
        {
            string root = Path.Join(directory, "main.asm");
            string text = $".include \"{header.Replace('\\', '/')}\"";
            File.WriteAllText(root, text);
            workspace.Update(root, text);

            List<Diagnostic> diagnostics = await client.Wait(uri, items =>
                items.Any(diagnostic => diagnostic.Code == "RETROCOREASM001"));

            diagnostics.Should().Contain(diagnostic => diagnostic.Message.Contains("whose environment is sos"));
            await workspace.IdleAsync(root, CancellationToken.None);

            // A recheck of the old browsing root can finish after the including root has published its error.
            workspace.ConfigurationChanged(Path.ChangeExtension(header, ".cfg"));
            await workspace.IdleRootAsync(header, CancellationToken.None);
            (await client.Wait(uri, _ => true)).Should().Contain(diagnostic => diagnostic.Code == "RETROCOREASM001");
            (workspace.AnalysisOf(header)?.Root).Should().Be(root);

            string second = Path.Join(directory, "second.asm");
            File.WriteAllText(second, text);
            workspace.Update(second, text);
            await workspace.IdleAsync(second, CancellationToken.None);
            (workspace.AnalysisOf(header)?.Root).Should().Be(second);

            workspace.Update(second, "    rts");
            await workspace.IdleAsync(second, CancellationToken.None);
            await workspace.IdleAsync(header, CancellationToken.None);
            (workspace.AnalysisOf(header)?.Root).Should().Be(root);
            (await client.Wait(uri, _ => true)).Should().Contain(diagnostic => diagnostic.Code == "RETROCOREASM001");

            workspace.Update(root, "    rts");
            await workspace.IdleAsync(root, CancellationToken.None);
            await workspace.IdleAsync(header, CancellationToken.None);
            (workspace.AnalysisOf(header)?.Root).Should().Be(header);
            (await client.Wait(uri, _ => true)).Should().NotContain(diagnostic => diagnostic.Code == "RETROCOREASM001");
        }
        finally
        {
            Directory.Delete(directory, recursive: true);
        }
    }

    /// <summary>
    ///  Browsing a machine header does not make it the editor's root for the firmware it includes.
    /// </summary>
    /// <returns>The test.</returns>
    [TestMethod]
    public async Task SdkHeaderBrowsingDoesNotClaimFirmwareDependencies()
    {
        string header = Path.Join(SdkModules.SdkDirectory, "1", "machines", "apple2", "machine.inc");
        string dependency = Path.Join(SdkModules.SdkDirectory, "Roms", "Apple2", "System", "MonitorEntries.asm");
        LanguageWorkspace workspace = new(new RecordingLanguageClient());
        workspace.Update(header, File.ReadAllText(header));
        await workspace.IdleAsync(header, CancellationToken.None);
        (workspace.AnalysisOf(header)?.Members).Should().Contain(dependency);

        workspace.Update(dependency, File.ReadAllText(dependency));
        await workspace.IdleAsync(dependency, CancellationToken.None);
        (workspace.AnalysisOf(dependency)?.Root).Should().Be(SourceIncludes.RootOf(dependency)).And.NotBe(header);
    }

    /// <summary>
    ///  Standalone SDK header analysis reports errors in the header, not on unopened files it includes.
    /// </summary>
    /// <returns>The test.</returns>
    [TestMethod]
    public async Task SdkHeaderBrowsingPublishesOnlyOnTheHeader()
    {
        string directory = Directory.CreateTempSubdirectory("retrocore-sdk-header").FullName;
        try
        {
            string header = Path.Join(SdkModules.SdkDirectory, "1", "environments", "sos", "environment.inc");
            string dependency = Path.Join(directory, "dependency.asm");
            File.WriteAllText(dependency, "    .byte MissingDependencySymbol");
            string text = File.ReadAllText(header)
                + $"\n.include \"{dependency.Replace('\\', '/')}\"\n    .byte MissingHeaderSymbol\n";

            RecordingLanguageClient client = new();
            LanguageWorkspace workspace = new(client);
            workspace.Update(header, text);
            await workspace.IdleAsync(header, CancellationToken.None);

            (workspace.AnalysisOf(header)?.Result.Diagnostics).Should().Contain(diagnostic =>
                diagnostic.Message.Contains("MissingDependencySymbol"));

            List<Diagnostic> diagnostics = await client.Wait(DocumentUri.FromFileSystemPath(header), _ => true);
            diagnostics.Should().Contain(diagnostic => diagnostic.Message.Contains("MissingHeaderSymbol"));
            client.HasPublished(DocumentUri.FromFileSystemPath(dependency)).Should().BeFalse();
        }
        finally
        {
            Directory.Delete(directory, recursive: true);
        }
    }

    /// <summary>
    ///  The comment's folder selects its words, even in an include: a nested folder wins over its parent, and a
    ///  similarly named sibling is not part of that parent.
    /// </summary>
    [TestMethod]
    public void UnlinkedWordsFollowTheCommentsWorkspaceFolder()
    {
        string directory = Directory.CreateTempSubdirectory("retrocore-words").FullName;
        try
        {
            string outer = Directory.CreateDirectory(Path.Join(directory, "outer")).FullName;
            string inner = Directory.CreateDirectory(Path.Join(outer, "inner")).FullName;
            string sibling = Directory.CreateDirectory(Path.Join(directory, "outer-other")).FullName;
            string root = Path.Join(outer, "root.asm");
            string innerFile = Path.Join(inner, "inner.asm");
            string siblingFile = Path.Join(sibling, "sibling.asm");
            File.WriteAllText(root, """
                ; retrocore: style=strict
                .org $6000
                ;; A flag.
                CommonTerm = 1
                ;; A flag.
                OuterTerm = 2
                ;; A flag.
                InnerTerm = 3
                ;; Reads CommonTerm and OuterTerm and InnerTerm.
                OuterEntry:
                    rts
                .include "inner/inner.asm"
                .include "../outer-other/sibling.asm"
                """);

            File.WriteAllText(innerFile, "; retrocore: style=strict\n;; Reads CommonTerm and OuterTerm and InnerTerm.\nInnerEntry:\n    rts\n");
            File.WriteAllText(siblingFile, "; retrocore: style=strict\n;; Reads CommonTerm and OuterTerm and InnerTerm.\nSiblingEntry:\n    rts\n");
            SourceAnalysis analysis = SourceAnalysis.Assemble(root, _ => null);
            analysis.Result.Success.Should().BeTrue();
            LanguageWorkspace workspace = new(new RecordingLanguageClient());
            workspace.SetEnabledRules(DocumentationRules.OptInRules);

            List<string?> Names(string file) => [.. workspace.ResolverFor(analysis).Lint()
                .Where(diagnostic => diagnostic.Rule == DocumentationRules.UnlinkedName && diagnostic.Path == file)
                .Select(diagnostic => diagnostic.Name)];

            Names(root).Should().BeEquivalentTo("CommonTerm", "OuterTerm", "InnerTerm");
            Names(innerFile).Should().BeEquivalentTo("CommonTerm", "OuterTerm", "InnerTerm");
            Names(siblingFile).Should().BeEquivalentTo("CommonTerm", "OuterTerm", "InnerTerm");
            LanguageHost.UnlinkedNameWordsChanged(workspace, new JsonObject
            {
                ["words"] = new JsonArray("CommonTerm"),
                ["folders"] = new JsonArray
                {
                    new JsonObject
                    {
                        ["uri"] = "vscode-vfs:/virtual", ["words"] = new JsonArray("VirtualTerm")
                    },
                    new JsonObject
                    {
                        ["uri"] = new Uri(inner).AbsoluteUri, ["words"] = new JsonArray("CommonTerm", "InnerTerm")
                    },
                    new JsonObject
                    {
                        ["uri"] = new Uri(outer).AbsoluteUri, ["words"] = new JsonArray("CommonTerm", "OuterTerm")
                    }
                }
            });

            Names(root).Should().BeEquivalentTo("InnerTerm");
            Names(innerFile).Should().BeEquivalentTo("OuterTerm");
            Names(siblingFile).Should().BeEquivalentTo("OuterTerm", "InnerTerm");
        }
        finally
        {
            Directory.Delete(directory, recursive: true);
        }
    }

    /// <summary>
    ///  A request about a file that nothing is analyzing answers at once, rather than waiting for an analysis that
    ///  never comes.
    /// </summary>
    /// <returns>The test.</returns>
    [TestMethod]
    public async Task RequestForAFileNotBeingAnalyzedAnswersAtOnce()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-waiting").FullName;
        try
        {
            // A folder of its own, away from other tests' temporary folders, as the editor reads the folders beside it.
            string probe = Directory.CreateDirectory(Path.Join(folder, "probe")).FullName;
            string path = Path.GetFullPath(Path.Join(probe, "Probe.asm"));
            File.WriteAllText(path, ".org $0300\n    rts\n");
            LanguageWorkspace workspace = new(new RecordingLanguageClient());

            Task<SourceAnalysis?> answer = workspace.AnalysisOfAsync(path, CancellationToken.None);

            answer.IsCompleted.Should().BeTrue();
            (await answer).Should().BeNull();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A request waiting for a document's first analysis goes on when the analysis ends without one: here a document
    ///  whose file is not on disk closes, so the attempt it schedules has nothing to read.
    /// </summary>
    /// <returns>The test.</returns>
    [TestMethod]
    public async Task WaitEndsWhenTheAnalysisEndsWithoutOne()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-waiting").FullName;
        try
        {
            string probe = Directory.CreateDirectory(Path.Join(folder, "probe")).FullName;
            string path = Path.GetFullPath(Path.Join(probe, "Unsaved.asm"));
            LanguageWorkspace workspace = new(new RecordingLanguageClient());
            workspace.Close(path);

            (await workspace.AnalysisOfAsync(path, CancellationToken.None)).Should().BeNull();
            await workspace.IdleAsync(path, CancellationToken.None);
            workspace.AnalysisOf(path).Should().BeNull();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  BASIC and Pascal do not start the SDK index; opening an assembly source does.
    /// </summary>
    [TestMethod]
    public void OnlyAssemblyDocumentsStartSdkIndexing()
    {
        RecordingLanguageClient client = new();
        LanguageWorkspace workspace = new(client);
        DocumentSyncHandler sync = new(workspace, new BasicDocuments(client), new PascalDocuments(client));
        Open("IndexProbe.bas", LanguageHost.AppleSoftId, "10 PRINT 1\n");
        Open("IndexProbe.text", LanguageHost.PascalId, "program probe; begin end.\n");
        workspace.HasStartedSdkIndexing.Should().BeFalse();

        Open("IndexProbe.asm", "retrocore-asm", "nop\n");
        workspace.HasStartedSdkIndexing.Should().BeTrue();

        void Open(string file, string language, string text) => sync.Open(new(
            new TextDocumentItem(DocumentUri.FromFileSystemPath(Path.GetFullPath(file)), language, text),
            new Position(0, 0), new ReferenceContext(IncludeDeclaration: false), "", []));
    }

    /// <summary>
    ///  A workspace symbol request starts SDK lookup without an open document, and shares the same index with other workspaces.
    /// </summary>
    /// <returns>The test.</returns>
    [TestMethod]
    public async Task WorkspacesShareTheSdkIndex()
    {
        LanguageWorkspace first = new(new RecordingLanguageClient());
        LanguageWorkspace second = new(new RecordingLanguageClient());
        WorkspaceSymbolHandler symbols = new(first);
        await symbols.Handle(LspParams.From(new JsonObject { ["query"] = "ReadLowResCoordinates" }));
        first.HasStartedSdkIndexing.Should().BeTrue();
        second.HasStartedSdkIndexing.Should().BeFalse();
        await first.StartSdkIndexing();

        List<SourceAnalysis> sdk = [.. first.SdkAnalyses()];
        sdk.Should().NotBeEmpty();
        second.SdkAnalyses().Should().Equal(sdk, (one, other) => ReferenceEquals(one, other));
    }

    /// <summary>
    ///  Threads that ask a new analysis for its documentation at once all get the same set. A hover resolves a link
    ///  against the set and then finds the analysis it came from by reference, while publishing diagnostics reads the
    ///  set on another thread; two sets left the link's hover empty.
    /// </summary>
    /// <returns>The test.</returns>
    [TestMethod]
    public async Task ConcurrentReadersShareOneDocumentationSet()
    {
        SourceAnalysis analysis = SourceAnalysis.Assemble(
            Path.Join(SdkModules.RomDirectory, "Apple2", "System", "Monitor.asm"), _ => null);

        const int Readers = 8;
        using Barrier start = new(Readers);

        // Threads of their own, so the barrier can't wait on a small thread pool; an exception fails the test.
        Task<DocumentationSet>[] readers = [.. Enumerable.Range(0, Readers).Select(_ => Task.Factory.StartNew(
            () =>
            {
                start.SignalAndWait(TimeSpan.FromMinutes(1)).Should().BeTrue("every reader starts together");
                return analysis.Documentation;
            },
            CancellationToken.None,
            TaskCreationOptions.LongRunning,
            TaskScheduler.Default))];

        DocumentationSet[] sets = await Task.WhenAll(readers);
        sets.Distinct().Should().ContainSingle().Which.Should().BeSameAs(analysis.Documentation);
    }
}
