// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Text.Json.Nodes;

using Retrocore.Assembler;
using Retrocore.Hosting;

namespace Retrocore.Debug.Language;

/// <summary>
///  Runs the retrocore language server over standard input and output, and holds what its handlers share.
/// </summary>
internal static partial class LanguageHost
{
    /// <summary>
    ///  The VS Code language the server serves.
    /// </summary>
    internal const string LanguageId = "retrocore-asm";

    /// <summary>
    ///  The VS Code language of MACRO-10 sources (<c>.mac</c>), served as assembly; a language of their own gives
    ///  them their own icon.
    /// </summary>
    internal const string Macro10Id = "retrocore-macro10";

    /// <summary>
    ///  The VS Code language of AppleSoft documents.
    /// </summary>
    internal const string AppleSoftId = "retrocore-applesoft";

    /// <summary>
    ///  The VS Code language of Level II BASIC documents.
    /// </summary>
    internal const string Level2Id = "retrocore-level2";

    /// <summary>
    ///  The VS Code language of Integer BASIC documents.
    /// </summary>
    internal const string IntegerId = "retrocore-integer";

    /// <summary>
    ///  The VS Code language of Business BASIC documents.
    /// </summary>
    internal const string BusinessId = "retrocore-business";

    /// <summary>
    ///  The VS Code language of Apple-1 BASIC documents.
    /// </summary>
    internal const string Apple1Id = "retrocore-apple1";

    /// <summary>
    ///  The VS Code language of Level I BASIC documents.
    /// </summary>
    internal const string Level1Id = "retrocore-level1";

    /// <summary>
    ///  The VS Code language of Color BASIC documents, with Extended and Disk Extended Color BASIC's words.
    /// </summary>
    internal const string ColorBasicId = "retrocore-colorbasic";

    /// <summary>
    ///  The VS Code language of the Dragon's BASIC documents, with DragonDOS's words.
    /// </summary>
    internal const string DragonBasicId = "retrocore-dragonbasic";

    /// <summary>
    ///  The VS Code language of BBC BASIC documents.
    /// </summary>
    internal const string BbcBasicId = "retrocore-bbcbasic";

    /// <summary>
    ///  The VS Code language of MBASIC (BASIC-80 5.21) documents.
    /// </summary>
    internal const string MbasicId = "retrocore-mbasic";

    /// <summary>
    ///  The VS Code language of TRS-80 Model 100 BASIC documents.
    /// </summary>
    internal const string Model100Id = "retrocore-model100";

    /// <summary>
    ///  The VS Code language of Commodore BASIC documents, the PET's and the VIC-20's, BASIC 4's words.
    /// </summary>
    internal const string CbmBasicId = "retrocore-cbmbasic";

    /// <summary>
    ///  The language Commodore BASIC documents had before it was <see cref="CbmBasicId"/>, which a client may still send.
    /// </summary>
    internal const string PetBasicId = "retrocore-petbasic";

    /// <summary>
    ///  The VS Code language of Atari BASIC documents.
    /// </summary>
    internal const string AtariBasicId = "retrocore-atari";

    /// <summary>
    ///  The VS Code language of the Commodore 128's BASIC 7.0 documents.
    /// </summary>
    internal const string Basic7Id = "retrocore-basic7";

    /// <summary>
    ///  The VS Code language of the Adam's SmartBASIC documents.
    /// </summary>
    internal const string SmartBasicId = "retrocore-smartbasic";

    /// <summary>
    ///  The VS Code language of the TI-99/4A's TI BASIC documents.
    /// </summary>
    internal const string TiBasicId = "retrocore-tibasic";

    /// <summary>
    ///  The VS Code language of TI Extended BASIC documents.
    /// </summary>
    internal const string TiExtendedBasicId = "retrocore-tiextendedbasic";

    /// <summary>
    ///  The VS Code language of Altair 4K BASIC documents.
    /// </summary>
    internal const string Altair4KId = "retrocore-altair4k";

    /// <summary>
    ///  The VS Code language of Altair 8K BASIC documents.
    /// </summary>
    internal const string Altair8KId = "retrocore-altair8k";

    /// <summary>
    ///  The VS Code language of Altair Extended BASIC documents.
    /// </summary>
    internal const string AltairExtendedId = "retrocore-altairextended";

    /// <summary>
    ///  The VS Code language of Altair Disk Extended BASIC documents.
    /// </summary>
    internal const string AltairDiskId = "retrocore-altairdisk";

