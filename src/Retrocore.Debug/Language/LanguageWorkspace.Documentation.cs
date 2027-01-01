// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Debug.Project;
using Retrocore.Documentation;
using Retrocore.Hosting;
using System.Collections.Concurrent;
using System.Runtime.CompilerServices;

namespace Retrocore.Debug.Language;

internal sealed partial class LanguageWorkspace
{
    // Each root's static analyses, which keep routines' analyses from one edit to the next.
    private readonly ConcurrentDictionary<string, AnalysisLint> _lints =
        new(StringComparer.OrdinalIgnoreCase);

    // Short TTL absorbs bursts of hover/completion/diagnostics lookups while still picking up unwatched filesystem changes.
    private const long BibliographyCacheMilliseconds = 2_000;
    private const long RepositoryRootCacheMilliseconds = 2_000;

    private readonly Lock _bibliographyLock = new();
    private long _bibliographyGeneration;
    private readonly ConditionalWeakTable<SourceAnalysis, StrongBox<(long Generation, long CachedAt, DocumentationBibliography Value)>> _bibliographies = [];
    private readonly Dictionary<string, (long Generation, long CachedAt, DocumentationBibliography Value)> _pathBibliographies =
        [with(LibraryFile.PathComparer)];

    private readonly Lock _repositoryRootLock = new();
    private long _repositoryRootGeneration;
    private readonly Dictionary<string, (long Generation, long CachedAt, string? Root)> _repositoryRoots =
        [with(LibraryFile.PathComparer)];

    /// <summary>
    ///  Gets the cached bibliography for an analysis, avoiding repeated directory walks and disk reads per request.
    /// </summary>
    /// <param name="analysis">The analysis.</param>
    /// <returns>The bibliography.</returns>
    internal DocumentationBibliography BibliographyFor(SourceAnalysis analysis)
    {
        while (true)
        {
            long generation;
            lock (_bibliographyLock)
            {
                long now = Environment.TickCount64;
                if (_bibliographies.TryGetValue(analysis, out StrongBox<(long Generation, long CachedAt, DocumentationBibliography Value)>? cached)
                    && cached.Value.Generation == _bibliographyGeneration
                    && now - cached.Value.CachedAt < BibliographyCacheMilliseconds)
                {
                    return cached.Value.Value;
                }

                generation = _bibliographyGeneration;
            }

            DocumentationBibliography bibliography = SourceBibliography.For(analysis.Root, analysis.Members);
            lock (_bibliographyLock)
            {
                if (_bibliographyGeneration != generation)
                {
                    continue;
                }

                _bibliographies.AddOrUpdate(
                    analysis,
                    new StrongBox<(long, long, DocumentationBibliography)>((generation, Environment.TickCount64, bibliography)));

                return bibliography;
            }
        }
    }

    /// <summary>
    ///  Gets the cached bibliography for a single file path.
    /// </summary>
    /// <param name="path">The source path.</param>
    /// <returns>The bibliography.</returns>
    internal DocumentationBibliography BibliographyFor(string path)
    {
        while (true)
        {
            long generation;
            lock (_bibliographyLock)
            {
                long now = Environment.TickCount64;
                if (_pathBibliographies.TryGetValue(path, out (long Generation, long CachedAt, DocumentationBibliography Value) cached)
                    && cached.Generation == _bibliographyGeneration
                    && now - cached.CachedAt < BibliographyCacheMilliseconds)
                {
                    return cached.Value;
                }

                generation = _bibliographyGeneration;
            }

            DocumentationBibliography bibliography = SourceBibliography.For(path);
            lock (_bibliographyLock)
            {
                if (_bibliographyGeneration != generation)
                {
                    continue;
                }

                _pathBibliographies[path] = (generation, Environment.TickCount64, bibliography);
                return bibliography;
            }
        }
    }

    private void ClearBibliographyCache()
    {
        lock (_bibliographyLock)
        {
            _bibliographyGeneration++;
            _bibliographies.Clear();
            _pathBibliographies.Clear();
        }
    }

