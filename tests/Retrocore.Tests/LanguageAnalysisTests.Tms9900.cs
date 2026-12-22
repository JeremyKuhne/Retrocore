// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug.Language;
using Retrocore.Documentation;

namespace Retrocore.Tests;

// The TMS 9900's addresses, whose @ is not part of the name after it.
public sealed partial class LanguageAnalysisTests
{
    /// <summary>
    ///  Hover, go to definition, find references and the deprecated check read the name after an address's <c>@</c>,
    ///  while a cheap local keeps its own.
    /// </summary>
    /// <returns>The test.</returns>
    [TestMethod]
    public async Task ATms9900AddressNamesItsSymbol()
    {
        const string Text = """
            .cpu TMS9900
            .scope Console
            ;; Fills it.
            ;; Deprecated: Use nothing.
            .proc Fill
                b    *R11
            .endproc
            .proc Start
                bl   @Fill
                mov  @Cursor(R3), @Cursor
            @loop:
                jmp  @loop
                b    @@loop
            .endproc
            Cursor: .dbyt 0
            .endscope
                bl   @Console::Fill
            Root:
                b    @::Root
            ;; Rests.
            ;; Also: OldRest
            Rest:
                b    @OldRest
                b    @::OldRest
            """;

        string folder = Directory.CreateTempSubdirectory("retrocore-tms9900").FullName;
        try
        {
            string path = Path.Join(folder, "main.s");
            File.WriteAllText(path, Text);
            RecordingLanguageClient client = new();
            LanguageWorkspace workspace = new(client);
            workspace.Update(path, Text);
            SourceAnalysis? analysis = await workspace.AnalysisOfAsync(path, CancellationToken.None);
            analysis.Should().NotBeNull();
            analysis.Result.Diagnostics.Should().BeEmpty();
            DocumentUri uri = DocumentUri.FromFileSystemPath(path);
            string[] lines = workspace.LinesOf(path);

            async Task<int> Definition(int line, int column)
            {
                IEnumerable<LspLocation> found =
                    await new DefinitionHandler(workspace, new BasicDocuments(client)).Handle(Request(uri, line, column));

                return found.Should().ContainSingle().Which.Range.Start.Line;
            }

            int call = Array.FindIndex(lines, line => line.Contains("@Fill", StringComparison.Ordinal));
            int at = lines[call].IndexOf('@');
            (await Definition(call, at)).Should().Be(4);
            (await Definition(call, at + 2)).Should().Be(4);
            (await Definition(call + 1, lines[call + 1].LastIndexOf('@') + 1)).Should().Be(14);
            (await Definition(call + 3, lines[call + 3].IndexOf('@') + 1)).Should().Be(10);
            (await Definition(call + 4, lines[call + 4].IndexOf('@') + 2)).Should().Be(10);
            (await Definition(16, lines[16].IndexOf("Fill", StringComparison.Ordinal))).Should().Be(4);

            (await Definition(18, lines[18].IndexOf("Root", StringComparison.Ordinal))).Should().Be(17);

            Hover? hover = await new HoverHandler(workspace, new BasicDocuments(client)).Handle(Request(uri, call, at + 1));
            (hover?.Contents.Value).Should().Contain("Fills it.");
            (hover?.Range?.Start).Should().Be(new Position(call, at + 1));

            string[] References(string name, int line, int column) =>
            [
                .. SymbolReferences.Find(
                    name,
                    LanguageHost.SitesAt(workspace, path, new Position(line, column)),
                    [analysis],
                    sdk: [],
                    includeDeclaration: false).Select(site => $"{site.Line}:{site.Column}:{site.Name}")
            ];

            References("Cursor", 14, 0).Should().Equal("9:10:Cursor", "9:23:Cursor");
            References("Fill", call, at + 1).Should().Equal("8:10:Fill", "16:10:Console::Fill");
            References("Root", 17, 0).Should().Equal("18:12:Root");

            List<Diagnostic> published = await client.Wait(
                uri,
                diagnostics => diagnostics.Any(diagnostic => diagnostic.Code == DocumentationRules.Deprecated));

            published.Where(diagnostic => diagnostic.Code == DocumentationRules.HistoricalName)
                .Select(diagnostic => diagnostic.Range.Start)
                .Should().Equal(new Position(22, 10), new Position(23, 12));

            published.Where(diagnostic => diagnostic.Code == DocumentationRules.Deprecated)
                .Select(diagnostic => diagnostic.Range.Start.Line).Should().Equal(8, 16);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }
}
