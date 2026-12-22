// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Basic;

/// <summary>
///  BASIC text as the interpreter reads it: its lines, the reserved words, line numbers, variables and functions
///  in them with their columns, and its problems.
/// </summary>
/// <remarks>
///  <para>
///   Each line is tokenized as the ROM would, so a name is what BASIC makes of it: in <c>SCORE</c>, BASIC finds
///   <c>OR</c>, so the variable is <c>SC</c>. Two names are the same variable when their first two characters,
///   their type and whether they are arrays agree. Integer BASIC keeps the whole name, and one variable for it.
///  </para>
/// </remarks>
public sealed partial class BasicSource
{
    private readonly Dictionary<int, BasicSourceLine> _numbered = [];

    private BasicSource(string[] lines, BasicParseResult parse)
    {
        Lines = lines;
        Parse = parse;
    }

    /// <summary>
    ///  Gets the dialect the text was read as; null when none was given or named.
    /// </summary>
    public BasicDialect? Dialect => Parse.Dialect;

    /// <summary>
    ///  Gets the text's lines.
    /// </summary>
    public IReadOnlyList<string> Lines { get; }

    /// <summary>
    ///  Gets the program the text holds, and the problems that keep it from being stored.
    /// </summary>
    public BasicParseResult Parse { get; }

    /// <summary>
    ///  Gets the numbered lines, in text order.
    /// </summary>
    public IReadOnlyList<BasicSourceLine> NumberedLines { get; private set; } = [];

    /// <summary>
    ///  Gets every reserved word, line number, variable and function, in text order.
    /// </summary>
    public IReadOnlyList<BasicSite> Sites { get; private set; } = [];

    /// <summary>
    ///  Gets every problem: those that keep the program from being stored, and warnings about what BASIC will make of
    ///  the text.
    /// </summary>
    public IReadOnlyList<BasicDiagnostic> Diagnostics { get; private set; } = [];

    /// <summary>
    ///  Reads BASIC text.
    /// </summary>
    /// <param name="text">The text.</param>
    /// <param name="dialect">The dialect when the text and path do not name one.</param>
    /// <param name="path">The file the text came from, for its extension.</param>
    /// <returns>The analysis.</returns>
    public static BasicSource Analyze(string text, BasicDialect? dialect = null, string? path = null)
    {
        ArgumentNullException.ThrowIfNull(text);
        string[] lines = BasicProgram.SplitLines(text);
        BasicSource source = new(lines, BasicProgram.Parse(lines, dialect, path));
        if (source.Dialect is { } basic) { source.Scan(basic); }
        else { source.Diagnostics = source.Parse.Diagnostics; }
        return source;
    }

    /// <summary>
    ///  Finds what is at a position.
    /// </summary>
    /// <param name="line">The zero-based line.</param>
    /// <param name="column">The column.</param>
    /// <returns>The site, or null.</returns>
    public BasicSite? SiteAt(int line, int column)
    {
        IReadOnlyList<BasicSite> sites = Sites;
        int low = 0;
        int high = sites.Count;
        while (low < high)
        {
            int middle = low + ((high - low) >> 1);
            if (sites[middle].Line < line) { low = middle + 1; }
            else { high = middle; }
        }

        BasicSite? found = null;
        for (int index = low; index < sites.Count && sites[index].Line == line; index++)
        {
            BasicSite site = sites[index];
            if (!site.Contains(column)) { continue; }

            // Just past one site and on the next: the next.
            found = site;
            if (column < site.End) { break; }
        }

        return found;
    }

    /// <summary>
    ///  Finds the line with a number.
    /// </summary>
    /// <param name="number">The line number.</param>
    /// <returns>The line, or null when there is none.</returns>
    public BasicSourceLine? LineNumbered(int number) => _numbered.GetValueOrDefault(number);

