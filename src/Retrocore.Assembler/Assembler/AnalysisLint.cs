// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Collections.Concurrent;
using Retrocore.Documentation;
using Retrocore.Isa;

namespace Retrocore.Assembler;

/// <summary>
///  The static analyses of an assembled program as lint diagnostics, under <see cref="DocumentationRules.AnalysisRules"/>:
///  the <c>Keeps:</c> and <c>Uses:</c> check (<see cref="AnalysisContracts"/>), conditions that never go one way,
///  and the code only that way reaches.
/// </summary>
/// <remarks>
///  <para>
///   One instance serves one program as it is edited: it keeps each routine's analysis for the next check, which
///   takes those whose code and callees have not changed (<see cref="AnalysisRoutineCache"/>). The diagnostics are
///   before exclusions; <see cref="DocumentationExclusions.Apply"/> filters them with the rest.
///  </para>
///  <para>
///   The check runs without a memory map, as a source does not say yet what machine state it runs in: memory holds
///   where values came from but no bits of them, so a table in ROM decides no branch.
///  </para>
/// </remarks>
internal sealed class AnalysisLint
{
    private readonly ConcurrentDictionary<string, AnalysisRoutineCache> _caches = new(StringComparer.Ordinal);

    // One check at a time: a check an edit canceled finishes its current routine before the next starts, so the two
    // do not share the cache's record of what each took.
    private readonly Lock _checking = new();

    /// <summary>
    ///  Gets the number of routines the last check took from the cache.
    /// </summary>
    internal int Reused { get; private set; }

    /// <summary>
    ///  Gets the number of routines the last check analyzed afresh.
    /// </summary>
    internal int Made { get; private set; }

    /// <summary>
    ///  Checks a program.
    /// </summary>
    /// <param name="result">The assembly; one with errors is not checked.</param>
    /// <param name="documentation">Its documentation.</param>
    /// <param name="others">Other modules' documentation, for <c>Inherit:</c>.</param>
    /// <param name="cancellation">Stops the check, between routines.</param>
    /// <returns>The diagnostics, before exclusions.</returns>
    internal List<DocumentationDiagnostic> Check(
        AssemblyResult result,
        DocumentationSet documentation,
        IEnumerable<DocumentationSet>? others = null,
        CancellationToken cancellation = default)
    {
        lock (_checking)
        {
            return CheckOne(result, documentation, others, cancellation);
        }
    }

    private List<DocumentationDiagnostic> CheckOne(
        AssemblyResult result,
        DocumentationSet documentation,
        IEnumerable<DocumentationSet>? others,
        CancellationToken cancellation)
    {
        List<DocumentationDiagnostic> diagnostics = [];
        Reused = 0;
        Made = 0;
        if (!result.Success) { return diagnostics; }

        List<DocumentationSet> otherSets = others is null ? [] : [.. others];
        Dictionary<ushort, (string Path, int Line)> lines = Lines(result);
        HashSet<(string Rule, string Path, int Line, string Message)> seen = [];
        foreach (InstructionSet set in Sets(documentation))
        {
            cancellation.ThrowIfCancellationRequested();
            AnalysisRoutineCache cache = _caches.GetOrAdd(set.Name, _ => new());
            cache.Begin();
            AnalysisContracts contracts = new(result, documentation, set, documentation.Model ?? "", otherSets)
            {
                Cache = cache,
                Cancellation = cancellation
            };

            AnalysisContractReport report = contracts.Check();
            Dictionary<ushort, IReadOnlyList<ushort>> dead = contracts.DeadCode(report);
            cache.End();
            Reused += cache.Reused;
            Made += cache.Made;

            foreach (AnalysisContractFinding finding in report.Findings) { Add(Contract(finding, lines)); }
            foreach ((ushort at, bool taken) in report.FixedConditions.OrderBy(pair => pair.Key))
            {
                if (!lines.TryGetValue(at, out (string Path, int Line) where)) { continue; }
                string kind = contracts.ConditionKind(at);
                if (!taken)
                {
                    Add(new(
                        $"This {kind} is never taken: what it tests is the same on every path to it.",
                        where.Path,
                        where.Line,
                        DocumentationSeverity.Information,
                        DocumentationRules.NeverTaken)
                    {
                        Unnecessary = true
                    });
                }

                if (!dead.TryGetValue(at, out IReadOnlyList<ushort>? unreached)) { continue; }
                string cause = taken ? $"the {kind} before it is always taken" : $"the {kind} to it is never taken";
                DocumentationRelated related = new(taken ? $"This {kind} is always taken." : $"This {kind} is never taken.", where.Path, where.Line);
                foreach ((string path, int first, int last) in Runs(unreached, contracts, lines))
                {
                    Add(new($"This code never runs: {cause}.", path, first, DocumentationSeverity.Information, DocumentationRules.Unreachable)
                    {
                        LastLine = last == first ? null : last,
                        Unnecessary = true,
                        Related = [related]
                    });
                }
            }
        }

        return diagnostics;

        void Add(DocumentationDiagnostic diagnostic)
        {
            if (seen.Add((diagnostic.Rule, diagnostic.Path, diagnostic.Line, diagnostic.Message)))
            {
                diagnostics.Add(diagnostic);
            }
        }
    }

