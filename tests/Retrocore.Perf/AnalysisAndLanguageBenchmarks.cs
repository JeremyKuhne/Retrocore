// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using BenchmarkDotNet.Attributes;
using Retrocore.Assembler;
using Retrocore.Debug.Language;
using Retrocore.Hosting;

namespace Retrocore.Perf;

/// <summary>
///  Measures the assembler routine analyzer (<see cref="AnalysisRoutineEngine"/> via <see cref="AnalysisLint"/>) and
///  the language server's warm scoped symbol lookup, <c>.using</c> enumeration, cross-SDK reference search, operand
///  and operation completion, and source-text scanning hot paths.
/// </summary>
[MemoryDiagnoser]
public class AnalysisAndLanguageBenchmarks : ILanguageClient
{
    private SourceAnalysis? _businessBasic;
    private SourceAnalysis[] _sdkAnalyses = [];
    private IReadOnlyList<SymbolSite> _referenceTargets = [];
    private string _referenceWord = "";
    private string[] _scopedQueries = [];
    private (string Path, int Line)[] _usingSites = [];
    private string[][] _businessLines = [];
    private CompletionHandler? _completion;
    private LspParams? _operandCompletion;
    private LspParams? _operationCompletion;
    private int _expectedBusinessDiagnostics;
    private int _expectedLookupTotal;
    private int _expectedReferenceCount;
    private int _expectedCompletionTotal;
    private int _expectedScannedTotal;