    private void ClearRepositoryRootCache()
    {
        lock (_repositoryRootLock)
        {
            _repositoryRootGeneration++;
            _repositoryRoots.Clear();
        }
    }

    /// <summary>
    ///  Creates a resolver for an analysis's documentation, reaching the SDK's ROM sources as other modules.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   See <see cref="SourceAnalysis.OtherModules"/> for which SDK modules it reaches.
    ///  </para>
    /// </remarks>
    /// <param name="analysis">The analysis.</param>
    /// <returns>The resolver.</returns>
    internal DocumentationResolver ResolverFor(SourceAnalysis analysis)
    {
        DocumentationNames? knownNames = _sdk.Value.Index.KnownNames;
        string model = ModelFor(analysis);
        return new(
            analysis.Documentation,
            analysis.OtherModules(SdkAnalyses()).Select(sdk => sdk.Documentation).OrderBy(set => ModelOrder(set.Model, model)),
            isDirective: name => DirectiveDocs.Describe(name) is not null,
            isInstruction: InstructionDocs.IsMnemonic,
            readText: path => OpenText(path) ?? (File.Exists(path) ? File.ReadAllText(path) : null),
            root: RepositoryRoot(analysis.Root))
        {
            KnownNames = knownNames,
            Bibliography = BibliographyFor(analysis),
            IgnoreUnlinkedName = IgnoreUnlinkedName,
            EnabledRules = _enabledRules,
            DisabledRules = [.. DocumentationRules.StyleRules.Except(_enabledRules)],
            IsDirectiveAt = (path, name) => DirectiveDocs.DescribeWidthAssertion(name) is not null
                && SourceText.SupportsWidthAssertions(path, analysis.LinesOf(path), analysis)
        };
    }

    /// <summary>
    ///  Gets the Apple II model whose symbol files a source's names are looked up in first, where several models' have them: its
    ///  own, or its target's machine's, or the active target's.
    /// </summary>
    /// <param name="analysis">The source's analysis, or null for one not analyzed yet.</param>
    /// <returns>The name the model's symbol files have; <c>Enhanced</c> for any other machine.</returns>
    internal static string ModelFor(SourceAnalysis? analysis)
    {
        if (analysis is not null && SourceAnalysis.ModelOf(analysis.Root) is { } own) { return own; }
        ProjectTarget? target = (analysis is null ? null : ProjectSources.Target(analysis.Root)) ?? ProjectSources.ActiveTarget;
        return target?.Machine.Id switch
        {
            "apple2-ii" => "II",
            "apple2-iiplus" => "IIPlus",
            "apple2-iie" => "Original",
            "apple2-iic" => "IIc4",
            "apple2-iic-plus" => "IIcPlus",
            _ => "Enhanced"
        };
    }

    /// <summary>
    ///  Gets the place of a model's symbol files among those a name is looked up in: the source's own model's first, and
    ///  for a II or II Plus the original IIe's next, whose AppleSoft is the II Plus's too, and for a IIc its other ROMs',
    ///  version 4's first, whose Monitor is version 3's too.
    /// </summary>
    /// <param name="other">The model of a source, or null for a source for every model.</param>
    /// <param name="model">The model the name is looked up for, as <see cref="ModelFor"/> gives it.</param>
    /// <returns>The place, from 0.</returns>
    internal static int ModelOrder(string? other, string model) => other switch
    {
        null => 0,
        _ when other == model => 0,
        "Original" when model is "II" or "IIPlus" => 1,
        "IIc4" when model.StartsWith("IIc", StringComparison.Ordinal) => 1,
        _ when other.StartsWith("IIc", StringComparison.Ordinal) && model.StartsWith("IIc", StringComparison.Ordinal) => 2,
        _ => 3
    };

