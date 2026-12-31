// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug.Language;
using Retrocore.Documentation;
using Retrocore.Hosting;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

// Includes changed on disk, which the client reports as watched files: the roots that read one are analyzed again,
// unless an editor has it open.
public sealed partial class LanguageAnalysisTests
{
    /// <summary>
    ///  An include two roots share, open in no editor, rewritten on disk: both roots' hovers and the include's
    ///  diagnostics describe the new text once the client reports the change. Once an editor opens it, its text wins
    ///  over a change on disk.
    /// </summary>
    /// <returns>The test.</returns>
    [TestMethod]
    public async Task WatchedChangeToAClosedSharedIncludeReanalyzesItsRoots()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-watched").FullName;
        try
        {
            string defs = Path.GetFullPath(Path.Join(folder, "defs.inc"));
            string first = Path.GetFullPath(Path.Join(folder, "first.asm"));
            string second = Path.GetFullPath(Path.Join(folder, "second.asm"));
            static string Root(int origin) => $".cpu Mos6502\n.org ${origin:X4}\n.include \"defs.inc\"\n    lda Buffer\n    rts\n";
            File.WriteAllText(defs, "Buffer = $0300\n");
            File.WriteAllText(first, Root(0x1000));
            File.WriteAllText(second, Root(0x2000));

            await SdkIndex.For(SdkModules.RomDirectory).Completion;
            RecordingLanguageClient client = new();
            LanguageWorkspace workspace = new(client);
            HoverHandler handler = new(workspace, new BasicDocuments(client));
            DocumentUri defsUri = DocumentUri.FromFileSystemPath(defs);
            async Task<string> HoverLoad(string root) =>
                (await handler.Handle(Request(DocumentUri.FromFileSystemPath(root), 3, 5)))?.Contents.Value ?? "";

            async Task<string> Settled(string root, string expected)
            {
                for (int attempt = 0; ; attempt++)
                {
                    await workspace.IdleAsync(root, CancellationToken.None);
                    string found = await HoverLoad(root);
                    if (found.Contains(expected, StringComparison.Ordinal) || attempt == 100) { return found; }
                    await Task.Delay(100);
                }
            }

            foreach (string root in new[] { first, second })
            {
                workspace.Update(root, File.ReadAllText(root));
                (await Settled(root, "Address: `Buffer` = `$0300`")).Should().Contain("Address: `Buffer` = `$0300`");
            }

            // Closed: the disk is the include's text, for every root that reads it.
            File.WriteAllText(defs, ";; See <MissingWatchedLink>.\nBuffer = $0400\n");
            WatchedChange(workspace, defs, type: 2);
            foreach (string root in new[] { first, second })
            {
                (await Settled(root, "Address: `Buffer` = `$0400`")).Should().Contain(
                    "Address: `Buffer` = `$0400`", $"{Path.GetFileName(root)} reads the include from disk");
            }

            List<Diagnostic> found = await client.Wait(defsUri, diagnostics => diagnostics.Any(IsWatchedLink));
            found.Where(IsWatchedLink).Should().NotBeEmpty("the include's new text has a link that does not resolve");

            // Open: the editor's text wins, and a change on disk reanalyzes nothing.
            workspace.Update(defs, "Buffer = $0500\n");
            foreach (string root in new[] { first, second })
            {
                workspace.Update(root, File.ReadAllText(root));
                (await Settled(root, "Address: `Buffer` = `$0500`")).Should().Contain("Address: `Buffer` = `$0500`");
            }

            SourceAnalysis?[] opened = [workspace.AnalysisOf(first), workspace.AnalysisOf(second)];
            File.WriteAllText(defs, "Buffer = $0600\n");
            WatchedChange(workspace, defs, type: 2);
            foreach (string root in new[] { first, second })
            {
                SourceAnalysis analysis = workspace.AnalysisOf(root) ?? throw new AssertFailedException("No analysis.");
                workspace.IsCurrent(analysis, root).Should().BeTrue("nothing is scheduled for {0}", root);
                (await HoverLoad(root)).Should().Contain(
                    "Address: `Buffer` = `$0500`", "the open include's text wins over disk");
            }

            await workspace.IdleAsync(first, CancellationToken.None);
            await workspace.IdleAsync(second, CancellationToken.None);
            SourceAnalysis?[] after = [workspace.AnalysisOf(first), workspace.AnalysisOf(second)];
            after.Should().Equal(opened, "nothing is analyzed again");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        static bool IsWatchedLink(Diagnostic diagnostic) =>
            diagnostic.Code == DocumentationRules.Link
                && diagnostic.Message.Contains("MissingWatchedLink", StringComparison.Ordinal);
    }