    /// <summary>
    ///  The VS Code language of MSX BASIC documents.
    /// </summary>
    internal const string MsxBasicId = "retrocore-msx";

    /// <summary>
    ///  The VS Code language of Spectrum BASIC documents.
    /// </summary>
    internal const string SpectrumBasicId = "retrocore-spectrum";

    /// <summary>
    ///  The VS Code language of ZX81 BASIC documents.
    /// </summary>
    internal const string Zx81BasicId = "retrocore-zx81";

    /// <summary>
    ///  The VS Code language of Locomotive BASIC documents.
    /// </summary>
    internal const string LocomotiveBasicId = "retrocore-locomotive";

    /// <summary>
    ///  The VS Code language of a BASIC document whose pragma or file name gives its dialect.
    /// </summary>
    internal const string BasicId = "retrocore-basic";

    /// <summary>
    ///  The VS Code language of Apple Pascal documents.
    /// </summary>
    internal const string PascalId = "retrocore-pascal";

    private const int ByteMaximum = 0xFF;
    private const int WordMaximum = 0xFFFF;

    /// <summary>
    ///  Tests whether a language is one of the BASIC languages.
    /// </summary>
    /// <param name="languageId">The language.</param>
    /// <returns>Whether it is BASIC.</returns>
    internal static bool IsBasic(string languageId) => languageId is AppleSoftId
        or Level2Id
        or IntegerId
        or Apple1Id
        or BusinessId
        or Level1Id
        or ColorBasicId
        or DragonBasicId
        or BbcBasicId
        or MbasicId
        or Model100Id
        or CbmBasicId
        or PetBasicId
        or Basic7Id
        or AtariBasicId
        or SmartBasicId
        or TiBasicId
        or TiExtendedBasicId
        or Altair4KId
        or Altair8KId
        or AltairExtendedId
        or AltairDiskId
        or MsxBasicId
        or SpectrumBasicId
        or Zx81BasicId
        or LocomotiveBasicId
        or BasicId;

    // Serves the requests about a machine that is off (LanguageHost.Machine.cs).
    static partial void ServeMachine(JsonRpcServer server);

    /// <summary>
    ///  Serves until the client disconnects.
    /// </summary>
    /// <returns>The task.</returns>
    internal static async Task Run()
    {
        JsonRpcServer server = new(Console.OpenStandardInput(), Console.OpenStandardOutput());
        LanguageWorkspace workspace = new(server);
        BasicDocuments basic = new(server);
        PascalDocuments pascal = new(server);
        DocumentSyncHandler sync = new(workspace, basic, pascal);
        DefinitionHandler definition = new(workspace, basic, pascal);
        ReferencesHandler references = new(workspace, basic, pascal);
        HoverHandler hover = new(workspace, basic, pascal);
        CompletionHandler completion = new(workspace, basic, pascal);
        DocumentSymbolHandler documentSymbols = new(workspace, basic, pascal);
        WorkspaceSymbolHandler workspaceSymbols = new(workspace);
        CodeActionHandler codeActions = new(workspace, basic, pascal);

        server.OnRequest("initialize", _ => Capabilities());
        server.OnRequest("shutdown", (JsonObject? _) => (JsonNode?)null);
        server.OnNotification("initialized", _ => { });
        server.OnNotification("textDocument/didOpen", parameters => sync.Open(LspParams.From(parameters)));
        server.OnNotification("textDocument/didChange", parameters => sync.Change(LspParams.From(parameters)));
        server.OnNotification("textDocument/didClose", parameters => sync.Close(LspParams.From(parameters)));
        server.OnNotification("workspace/didChangeWatchedFiles", parameters =>
        {
            WatchedFilesChanged(workspace, parameters);
            pascal.FilesChanged();
        });

        server.OnNotification("retrocore/lintRules", parameters => LintRulesChanged(workspace, pascal, parameters));
        server.OnNotification("retrocore/unlinkedNameWords", parameters => UnlinkedNameWordsChanged(workspace, parameters));
        server.OnNotification("retrocore/activeTarget", parameters => ActiveTargetChanged(workspace, parameters));
        server.OnRequest("retrocore/inactiveRanges", parameters => InactiveRanges(workspace, parameters));
        server.OnRequest("retrocore/instructionModes", InstructionModes);
        server.OnRequest("textDocument/definition", parameters => Answer(definition.Handle, parameters, Locations));
        server.OnRequest("textDocument/references", parameters => Answer(references.Handle, parameters, Locations));
        server.OnRequest("textDocument/hover", parameters => Answer(hover.Handle, parameters, found => found?.ToJson()));
        server.OnRequest(
            "textDocument/completion",
            parameters => Answer(completion.Handle, parameters, items => Array(items, item => item.ToJson())));

        server.OnRequest(
            "textDocument/documentSymbol",
            parameters => Answer(documentSymbols.Handle, parameters, symbols => Array(symbols, symbol => symbol.ToJson())));

        server.OnRequest(
            "workspace/symbol",
            (parameters, cancellation) => Answer(
                request => workspaceSymbols.Handle(request, cancellation), parameters, symbols => Array(symbols, symbol => symbol.ToJson())));

        server.OnRequest("textDocument/codeAction", codeActions.Handle);
        server.OnRequest("retrocore/basic/renumber", parameters => BasicFiles.Renumber(parameters ?? []));
        server.OnRequest("retrocore/basic/list", parameters => BasicFiles.List(parameters ?? []));
        server.OnRequest("retrocore/basic/store", parameters => BasicFiles.Store(parameters ?? []));

        // A machine set up while it is off, for the Machine and Drives views with no debug session.
        ServeMachine(server);

        // The recovery journals of sessions that did not end cleanly, and what a person decides for one.
        server.OnRequest("retrocore/recovery/list", parameters => new JsonObject
        {
            ["journals"] = RecoveryJournal.Unclean(parameters)
        });

        server.OnRequest("retrocore/recovery/resolve", parameters => RecoveryJournal.Resolve(parameters ?? []));

        // Where Retrocore keeps its files on this PC, which the extension asks for rather than working them out.
        server.OnRequest("retrocore/places", (JsonObject? _) => (JsonNode?)RetrocorePlaces.Current.Describe());

        await server.Run().ConfigureAwait(continueOnCapturedContext: false);
    }