    // A Keeps: or Uses: finding, at the instruction that changes the item where there is one, else at its section.
    private static DocumentationDiagnostic Contract(AnalysisContractFinding finding, Dictionary<ushort, (string Path, int Line)> lines)
    {
        bool keeps = finding.Kind == AnalysisContractProblem.NotKept;
        string sectionName = keeps ? finding.Entry is null ? "Keeps" : "Entry" : "Uses";
        (string Path, int Line) section = Section(finding, sectionName);
        string promise = finding.Entry is { } entry && keeps
            ? $"{finding.Routine}'s entry {entry} keeps it"
            : keeps
                ? $"{finding.Routine}'s Keeps: lists it"
                : $"{finding.Routine}'s Uses:, Out: and Keeps: do not list it";

        DocumentationRelated related = new($"{finding.Routine}'s {sectionName}:", section.Path, section.Line);

        // The promise is the routine's own comment: its section, or where it inherits the section, the start of the
        // comment that does, so an exclusion above the routine's block covers it, and one above a routine others inherit
        // from does not cover theirs.
        DocumentationRelated anchor = related;
        if (!Local(finding, section))
        {
            (string ownPath, int ownLine) = Own(finding);
            anchor = new(related.Message, ownPath, ownLine);
        }

        if (finding.ChangedAt is { } at && lines.TryGetValue(at, out (string Path, int Line) where))
        {
            return new($"This changes {finding.Item} on a path to a return, but {promise}.", where.Path, where.Line, DocumentationSeverity.Warning, keeps ? DocumentationRules.Keeps : DocumentationRules.Uses)
            {
                Name = finding.Item,
                Related = [related],
                Promise = anchor
            };
        }

        string message = keeps
            ? $"{finding.Routine}'s paths to a return leave {finding.Item} changed, but {promise}."
            : $"{finding.Routine}'s paths to a return leave {finding.Item} changed, but its Uses:, Out: and Keeps: do not list it.";

        return new(message, anchor.Path, anchor.Line, DocumentationSeverity.Warning, keeps ? DocumentationRules.Keeps : DocumentationRules.Uses)
        {
            Name = finding.Item,
            Promise = anchor
        };
    }

