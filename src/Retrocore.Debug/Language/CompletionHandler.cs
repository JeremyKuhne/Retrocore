// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Documentation;
using System.Runtime.CompilerServices;

namespace Retrocore.Debug.Language;

/// <summary>
///  Completes instructions, directives and macros where an operation goes, and the assembly's names in operands.
/// </summary>
internal sealed class CompletionHandler
{
    private readonly LanguageWorkspace _workspace;
    private readonly BasicDocuments _basic;
    private readonly PascalDocuments? _pascal;
    private readonly ConditionalWeakTable<SourceAnalysis, StrongBox<(
        bool SdkIndexed,
        Dictionary<string, string> StaticValues,
        HashSet<string> DynamicNames,
        DocumentationTopic[] DynamicTopics,
        StrongBox<Tuple<CompletionItem[], (int Index, SymbolSite Site, string Also)[]>?> MacroTemplate,
        StrongBox<Tuple<CompletionItem[], (int Index, SymbolSite Site, string Also)[]>?> SymbolTemplate)>> _summaries = [];

    /// <summary>
    ///  Creates the handler.
    /// </summary>
    /// <param name="workspace">The workspace.</param>
    /// <param name="basic">The open BASIC documents.</param>
    /// <param name="pascal">The open Pascal documents, or null for none.</param>
    public CompletionHandler(LanguageWorkspace workspace, BasicDocuments basic, PascalDocuments? pascal = null)
    {
        _workspace = workspace;
        _basic = basic;
        _pascal = pascal;
    }

    /// <summary>
    ///  Answers <c>textDocument/completion</c>.
    /// </summary>
    /// <param name="request">The request's params.</param>
    /// <returns>The completions.</returns>
    public Task<List<CompletionItem>> Handle(LspParams request)
    {
        // = and , ask only for an exclusion's rules, which BASIC has none of.
        bool ruleTrigger = request.TriggerCharacter is "=" or ",";
        if (_basic.Get(request.TextDocument.Uri) is { } basic)
        {
            if (ruleTrigger) { return Task.FromResult(new List<CompletionItem>()); }
            return Task.FromResult(BasicFeatures.Complete(basic, request.Position));
        }

        // Pascal has no completion yet, and the assembly's would be wrong for it.
        if (_pascal?.IsOpen(request.TextDocument.Uri) is true) { return Task.FromResult(new List<CompletionItem>()); }

        // Any other document that is not a file, such as an untitled one, has no assembly to complete.
        if (!Uri.TryCreate(request.TextDocument.Uri.Text, UriKind.Absolute, out Uri? parsed) || !parsed.IsFile)
        {
            return Task.FromResult(new List<CompletionItem>());
        }

        string path = LanguageHost.PathOf(request.TextDocument.Uri);
        string[] lines = _workspace.LinesOf(path);
        int line = request.Position.Line;
        string before = line < lines.Length ? lines[line][..Math.Min(request.Position.Character, lines[line].Length)] : "";
        List<CompletionItem>? rules = LintEditor.Complete(before, line);
        if (rules is not null) { return Task.FromResult(rules); }

        // In a comment, only an exclusion's rules complete; and the characters that ask for them ask for nothing else.
        if (SourceText.CommentStart(before) >= 0 || ruleTrigger)
        {
            return Task.FromResult(new List<CompletionItem>());
        }

        SourceAnalysis? analysis = _workspace.AnalysisOf(path);
        List<CompletionItem> items = [];
        if (SourceText.IsOperation(before))
        {
            SourceAnalysis? current = analysis is not null && _workspace.IsCurrent(analysis, path) ? analysis : null;
            items.AddRange(InstructionDocs.MnemonicsFor(SourceText.InstructionSetOf(lines, line, path, current)).Select(mnemonic => new CompletionItem
            {
                Label = mnemonic.ToLowerInvariant(),
                Kind = CompletionItemKind.Keyword,
                Detail = "instruction"
            }));

            bool widthAssertions = SourceText.SupportsWidthAssertions(path, lines, analysis);
            items.AddRange(DirectiveDocs.Names(widthAssertions).Select(directive => new CompletionItem
            {
                Label = directive,
                Kind = CompletionItemKind.Keyword,
                Detail = DirectiveDocs.Describe(directive, widthAssertions)
            }));

            if (analysis is not null) { items.AddRange(CachedNames(analysis, macros: true, out _)); }
        }
        else if (analysis is not null)
        {
            items.AddRange(CachedNames(analysis, macros: false, out Dictionary<string, string> summaries));
            items.AddRange(UsedNames(analysis, path, line, summaries));
            if (AddressedName(lines, line, before.Length, path, analysis) is { } range)
            {
                items = [.. items.Select(item => item.Replacing(range))];
            }
        }

        return Task.FromResult(items);
    }