    /// <summary>
    ///  A root whose include is missing assembles once the include is created on disk and the client reports it.
    /// </summary>
    /// <returns>The test.</returns>
    [TestMethod]
    public async Task WatchedCreationOfAMissingIncludeReanalyzesItsRoot()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-watched").FullName;
        try
        {
            string later = Path.GetFullPath(Path.Join(folder, "later.inc"));
            string root = Path.GetFullPath(Path.Join(folder, "main.asm"));
            File.WriteAllText(root, ".cpu Mos6502\n.org $1000\n.include \"later.inc\"\n    lda Buffer\n    rts\n");

            // Indexed first, as indexing reanalyzes every root, which would find the include without the watcher.
            await SdkIndex.For(SdkModules.RomDirectory).Completion;
            RecordingLanguageClient client = new();
            LanguageWorkspace workspace = new(client);
            DocumentUri uri = DocumentUri.FromFileSystemPath(root);
            workspace.Update(root, File.ReadAllText(root));
            List<Diagnostic> missing = await client.Wait(uri, diagnostics => diagnostics.Any(IsError));
            missing.Where(IsError).Should().NotBeEmpty("the include is missing");
            await workspace.IdleAsync(root, CancellationToken.None);

            File.WriteAllText(later, "Buffer = $0300\n");
            WatchedChange(workspace, later, type: 1);

            List<Diagnostic> created = await client.Wait(uri, diagnostics => !diagnostics.Any(IsError));
            created.Where(IsError).Should().BeEmpty("the include now exists");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        static bool IsError(Diagnostic diagnostic) => diagnostic.Severity == DiagnosticSeverity.Error;
    }

    /// <summary>
    ///  Editing or deleting <c>Bibliography.md</c> on disk through watched-file notifications invalidates the cached
    ///  bibliography and republishes citation diagnostics for open assembly sources.
    /// </summary>
    /// <returns>The test.</returns>
    [TestMethod]
    public async Task WatchedChangeToBibliographyRepublishesDiagnostics()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-watched-bib").FullName;
        try
        {
            string bibliography = Path.GetFullPath(Path.Join(folder, "Bibliography.md"));
            string root = Path.GetFullPath(Path.Join(folder, "Cite.asm"));
            string text = """
                .cpu Mos6502
                .org $1000
                ;; Prints a character.
                ;; Also: COUT (NEWBOOK)
                CharacterOut:
                    rts
                """.ReplaceLineEndings("\n");

            File.WriteAllText(
                bibliography,
                "| Key | Title | Year | Publisher | Link |\n| --- | --- | --- | --- | --- |\n"
                    + "| OLDBOOK | The Old Book | 1978 | Me | |\n");

            File.WriteAllText(root, text);

            await SdkIndex.For(SdkModules.RomDirectory).Completion;
            RecordingLanguageClient client = new();
            LanguageWorkspace workspace = new(client);
            workspace.SetEnabledRules([DocumentationRules.Also]);
            await workspace.StartSdkIndexing();
            DocumentUri uri = DocumentUri.FromFileSystemPath(root);
            workspace.Update(root, text);

            List<Diagnostic> initial = await client.Wait(uri, diagnostics => diagnostics.Any(IsUnknownKey));
            initial.Where(IsUnknownKey).Should().NotBeEmpty("NEWBOOK is not yet in Bibliography.md");
            await workspace.IdleAsync(root, CancellationToken.None);

            File.WriteAllText(
                bibliography,
                "| Key | Title | Year | Publisher | Link |\n| --- | --- | --- | --- | --- |\n"
                    + "| OLDBOOK | The Old Book | 1978 | Me | |\n"
                    + "| NEWBOOK | The New Book | 1980 | Me | |\n");

            WatchedChange(workspace, bibliography, type: 2);

            List<Diagnostic> updated = await client.Wait(uri, diagnostics => !diagnostics.Any(IsUnknownKey));
            updated.Where(IsUnknownKey).Should().BeEmpty("Bibliography.md now defines NEWBOOK");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        static bool IsUnknownKey(Diagnostic diagnostic) =>
            diagnostic.Code == DocumentationRules.Also
                && diagnostic.Message.Contains("NEWBOOK", StringComparison.Ordinal);
    }

    // The client's report of a watched file changed on disk: LSP's change type, 1 created, 2 changed, 3 deleted.
    private static void WatchedChange(LanguageWorkspace workspace, string path, int type)
    {
        JsonObject change = new() { ["uri"] = DocumentUri.FromFileSystemPath(path).Text, ["type"] = type };
        LanguageHost.WatchedFilesChanged(workspace, new JsonObject { ["changes"] = new JsonArray(change) });
    }
}
