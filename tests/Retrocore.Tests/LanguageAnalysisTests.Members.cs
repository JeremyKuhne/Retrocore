// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Debug.Language;
using Retrocore.Documentation;

namespace Retrocore.Tests;

// The editor's handling of a struct member's historical name (docs/DocComments.md).
public sealed partial class LanguageAnalysisTests
{
    // A strict file whose struct has an anonymous union of documented members, used by their old names. The probes' old
    // names are their own: one the SDK also gives (DOS's IBCMD) would have two definitions, so no hint.
    private const string MemberProbe = """
        ; retrocore: style=strict
        ;; A probe.

        .cpu Mos6502
        .org $0300

        ;; An I/O block.
        .struct Iob
            ;; The block's type.
            ;; Also: QBTYPE (A2RM78)
            TYPE .byte
            .union
                ;; The command, before the call.
                ;; Also: QBCMD (A2RM78)
                COMMAND .byte
                ;; The status, after it.
                ;; Also: QBSTAT (A2RM78)
                STATUS .byte
            .endunion
        .endstruct

        ;; Echoes <QBCMD> and <Iob::STATUS>.
        Echo:
            lda #QBCMD
            ldy #Iob::STATUS
            rts
        """;

    // The probe's folder's own bibliography, with the document its Also: sections cite.
    private const string MemberBibliography = """
        | Key | Title | Year | Publisher | Link |
        | --- | --- | --- | --- | --- |
        | A2RM78 | A Manual | 1978 | Apple | |
        """;