    // What can follow the operand being typed, for an instruction that isn't one without it: nothing, a second operand,
    // or a count.
    private static readonly string[] s_operandEndings = ["", ",R0", ",1"];

    // The typed part of a name after an addressing mode's @, as in the TMS 9900's bl @Name, or null for any other. An
    // editor's words, for cheap locals, take in the @, which no name's completion would then match.
    private static LspRange? AddressedName(string[] lines, int line, int column, string path, SourceAnalysis analysis)
    {
        if (line >= lines.Length
            || SourceText.WordAt(lines[line], column) is not ({ Length: > 1 } word, int start)
            || word[0] != '@')
        {
            return null;
        }

        string[] ended = [.. lines];
        foreach (string ending in s_operandEndings)
        {
            ended[line] = $"{lines[line][..(start + word.Length)]}{ending}";
            if (!SourceText.IsAddressingMark(ended, line, start, path, analysis)) { continue; }
            int name = SourceText.Unmarked(word, start).Start;
            return name > column ? null : new(new(line, name), new(line, column));
        }

        return null;
    }

    private CompletionItem[] CachedNames(
        SourceAnalysis analysis,
        bool macros,
        out Dictionary<string, string> summaries)
    {
        StrongBox<(
            bool SdkIndexed,
            Dictionary<string, string> StaticValues,
            HashSet<string> DynamicNames,
            DocumentationTopic[] DynamicTopics,
            StrongBox<Tuple<CompletionItem[], (int Index, SymbolSite Site, string Also)[]>?> MacroTemplate,
            StrongBox<Tuple<CompletionItem[], (int Index, SymbolSite Site, string Also)[]>?> SymbolTemplate)> cached = CachedSummaries(analysis);

        StrongBox<Tuple<CompletionItem[], (int Index, SymbolSite Site, string Also)[]>?> templateBox = macros
            ? cached.Value.MacroTemplate
            : cached.Value.SymbolTemplate;

        Tuple<CompletionItem[], (int Index, SymbolSite Site, string Also)[]>? built = Volatile.Read(ref templateBox.Value);
        if (built is null)
        {
            Tuple<CompletionItem[], (int Index, SymbolSite Site, string Also)[]> created =
                BuildNameTemplates(analysis, macros, cached.Value.StaticValues, cached.Value.DynamicNames);

            built = Interlocked.CompareExchange(ref templateBox.Value, created, comparand: null) ?? created;
        }

        CompletionItem[] template = built.Item1;
        (int Index, SymbolSite Site, string Also)[] dynamicSlots = built.Item2;
        if (cached.Value.DynamicTopics.Length == 0)
        {
            summaries = cached.Value.StaticValues;
            return template;
        }

        summaries = new Dictionary<string, string>(cached.Value.StaticValues, StringComparer.Ordinal);
        DocumentationResolver resolver = _workspace.ResolverFor(analysis);
        foreach (DocumentationTopic topic in cached.Value.DynamicTopics)
        {
            string summary = DocumentationMarkdown.Summary(resolver.Effective(topic), resolver);
            if (summary.Length != 0) { summaries.TryAdd(topic.Name, summary); }
        }

        if (dynamicSlots.Length == 0)
        {
            return template;
        }

        CompletionItem[] patched = (CompletionItem[])template.Clone();
        foreach ((int index, SymbolSite site, string also) in dynamicSlots)
        {
            patched[index] = CreateNameItem(site, also, summaries);
        }

        return patched;
    }

    // The summary and lazy completion templates of each documented name in the analysis.
    private StrongBox<(
        bool SdkIndexed,
        Dictionary<string, string> StaticValues,
        HashSet<string> DynamicNames,
        DocumentationTopic[] DynamicTopics,
        StrongBox<Tuple<CompletionItem[], (int Index, SymbolSite Site, string Also)[]>?> MacroTemplate,
        StrongBox<Tuple<CompletionItem[], (int Index, SymbolSite Site, string Also)[]>?> SymbolTemplate)> CachedSummaries(SourceAnalysis analysis)
    {
        bool sdkIndexed = _workspace.IsSdkIndexed;
        bool found = _summaries.TryGetValue(
            analysis,
            out StrongBox<(
                bool SdkIndexed,
                Dictionary<string, string> StaticValues,
                HashSet<string> DynamicNames,
                DocumentationTopic[] DynamicTopics,
                StrongBox<Tuple<CompletionItem[], (int Index, SymbolSite Site, string Also)[]>?> MacroTemplate,
                StrongBox<Tuple<CompletionItem[], (int Index, SymbolSite Site, string Also)[]>?> SymbolTemplate)>? cached);

        if (!found || cached is null || cached.Value.SdkIndexed != sdkIndexed)
        {
            HashSet<string> dynamicNames = [with(StringComparer.Ordinal)];
            foreach (DocumentationTopic topic in analysis.Documentation.Topics)
            {
                if (HasDynamicSummary(topic)) { dynamicNames.Add(topic.Name); }
            }

            Dictionary<string, string> staticSummaries = [with(StringComparer.Ordinal)];
            List<DocumentationTopic> dynamicTopics = [];
            DocumentationResolver initialResolver = _workspace.ResolverFor(analysis);
            foreach (DocumentationTopic topic in analysis.Documentation.Topics)
            {
                if (dynamicNames.Contains(topic.Name))
                {
                    dynamicTopics.Add(topic);
                    continue;
                }

                string summary = DocumentationMarkdown.Summary(initialResolver.Effective(topic), initialResolver);
                if (summary.Length != 0) { staticSummaries.TryAdd(topic.Name, summary); }
            }

            cached = new((
                sdkIndexed,
                staticSummaries,
                dynamicNames,
                [.. dynamicTopics],
                new StrongBox<Tuple<CompletionItem[], (int Index, SymbolSite Site, string Also)[]>?>(),
                new StrongBox<Tuple<CompletionItem[], (int Index, SymbolSite Site, string Also)[]>?>()));

            _summaries.AddOrUpdate(analysis, cached);
        }

        return cached;
    }