    /// <summary>
    ///  Finds the documentation of a definition.
    /// </summary>
    /// <param name="site">The definition.</param>
    /// <returns>The topic, inheritance merged, with the resolver for its links; or null when undocumented.</returns>
    internal (DocumentationTopic Topic, DocumentationResolver Resolver)? TopicOf(SymbolSite site)
    {
        foreach (SourceAnalysis analysis in AllAnalyses())
        {
            if (!analysis.Members.Contains(site.Path)) { continue; }
            DocumentationSet set = analysis.Documentation;
            DocumentationTopic? topic = set.Topics.FirstOrDefault(candidate => Documents(candidate, site))
                ?? set.Find(site.Name)
                ?? set.FindRoutine(site.Name);

            if (topic is null) { continue; }
            DocumentationResolver resolver = ResolverFor(analysis);
            return (resolver.Effective(topic), resolver);
        }

        return null;
    }

    private static bool Documents(DocumentationTopic topic, SymbolSite site) =>
        topic.Comments.Any(comment =>
            comment.TargetLine == site.Line && string.Equals(comment.Path, site.Path, StringComparison.OrdinalIgnoreCase));

    /// <summary>
    ///  Gets the address a documentation link opens: the definition's file and line.
    /// </summary>
    /// <param name="target">The resolved target.</param>
    /// <param name="path">The file containing the link.</param>
    /// <returns>A file URI with a line fragment, or null.</returns>
    internal string? Href(DocumentationTarget target, string path)
    {
        if (target.Topic is { } topic)
        {
            // Where macros' bodies share the topic with other definitions of the name, the target's symbol is one of
            // them: its own comment, a definition outside the bodies first, as without the macro. Only a definition
            // in the build counts: a body the build expands once, or one outside in the build's branch. Failing
            // those, the link opens the only definition the build has, if it has just one.
            bool Gives(DocumentationComment comment) =>
                topic.Set.ReachesInBuild(comment) && topic.Set.SymbolOf(topic, comment) == target.Name;

            List<DocumentationComment> defining = [.. topic.Comments.Where(topic.Set.ReachesInBuild)];
            DocumentationComment? own = topic.Comments.Any(comment => comment.Macro is not null)
                ? topic.Comments.FirstOrDefault(comment => comment.Macro is null && Gives(comment))
                    ?? topic.Comments.FirstOrDefault(Gives)
                    ?? (defining.Count == 1 ? defining[0] : null)
                : null;

            return own is null ? FileLink(topic.Path, topic.Line) : FileLink(own.Path, own.Line);
        }

        bool macro10 = AnalysisOf(path)?.UsesMacro10(path) ?? SourceText.Macro10Dialect(path, LinesOf(path)) == true;
        foreach (SourceAnalysis analysis in AllAnalyses())
        {
            if (analysis.Find(target.Name, macro10).FirstOrDefault() is { } site)
            {
                return FileLink(site.Path, site.Line);
            }
        }

        return null;
    }

    private static string FileLink(string path, int line) => $"{new Uri(path).AbsoluteUri}#L{line + 1}";

    /// <summary>
    ///  Gets the documentation problems of an analysis as editor diagnostics, by file: the lint, uses of deprecated
    ///  definitions and of historical names, less what the files' <c>ignore=</c> exclusions turn off. Each carries
    ///  its rule's ID as its code.
    /// </summary>
    private Dictionary<string, List<Diagnostic>> DocumentationDiagnostics(SourceAnalysis analysis)
    {
        Dictionary<DocumentationDiagnostic, (string Name, string? Alternative)> replacements = [];
        // The assembler's warnings come with the documentation's, as a successful assembly gives them at once; the
        // analyses' pass reports their rules' unused exclusions, by the build each file belongs to.
        List<DocumentationDiagnostic> own =
            [.. Deprecated(analysis), .. HistoricalNames(analysis, replacements), .. AssemblyLint.Warnings(analysis.Result)];

        Dictionary<string, List<Diagnostic>> byFile = [with(StringComparer.OrdinalIgnoreCase)];
        Dictionary<string, string[]> lines = [with(StringComparer.Ordinal)];
        foreach (DocumentationDiagnostic diagnostic in ResolverFor(analysis).Lint(own, DocumentationRules.NameRules))
        {
            string path = Path.GetFullPath(diagnostic.Path);
            if (!byFile.TryGetValue(path, out List<Diagnostic>? list)) { byFile[path] = list = []; }
            if (!lines.TryGetValue(path, out string[]? text)) { lines[path] = text = LinesOf(path); }
            int line = diagnostic.Line;
            int length = line < text.Length ? text[line].Length : 0;
            (string Name, string? Alternative)? fix = replacements.TryGetValue(diagnostic, out var found) ? found : null;
            list.Add(LintEditor.ToDiagnostic(diagnostic, new LspRange(line, 0, line, length), fix?.Name, fix?.Alternative));
        }

        return byFile;
    }