    // A watched file's change type for a new file (LSP's FileChangeType.Created).
    private const int FileCreated = 1;

    /// <summary>
    ///  Reanalyzes after files changed on disk: a configuration or project file, the roots it configures; any other
    ///  file, the roots that read it.
    /// </summary>
    /// <param name="workspace">The workspace to reanalyze.</param>
    /// <param name="parameters"><c>changes</c>, each a file's <c>uri</c> and LSP's change <c>type</c>.</param>
    internal static void WatchedFilesChanged(LanguageWorkspace workspace, JsonObject? parameters)
    {
        foreach (JsonNode? change in parameters.Array("changes") ?? [])
        {
            if (change.String("uri") is not { } uri) { continue; }
            string path = PathOf(new DocumentUri(uri));
            if (Path.GetExtension(path).Equals(".cfg", StringComparison.OrdinalIgnoreCase)
                || Path.GetFileName(path).Equals(Project.RetrocoreProject.FileName, StringComparison.OrdinalIgnoreCase))
            {
                workspace.ConfigurationChanged(path);
            }
            else
            {
                // An assembly source or include; a Pascal file, which no assembly reads, changes nothing here.
                workspace.SourceChanged(path, created: change.Int("type") == FileCreated);
            }
        }
    }

    /// <summary>
    ///  Takes the target the client made active: its project's sources are analyzed through it from now on, with its
    ///  headers, defines and CPU.
    /// </summary>
    /// <param name="workspace">The workspace to reanalyze.</param>
    /// <param name="parameters">
    ///  <c>project</c>, a <c>retrocore.json</c> or its folder, as a path or a file URI, and <c>target</c>, the target's
    ///  name, or <c>project/target</c> for one of a root file's projects; null for either clears it.
    /// </param>
    internal static void ActiveTargetChanged(LanguageWorkspace workspace, JsonObject? parameters)
    {
        string? project = parameters.String("project") is { } given ? ProjectPath(given) : null;
        (string File, string Target)? previous = ProjectSources.Active;
        ProjectSources.SetActive(project, parameters.String("target"));
        string?[] changed = [previous?.File, ProjectSources.Active?.File];
        foreach (string file in changed.OfType<string>().Distinct(StringComparer.OrdinalIgnoreCase))
        {
            workspace.ProjectChanged(file);
        }
    }

    // A project given as a file URI or a path.
    private static string ProjectPath(string project) =>
        Uri.TryCreate(project, UriKind.Absolute, out Uri? uri) && uri.IsFile ? PathOf(new DocumentUri(project)) : Path.GetFullPath(project);

