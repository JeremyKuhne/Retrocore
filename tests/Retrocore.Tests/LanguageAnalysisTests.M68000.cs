// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug.Language;

namespace Retrocore.Tests;

// The editor on a 68000 source, whose mnemonics have size suffixes and no documentation yet.
public sealed partial class LanguageAnalysisTests
{
    /// <summary>
    ///  Verifies that hover and completion on a 68000 source answer without documentation, and that completion
    ///  offers size-suffixed mnemonics.
    /// </summary>
    /// <returns>The test.</returns>
    [TestMethod]
    public async Task M68000SourceHoversAndCompletes()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-m68000").FullName;
        try
        {
            string path = Path.Join(folder, "Probe.asm");
            string text = """
                .cpu M68000
                .org $FC0000
                Start:  move.w d0,d1
                        bra.w Start
                """;

            RecordingLanguageClient client = new();
            LanguageWorkspace workspace = new(client);
            workspace.Update(path, text);
            DocumentUri uri = DocumentUri.FromFileSystemPath(path);
            await workspace.AnalysisOfAsync(path, CancellationToken.None);

            HoverHandler hover = new(workspace, new BasicDocuments(client));
            (await hover.Handle(Request(uri, 2, 10))).Should().BeNull();
            (await hover.Handle(Request(uri, 3, 10))).Should().BeNull();

            List<CompletionItem> completions = await new CompletionHandler(workspace, new BasicDocuments(client))
                .Handle(Request(uri, 3, 8));

            completions.Select(item => item.Label).Should().Contain(["move.w", "bra.w", "moveq"]);

            await workspace.IdleAsync(path, CancellationToken.None);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }
}