    /// <summary>
    ///  Assembles <c>BusinessBasic.asm</c>, indexes the SDK ROMs, and validates non-empty deterministic LSP lookup,
    ///  <c>.using</c>, cross-SDK reference, and operand/operation completion workloads.
    /// </summary>
    [GlobalSetup]
    public void Setup()
    {
        string repo = Repository();
        string businessPath = Path.Join(repo, "src", "Retrocore.Machines.Apple3", "Roms", "BusinessBasic", "BusinessBasic.asm");

        _businessBasic = SourceAnalysis.Assemble(businessPath, _ => null);
        if (!_businessBasic.Result.Success)
        {
            throw new InvalidOperationException("BusinessBasic.asm failed to assemble.");
        }

        _expectedBusinessDiagnostics = new AnalysisLint().Check(_businessBasic.Result, _businessBasic.Documentation).Count;

        SdkIndex sdk = SdkIndex.For(SdkModules.RomDirectory);
        sdk.Completion.GetAwaiter().GetResult();
        _sdkAnalyses = sdk.Analyses();
        if (_sdkAnalyses.Length == 0)
        {
            throw new InvalidOperationException("SDK index returned zero analyses.");
        }

        // Collect representative scoped names (queried by plain suffix) and missing/historical probes from BusinessBasic.
        List<string> queries =
        [
            .. _businessBasic.Definitions
                .Select(site => site.Name)
                .Where(name => name.Contains("::", StringComparison.Ordinal))
                .Select(name => name[(name.LastIndexOf("::", StringComparison.Ordinal) + 2)..])
                .Distinct(StringComparer.OrdinalIgnoreCase)
                .Take(24),
            "NonExistentSymbolProbeA",
            "NonExistentSymbolProbeB",
        ];

        _scopedQueries = [.. queries];
        if (_scopedQueries.Length < 10)
        {
            throw new InvalidOperationException($"Expected scoped queries in BusinessBasic, found {_scopedQueries.Length}.");
        }

        // Collect member lines in BusinessBasic that have active .using scopes (e.g. DiskStuf2.asm, FileStuf.asm),
        // and locate a real member instruction line for both operand (!IsOperation) and operation (IsOperation) completion.
        List<(string Path, int Line)> usingSites = [];
        List<string[]> memberLines = [];
        string? completionMember = null;
        int operandLine = -1;
        int operandCol = -1;
        int opLine = -1;
        int opCol = -1;
        foreach (string member in _businessBasic.Members.OrderBy(path => path, StringComparer.OrdinalIgnoreCase))
        {
            string[] lines = _businessBasic.LinesOf(member);
            memberLines.Add(lines);
            for (int line = 0; line < lines.Length; line++)
            {
                if (usingSites.Count < 16 && _businessBasic.ScopesAt(member, line).Any(scope => scope.Usings.Count != 0))
                {
                    usingSites.Add((member, line));
                    break;
                }
            }

            if (completionMember is null)
            {
                int foundOperandLine = -1;
                int foundOperandCol = -1;
                int foundOpLine = -1;
                int foundOpCol = -1;
                for (int line = 0; line < lines.Length; line++)
                {
                    string raw = lines[line];
                    if (SourceText.CommentStart(raw) == 0) { continue; }
                    int comment = SourceText.CommentStart(raw);
                    string code = comment < 0 ? raw : raw[..comment];
                    if (foundOperandLine < 0 && code.Length >= 10 && code.StartsWith("    lda ", StringComparison.OrdinalIgnoreCase))
                    {
                        string beforeOperand = raw[..9];
                        if (!SourceText.IsOperation(beforeOperand) && SourceText.CommentStart(beforeOperand) < 0)
                        {
                            foundOperandLine = line;
                            foundOperandCol = 9;
                        }
                    }
                    else if (foundOpLine < 0 && code.Length >= 7 && code.StartsWith("    rts", StringComparison.OrdinalIgnoreCase))
                    {
                        string beforeOp = raw[..6];
                        if (SourceText.IsOperation(beforeOp) && SourceText.CommentStart(beforeOp) < 0)
                        {
                            foundOpLine = line;
                            foundOpCol = 6;
                        }
                    }

                    if (foundOperandLine >= 0 && foundOpLine >= 0)
                    {
                        completionMember = member;
                        operandLine = foundOperandLine;
                        operandCol = foundOperandCol;
                        opLine = foundOpLine;
                        opCol = foundOpCol;
                        break;
                    }
                }
            }
        }

        _usingSites = [.. usingSites];
        _businessLines = [.. memberLines];
        if (_usingSites.Length == 0 || completionMember is null)
        {
            throw new InvalidOperationException($"Missing .using sites ({_usingSites.Length}) or completion member.");
        }

        // Pick a symbol defined in an SDK header shared across multiple SDK ROM analyses (e.g. Microsoft BASIC / Apple II).
        Dictionary<string, int> memberFrequency = [with(StringComparer.OrdinalIgnoreCase)];
        foreach (SourceAnalysis sdkAnalysis in _sdkAnalyses)
        {
            foreach (string member in sdkAnalysis.Members)
            {
                memberFrequency[member] = memberFrequency.GetValueOrDefault(member) + 1;
            }
        }

        SymbolSite? sharedTarget = null;
        SourceAnalysis? definingSdk = null;
        foreach (SourceAnalysis sdkAnalysis in _sdkAnalyses)
        {
            SymbolSite? candidate = sdkAnalysis.Definitions.FirstOrDefault(
                site => site.Kind != SymbolSiteKind.Macro && memberFrequency.GetValueOrDefault(site.Path) >= 3);

            if (candidate is not null)
            {
                definingSdk = sdkAnalysis;
                sharedTarget = candidate;
                break;
            }
        }

        if (sharedTarget is null || definingSdk is null)
        {
            definingSdk = _sdkAnalyses[0];
            sharedTarget = definingSdk.Definitions.First(site => site.Kind != SymbolSiteKind.Macro);
        }

        _referenceWord = sharedTarget.Name;
        _referenceTargets = definingSdk.Find(_referenceWord);

        // Open BusinessBasic root and its completion member in LanguageWorkspace.
        LanguageWorkspace workspace = new(this);
        workspace.StartSdkIndexing().GetAwaiter().GetResult();
        workspace.Update(businessPath, File.ReadAllText(businessPath));
        workspace.IdleAsync(businessPath, CancellationToken.None).GetAwaiter().GetResult();
        workspace.Update(completionMember, File.ReadAllText(completionMember));
        workspace.IdleAsync(completionMember, CancellationToken.None).GetAwaiter().GetResult();

        _completion = new CompletionHandler(workspace, new BasicDocuments(this));
        DocumentUri uri = DocumentUri.FromFileSystemPath(completionMember);
        TextDocumentItem doc = new(uri, "retrocore-asm", "");
        ReferenceContext refCtx = new(IncludeDeclaration: false);
        _operandCompletion = new LspParams(doc, new Position(operandLine, operandCol), refCtx, "", []);
        _operationCompletion = new LspParams(doc, new Position(opLine, opCol), refCtx, "", []);

        _expectedLookupTotal = ComputeLookupAndUsedNames();
        _expectedReferenceCount = SymbolReferences.Find(
            _referenceWord,
            _referenceTargets,
            _sdkAnalyses,
            _sdkAnalyses,
            includeDeclaration: true).Count;

        _expectedCompletionTotal = ComputeCompletions();
        _expectedScannedTotal = ComputeScannedNames();

        if (_expectedLookupTotal <= 0 || _expectedReferenceCount <= 0 || _expectedCompletionTotal <= 0 || _expectedScannedTotal <= 0)
        {
            throw new InvalidOperationException("One or more benchmark workloads returned zero items.");
        }
    }

