// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Debug.Language;
using Retrocore.Pascal.Source;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the language server's Apple Pascal features: the lint's problems, hover for documentation comments and
///  historical names, go to definition, and the outline, for a file read as part of the program that includes it.
/// </summary>
[TestClass]
public sealed class PascalLanguageTests
{
    private string _folder = "";

    /// <summary>
    ///  Makes a folder for the test's files.
    /// </summary>
    [TestInitialize]
    public void MakeFolder() => _folder = Directory.CreateTempSubdirectory("pascal").FullName;

    /// <summary>
    ///  Removes the test's folder.
    /// </summary>
    [TestCleanup]
    public void RemoveFolder() => Directory.Delete(_folder, recursive: true);

    /// <summary>
    ///  An included file, opened alone, is read as part of its program: its problems are the lint's, and a name it
    ///  uses from the main file is found there.
    /// </summary>
    /// <returns>The test.</returns>
    [TestMethod]
    public async Task IncludedFileIsReadWithItsProgram()
    {
        // The routine's BEGIN, the one at the start of its line, in lower case: whatever the checkout's line endings.
        string[] partLines = PascalLexer.Lines(PascalSourceTests.Part);
        int begin = Array.FindLastIndex(partLines, text => text == "BEGIN");
        partLines[begin] = "begin";
        string part = Write("PART.TEXT", string.Join('\n', partLines));
        Write("SAMPLE.TEXT", PascalSourceTests.Sample);
        RecordingLanguageClient client = new();
        (DocumentSyncHandler sync, HoverHandler hover, DefinitionHandler definition, _) = Handlers(client);
        DocumentUri uri = Open(sync, part);

        List<Diagnostic> problems = await client.Wait(uri, found => found.Count > 0);
        Diagnostic problem = problems.Should().ContainSingle().Which;
        problem.Code.Should().Be("case");
        problem.Message.Should().Contain("BEGIN");

        string[] lines = File.ReadAllLines(part);
        int line = Array.FindIndex(lines, text => text.Contains("INCR(", StringComparison.Ordinal));
        Position at = new(line, lines[line].IndexOf("INCR", StringComparison.Ordinal) + 1);

        string text = (await hover.Handle(Request(uri, at)))?.Contents.Value ?? "";
        text.Should().Contain("FUNCTION Increment");
        text.Should().Contain("`INCR` is a historical name of `Increment`.");
        text.Should().Contain("Adds one to a number, as `Increment` does.");
        text.Should().Contain("**Parameters:** Number = the number");
        text.Should().Contain("**Also:** `INCR`").And.NotContain("UCSD20").And.NotContain("UCSD Pascal");

        List<LspLocation> definitions = [.. await definition.Handle(Request(uri, at))];
        LspLocation found = definitions.Should().ContainSingle().Which;
        found.Uri.GetFileSystemPath().Should().EndWith("SAMPLE.TEXT");
        string[] sample = File.ReadAllLines(Path.Join(_folder, "SAMPLE.TEXT"));
        sample[found.Range.Start.Line].Should().StartWith("FUNCTION Increment");
    }

    /// <summary>
    ///  The style rules are off until the settings name them, and the rules on real problems always run.
    /// </summary>
    /// <returns>The test.</returns>
    [TestMethod]
    public async Task StyleRulesAreOffByDefault()
    {
        string path = Write(
            "hello.pas",
            "program hello;\n(*$I GONE*)\nvar my_count: integer;\nbegin\n\t{ say hello }\n\twriteln('hi')\nend.\n");

        RecordingLanguageClient client = new();
        LanguageWorkspace workspace = new(client);
        PascalDocuments pascal = new(client);
        DocumentUri uri = Open(new(workspace, new(client), pascal), path);
        (await client.Wait(uri, found => found.Count > 0)).Select(problem => problem.Code).Should().Equal("include");

        JsonObject rules = new() { ["rules"] = new JsonArray("tab", "name-style", "placement") };
        LanguageHost.LintRulesChanged(workspace, pascal, rules);
        (await client.Wait(uri, found => found.Count > 1)).Select(problem => problem.Code)
            .Should().Equal("include", "name-style", "tab", "tab");
    }