    /// <summary>
    ///  Gets the static analyses' problems as editor diagnostics, by file, less what the files' <c>ignore=</c>
    ///  exclusions turn off, with information for each exclusion of an analysis rule that turns nothing off.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   They run only once the SDK is indexed, as the documentation's do, for <c>Inherit:</c> from other modules, and
    ///   only on an assembly without errors. The root's <see cref="AnalysisLint"/> keeps each routine's analysis for
    ///   the next edit.
    ///  </para>
    /// </remarks>
    /// <param name="analysis">The analysis.</param>
    /// <param name="cancellation">Stops the analyses, as a newer edit does.</param>
    /// <returns>The diagnostics by file; none when the analyses did not run.</returns>
    internal Dictionary<string, List<Diagnostic>> AnalysisDiagnostics(SourceAnalysis analysis, CancellationToken cancellation)
    {
        Dictionary<string, List<Diagnostic>> byFile = [with(StringComparer.OrdinalIgnoreCase)];
        if (!_sdkIndexed || !analysis.Result.Success || RomListing.Is(analysis.Root)) { return byFile; }
        AnalysisLint lint = _lints.GetOrAdd(analysis.Root, _ => new());
        List<DocumentationDiagnostic> found = lint.Check(
            analysis.Result,
            analysis.Documentation,
            analysis.OtherModules(SdkAnalyses()).Select(sdk => sdk.Documentation),
            cancellation);

        // Only the analysis rules' and the assembler's exclusions are checked here; the others were with the
        // documentation, which published the assembler's warnings, so those only mark their exclusions used. One in a
        // file other builds include too, as a shared BASIC source, is checked by the build the file belongs to, as the
        // CI check of the repository's sources does, since another build's code may be what it is for, and one on a
        // line conditional assembly left out is not checked.
        List<DocumentationDiagnostic> kept = [.. DocumentationExclusions.Apply(
            [.. found, .. AssemblyLint.Warnings(analysis.Result)],
            analysis.Documentation.Files,
            exclusion => (DocumentationRules.AnalysisRules.Contains(exclusion.Rule) || DocumentationRules.AssemblerRules.Contains(exclusion.Rule))
                && string.Equals(RootOf(Path.GetFullPath(exclusion.Path)), analysis.Root, StringComparison.OrdinalIgnoreCase)
                && analysis.Result.SkippedLines?.IsAssembled(exclusion.Path, exclusion.Line) != false)
            .Where(diagnostic => !DocumentationRules.AssemblerRules.Contains(diagnostic.Rule))];

        // Each file's lines read once, rather than for each diagnostic and place.
        Dictionary<string, string[]> lines = [with(StringComparer.OrdinalIgnoreCase)];
        LspRange Line(string file, int line)
        {
            string full = Path.GetFullPath(file);
            if (!lines.TryGetValue(full, out string[]? text)) { lines[full] = text = LinesOf(full); }
            int length = line >= 0 && line < text.Length ? text[line].Length : 0;
            return new LspRange(line, 0, line, length);
        }

        foreach (DocumentationDiagnostic diagnostic in kept)
        {
            cancellation.ThrowIfCancellationRequested();
            string path = Path.GetFullPath(diagnostic.Path);
            if (!byFile.TryGetValue(path, out List<Diagnostic>? list)) { byFile[path] = list = []; }
            list.Add(LintEditor.ToDiagnostic(diagnostic, Line(path, diagnostic.Line), replacement: null, lineOf: Line));
        }

        return byFile;
    }