    /// <summary>
    ///  Answers every form of a mnemonic for a CPU, for the instruction hover's link.
    /// </summary>
    /// <param name="parameters"><c>mnemonic</c>, and <c>cpu</c>, an instruction set's name.</param>
    /// <returns><c>markdown</c>: the forms, or null where the CPU or the mnemonic is unknown.</returns>
    internal static JsonNode? InstructionModes(JsonObject? parameters)
    {
        string? mnemonic = parameters.String("mnemonic");
        string? cpu = parameters.String("cpu");
        Retrocore.Isa.InstructionSet? set = null;
        if (cpu is not null) { _ = Retrocore.Assembler.CpuCatalog.InstructionSets.TryGetValue(cpu, out set); }
        string? markdown = mnemonic is null || set is null ? null : InstructionDocs.Describe(mnemonic, set);
        return new JsonObject { ["markdown"] = markdown };
    }

    /// <summary>
    ///  Answers which lines of a document its conditional assembly left out, for the editor to dim.
    /// </summary>
    /// <param name="workspace">The workspace.</param>
    /// <param name="parameters"><c>textDocument</c>, with the document's <c>uri</c>.</param>
    /// <returns>
    ///  <c>ranges</c>: each run of lines left out, from the start of its first line to the start of the line after
    ///  its last; null when no analysis opened the document, so nothing says which lines are.
    /// </returns>
    internal static async Task<JsonNode?> InactiveRanges(LanguageWorkspace workspace, JsonObject? parameters)
    {
        string uri = parameters?["textDocument"].String("uri") ?? throw new InvalidOperationException("Missing textDocument.uri.");
        IReadOnlyList<AssemblyLineRange>? lines = await workspace
            .InactiveLinesAsync(PathOf(new DocumentUri(uri)), CancellationToken.None)
            .ConfigureAwait(continueOnCapturedContext: false);

        return new JsonObject
        {
            ["ranges"] = lines?.Select(range => (JsonNode?)new JsonObject
            {
                ["start"] = new JsonObject { ["line"] = range.Start, ["character"] = 0 },
                ["end"] = new JsonObject { ["line"] = range.End, ["character"] = 0 }
            }).ToJsonArray()
        };
    }

    /// <summary>
    ///  Turns on the opt-in and style lint rules the client's settings name, for assembly and Pascal.
    /// </summary>
    /// <param name="workspace">The workspace to recheck.</param>
    /// <param name="pascal">The Pascal documents to recheck.</param>
    /// <param name="parameters">The rules' IDs.</param>
    internal static void LintRulesChanged(LanguageWorkspace workspace, PascalDocuments pascal, JsonObject? parameters)
    {
        JsonArray rules = parameters?["rules"] as JsonArray ?? throw new InvalidOperationException("Missing lint rules.");
        string[] enabled = [.. rules.Select(rule => rule?.GetValue<string>()
            ?? throw new InvalidOperationException("A lint rule must be a string."))];

        workspace.SetEnabledRules(enabled);
        pascal.SetEnabledRules(enabled);
    }

    /// <summary>
    ///  Applies the client's configured unlinked-name dictionaries.
    /// </summary>
    /// <param name="workspace">The workspace to recheck.</param>
    /// <param name="parameters">The common and folder-specific words.</param>
    internal static void UnlinkedNameWordsChanged(LanguageWorkspace workspace, JsonObject? parameters)
    {
        static HashSet<string> Words(JsonNode? node) =>
            node is JsonArray array
                ? new(array.Select(value => value?.GetValue<string>()
                    ?? throw new InvalidOperationException("A lint word must be a string.")), StringComparer.Ordinal)
                : throw new InvalidOperationException("The lint words must be an array.");

        HashSet<string> common = Words(parameters?["words"]);
        JsonArray folders = parameters?["folders"] as JsonArray ?? throw new InvalidOperationException("Missing lint word folders.");
        List<(string Folder, HashSet<string> Words)> configured = [];
        foreach (JsonNode? item in folders)
        {
            string uri = item.String("uri") ?? throw new InvalidOperationException("A lint word folder needs a URI.");
            // Assembly documents use file URIs; a virtual workspace folder cannot contain one.
            if (Uri.TryCreate(uri, UriKind.Absolute, out Uri? folder) && !folder.IsFile) { continue; }
            configured.Add((PathOf(new DocumentUri(uri)), Words(item?["words"])));
        }

        workspace.SetUnlinkedWords(common, configured);
    }