    /// <summary>
    ///  A link in a documentation comment hovers and leads to what it names.
    /// </summary>
    /// <returns>The test.</returns>
    [TestMethod]
    public async Task LinksInCommentsLeadToTheirDeclarations()
    {
        string sample = Write("SAMPLE.TEXT", PascalSourceTests.Sample);
        Write("PART.TEXT", PascalSourceTests.Part);
        (DocumentSyncHandler sync, HoverHandler hover, DefinitionHandler definition, _) = Handlers(new RecordingLanguageClient());
        DocumentUri uri = Open(sync, sample);

        string[] lines = File.ReadAllLines(sample);
        int line = Array.FindIndex(lines, text => text.Contains("<Increment>", StringComparison.Ordinal));
        Position at = new(line, lines[line].IndexOf("<Increment>", StringComparison.Ordinal) + 2);

        ((await hover.Handle(Request(uri, at)))?.Contents.Value).Should().Contain("FUNCTION Increment");
        List<LspLocation> definitions = [.. await definition.Handle(Request(uri, at))];
        lines[definitions.Should().ContainSingle().Which.Range.Start.Line].Should().StartWith("FUNCTION Increment");
    }

    /// <summary>
    ///  The outline lists a file's routines, types, constants and variables, with what a routine or record declares
    ///  under it.
    /// </summary>
    /// <returns>The test.</returns>
    [TestMethod]
    public async Task OutlineListsDeclarations()
    {
        string sample = Write("SAMPLE.TEXT", PascalSourceTests.Sample);
        string part = Write("PART.TEXT", PascalSourceTests.Part);
        (DocumentSyncHandler sync, _, _, DocumentSymbolHandler outline) = Handlers(new RecordingLanguageClient());
        DocumentUri uri = Open(sync, sample);

        List<DocumentSymbol> symbols = [.. await outline.Handle(Request(uri, new Position(0, 0))) ?? []];
        symbols.Select(symbol => symbol.Name).Should().Equal("Sample", "MaxItems", "Item", "Count", "First", "Increment");
        (symbols.Single(symbol => symbol.Name == "Item").Children ?? []).Select(child => child.Name)
            .Should().Equal("Value", "Next");

        symbols.Single(symbol => symbol.Name == "Increment").Children.Should().BeNull();

        DocumentUri included = Open(sync, part);
        symbols = [.. await outline.Handle(Request(included, new Position(0, 0))) ?? []];
        DocumentSymbol report = symbols.Should().ContainSingle().Which;
        report.Name.Should().Be("Report");
        (report.Children ?? []).Select(child => child.Name).Should().Equal("WriteLine");
    }

    /// <summary>
    ///  Find all references lists a declaration's uses by any of its names; completion and code actions offer the
    ///  assembly's nothing.
    /// </summary>
    /// <returns>The test.</returns>
    [TestMethod]
    public async Task ReferencesAndNoAssemblyFeatures()
    {
        Write("SAMPLE.PAS", PascalSourceTests.Sample.Replace("(*$I PART*)", "(*$I PART.PAS*)", StringComparison.Ordinal));
        string part = Write("PART.PAS", PascalSourceTests.Part);
        RecordingLanguageClient client = new();
        LanguageWorkspace workspace = new(client);
        BasicDocuments basic = new(client);
        PascalDocuments pascal = new(client);
        DocumentSyncHandler sync = new(workspace, basic, pascal);
        DocumentUri uri = Open(sync, part);

        // The .pas main file beside it is its program, so Increment is found through it.
        string[] lines = File.ReadAllLines(part);
        int line = Array.FindIndex(lines, text => text.Contains("INCR(", StringComparison.Ordinal));
        Position at = new(line, lines[line].IndexOf("INCR", StringComparison.Ordinal) + 1);
        List<LspLocation> uses = [.. await new ReferencesHandler(workspace, basic, pascal).Handle(Request(uri, at)) ?? []];
        uses.Select(use => Path.GetFileName(use.Uri.GetFileSystemPath())).Should().BeEquivalentTo(["SAMPLE.PAS", "SAMPLE.PAS", "PART.PAS"]);

        (await new CompletionHandler(workspace, basic, pascal).Handle(Request(uri, at))).Should().BeEmpty();
        JsonNode? actions = new CodeActionHandler(workspace, basic, pascal).Handle(new JsonObject
        {
            ["textDocument"] = new JsonObject { ["uri"] = uri.Text },
            ["context"] = new JsonObject
            {
                ["diagnostics"] = new JsonArray(new Diagnostic
                {
                    Range = new LspRange(line, 0, line, 4),
                    Code = "line-length",
                    Message = "Line is over 80 columns, the Editor's."
                }.ToJson())
            }
        });

        (actions as JsonArray).Should().BeEmpty();
    }