    /// <summary>
    ///  Instruction mnemonics are not symbol uses, but operands of the same spelling still get name lint.
    /// </summary>
    /// <returns>The test.</returns>
    [TestMethod]
    public async Task NameLintIgnoresInstructionKeywords()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-instruction-names").FullName;
        try
        {
            string path = Path.Join(folder, "Probe.rom.asm");
            string text = """
                .cpu Z80
                .scope Statements
                ;; Runs a routine.
                ;; Also: CALL (A2RM78)
                .proc Call
                    ret
                .endproc
                ;; An old numeric value.
                ;; Deprecated: Use a new value.
                LD = 1
                .endscope
                    CALL Statements::Call
                Entry: CALL CALL
                    LD A, 2
                    LD A, Statements::LD
                .if 0
                    CALL CALL
                    LD A, Statements::LD
                .endif
                .section CALL, $0100, 1
                .rom Test.Probe, $0000, $0100
                """;

            File.WriteAllText(path, text);
            File.WriteAllText(Path.Join(folder, "Bibliography.md"), MemberBibliography);
            RecordingLanguageClient client = new();
            LanguageWorkspace workspace = new(client);
            workspace.SetEnabledRules(DocumentationRules.OptInRules);
            workspace.Update(path, text);
            SourceAnalysis? analysis = await workspace.AnalysisOfAsync(path, CancellationToken.None);
            (analysis?.Result.Success).Should().Be(expected: true);

            List<Diagnostic> published = await client.Wait(
                DocumentUri.FromFileSystemPath(path),
                diagnostics => diagnostics.Any(diagnostic => diagnostic.Code == DocumentationRules.HistoricalName)
                    && diagnostics.Any(diagnostic => diagnostic.Code == DocumentationRules.Deprecated));

            Diagnostic alias = published.Should().ContainSingle(diagnostic => diagnostic.Code == DocumentationRules.HistoricalName).Which;
            alias.Range.Start.Should().Be(new Position(12, 12));
            Diagnostic obsolete = published.Should().ContainSingle(diagnostic => diagnostic.Code == DocumentationRules.Deprecated).Which;
            obsolete.Range.Start.Line.Should().Be(14);
            await workspace.IdleAsync(path, CancellationToken.None);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Definition probes intentionally test a spelling; only ordinary uses should offer a name replacement.
    /// </summary>
    /// <returns>The test.</returns>
    [TestMethod]
    public async Task NameLintPreservesTheSpellingInDefinitionTests()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-defined-name").FullName;
        try
        {
            string path = Path.Join(folder, "Probe.asm");
            string text = """
                .assert .not .defined ( ::OLDSIZE )
                .assert .not .definedmacro(OLDSIZE)
                .ifndef OLDSIZE
                    .byte 0
                .endif
                ;; Size of the buffer.
                ;; Also: OLDSIZE (A2RM78)
                BUFFER_SIZE = 4
                .ifdef OLDSIZE
                    .byte 1
                .endif
                .assert .def(OLDSIZE)
                .assert OLDSIZE = 4
                    lda #OLDSIZE
                """;

            RecordingLanguageClient client = new();
            LanguageWorkspace workspace = new(client);
            workspace.SetEnabledRules(DocumentationRules.OptInRules);
            workspace.Update(path, text);
            SourceAnalysis? analysis = await workspace.AnalysisOfAsync(path, CancellationToken.None);
            (analysis?.Result.Success).Should().Be(expected: true);

            List<Diagnostic> published = await client.Wait(DocumentUri.FromFileSystemPath(path), diagnostics =>
                diagnostics.Any(diagnostic => diagnostic.Code == DocumentationRules.HistoricalName));

            published.Where(diagnostic => diagnostic.Code == DocumentationRules.HistoricalName)
                .Select(diagnostic => diagnostic.Range.Start).Should().Equal(new Position(12, 8), new Position(13, 9));

            await workspace.IdleAsync(path, CancellationToken.None);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  The 6809's register operands are not historical or deprecated references, but expressions can use those names.
    /// </summary>
    /// <returns>The test.</returns>
    [TestMethod]
    public async Task NameLintDistinguishes6809RegistersFromSymbols()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-register-names").FullName;
        try
        {
            string path = Path.Join(folder, "Probe.asm");
            string text = """
                .cpu M6809
                .scope Options
                ;; Option for byte access.
                ;; Also: B (A2RM78)
                OPTION_BYTE = 2
                ;; Old index offset.
                ;; Deprecated: Use a new offset.
                X = 3
                .endscope
                    tfr B,DP
                    pshs B,X
                    lda B,X
                    lda B + 1,X
                    lda #B
                    lda B
                    pshs #B
                    lda Options::X,X
                """;

            RecordingLanguageClient client = new();
            LanguageWorkspace workspace = new(client);
            workspace.SetEnabledRules(DocumentationRules.OptInRules);
            workspace.Update(path, text);
            SourceAnalysis? analysis = await workspace.AnalysisOfAsync(path, CancellationToken.None);
            (analysis?.Result.Success).Should().Be(expected: true);

            List<Diagnostic> published = await client.Wait(
                DocumentUri.FromFileSystemPath(path),
                diagnostics => diagnostics.Any(diagnostic => diagnostic.Code == DocumentationRules.HistoricalName)
                    && diagnostics.Any(diagnostic => diagnostic.Code == DocumentationRules.Deprecated));

            published.Where(diagnostic => diagnostic.Code == DocumentationRules.HistoricalName)
                .Select(diagnostic => diagnostic.Range.Start).Should().BeEquivalentTo(
                    [new Position(12, 8), new Position(13, 9), new Position(14, 8), new Position(15, 10)]);

            published.Should().ContainSingle(diagnostic => diagnostic.Code == DocumentationRules.Deprecated)
                .Which.Range.Start.Line.Should().Be(16);

            await workspace.IdleAsync(path, CancellationToken.None);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A member's old name works in the editor like any definition's: the file is clean apart from the information
    ///  hint, whose quick fix writes the qualified name; hover says whose old name it is; completion and workspace
    ///  symbols find the member by it; and go to definition lands on the member's line.
    /// </summary>
    /// <returns>The test.</returns>
    [TestMethod]
    public async Task MembersOldNamesWorkInTheEditor()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-members").FullName;
        try
        {
            string text = MemberProbe.ReplaceLineEndings("\n");
            string[] lines = text.Split('\n');
            // The editor reads the folders beside a source's, so the probe gets a folder of its own inside the
            // temporary one, away from other tests' temporary folders, which come and go while it runs.
            string probe = Directory.CreateDirectory(Path.Join(folder, "probe")).FullName;
            string path = Path.GetFullPath(Path.Join(probe, "Probe.asm"));
            File.WriteAllText(path, text);
            File.WriteAllText(Path.Join(probe, "Bibliography.md"), MemberBibliography);
            RecordingLanguageClient client = new();
            LanguageWorkspace workspace = new(client);
            workspace.SetEnabledRules(DocumentationRules.OptInRules);
            workspace.Update(path, text);
            SourceAnalysis? analysis = await workspace.AnalysisOfAsync(path, CancellationToken.None);

            analysis.Should().NotBeNull();
            DocumentUri uri = DocumentUri.FromFileSystemPath(path);

            int use = Array.FindIndex(lines, line => line.Contains("lda #QBCMD", StringComparison.Ordinal));
            int column = lines[use].IndexOf("QBCMD", StringComparison.Ordinal);
            int member = Array.FindIndex(lines, line => line.Contains("COMMAND .byte", StringComparison.Ordinal));
            LspParams at = Request(uri, use, column + 1);

            // The only problem is the hint on the old name, and its quick fix writes the qualified name.
            // The workspace can publish an earlier set first (the assembly's, before the documentation's), so wait for
            // the one that holds the hint; a wrong extra problem then times out and fails below.
            List<Diagnostic> published = await client.Wait(
                uri,
                diagnostics => diagnostics.Count == 1 && diagnostics[0].Code == DocumentationRules.HistoricalName);

            Diagnostic hint = published.Should().ContainSingle().Which;
            hint.Code.Should().Be(DocumentationRules.HistoricalName);
            hint.Message.Should().Be("QBCMD is a historical name of Iob::COMMAND.");
            hint.Range.Start.Should().Be(new Position(use, column));
            JsonNode? actions = new CodeActionHandler(workspace, new BasicDocuments(client)).Handle(new JsonObject
            {
                ["textDocument"] = new JsonObject { ["uri"] = uri.Text },
                ["context"] = new JsonObject { ["diagnostics"] = new JsonArray(hint.ToJson()) }
            });

            // Beside the fix, the lint offers exclusions that ignore the rule; the fix is the one that uses the name.
            JsonNode? fix = (actions as JsonArray)?.FirstOrDefault(
                action => action?["title"]?.GetValue<string>() == "Use Iob::COMMAND");

            JsonNode? edit = fix?["edit"]?["changes"]?[uri.Text]?[0];
            (edit?["newText"]?.GetValue<string>()).Should().Be("Iob::COMMAND");

            Hover? hover = await new HoverHandler(workspace, new BasicDocuments(client)).Handle(at);
            (hover?.Contents.Value).Should().Contain("`QBCMD` is a historical name of `Iob::COMMAND`.");

            List<CompletionItem> completions = await new CompletionHandler(workspace, new BasicDocuments(client))
                .Handle(Request(uri, use, column));

            CompletionItem completion = completions.Should().ContainSingle(item => item.Label == "Iob::COMMAND").Which;
            completion.FilterText.Should().Contain("QBCMD");

            LspParams query = Request(uri, 0, 0) with { Query = "QBCMD" };
            IEnumerable<WorkspaceSymbol> symbols = await new WorkspaceSymbolHandler(workspace).Handle(query);
            symbols.Select(symbol => symbol.Name).Should().Contain("Iob::COMMAND (QBCMD)");

            IEnumerable<LspLocation> definitions = await new DefinitionHandler(workspace, new BasicDocuments(client)).Handle(at);
            LspLocation definition = definitions.Should().ContainSingle().Which;
            definition.Range.Start.Line.Should().Be(member);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    // An old name that a .using brings to another type's member inside one procedure.
    private const string ShadowProbe = """
        ;; An I/O block.
        .struct Iob
            ;; The block's type, which a listing also calls TYPE.
            ;; Also: TYPE (A2RM78)
            TYPE .byte
            ;; The command.
            ;; Also: QBCMD (A2RM78)
            COMMAND .byte
        .endstruct

        ;; Uses an old name that the .using here brings to the old name's own definition.
        .proc Agreeing
        .using Iob
            lda #TYPE
            rts
        .endproc

        ;; Another block, with a field of the same spelling.
        .struct Other
            ;; Padding.
            PAD .byte
            ;; Its own field.
            QBCMD .byte
        .endstruct

        ;; Uses the name under a .using.
        .proc Shadowed
        .using Other
            lda #QBCMD
            rts
        .endproc

        ;; Uses the old name, which nothing shadows here, and the other field by its full name.
        .proc Plain
            lda #QBCMD
            lda #Other::QBCMD
            rts
        .endproc
        """;

    /// <summary>
    ///  A source opened as an SDK module stands in for its copy, including for historical names.
    /// </summary>
    /// <returns>The test.</returns>
    [TestMethod]
    public async Task HistoricalNamesExcludeTheSdkCopyOfTheOpenedModule()
    {
        const string Text = ".cpu Mos6502\n.org $0300\n    lda #PLOTFNS\n";
        LanguageWorkspace workspace = new(new RecordingLanguageClient());
        workspace.SetEnabledRules(DocumentationRules.OptInRules);
        await workspace.StartSdkIndexing();

        Hints("Probe.asm").Select(diagnostic => diagnostic.Message).Should()
            .Equal("PLOTFNS is a historical name of ReadLowResCoordinates.");

        Hints("AppleSoft.asm").Should().BeEmpty();

        IEnumerable<Diagnostic> Hints(string name)
        {
            string path = Path.GetFullPath(name);
            SourceAnalysis analysis = SourceAnalysis.Assemble(path, file => file == path ? Text : null);
            return workspace.Diagnostics(analysis)[path].Where(diagnostic => diagnostic.Code == DocumentationRules.HistoricalName);
        }
    }

    /// <summary>
    ///  A historical name that a <c>.using</c> makes mean another definition gets a <c>using-shadow</c> warning where
    ///  code uses it, with quick fixes that write either name; elsewhere it is an ordinary historical name, and a
    ///  qualified name is neither. A <c>.using</c> that brings the old name to its own definition is not reported. With
    ///  the opt-in rules off, as by default, the warning stays and the ordinary historical name's goes.
    /// </summary>
    /// <returns>The test.</returns>
    [TestMethod]
    public async Task ShadowedOldNamesAreReported()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-shadow").FullName;
        try
        {
            string text = ShadowProbe.ReplaceLineEndings("\n");
            string[] lines = text.Split('\n');
            string probe = Directory.CreateDirectory(Path.Join(folder, "probe")).FullName;
            string path = Path.GetFullPath(Path.Join(probe, "Shadow.asm"));
            File.WriteAllText(path, text);
            File.WriteAllText(Path.Join(probe, "Bibliography.md"), MemberBibliography);
            RecordingLanguageClient client = new();
            LanguageWorkspace workspace = new(client);
            workspace.SetEnabledRules(DocumentationRules.OptInRules);
            workspace.Update(path, text);
            DocumentUri uri = DocumentUri.FromFileSystemPath(path);

            int shadowedLine = Array.FindIndex(lines, line => line.Contains("lda #QBCMD", StringComparison.Ordinal));
            int plainLine = Array.FindLastIndex(lines, line => line.Contains("lda #QBCMD", StringComparison.Ordinal));
            List<Diagnostic> published = await client.Wait(uri, diagnostics => diagnostics.Count == 2);
            published.Select(diagnostic => (diagnostic.Code, diagnostic.Range.Start.Line, diagnostic.Message)).Should().BeEquivalentTo(
            [
                (DocumentationRules.UsingShadow, shadowedLine,
                    "QBCMD is a historical name of Iob::COMMAND, but the .using in effect here makes it Other::QBCMD."),
                (DocumentationRules.HistoricalName, plainLine, "QBCMD is a historical name of Iob::COMMAND.")
            ]);

            Diagnostic shadowed = published.Single(diagnostic => diagnostic.Code == DocumentationRules.UsingShadow);
            shadowed.Severity.Should().Be(DiagnosticSeverity.Warning);
            JsonNode? actions = new CodeActionHandler(workspace, new BasicDocuments(client)).Handle(new JsonObject
            {
                ["textDocument"] = new JsonObject { ["uri"] = uri.Text },
                ["context"] = new JsonObject { ["diagnostics"] = new JsonArray(shadowed.ToJson()) }
            });

            List<(string? Title, bool Preferred, string? Text)> fixes = [.. ((actions as JsonArray) ?? [])
                .Where(action => action?["title"]?.GetValue<string>()?.StartsWith("Use ", StringComparison.Ordinal) == true)
                .Select(action => (
                    action?["title"]?.GetValue<string>(),
                    action?["isPreferred"]?.GetValue<bool>() == true,
                    action?["edit"]?["changes"]?[uri.Text]?[0]?["newText"]?.GetValue<string>()))];

            fixes.Should().Equal(("Use Other::QBCMD", true, "Other::QBCMD"), ("Use Iob::COMMAND", false, "Iob::COMMAND"));

            LanguageHost.LintRulesChanged(workspace, new JsonObject { ["rules"] = new JsonArray() });
            (await client.Wait(uri, diagnostics => diagnostics.Count == 1))
                .Select(diagnostic => diagnostic.Code).Should().Equal(DocumentationRules.UsingShadow);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A definition in a branch of conditional assembly that the build does not take is found in the text, and is
    ///  qualified by its scope as the assembler would qualify it: it is not taken for a root name, so an old name of
    ///  the same spelling still gets its hint where code uses it, and its warning where a <c>.using</c> of the scope
    ///  makes it the scope's.
    /// </summary>
    /// <returns>The test.</returns>
    [TestMethod]
    public async Task UnassembledDefinitionsKeepTheirScope()
    {
        const string Probe = """
            ;; Picks the build.
            VARIANT = 1

            ;; An I/O block.
            .struct Iob
                ;; The block's type.
                TYPE .byte
                ;; The command.
                ;; Also: QBCMD (A2RM78)
                COMMAND .byte
            .endstruct

            ;; Constants that differ by build.
            .scope Other
            .if VARIANT
            ;; The first build's value.
            QBCMD = 1
            .else
            ;; The second build's value.
            QBCMD = 2
            .endif
            .endscope

            ;; Uses the old name, outside the scope.
            .proc Use
                lda #QBCMD
                rts
            .endproc

            ;; Uses the name under a .using of the scope.
            .proc Shadowed
            .using Other
                lda #QBCMD
                rts
            .endproc
            """;

        string folder = Directory.CreateTempSubdirectory("retrocore-unassembled").FullName;
        try
        {
            string text = Probe.ReplaceLineEndings("\n");
            string[] lines = text.Split('\n');
            string probe = Directory.CreateDirectory(Path.Join(folder, "probe")).FullName;
            string path = Path.GetFullPath(Path.Join(probe, "Builds.asm"));
            File.WriteAllText(path, text);
            File.WriteAllText(Path.Join(probe, "Bibliography.md"), MemberBibliography);
            RecordingLanguageClient client = new();
            LanguageWorkspace workspace = new(client);
            workspace.SetEnabledRules(DocumentationRules.OptInRules);
            workspace.Update(path, text);
            DocumentUri uri = DocumentUri.FromFileSystemPath(path);

            SourceAnalysis? analysis = await workspace.AnalysisOfAsync(path, CancellationToken.None);

            // The taken branch is assembled; the other is found in the text, in its scope, where the assembled one
            // already defines the name. Neither is a root name.
            int taken = Array.FindIndex(lines, line => line.Contains("QBCMD = 1", StringComparison.Ordinal));
            (analysis?.Definitions ?? []).Where(site => site.Name.EndsWith("QBCMD", StringComparison.Ordinal))
                .Select(site => (site.Name, site.Line)).Should().Equal(("Other::QBCMD", taken));

            int use = Array.FindIndex(lines, line => line.Contains("lda #QBCMD", StringComparison.Ordinal));
            int shadowed = Array.FindLastIndex(lines, line => line.Contains("lda #QBCMD", StringComparison.Ordinal));
            List<Diagnostic> published = await client.Wait(uri, diagnostics => diagnostics.Count == 2);
            published.Select(diagnostic => (diagnostic.Code, diagnostic.Range.Start.Line, diagnostic.Message)).Should().BeEquivalentTo(
            [
                (DocumentationRules.HistoricalName, use, "QBCMD is a historical name of Iob::COMMAND."),
                (DocumentationRules.UsingShadow, shadowed,
                    "QBCMD is a historical name of Iob::COMMAND, but the .using in effect here makes it Other::QBCMD.")
            ]);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A file included inside two scopes defines its text-only names in each: a definition in a branch the build
    ///  does not take is recorded once per scope, and never as a root name. That holds for a file the assembly reaches
    ///  (whose statements show where it is included) and for one whose whole content the build skips (whose
    ///  <c>.include</c> lines show it).
    /// </summary>
    [TestMethod]
    public void TextOnlyDefinitionsAreInEachScopeAFileIsIncludedIn()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-included").FullName;
        try
        {
            string main = Path.Join(folder, "Main.asm");
            File.WriteAllText(main, """
                .org $0300
                .scope First
                .include "Shared.asm"
                .include "Skipped.asm"
                .endscope
                .scope Second
                .include "Shared.asm"
                .include "Skipped.asm"
                .endscope
                """.ReplaceLineEndings("\n"));

            // This file assembles a statement; the other assembles nothing.
            File.WriteAllText(Path.Join(folder, "Shared.asm"), """
                    nop
                .if 0
                VALUE = 1
                .endif
                """.ReplaceLineEndings("\n"));

            File.WriteAllText(Path.Join(folder, "Skipped.asm"), """
                .if 0
                SKIPPED = 1
                .endif
                """.ReplaceLineEndings("\n"));

            SourceAnalysis analysis = SourceAnalysis.Assemble(Path.GetFullPath(main), _ => null);
            List<string> names = [.. analysis.Definitions.Select(site => site.Name)];
            names.Where(name => name.EndsWith("VALUE", StringComparison.Ordinal)).Should().BeEquivalentTo("First::VALUE", "Second::VALUE");
            names.Where(name => name.EndsWith("SKIPPED", StringComparison.Ordinal)).Should().BeEquivalentTo("First::SKIPPED", "Second::SKIPPED");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  In a source with errors, a text-only definition written qualified keeps its spelling rather than gaining its
    ///  scope twice, and a cheap local keeps its own, while a plain label is qualified by its scope.
    /// </summary>
    [TestMethod]
    public void TextOnlyQualifiedNamesAndCheapLocalsKeepTheirSpelling()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-spelling").FullName;
        try
        {
            string main = Path.Join(folder, "Broken.asm");
            File.WriteAllText(main, """
                .org $0300
                .scope Outer
                Outer::Written:
                    nop
                Plain:
                @loop:
                    bne @loop
                    lda #
                .endscope
                """.ReplaceLineEndings("\n"));

            SourceAnalysis analysis = SourceAnalysis.Assemble(Path.GetFullPath(main), _ => null);
            analysis.Result.Success.Should().BeFalse();
            analysis.Definitions.Select(site => site.Name).Should().Contain(["Outer::Written", "Outer::Plain", "@loop"])
                .And.NotContain(["Outer::Outer::Written", "Outer::@loop", "Plain"]);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A file named by an absolute path in an <c>.include</c> is found where the workspace's resolver finds it: a
    ///  skipped file is placed in the scope it is included in, and the root search finds the source that includes it.
    ///  A name no path can hold is passed over rather than failing the search.
    /// </summary>
    [TestMethod]
    public void AbsoluteIncludesAreFoundWhereTheResolverFindsThem()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-absolute").FullName;
        try
        {
            // The included file is in another folder, so a name resolved from the including file's folder misses it.
            string library = Directory.CreateDirectory(Path.Join(folder, "library")).FullName;
            string program = Directory.CreateDirectory(Path.Join(folder, "program")).FullName;
            string skipped = Path.GetFullPath(Path.Join(library, "Skipped.asm"));
            File.WriteAllText(skipped, """
                .if 0
                ABSOLUTE = 1
                .endif
                """.ReplaceLineEndings("\n"));

            string main = Path.GetFullPath(Path.Join(program, "Main.asm"));
            File.WriteAllText(main, $"""
                .org $0300
                .scope First
                .include "{skipped}"
                .endscope
                .include "bad{'\0'}name.asm"
                """.ReplaceLineEndings("\n"));

            SourceIncludes.IncludesOf(main).Should().Equal(skipped);
            SourceIncludes.IncludeLines(main, File.ReadAllLines(main)).Should().Equal((2, skipped));
            SourceIncludes.RootOf(skipped).Should().Be(main);

            SourceAnalysis analysis = SourceAnalysis.Assemble(main, _ => null);
            analysis.Definitions.Select(site => site.Name).Where(name => name.EndsWith("ABSOLUTE", StringComparison.Ordinal))
                .Should().Equal("First::ABSOLUTE");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  The editor names an included file by the path the assembler reads it from: a relative or parent name from
    ///  the including folder, a fully qualified one as it is, and none for a name no path can hold.
    /// </summary>
    [TestMethod]
    public void IncludesNameTheFilesTheAssemblerReads()
    {
        string folder = Path.GetFullPath(Path.Join(Path.GetTempPath(), "retrocore-paths", "program"));
        string from = Path.Join(folder, "Main.asm");
        string qualified = Path.GetFullPath(Path.Join(Path.GetTempPath(), "shared", "Library.asm"));
        string[] lines = [".include \"Library.asm\"", ".include \"../lib/Library.asm\"", $".include \"{qualified}\"", $".include \"bad{'\0'}name\""];

        SourceIncludes.IncludeLines(from, lines).Should().Equal(
            (0, Path.Join(folder, "Library.asm")),
            (1, Path.GetFullPath(Path.Join(folder, "..", "lib", "Library.asm"))),
            (2, qualified));

        LanguagePaths.Resolve(from, "Library.asm").Should().Be(Path.Join(folder, "Library.asm"));
        LanguagePaths.Resolve(from, qualified).Should().Be(qualified);
    }

    /// <summary>
    ///  On Windows, a name rooted without being fully qualified depends on current-directory state, so the editor
    ///  does not take it for an include, as the assembler rejects it; a fully qualified or relative name is.
    /// </summary>
    [TestMethod]
    [OSCondition(OperatingSystems.Windows)]
    public void CurrentDirectoryIncludesAreNotFilesOnWindows()
    {
        const string From = @"C:\work\program\Main.asm";
        string[] lines = [@".include ""\lib\Library.asm""", @".include ""C:Library.asm""", @".include ""D:\lib\Library.asm""", @".include ""lib\Library.asm"""];
        SourceIncludes.IncludeLines(From, lines).Should().Equal((2, @"D:\lib\Library.asm"), (3, @"C:\work\program\lib\Library.asm"));
    }

    private static LspParams Request(DocumentUri uri, int line, int character) =>
        new(new TextDocumentItem(uri, "retrocore-asm", ""), new Position(line, character), new ReferenceContext(IncludeDeclaration: false), "", []);
}
