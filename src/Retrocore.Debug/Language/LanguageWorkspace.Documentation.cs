// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Documentation;
using Retrocore.Isa;
using System.Runtime.InteropServices;
using NativeAssembler = Retrocore.Assembler.Assembler;

namespace Retrocore.Debug.Language;

internal sealed partial class LanguageWorkspace
{
    // Each root's static analyses, which keep routines' analyses from one edit to the next.
    private readonly System.Collections.Concurrent.ConcurrentDictionary<string, AnalysisLint> _lints =
        new(StringComparer.OrdinalIgnoreCase);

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
    internal DocumentationResolver ResolverFor(SourceAnalysis analysis) => new(
        analysis.Documentation,
        analysis.OtherModules(SdkAnalyses()).Select(sdk => sdk.Documentation),
        isDirective: name => DirectiveDocs.Describe(name) is not null,
        isInstruction: InstructionDocs.IsMnemonic,
        readText: path => OpenText(path) ?? (File.Exists(path) ? File.ReadAllText(path) : null),
        root: RepositoryRoot(analysis.Root))
    {
        Bibliography = SourceBibliography.For(analysis.Root, analysis.Members),
        IgnoreUnlinkedName = IgnoreUnlinkedName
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
        foreach (DocumentationDiagnostic diagnostic in ResolverFor(analysis).Lint(own, DocumentationRules.NameRules))
        {
            string path = Path.GetFullPath(diagnostic.Path);
            if (!byFile.TryGetValue(path, out List<Diagnostic>? list)) { byFile[path] = list = []; }
            (string Name, string? Alternative)? fix = replacements.TryGetValue(diagnostic, out var found) ? found : null;
            list.Add(LintEditor.ToDiagnostic(diagnostic, LineRange(path, diagnostic.Line, 0), fix?.Name, fix?.Alternative));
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
        if (!_sdkIndexed || !analysis.Result.Success) { return byFile; }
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

    /// <summary>
    ///  Gets every problem the editor shows for a root source on disk, the static analyses' included, by file, once
    ///  the SDK's ROM sources are indexed, so links to their modules resolve. <c>--check-disassembly</c> reports them.
    /// </summary>
    /// <param name="root">The root's full path.</param>
    /// <param name="cancellation">Stops the check.</param>
    /// <returns>The analysis and its problems by file, the hints that fade inactive lines left out.</returns>
    internal async Task<(SourceAnalysis Analysis, Dictionary<string, List<Diagnostic>> Problems)> CheckAsync(
        string root,
        CancellationToken cancellation)
    {
        await _sdk.Completion.WaitAsync(cancellation).ConfigureAwait(continueOnCapturedContext: false);

        // The index is complete, so the documentation checks can run now rather than when SdkIndexed's continuation
        // gets to them; nothing else is open here for it to check again.
        _sdkIndexed = true;
        SourceAnalysis analysis = SourceAnalysis.Assemble(root, OpenText);
        Dictionary<string, List<Diagnostic>> problems = Diagnostics(analysis);
        foreach ((string path, List<Diagnostic> found) in AnalysisDiagnostics(analysis, cancellation))
        {
            if (!problems.TryGetValue(path, out List<Diagnostic>? list)) { problems[path] = list = []; }
            list.AddRange(found);
        }

        foreach (List<Diagnostic> list in problems.Values)
        {
            list.RemoveAll(diagnostic => diagnostic.IsUnnecessary && diagnostic.Severity == DiagnosticSeverity.Hint);
        }

        return (analysis, problems);
    }

    // Code that uses a deprecated definition, here or in the SDK, gets a warning at each use.
    private IEnumerable<DocumentationDiagnostic> Deprecated(SourceAnalysis analysis)
    {
        List<DocumentationTopic> deprecated = [.. SdkAnalyses().Append(analysis)
            .SelectMany(source => source.Documentation.Topics)
            .Where(topic => topic.Section("Deprecated") is not null)];

        if (deprecated.Count == 0) { yield break; }
        foreach (string member in analysis.Members)
        {
            string[] lines = analysis.LinesOf(member);
            for (int line = 0; line < lines.Length; line++)
            {
                if (analysis.Result.SkippedLines?.IsAssembled(member, line) == false) { continue; }
                int comment = SourceText.CommentStart(lines[line]);
                string code = comment < 0 ? lines[line] : lines[line][..comment];
                foreach (DocumentationTopic topic in deprecated)
                {
                    string name = topic.Name[(topic.Name.LastIndexOf(':') + 1)..];
                    bool definition = topic.Line == line && string.Equals(topic.Path, member, StringComparison.OrdinalIgnoreCase);
                    if (!definition && Mentions(analysis, member, lines, line, code, name))
                    {
                        string reason = topic.Section("Deprecated")?.Text ?? "";
                        yield return new(
                            $"{name} is deprecated. {reason}".Trim(),
                            member,
                            line,
                            DocumentationSeverity.Warning,
                            DocumentationRules.Deprecated)
                        {
                            Name = name
                        };
                    }
                }
            }
        }
    }

    // Code written with a historical name gets an information message at each use, which a quick fix replaces with
    // the definition's current name. A name that two definitions give is the assembler's error instead. Where a
    // .using makes the name mean another definition, the use gets a warning, since code typed in from a listing
    // would mean the old name's definition; its quick fixes write either name. A MACRO-10 source, such as Microsoft's
    // m6502.asm or an overlay on it, gets only the names its own build gives: no MACRO-10 build can include the SDK's
    // native modules, so their definitions are out of its reach, and its names are the ones those modules cite.
    private List<DocumentationDiagnostic> HistoricalNames(
        SourceAnalysis analysis,
        Dictionary<DocumentationDiagnostic, (string Name, string? Alternative)> replacements)
    {
        List<DocumentationDiagnostic> diagnostics = [];
        Dictionary<string, string?> current = [with(StringComparer.Ordinal)];
        HashSet<string> own = [with(StringComparer.Ordinal)];

        // The old names a MACRO-10 source may use: those its build gives, or, while it has errors and the assembler
        // has no table of them, those its build's documentation gives.
        HashSet<string> macro10Names = [with(StringComparer.Ordinal)];
        foreach (DocumentationSet set in analysis.OtherModules(SdkAnalyses()).Select(sdk => sdk.Documentation).Prepend(analysis.Documentation))
        {
            bool thisBuild = ReferenceEquals(set, analysis.Documentation);
            foreach (string name in set.AlsoNames)
            {
                // A name a root symbol has is never historical; one a scope defines is checked at each use, below.
                if (analysis.Defines(name)) { continue; }

                // The file's own build gives its old names first: an SDK module's Also: of the same spelling, which
                // the build does not include, neither replaces nor cancels one the build gives.
                if (!thisBuild && own.Contains(name)) { continue; }

                IReadOnlyList<DocumentationTopic> topics = set.FindAlso(name, thisBuild);
                IReadOnlyList<string> symbols = topics.Count == 1 ? set.SymbolsOf(topics[0], name, thisBuild) : [];
                string? replacement = symbols.Count == 1 ? symbols[0] : null;
                current[name] = current.TryGetValue(name, out string? earlier) && earlier != replacement ? null : replacement;

                // Only a name the build gives takes precedence, and only for the definition it gives it to: the
                // assembler's own table of historical names says so. Anything else stays as ambiguous with the SDK's
                // as before. While the file has errors there is no such table, and the text alone cannot say what
                // the assembler would make of conditions, repeats, macros and scoped includes, so the merge behaves
                // as before then.
                bool given = replacement is not null
                    && topics.Count == 1
                    && analysis.Result.Success
                    && analysis.Result.HistoricalNames.TryGetValue(name, out AssemblySymbol? target)
                    && target.Name == replacement;

                if (thisBuild && given)
                {
                    own.Add(name);
                }

                if (thisBuild && (given || !analysis.Result.Success))
                {
                    macro10Names.Add(name);
                }
            }
        }

        if (current.Count == 0) { return diagnostics; }
        foreach (string member in analysis.Members)
        {
            bool macro10 = analysis.UsesMacro10(member);
            if (macro10 && macro10Names.Count == 0) { continue; }
            string[] lines = analysis.LinesOf(member);
            foreach ((int line, int start, string name) in SourceText.CodeNames(lines))
            {
                if (!current.TryGetValue(name, out string? replacement)
                    || replacement is null
                    || (macro10 && !macro10Names.Contains(name))
                    || analysis.Result.SkippedLines?.IsAssembled(member, line) == false
                    || IsNonSymbolSyntax(analysis, member, lines, line, start, name.Length))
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

    // Whether code uses a name as a whole word outside a definition or reserved syntax.
    private static bool Mentions(SourceAnalysis analysis, string path, string[] lines, int line, string code, string name)
    {
        int index = 0;
        while ((index = code.IndexOf(name, index, StringComparison.Ordinal)) >= 0)
        {
            int end = index + name.Length;
            bool start = index == 0 || !SourceText.IsNameCharacter(code[index - 1]);
            bool finish = end == code.Length || !SourceText.IsNameCharacter(code[end]);
            bool label = index == 0 && end < code.Length && code[end] == ':';
            if (start
                && finish
                && !label
                && index != 0
                && !IsNonSymbolSyntax(analysis, path, lines, line, index, name.Length))
            {
                return true;
            }

            index = end;
        }

        return false;
    }

    private static bool IsNonSymbolSyntax(SourceAnalysis analysis, string path, string[] lines, int line, int start, int length)
    {
        ReadOnlyMemory<char> text = lines[line].AsMemory();
        AssemblyStatement? statement = NativeAssembler.ParseLine(text, line, out ReadOnlySpan<char> directive, out _);
        if (directive.Equals(".ifdef", StringComparison.OrdinalIgnoreCase)
            || directive.Equals(".ifndef", StringComparison.OrdinalIgnoreCase)
            || IsDefinitionProbe(text.Span, start, length))
        {
            return true;
        }

        if (statement is { Kind: AssemblyStatementKind.Section })
        {
            ReadOnlyMemory<char> section = statement.Operand.Memory;
            int comma = section.Span.IndexOf(',');
            return MemoryMarshal.TryGetString(section, out _, out int sectionStart, out int sectionSize)
                && start >= sectionStart
                && start + length <= sectionStart + (comma < 0 ? sectionSize : comma);
        }

        if (statement is not { Kind: AssemblyStatementKind.Instruction } || analysis.UsesMacro10(path))
        {
            return false;
        }

        // An 8-bit CPU's .w suffix forces absolute or extended addressing; a 68000 mnemonic's size suffix is its own.
        ReadOnlySpan<char> mnemonic = statement.OperationMemory.Span;
        bool wide = mnemonic.EndsWith(".w", StringComparison.OrdinalIgnoreCase);
        InstructionSet? cpu = analysis.InstructionSetAt(path, line, out bool ambiguous);
        bool operation = statement.OperationMemory.Equals(text.Slice(start, length));
        if (ambiguous)
        {
            return operation && InstructionDocs.IsMnemonic((wide ? mnemonic[..^2] : mnemonic).ToString());
        }

        cpu ??= SourceText.InstructionSetOf(lines, line);
        if (wide && !cpu.HasOpcodePatterns) { mnemonic = mnemonic[..^2]; }
        int id = cpu.GetMnemonic(mnemonic);
        if (id == InstructionSet.UnknownMnemonic) { return false; }
        if (operation) { return true; }

        ReadOnlyMemory<char> operand = statement.Operand.Memory;
        return MemoryMarshal.TryGetString(operand, out _, out int column, out int size)
            && start >= column
            && start + length <= column + size
            && AssemblyNameResolver.IsInstructionOperandSyntax(cpu, id, operand.Span, start - column, length);
    }

    // Definition tests look up a spelling at this point in the source; replacing it can change the test's result.
    private static bool IsDefinitionProbe(ReadOnlySpan<char> text, int start, int length)
    {
        int end = start + length;
        while (end < text.Length && (SourceText.IsNameCharacter(text[end]) || text[end] == ':')) { end++; }
        if (!text[end..].TrimStart().StartsWith(")", StringComparison.Ordinal)) { return false; }

        while (start > 0 && (SourceText.IsNameCharacter(text[start - 1]) || text[start - 1] == ':')) { start--; }
        ReadOnlySpan<char> prefix = text[..start].TrimEnd();
        if (prefix.IsEmpty || prefix[^1] != '(') { return false; }

        prefix = prefix[..^1].TrimEnd();
        int function = prefix.Length;
        while (function > 0 && SourceText.IsNameCharacter(prefix[function - 1])) { function--; }
        ReadOnlySpan<char> name = prefix[function..];
        return name.Equals(".defined", StringComparison.OrdinalIgnoreCase)
            || name.Equals(".def", StringComparison.OrdinalIgnoreCase)
            || name.Equals(".definedmacro", StringComparison.OrdinalIgnoreCase);
    }

    private static string? RepositoryRoot(string path)
    {
        for (string? directory = Path.GetDirectoryName(path); directory is not null; directory = Path.GetDirectoryName(directory))
        {
            string git = Path.Join(directory, ".git");
            if (Directory.Exists(git) || File.Exists(git)) { return directory; }
        }

        return null;
    }
}
