// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.RegularExpressions;
using BenchmarkDotNet.Attributes;
using Retrocore.Assembler;
using Retrocore.Debug.Language;
using Retrocore.Documentation;

namespace Retrocore.Perf;

/// <summary>
///  Measures the language server's work on a large root after an edit: the edit path that publishes the first
///  diagnostics (the assembly and the documentation lint), and the static analyses that follow it off that path
///  (<see cref="AnalysisLint"/>), from nothing, again with nothing changed, and after an operand changed.
/// </summary>
[MemoryDiagnoser]
public partial class AnalysisLintBenchmarks
{
    private SourceAnalysis? _root;
    private SourceAnalysis[] _edited = [];
    private AnalysisLint _warm = new();
    private AnalysisLint _editing = new();
    private int _turn;

    private SourceAnalysis Analysis => _root ?? throw new InvalidOperationException("Setup has not run.");
    private int _expected;

    /// <summary>
    ///  Gets or sets the root, by its path under the repository's <c>src</c>.
    /// </summary>
    [Params(
        "Retrocore.Machines.Acorn/Roms/Mos.asm",
        "Retrocore.Machines.Apple3/Roms/BusinessBasic/BusinessBasic.asm",
        "Retrocore.Machines.Apple2/Roms/AppleSoft/AppleSoft.asm")]
    public string Root { get; set; } = "";

    /// <summary>
    ///  Assembles the root, and two versions of it with one operand changed, and records what the analyses find,
    ///  outside timing.
    /// </summary>
    [GlobalSetup]
    public void Setup()
    {
        string path = Path.Join(Repository(), "src", Root);
        _root = SourceAnalysis.Assemble(path, _ => null);
        if (!Analysis.Result.Success) { throw new InvalidOperationException($"{Root} does not assemble."); }

        // An edit as typing makes one: a load's constant changed in the first member with one, which moves nothing.
        (string member, Match load) = Analysis.Members
            .Select(file => (file, Load().Match(File.ReadAllText(file))))
            .First(pair => pair.Item2.Success);

        string text = File.ReadAllText(member);
        _edited = [.. new[] { "1", "2" }.Select(digit =>
        {
            string changed = text[..load.Groups["value"].Index] + digit + text[(load.Groups["value"].Index + load.Groups["value"].Length)..];
            SourceAnalysis analysis = SourceAnalysis.Assemble(path, file => file == member ? changed : null);
            return analysis.Result.Success ? analysis : throw new InvalidOperationException($"The edit in {member} does not assemble.");
        })];

        _expected = new AnalysisLint().Check(Analysis.Result, Analysis.Documentation).Count;
        _warm = new();
        _warm.Check(Analysis.Result, Analysis.Documentation);
        _editing = new();
        _editing.Check(_edited[1].Result, _edited[1].Documentation);
        Console.WriteLine($"{Root}: {Analysis.Members.Count} files, {_expected} analysis diagnostics, edit in {Path.GetFileName(member)}");
    }

    /// <summary>
    ///  The root assembled and its documentation linted without the SDK.
    ///  See <see cref="EditorPublishBenchmarks"/> for the full diagnostics path.
    /// </summary>
    /// <returns>The number of diagnostics.</returns>
    [Benchmark(Baseline = true)]
    public int EditPath()
    {
        SourceAnalysis analysis = SourceAnalysis.Assemble(Analysis.Root, _ => null);
        DocumentationResolver resolver = new(
            analysis.Documentation,
            [],
            isDirective: name => DirectiveDocs.Describe(name) is not null,
            isInstruction: InstructionDocs.IsMnemonic);

        return resolver.Lint([], DocumentationRules.NameRules).Count;
    }

    /// <summary>
    ///  The analyses from nothing, as on the first analysis of a root.
    /// </summary>
    /// <returns>The number of diagnostics.</returns>
    [Benchmark]
    public int AnalysesCold() => Checked(new AnalysisLint().Check(Analysis.Result, Analysis.Documentation).Count);

    /// <summary>
    ///  The analyses again with no byte or contract changed, as after typing in a comment.
    /// </summary>
    /// <returns>The number of diagnostics.</returns>
    [Benchmark]
    public int AnalysesUnchanged() => Checked(_warm.Check(Analysis.Result, Analysis.Documentation).Count);

    /// <summary>
    ///  The analyses after one operand changed, each run the other of two versions.
    /// </summary>
    /// <returns>The number of routines analyzed afresh.</returns>
    [Benchmark]
    public int AnalysesAfterEdit()
    {
        SourceAnalysis edited = _edited[_turn++ & 1];
        _editing.Check(edited.Result, edited.Documentation);
        return _editing.Made;
    }

    private int Checked(int count) =>
        count == _expected ? count : throw new InvalidOperationException($"{count} diagnostics, expected {_expected}.");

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

    [GeneratedRegex(@"^\s+ld[axy] #(?<value>[0-9])\s*(;|$)", RegexOptions.Multiline)]
    private static partial Regex Load();
}
