// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.RegularExpressions;

namespace Retrocore.Debug.Language;

/// <summary>
///  Finds where a label, constant or macro is used: each place its name appears in code, or in a documentation
///  comment's <c>&lt;NAME&gt;</c> link, that resolves to the same definition.
/// </summary>
/// <remarks>
///  <para>
///   The assembler does not record where names are used, so the source text is searched. Each occurrence is
///   resolved the way going to its definition is, so a local label, or another assembly's name that is spelled
///   the same, is not counted. Strings and ordinary comments are skipped.
///  </para>
/// </remarks>
internal static partial class SymbolReferences
{
    /// <summary>
    ///  Finds the references to a name's definitions.
    /// </summary>
    /// <param name="word">The name as written where the search started, which may be scoped (<c>a::b</c>).</param>
    /// <param name="targets">Its definitions.</param>
    /// <param name="analyses">The assemblies to search: the open roots and the SDK's ROM sources.</param>
    /// <param name="sdk">The SDK's ROM sources, which resolve names an assembly does not define.</param>
    /// <param name="includeDeclaration">Whether to include the definitions themselves.</param>
    /// <returns>Each reference: the name as written there, its file, line and column, in file and line order.</returns>
    internal static List<SymbolSite> Find(
        string word,
        IReadOnlyList<SymbolSite> targets,
        IEnumerable<SourceAnalysis> analyses,
        IReadOnlyList<SourceAnalysis> sdk,
        bool includeDeclaration)
    {
        int scope = word.LastIndexOf("::", StringComparison.Ordinal);
        string needle = scope < 0 ? word : word[(scope + 2)..];
        if (needle.Length == 0 || targets.Count == 0) { return []; }
        Dictionary<(string Path, int Line, int Column), SymbolSite> found = [];
        Dictionary<string[], List<(int Line, string Token, int Column)>> lineOccurrences =
            [with(ReferenceEqualityComparer.Instance)];

        foreach (SourceAnalysis analysis in analyses)
        {
            foreach (string path in analysis.Members)
            {
                string[] lines = analysis.LinesOf(path);
                if (!lineOccurrences.TryGetValue(lines, out List<(int Line, string Token, int Column)>? hits))
                {
                    hits = ScanLines(lines, needle);
                    lineOccurrences[lines] = hits;
                }

                if (hits.Count == 0) { continue; }
                string? upperPath = null;
                foreach ((int line, string written, int at) in hits)
                {
                    // An addressing mode's @, which only the CPU tells from a cheap local's, is not the name's.
                    string token = written;
                    int column = at;
                    if (token.Length > 1 && SourceText.IsAddressingMark(lines, line, column, path, analysis))
                    {
                        token = token[1..];
                        column++;
                    }

                    if (!EndsWith(token, needle)) { continue; }
                    if (!Resolves(analysis, sdk, lines, (path, line), token, targets)) { continue; }
                    if (!includeDeclaration && Declares(targets, path, line, column)) { continue; }
                    SymbolSite site = new(token, path, line, column, targets[0].Kind, targets[0].Value);
                    found.TryAdd((upperPath ??= path.ToUpperInvariant(), line, column), site);
                }
            }
        }

        return
        [
            .. found.Values
                .OrderBy(site => site.Path, StringComparer.OrdinalIgnoreCase)
                .ThenBy(site => site.Line)
                .ThenBy(site => site.Column)
        ];
    }

    private static List<(int Line, string Token, int Column)> ScanLines(string[] lines, string needle)
    {
        List<(int Line, string Token, int Column)>? hits = null;
        for (int line = 0; line < lines.Length; line++)
        {
            if (lines[line].IndexOf(needle, StringComparison.OrdinalIgnoreCase) < 0) { continue; }
            foreach ((string token, int column) in Occurrences(lines[line], needle))
            {
                (hits ??= []).Add((line, token, column));
            }
        }

        return hits ?? [];
    }

    // Whether an occurrence is one of the definitions.
    private static bool Declares(IReadOnlyList<SymbolSite> targets, string path, int line, int column)
    {
        for (int index = 0; index < targets.Count; index++)
        {
            SymbolSite target = targets[index];
            if (target.Line == line && target.Column == column && Same(target.Path, path)) { return true; }
        }

        return false;
    }