    /// <summary>
    ///  Finds every place that means the same as a site: a line's number and each reference to it, or each use of a
    ///  variable or function.
    /// </summary>
    /// <param name="site">The site.</param>
    /// <param name="includeDefinition">Whether to include the line's own number.</param>
    /// <returns>The sites, in text order.</returns>
    public IEnumerable<BasicSite> References(BasicSite site, bool includeDefinition = true) => site.Kind switch
    {
        BasicSiteKind.LineNumber or BasicSiteKind.LineReference or BasicSiteKind.Label =>
            Sites.Where(other => SameLine(other, site, includeDefinition)),
        BasicSiteKind.Variable or BasicSiteKind.Function => Sites.Where(other => other.Kind == site.Kind && other.Key == site.Key),
        _ => []
    };

    // Whether a site is the line a line site names: a reference to it, or its own number.
    private static bool SameLine(BasicSite other, BasicSite site, bool includeDefinition)
    {
        if (other.Number != site.Number) { return false; }
        return other.Kind == BasicSiteKind.LineReference
            || (includeDefinition && other.Kind is BasicSiteKind.LineNumber or BasicSiteKind.Label);
    }

    /// <summary>
    ///  Describes a variable or function for a hover: its name, its type, what BASIC calls it, and its other spellings
    ///  in the program.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The Microsoft BASICs keep only a name's first two characters and its type, so a longer name is told by what
    ///   BASIC keeps and the program's other spellings of it. BBC BASIC keeps names whole, and a routine with its
    ///   word: PROCfoo is a procedure and FNfoo a function, two routines.
    ///  </para>
    /// </remarks>
    /// <param name="site">The variable or function.</param>
    /// <returns>The description, in Markdown.</returns>
    internal string Summary(BasicSite site)
    {
        if (Dialect is BbcBasicDialect && site.Kind == BasicSiteKind.Function)
        {
            bool procedure = site.Key.StartsWith("PROC", StringComparison.Ordinal);
            return $"**{(procedure ? "PROC" : "FN")}{site.Name}**: a {(procedure ? "procedure" : "function")}.";
        }

        string kind = Describe(site, Dialect);
        string stored = site.Key.TrimEnd('(');
        string[] spellings = [.. References(site).Select(other => other.Name).Distinct(StringComparer.Ordinal)];
        string article = kind[0] is 'a' or 'e' or 'i' or 'o' or 'u' ? "an" : "a";
        string text = site.Kind == BasicSiteKind.Function ? $"**FN {site.Name}**: a function" : $"**{site.Name}**: {article} {kind}";
        if (Dialect is not BbcBasicDialect && (site.Name != stored || spellings.Length > 1))
        {
            text += $". BASIC keeps only the first two characters and the type, so it is **{stored}**";
            string[] others = [.. spellings.Where(name => name != site.Name)];
            if (others.Length > 0) { text += $"; the program also writes it as {string.Join(", ", others)}"; }
        }

        return text + ".";
    }

    /// <summary>
    ///  Describes a variable's or function's type, as its suffix and parentheses give it.
    /// </summary>
    /// <param name="site">The variable or function.</param>
    /// <param name="dialect">The dialect; Integer BASIC's numbers are integers, and it has no string arrays.</param>
    /// <returns>Such as "string array" or "integer variable".</returns>
    public static string Describe(BasicSite site, BasicDialect? dialect = null)
    {
        if (site.Kind == BasicSiteKind.Function) { return "function"; }
        if (dialect is IntegerBasicDialect)
        {
            return site.Key.EndsWith('$') ? "string variable" : site.Subscripted ? "integer array" : "integer variable";
        }

        string type = site.Key.TrimEnd('(')[^1] switch
        {
            '$' => "string",
            '%' => "integer",
            '&' when dialect == BasicDialect.BusinessBasic => "long integer",
            '!' => "single-precision",
            '#' => "double-precision",
            _ => "numeric"
        };

        return site.Key.EndsWith('(') ? $"{type} array" : $"{type} variable";
    }
}