    // Topics with Include:, Inherit:, or doc: links depend on external files or repository roots that can change without reassembly.
    private static bool HasDynamicSummary(DocumentationTopic topic) =>
        topic.Section("Include") is not null
            || topic.Section("Inherit") is not null
            || topic.Summary.Contains("doc:", StringComparison.OrdinalIgnoreCase);

    private static Tuple<CompletionItem[], (int Index, SymbolSite Site, string Also)[]> BuildNameTemplates(
        SourceAnalysis analysis,
        bool macros,
        Dictionary<string, string> staticSummaries,
        HashSet<string> dynamicNames)
    {
        List<CompletionItem> items = [];
        List<(int Index, SymbolSite Site, string Also)> dynamicSlots = [];
        foreach (SymbolSite site in analysis.Definitions
            .Where(site => macros ? site.Kind == SymbolSiteKind.Macro : site.Kind != SymbolSiteKind.Macro)
            .DistinctBy(site => site.Name))
        {
            string also = AlsoNames(analysis, site.Name);
            if (dynamicNames.Contains(site.Name))
            {
                dynamicSlots.Add((items.Count, site, also));
            }

            items.Add(CreateNameItem(site, also, staticSummaries));
        }

        return Tuple.Create<CompletionItem[], (int Index, SymbolSite Site, string Also)[]>([.. items], [.. dynamicSlots]);
    }

    private static CompletionItem CreateNameItem(SymbolSite site, string also, Dictionary<string, string> summaries) =>
        new()
        {
            Label = site.Name,
            FilterText = also.Length > 0 ? $"{site.Name} {also}" : null,
            Kind = site.Kind switch
            {
                SymbolSiteKind.Macro => CompletionItemKind.Function,
                SymbolSiteKind.Constant => CompletionItemKind.Constant,
                _ => CompletionItemKind.Reference
            },
            Detail = Detail(site, also),
            Documentation = summaries.TryGetValue(site.Name, out string? summary)
                ? new MarkupContent { Kind = MarkupKind.Markdown, Value = summary }
                : null
        };

    // The names the .using directives in effect make usable unqualified, listed after the other names.
    private static IEnumerable<CompletionItem> UsedNames(SourceAnalysis analysis, string path, int line, Dictionary<string, string> summaries)
    {
        HashSet<string> seen = [with(StringComparer.OrdinalIgnoreCase)];
        foreach ((string name, SymbolSite site) in analysis.UsedNames(path, line))
        {
            if (site.Kind == SymbolSiteKind.Macro || !seen.Add(name)) { continue; }
            MarkupContent? documentation = summaries.TryGetValue(site.Name, out string? summary)
                ? new MarkupContent { Kind = MarkupKind.Markdown, Value = summary }
                : null;

            yield return new CompletionItem
            {
                Label = name,
                Kind = site.Kind == SymbolSiteKind.Constant ? CompletionItemKind.Constant : CompletionItemKind.Reference,
                Detail = $"{Detail(site, AlsoNames(analysis, site.Name))}, {site.Name}",
                SortText = $"~{name}",
                Documentation = documentation
            };
        }
    }

    // The value, and the historical names typing finds the definition by: "$FDED, also COUT".
    private static string Detail(SymbolSite site, string also)
    {
        string detail = site.Value is { } value ? LanguageHost.Hex(value) : "macro";
        return also.Length == 0 ? detail : $"{detail}, also {also.Replace(" ", ", ", StringComparison.Ordinal)}";
    }

    // A definition's historical names, from its Also: sections, separated by spaces.
    private static string AlsoNames(SourceAnalysis analysis, string name) =>
        analysis.Documentation.FindSymbol(name) is { } topic
            ? string.Join(" ", analysis.Documentation.AlsoOf(topic, name).Select(also => also.Name))
            : "";
}