    /// <summary>
    ///  Validates that benchmarked workloads still produce exact expected results.
    /// </summary>
    [GlobalCleanup]
    public void Cleanup()
    {
        if (WarmScopedLookupAndUsedNames() != _expectedLookupTotal
            || SymbolReferencesAcrossSdk() != _expectedReferenceCount
            || WarmCompletionOperandAndOperation() != _expectedCompletionTotal
            || SourceTextCodeNamesAndLocals() != _expectedScannedTotal)
        {
            throw new InvalidOperationException("Benchmark workload output drifted from Setup baseline.");
        }
    }

    /// <summary>
    ///  Runs cold <see cref="AnalysisLint"/> abstract interpretation over <c>BusinessBasic.asm</c>.
    /// </summary>
    /// <returns>Diagnostic count.</returns>
    [Benchmark]
    public int AnalysisLintColdBusinessBasic()
    {
        SourceAnalysis business = _businessBasic ?? throw new InvalidOperationException("Setup not run.");
        int count = new AnalysisLint().Check(business.Result, business.Documentation).Count;
        return count == _expectedBusinessDiagnostics
            ? count
            : throw new InvalidOperationException($"Expected {_expectedBusinessDiagnostics}, got {count}.");
    }

    /// <summary>
    ///  Resolves warm scoped/unqualified symbol queries and enumerates <c>.using</c>-imported names across
    ///  <c>BusinessBasic.asm</c>.
    /// </summary>
    /// <returns>Total matched symbol sites.</returns>
    [Benchmark]
    public int WarmScopedLookupAndUsedNames() => ComputeLookupAndUsedNames();

    /// <summary>
    ///  Finds all references to a shared SDK symbol across all indexed SDK ROM analyses.
    /// </summary>
    /// <returns>Reference count.</returns>
    [Benchmark]
    public int SymbolReferencesAcrossSdk() =>
        SymbolReferences.Find(_referenceWord, _referenceTargets, _sdkAnalyses, _sdkAnalyses, includeDeclaration: true).Count;

    /// <summary>
    ///  Answers one warm operand completion request (including <c>.using</c> names) and one warm operation completion
    ///  request on an open <c>BusinessBasic</c> member source.
    /// </summary>
    /// <returns>Total completion items returned.</returns>
    [Benchmark]
    public int WarmCompletionOperandAndOperation() => ComputeCompletions();

    /// <summary>
    ///  Scans <c>BusinessBasic.asm</c>'s member lines with <see cref="SourceText.CodeNames"/>,
    ///  <see cref="SourceText.IsOperation"/>, and <see cref="SourceText.LocalDefinition"/>.
    /// </summary>
    /// <returns>Scanned identifier count.</returns>
    [Benchmark]
    public int SourceTextCodeNamesAndLocals() => ComputeScannedNames();

    void ILanguageClient.PublishDiagnostics(DocumentUri uri, IEnumerable<Diagnostic> diagnostics)
    {
    }

    private int ComputeLookupAndUsedNames()
    {
        SourceAnalysis business = _businessBasic ?? throw new InvalidOperationException("Setup not run.");
        int count = 0;
        for (int i = 0; i < _scopedQueries.Length; i++)
        {
            count += business.Find(_scopedQueries[i]).Count;
        }

        for (int i = 0; i < _usingSites.Length; i++)
        {
            (string path, int line) = _usingSites[i];
            foreach ((string _, SymbolSite _) in business.UsedNames(path, line))
            {
                count++;
            }
        }

        return count;
    }

    private int ComputeCompletions()
    {
        CompletionHandler handler = _completion ?? throw new InvalidOperationException("Setup not run.");
        LspParams operand = _operandCompletion ?? throw new InvalidOperationException("Setup not run.");
        LspParams operation = _operationCompletion ?? throw new InvalidOperationException("Setup not run.");
        int count = handler.Handle(operand).GetAwaiter().GetResult().Count;
        count += handler.Handle(operation).GetAwaiter().GetResult().Count;
        return count;
    }

    private int ComputeScannedNames()
    {
        int count = 0;
        for (int f = 0; f < _businessLines.Length; f++)
        {
            string[] lines = _businessLines[f];
            foreach ((int _, int _, string _) in SourceText.CodeNames(lines))
            {
                count++;
            }

            if (lines.Length > 20)
            {
                if (SourceText.IsOperation(lines[10])) { count++; }
                if (SourceText.LocalDefinition(lines, "@done", lines.Length / 2) is not null) { count++; }
            }
        }

        return count;
    }

    private static string Repository()
    {
        for (string? directory = AppContext.BaseDirectory; directory is not null; directory = Path.GetDirectoryName(directory))
        {
            if (Directory.Exists(Path.Join(directory, ".git")) || File.Exists(Path.Join(directory, ".git")))
            {
                return directory;
            }
        }

        throw new InvalidOperationException("The benchmark runs from inside the repository.");
    }
}