    // The names in a line that end in the needle, or do after an @ that may be an addressing mode's: in its code, outside strings, and in a ;; comment's links.
    private static IEnumerable<(string Token, int Column)> Occurrences(string line, string needle)
    {
        int comment = SourceText.CommentStart(line);
        int end = comment < 0 ? line.Length : comment;
        char quote = '\0';
        for (int index = 0; index < end; index++)
        {
            char character = line[index];
            if (quote != '\0')
            {
                if (character == quote) { quote = '\0'; }
                continue;
            }

            if (IsQuote(line, index))
            {
                quote = character;
                continue;
            }

            if (!StartsName(line, index) || SourceText.WordAt(line, index) is not { } word) { continue; }
            if (word.Start != index) { continue; }
            if (EndsWith(word.Word, needle) || (character == '@' && EndsWith(word.Word[1..], needle)))
            {
                yield return word;
            }
        }

        // A documentation comment links names as <NAME>.
        if (comment >= 0 && comment + 1 < line.Length && line[comment + 1] == ';')
        {
            foreach (Match link in DocumentationLink().Matches(line, comment))
            {
                Group name = link.Groups["name"];
                if (EndsWith(name.Value, needle)) { yield return (name.Value, name.Index); }
            }
        }
    }

    // A quote starts a string, except the apostrophe of the Z80's alternate register, AF'.
    private static bool IsQuote(string line, int index)
    {
        char character = line[index];
        if (character == '"') { return true; }
        if (character != '\'') { return false; }
        return index < 2 || !line.AsSpan(index - 2, 2).Equals("AF", StringComparison.OrdinalIgnoreCase);
    }

    // Whether a name can start here: the line's start, or after a character that is not part of a name.
    private static bool StartsName(string line, int index) =>
        index == 0 || !(SourceText.IsNameCharacter(line[index - 1]) || line[index - 1] == ':');

    private static bool EndsWith(string token, string needle)
    {
        if (token.Equals(needle, StringComparison.OrdinalIgnoreCase)) { return true; }
        int prefixLength = token.Length - needle.Length;
        return prefixLength >= 2
            && token[prefixLength - 1] == ':'
            && token[prefixLength - 2] == ':'
            && token.AsSpan(prefixLength).Equals(needle, StringComparison.OrdinalIgnoreCase);
    }

    // Resolves a name where it is used, as going to its definition does, and tests whether that is a target.
    private static bool Resolves(
        SourceAnalysis analysis,
        IReadOnlyList<SourceAnalysis> sdk,
        string[] lines,
        (string Path, int Line) where,
        string token,
        IReadOnlyList<SymbolSite> targets)
    {
        bool macro10 = analysis.UsesMacro10(where.Path);
        IReadOnlyList<SymbolSite> sites = analysis.Find(token, where.Path, where.Line, macro10);
        if (sites.Count == 0
            && SourceText.LocalDefinition(lines, token, where.Line, SourceText.SupportsWidthAssertions(where.Path, lines, analysis)) is { } local)
        {
            return MatchesAnyTarget(where.Path, local.Line, targets);
        }

        if (sites.Count == 0)
        {
            for (int index = 0; index < sdk.Count; index++)
            {
                IReadOnlyList<SymbolSite> sdkSites = sdk[index].Find(token, macro10);
                if (sdkSites.Count != 0)
                {
                    return MatchesAnyTarget(sdkSites[0].Path, sdkSites[0].Line, targets);
                }
            }

            return false;
        }

        for (int index = 0; index < sites.Count; index++)
        {
            if (MatchesAnyTarget(sites[index].Path, sites[index].Line, targets)) { return true; }
        }

        return false;
    }

    private static bool MatchesAnyTarget(string path, int line, IReadOnlyList<SymbolSite> targets)
    {
        for (int index = 0; index < targets.Count; index++)
        {
            if (targets[index].Line == line && Same(path, targets[index].Path)) { return true; }
        }

        return false;
    }

    private static bool Same(string left, string right) => string.Equals(left, right, StringComparison.OrdinalIgnoreCase);

    [GeneratedRegex(@"<(?<name>[A-Za-z_@.][A-Za-z0-9_@.$:]*)>")]
    private static partial Regex DocumentationLink();
}