    // The heading of the section that made the promise: in the routine's own comments, else in those of the topic it
    // inherits the section from; the start of the routine's own comment where neither has it.
    private static (string Path, int Line) Section(AnalysisContractFinding finding, string name)
    {
        for (DocumentationTopic? topic = finding.Topic; topic is not null; topic = topic.InheritedFrom)
        {
            if (Find(topic) is { } found) { return found; }
        }

        return Own(finding);

        (string Path, int Line)? Find(DocumentationTopic topic)
        {
            foreach (DocumentationComment comment in topic.Comments)
            {
                foreach (DocumentationSection section in comment.Sections)
                {
                    if (!section.Name.Equals(name, StringComparison.OrdinalIgnoreCase)) { continue; }
                    if (finding.Entry is { } entry && name == "Entry")
                    {
                        DocumentationEntry? named = section.Entries.FirstOrDefault(item => item.Name == entry);
                        if (named is null) { continue; }
                        return (comment.Path, named.Line);
                    }

                    return (comment.Path, section.Line);
                }
            }

            return null;
        }
    }

    // Whether a section's heading is in one of the routine's own comments.
    private static bool Local(AnalysisContractFinding finding, (string Path, int Line) section) =>
        finding.Topic?.Comments.Any(comment =>
            string.Equals(comment.Path, section.Path, StringComparison.OrdinalIgnoreCase)
                && comment.Line <= section.Line
                && section.Line < comment.TargetLine) == true;

    // The start of the routine's own ;; comment, which an exclusion above it covers, or its definition without one.
    private static (string Path, int Line) Own(AnalysisContractFinding finding) =>
        finding.Topic?.Comments.FirstOrDefault(comment => comment.Line < comment.TargetLine) is { } own
            ? (own.Path, own.Line)
            : (finding.Path, finding.Line);

    // The runs of unreached instructions, one after another in memory and in one file, as lines.
    private static IEnumerable<(string Path, int First, int Last)> Runs(
        IReadOnlyList<ushort> unreached,
        AnalysisContracts contracts,
        Dictionary<ushort, (string Path, int Line)> lines)
    {
        (string Path, int First, int Last)? run = null;
        ushort expected = 0;
        foreach (ushort at in unreached)
        {
            if (!lines.TryGetValue(at, out (string Path, int Line) where)) { continue; }
            if (run is { } current
                && at == expected
                && string.Equals(current.Path, where.Path, StringComparison.OrdinalIgnoreCase)
                && where.Line >= current.Last)
            {
                run = (current.Path, current.First, where.Line);
            }
            else
            {
                if (run is { } done) { yield return done; }
                run = (where.Path, where.Line, where.Line);
            }

            expected = (ushort)(at + contracts.SizeAt(at));
        }

        if (run is { } last) { yield return last; }
    }

    // The line of each instruction's statement, by address: for a macro's body, the line that invokes the macro,
    // where an exclusion can go.
    private static Dictionary<ushort, (string Path, int Line)> Lines(AssemblyResult result)
    {
        Dictionary<ushort, (string Path, int Line)> lines = [];

        // The entries name a few files between them, so each path is made full once.
        Dictionary<string, string> full = [with(StringComparer.Ordinal)];
        foreach (AssemblySourceMapEntry entry in result.SourceMap)
        {
            if (entry.Size == 0 || entry.Location is not { } location) { continue; }
            if (entry.InstructionSet?.GetMnemonic(entry.Operation) is not >= 0) { continue; }
            while (location.IsMacroExpansion && location.ExpandedFrom is { } from) { location = from; }
            if (location.Path.Length == 0 || !Path.IsPathFullyQualified(location.Path)) { continue; }
            if (!full.TryGetValue(location.Path, out string? path))
            {
                full[location.Path] = path = Path.GetFullPath(location.Path);
            }

            lines.TryAdd((ushort)entry.Address, (path, location.Line));
        }

        return lines;
    }

    // The instruction sets the documented routines are in.
    private static IEnumerable<InstructionSet> Sets(DocumentationSet documentation) => documentation.Topics
        .Where(topic => topic.Kind == DocumentationKind.Routine && topic.Value is not null)
        .Select(topic => documentation.InstructionSetAt(topic.Path, topic.Line))
        .OfType<InstructionSet>()
        .Distinct();
}