    /// <summary>
    ///  An include that holds a segment's nested procedures outlines them, though the segment is declared in the
    ///  file that includes it.
    /// </summary>
    /// <returns>The test.</returns>
    [TestMethod]
    public async Task OutlineOfAnIncludedSegmentBody()
    {
        Write("MAIN.TEXT", "PROGRAM Main;\nSEGMENT PROCEDURE BODYPART;\n(*$I BODY*)\nBEGIN END;\nBEGIN END.\n");
        string body = Write("BODY.TEXT", "PROCEDURE Inner;\nVAR Count: INTEGER;\nBEGIN END;\n");
        (DocumentSyncHandler sync, _, _, DocumentSymbolHandler outline) = Handlers(new RecordingLanguageClient());
        DocumentUri uri = Open(sync, body);

        List<DocumentSymbol> symbols = [.. await outline.Handle(Request(uri, new Position(0, 0))) ?? []];
        DocumentSymbol inner = symbols.Should().ContainSingle().Which;
        inner.Name.Should().Be("Inner");
        (inner.Children ?? []).Select(child => child.Name).Should().Equal("Count");

        // A FORWARD routine's body in an include outlines nothing of it, as its heading is elsewhere; nor do an
        // anonymous record's fields show at the top.
        Write("MAIN2.TEXT", "PROGRAM Main2;\nVAR R: RECORD A: INTEGER END;\nPROCEDURE Foo(N: INTEGER); FORWARD;\n(*$I BODY2*)\nBEGIN END.\n");
        string body2 = Write("BODY2.TEXT", "PROCEDURE Foo;\nVAR Count: INTEGER;\nBEGIN END;\n");
        uri = Open(sync, body2);
        symbols = [.. await outline.Handle(Request(uri, new Position(0, 0))) ?? []];
        symbols.Should().BeEmpty();
        uri = Open(sync, Path.Join(_folder, "MAIN2.TEXT"));
        symbols = [.. await outline.Handle(Request(uri, new Position(0, 0))) ?? []];
        symbols.Select(symbol => symbol.Name).Should().Equal("Main2", "R", "Foo");
    }

    /// <summary>
    ///  An include two main files read is checked with the first in name order, the one hover uses, whichever was
    ///  opened first.
    /// </summary>
    /// <returns>The test.</returns>
    [TestMethod]
    public async Task SharedIncludeIsCheckedWithTheFirstMainFile()
    {
        // In A's program, Length is its variable; in B's, the standard identifier, which the lint wants in capitals.
        Write("AMAIN.TEXT", "PROGRAM AMain;\nVAR Length: INTEGER;\n(*$I SHARED*)\nBEGIN END.\n");
        string second = Write("BMAIN.TEXT", "PROGRAM BMain;\n(*$I SHARED*)\nBEGIN END.\n");
        string shared = Write("SHARED.TEXT", "PROCEDURE Store;\nBEGIN\n  Length := 1\nEND;\n");
        RecordingLanguageClient client = new();
        (DocumentSyncHandler sync, HoverHandler hover, _, _) = Handlers(client);
        Open(sync, second);
        DocumentUri uri = Open(sync, shared);

        (await client.Wait(uri, _ => true)).Should().BeEmpty();
        string text = (await hover.Handle(Request(uri, new Position(2, 3))))?.Contents.Value ?? "";
        text.Should().Contain("VAR Length");
    }

    private static (DocumentSyncHandler, HoverHandler, DefinitionHandler, DocumentSymbolHandler) Handlers(
        RecordingLanguageClient client)
    {
        LanguageWorkspace workspace = new(client);
        BasicDocuments basic = new(client);
        PascalDocuments pascal = new(client);
        pascal.SetEnabledRules(PascalLint.StyleRules);
        return (
            new DocumentSyncHandler(workspace, basic, pascal),
            new HoverHandler(workspace, basic, pascal),
            new DefinitionHandler(workspace, basic, pascal),
            new DocumentSymbolHandler(workspace, basic, pascal));
    }

    private static DocumentUri Open(DocumentSyncHandler sync, string path)
    {
        DocumentUri uri = DocumentUri.FromFileSystemPath(path);
        sync.Open(Request(uri, new Position(0, 0), File.ReadAllText(path)));
        return uri;
    }

    private static LspParams Request(DocumentUri uri, Position position, string text = "") => new(
        new TextDocumentItem(uri, LanguageHost.PascalId, text),
        position,
        new ReferenceContext(IncludeDeclaration: false),
        "",
        []);

    private string Write(string name, string text)
    {
        string path = Path.Join(_folder, name);
        File.WriteAllText(path, text);
        return path;
    }
}