    // Code that uses a deprecated definition, here or in the SDK, gets a warning at each use.
    private IEnumerable<DocumentationDiagnostic> Deprecated(SourceAnalysis analysis) => DeprecatedUses.FindPrepared(
        _sdk.Value.Index.NameDiagnostics.Deprecated.Concat(DeprecatedUses.Definitions(analysis.Documentation.Topics)),
        analysis.Members,
        analysis.LinesOf,
        analysis.Result.SkippedLines,
        analysis.InstructionSetAt,
        analysis.UsesMacro10);

    // Code written with a historical name gets an information message at each use, when that rule is on, which a
    // quick fix replaces with the definition's current name. A name that two definitions give is the assembler's
    // error instead. Where a .using makes the name mean another definition, the use gets a warning, since code typed in from a listing
    // would mean the old name's definition; its quick fixes write either name. A MACRO-10 source, such as Microsoft's
    // m6502.asm or an overlay on it, gets only the names its own build gives: no MACRO-10 build can include the SDK's
    // native modules, so their definitions are out of its reach, and its names are the ones those modules cite.
    private List<DocumentationDiagnostic> HistoricalNames(
        SourceAnalysis analysis,
        Dictionary<DocumentationDiagnostic, (string Name, string? Alternative)> replacements)
    {
        List<DocumentationDiagnostic> diagnostics = [];
        Dictionary<string, (string? Replacement, bool Given)> current = [with(StringComparer.Ordinal)];
        SdkNameDiagnostics sdk = _sdk.Value.Index.NameDiagnostics;

        // The old names a MACRO-10 source may use: those its build gives, or, while it has errors and the assembler
        // has no table of them, those its build's documentation gives.
        HashSet<string> macro10Names = [with(StringComparer.Ordinal)];
        DocumentationSet set = analysis.Documentation;
        foreach (string name in set.AlsoNames)
        {
            // A name a root symbol has is never historical; one a scope defines is checked at each use, below.
            if (analysis.Defines(name)) { continue; }
            IReadOnlyList<DocumentationTopic> topics = set.FindAlso(name, thisBuild: true);
            IReadOnlyList<string> symbols = topics.Count == 1 ? set.SymbolsOf(topics[0], name, thisBuild: true) : [];
            string? replacement = symbols.Count == 1 ? symbols[0] : null;

            // Only a name the assembler's own table gives takes precedence over the SDK's.
            bool given = replacement is not null
                && analysis.Result.Success
                && analysis.Result.HistoricalNames.TryGetValue(name, out AssemblySymbol? target)
                && target.Name == replacement;

            current[name] = (replacement, given);
            if (given || !analysis.Result.Success) { macro10Names.Add(name); }
        }

        foreach (string member in analysis.Members)
        {
            bool macro10 = analysis.UsesMacro10(member);
            if (macro10 && macro10Names.Count == 0) { continue; }
            string[] lines = analysis.LinesOf(member);
            foreach ((int line, int at, string word) in SourceText.CodeNames(lines))
            {
                // An addressing mode's @, as in the TMS 9900's bl @Name, is not the name's.
                bool marked = word.Length > 1 && SourceText.IsAddressingMark(lines, line, at, member, analysis);
                string name = marked ? word[1..] : word;
                int start = marked ? at + 1 : at;
                if ((macro10 && !macro10Names.Contains(name))
                    || Replacement(name) is not { } replacement
                    || analysis.Result.SkippedLines?.IsAssembled(member, line) == false
                    || DeprecatedUses.IsNonSymbolSyntax(analysis.InstructionSetAt, macro10, member, lines, line, start, name.Length))
                {
                    continue;
                }

                // A name the line's scopes or .using directives define binds there, not to the historical name; a
                // .using that does so is reported, as the code may mean the old name. A root-qualified ::Name is the
                // plain name at the root, which no scope or .using changes.
                bool root = start >= 2 && lines[line].AsSpan(start - 2, 2) is "::";
                if (!root && analysis.Bound(name, member, line) is not null)
                {
                    if (Shadowed(analysis, name, member, line, start, replacement) is { } shadowed)
                    {
                        diagnostics.Add(shadowed.Diagnostic);
                        replacements[shadowed.Diagnostic] = (shadowed.Used, replacement);
                    }

                    continue;
                }

                DocumentationDiagnostic diagnostic = new(
                    $"{name} is a historical name of {replacement}.",
                    member,
                    line,
                    DocumentationSeverity.Information,
                    DocumentationRules.HistoricalName)
                {
                    Name = name,
                    Column = start,
                    Length = name.Length
                };

                diagnostics.Add(diagnostic);
                replacements[diagnostic] = (replacement, null);
            }
        }

        return diagnostics;

        string? Replacement(string name)
        {
            if (current.TryGetValue(name, out var local) && (local.Given || local.Replacement is null))
            {
                return local.Replacement;
            }

            if (!sdk.TryHistoricalName(name, analysis, out string? inherited)) { return local.Replacement; }
            if (inherited is null || (local.Replacement is not null && local.Replacement != inherited) || analysis.Defines(name))
            {
                return null;
            }

            return inherited;
        }
    }

