// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Debug.Language;

namespace Retrocore.Tests;

/// <summary>
///  The static analyses in the editor: published after the other diagnostics, turned off by an exclusion where the
///  promise is, and given the quick fix that writes one there.
/// </summary>
[TestClass]
public class AnalysisLintEditorTests
{
    private const string Source = """
        .cpu Mos6502
        .org $6000
        ;; Clears A.
        ;; Keeps: X
        ClearA:
            lda #0
            ldx #1 ; one
            rts
        """;

    /// <summary>
    ///  A <c>Keeps:</c> the code breaks is a warning at the change, coded with its rule, with its section as related
    ///  information; the change's line has a comment, so the quick fix that ignores it goes above the routine's
    ///  <c>;;</c> block, and an exclusion there turns the warning off.
    /// </summary>
    /// <returns>The test.</returns>
    [TestMethod]
    public async Task KeepsWarningsArePublishedAndIgnoredWithThePromise()
    {
        string directory = Directory.CreateTempSubdirectory("retrocore-analysis").FullName;
        try
        {
            string path = Path.Join(directory, "test.asm");
            string text = Source.ReplaceLineEndings("\n");
            File.WriteAllText(path, text);
            RecordingLanguageClient client = new();
            LanguageWorkspace workspace = new(client);
            DocumentUri uri = DocumentUri.FromFileSystemPath(path);
            workspace.Update(path, text);
            List<Diagnostic> published = await client.Wait(uri, found => found.Any(diagnostic => diagnostic.Code == "keeps"));
            Diagnostic keeps = published.Should().ContainSingle(diagnostic => diagnostic.Code == "keeps").Subject;
            keeps.Range.Start.Line.Should().Be(6);
            keeps.Severity.Should().Be(DiagnosticSeverity.Warning);
            keeps.RelatedInformation.Should().ContainSingle().Which.Location.Range.Start.Line.Should().Be(3);

            string[] lines = text.Split('\n');
            JsonArray actions = LintEditor.Actions(uri.Text, lines, [(JsonNode)keeps.ToJson()]);
            JsonNode? promise = actions.Single(action => action?["title"]?.GetValue<string>() == "Ignore keeps:X for the comment that promises it");
            promise?["edit"]?["changes"]?[uri.Text]?[0]?["newText"]?.GetValue<string>().Should().Be("; retrocore: ignore=keeps:X\n");

            string ignored = text.Replace(";; Clears A.", "; retrocore: ignore=keeps:X -- a test\n;; Clears A.", StringComparison.Ordinal);
            workspace.Update(path, ignored);
            await workspace.IdleAsync(path, CancellationToken.None);
            published = await client.Wait(uri, found => !found.Any(diagnostic => diagnostic.Code == "keeps"));
            published.Should().NotContain(diagnostic => diagnostic.Code == "keeps" || diagnostic.Code == "exclusion");
        }
        finally
        {
            Directory.Delete(directory, recursive: true);
        }
    }

    /// <summary>
    ///  The assembler's warnings are published with the other diagnostics, each coded with its rule, and an exclusion
    ///  turns one off.
    /// </summary>
    /// <returns>The test.</returns>
    [TestMethod]
    public async Task AssemblerWarningsArePublished()
    {
        string directory = Directory.CreateTempSubdirectory("retrocore-warnings").FullName;
        try
        {
            string path = Path.Join(directory, "test.asm");
            const string Text = ".cpu Mos6502\n.org $6000\n    jmp ($12FF)\n";
            File.WriteAllText(path, Text);
            RecordingLanguageClient client = new();
            LanguageWorkspace workspace = new(client);
            DocumentUri uri = DocumentUri.FromFileSystemPath(path);
            workspace.Update(path, Text);
            List<Diagnostic> published = await client.Wait(uri, found => found.Any(diagnostic => diagnostic.Code == "indirect-page-wrap"));
            Diagnostic warning = published.Should().ContainSingle(diagnostic => diagnostic.Code == "indirect-page-wrap").Subject;
            warning.Range.Start.Line.Should().Be(2);
            warning.Severity.Should().Be(DiagnosticSeverity.Warning);

            workspace.Update(path, Text.Replace("($12FF)", "($12FF) ; retrocore: ignore=indirect-page-wrap -- a test", StringComparison.Ordinal));
            await workspace.IdleAsync(path, CancellationToken.None);
            published = await client.Wait(uri, found => !found.Any(diagnostic => diagnostic.Code == "indirect-page-wrap"));
            published.Should().NotContain(diagnostic => diagnostic.Code == "indirect-page-wrap" || diagnostic.Code == "exclusion");
        }
        finally
        {
            Directory.Delete(directory, recursive: true);
        }
    }
}
