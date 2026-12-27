// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json;
using BenchmarkDotNet.Attributes;
using Retrocore.Debug.Language;

namespace Retrocore.Perf;

/// <summary>
///  Measures assembly through the first editor diagnostics after an edit, with the SDK already indexed.
/// </summary>
[MemoryDiagnoser]
public class EditorPublishBenchmarks : ILanguageClient
{
    private const string TinyProgram = """
        .cpu Mos6502
        .org $0300
        ;; Stores a value in zero page.
        Start:
            lda #1
            sta $20
            inc $20
            lda $20
            sta $21
            rts
        """;

    private LanguageWorkspace? _workspace;
    private string _root = "";
    private string[] _edits = [];
    private string[] _expected = [];
    private Dictionary<string, List<Diagnostic>> _last = [];
    private int _turn;

    private LanguageWorkspace Workspace => _workspace ?? throw new InvalidOperationException("Setup has not run.");

    /// <summary>
    ///  Gets or sets the source to edit: a large SDK root or a small standalone program.
    /// </summary>
    [Params("AppleSoft.asm", "BusinessBasic.asm", "Tiny")]
    public string Root { get; set; } = "";

    /// <summary>
    ///  Waits for the SDK index and validates the two edits outside measurement.
    /// </summary>
    [GlobalSetup]
    public void Setup()
    {
        _workspace = new(this);
        _workspace.StartSdkIndexing().GetAwaiter().GetResult();
        SourceAnalysis[] sdk = [.. _workspace.SdkAnalyses()];
        if (!_workspace.IsSdkIndexed || sdk.Length <= 1)
        {
            throw new InvalidOperationException("The SDK index is not ready.");
        }

        bool tiny = Root == "Tiny";
        _root = tiny
            ? Path.Join(Path.GetDirectoryName(sdk[0].Root), "EditorPublishProbe.asm")
            : sdk.Single(analysis => Path.GetFileName(analysis.Root) == Root).Root;

        string text = tiny ? TinyProgram : File.ReadAllText(_root);
        _edits = [text + "\n; An editor comment.\n", text + "\n; Another editor comment.\n"];
        _expected = new string[_edits.Length];
        for (int edit = 0; edit < _edits.Length; edit++)
        {
            SourceAnalysis analysis = Assemble(_edits[edit]);
            if (!analysis.Result.Success || analysis.Documentation.Topics.Count == 0)
            {
                throw new InvalidOperationException($"{Root} failed to assemble or had no documentation.");
            }

            _expected[edit] = Signature(_workspace.Diagnostics(analysis));
        }

        Console.WriteLine($"{Root}: {sdk.Length} SDK roots indexed");
    }

    /// <summary>
    ///  Assembles the edited root and computes the first diagnostics the editor would receive.
    /// </summary>
    /// <returns>The number of files for which diagnostics are published.</returns>
    [Benchmark]
    public int EditToDiagnostics()
    {
        _last = Workspace.Diagnostics(Assemble(_edits[_turn++ & 1]));
        return _last.Count;
    }

    /// <summary>
    ///  Checks the complete diagnostic output from the last edit outside timing.
    /// </summary>
    [GlobalCleanup]
    public void Validate()
    {
        if (_turn != 0 && Signature(_last) != _expected[(_turn - 1) & 1])
        {
            throw new InvalidOperationException($"The diagnostics for {Root} changed during the run.");
        }
    }

    private SourceAnalysis Assemble(string text) => SourceAnalysis.Assemble(_root, path => path == _root ? text : null);

    private static string Signature(Dictionary<string, List<Diagnostic>> diagnostics) =>
        JsonSerializer.Serialize(diagnostics.OrderBy(pair => pair.Key, StringComparer.Ordinal)
            .Select(pair => new { pair.Key, Diagnostics = pair.Value.Select(diagnostic => diagnostic.ToJson()) }));

    void ILanguageClient.PublishDiagnostics(DocumentUri uri, IEnumerable<Diagnostic> diagnostics)
    {
    }
}