    // The warning for a historical name that a .using brings to another definition at a use, and that definition's
    // name; null when the code's own scopes bind it, or the .using reaches more than one definition site (even of one
    // name), so the fix would be a guess.
    private static (DocumentationDiagnostic Diagnostic, string Used)? Shadowed(
        SourceAnalysis analysis,
        string name,
        string member,
        int line,
        int start,
        string replacement)
    {
        if (analysis.BoundThroughUsing(name, member, line) is not { } used) { return null; }

        // A .using is native syntax only, and does not reach into an included file, so the names compare as the
        // native dialect's do: case matters.
        if (used.Count != 1 || used[0].Name == replacement) { return null; }
        string target = used[0].Name;
        DocumentationDiagnostic diagnostic = new(
            $"{name} is a historical name of {replacement}, but the .using in effect here makes it {target}.",
            member,
            line,
            DocumentationSeverity.Warning,
            DocumentationRules.UsingShadow)
        {
            Name = name,
            Column = start,
            Length = name.Length
        };

        return (diagnostic, target);
    }

    private string? RepositoryRoot(string path)
    {
        string? start = Path.GetDirectoryName(Path.GetFullPath(path));
        if (start is null) { return null; }

        while (true)
        {
            long generation;
            lock (_repositoryRootLock)
            {
                long now = Environment.TickCount64;
                if (_repositoryRoots.TryGetValue(start, out (long Generation, long CachedAt, string? Root) cached)
                    && cached.Generation == _repositoryRootGeneration
                    && now - cached.CachedAt < RepositoryRootCacheMilliseconds)
                {
                    return cached.Root;
                }

                generation = _repositoryRootGeneration;
            }

            string? found = null;
            for (string? directory = start; directory is not null; directory = Path.GetDirectoryName(directory))
            {
                string git = Path.Join(directory, ".git");
                if (Directory.Exists(git) || File.Exists(git))
                {
                    found = directory;
                    break;
                }
            }

            lock (_repositoryRootLock)
            {
                if (_repositoryRootGeneration != generation)
                {
                    continue;
                }

                _repositoryRoots[start] = (generation, Environment.TickCount64, found);
                return found;
            }
        }
    }
}