    // What the server does, in its answer to initialize: whole-document sync, and the features the handlers serve.
    // The client sends only the retrocore languages' documents.
    private static JsonObject Capabilities() => new()
    {
        ["capabilities"] = new JsonObject
        {
            ["textDocumentSync"] = new JsonObject
            {
                ["openClose"] = true,
                ["change"] = 1,
                ["save"] = new JsonObject { ["includeText"] = false }
            },
            ["definitionProvider"] = true,
            ["referencesProvider"] = true,
            ["hoverProvider"] = true,
            ["completionProvider"] = new JsonObject
            {
                ["triggerCharacters"] = new JsonArray(".", "=", ","),
                ["resolveProvider"] = false
            },
            ["documentSymbolProvider"] = true,
            ["workspaceSymbolProvider"] = true,
            ["codeActionProvider"] = new JsonObject { ["codeActionKinds"] = new JsonArray("quickfix") }
        },
        ["serverInfo"] = new JsonObject { ["name"] = "retrocore" }
    };

    // Runs a handler on a request's params and writes what it finds.
    private static async Task<JsonNode?> Answer<T>(
        Func<LspParams, Task<T>> handler,
        JsonObject? parameters,
        Func<T, JsonNode?> write)
    {
        T found = await handler(LspParams.From(parameters)).ConfigureAwait(continueOnCapturedContext: false);
        return write(found);
    }

    // Items as an LSP array, or null for none.
    private static JsonArray? Array<T>(IEnumerable<T>? items, Func<T, JsonObject> write) =>
        items?.Select(item => (JsonNode?)write(item)).ToJsonArray();

    // Locations as LSP lists them, or null for none.
    private static JsonArray? Locations(IEnumerable<LspLocation>? locations) => Array(locations, location => location.ToJson());

    /// <summary>
    ///  Gets a document's full path.
    /// </summary>
    /// <param name="uri">The document.</param>
    /// <returns>The path.</returns>
    internal static string PathOf(DocumentUri uri) => Path.GetFullPath(uri.GetFileSystemPath());

    /// <summary>
    ///  Formats a value as the sources write it.
    /// </summary>
    /// <param name="value">The value.</param>
    /// <returns>Hex for addresses and bytes, decimal otherwise.</returns>
    internal static string Hex(long value) => value switch
    {
        >= 0 and <= ByteMaximum => $"${value:X2}",
        >= 0 and <= WordMaximum => $"${value:X4}",
        _ => value.ToString(CultureInfo.InvariantCulture)
    };

    /// <summary>
    ///  Gets the outline kind for a definition.
    /// </summary>
    /// <param name="site">The definition.</param>
    /// <returns>The kind.</returns>
    internal static SymbolKind KindOf(SymbolSite site) => site.Kind switch
    {
        SymbolSiteKind.Constant => SymbolKind.Constant,
        SymbolSiteKind.Macro => SymbolKind.Method,
        _ => SymbolKind.Function
    };

    /// <summary>
    ///  Finds the definitions of the name under the cursor.
    /// </summary>
    /// <param name="workspace">The workspace.</param>
    /// <param name="path">The document.</param>
    /// <param name="position">The cursor.</param>
    /// <returns>The definitions; none when the cursor is not on a defined name.</returns>
    internal static IReadOnlyList<SymbolSite> SitesAt(LanguageWorkspace workspace, string path, Position position)
    {
        string[] lines = workspace.LinesOf(path);
        if (position.Line >= lines.Length) { return []; }
        SourceAnalysis? analysis = workspace.AnalysisOf(path);
        if (SourceText.NameAt(lines, position.Line, position.Character, path, analysis) is not { } word) { return []; }
        bool macro10 = analysis?.UsesMacro10(path) ?? SourceText.Macro10Dialect(path, lines) == true;
        if (analysis?.Find(word.Word, path, position.Line, macro10) is { Count: > 0 } sites) { return sites; }

        // A local label: the nearest line in this file that defines it.
        if (SourceText.LocalDefinition(lines, word.Word, position.Line, SourceText.SupportsWidthAssertions(path, lines, analysis)) is { } local)
        {
            return [local with { Path = path }];
        }

        // A name the SDK's ROM sources define.
        string model = LanguageWorkspace.ModelFor(analysis);
        IEnumerable<SourceAnalysis> sdk = workspace.SdkAnalyses().OrderBy(source => LanguageWorkspace.ModelOrder(source.Documentation.Model, model));
        return [.. sdk.SelectMany(source => source.Find(word.Word, macro10)).Take(1)];
    }
}
