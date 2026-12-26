// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Basic;

public sealed partial class BasicSource
{
    private static readonly HashSet<string> s_noForeignWords = [with(StringComparer.Ordinal)];
    private static readonly ConditionalWeakTable<BasicDialect, HashSet<string>> s_foreignWords = [];

    private void Scan(BasicDialect dialect)
    {
        List<BasicSite> sites = [];
        List<BasicDiagnostic> diagnostics = [.. Parse.Diagnostics];
        List<BasicSourceLine> numbered = [];
        HashSet<string> foreign = ForeignWords(dialect);

        // BBC BASIC's assembler runs from a [ to a ], over as many lines as it takes.
        bool assembling = false;
        IReadOnlyDictionary<string, BasicLabel> labels = Parse.Labels;

        // Atari BASIC and SmartBASIC number the variables as the lines are typed, in the file's order.
        BasicDialect tokenizer = dialect switch
        {
            AtariBasicDialect => AtariBasicDialect.Fresh(),
            SmartBasicDialect => SmartBasicDialect.Fresh(),
            _ => dialect
        };

        foreach (BasicLabel label in labels.Values)
        {
            string written = Lines[label.Line][label.Start..label.End];
            sites.Add(new(BasicSiteKind.Label, label.Line, label.Start, label.End, written) { Number = label.Number });
        }

        foreach (BasicTextLine text in Parse.Lines)
        {
            int index = text.Line;
            string line = Lines[index];
            int number = text.Number;
            int start = text.Numbered ? line.Length - line.TrimStart(' ').Length : text.Column;
            int end = start;
            while (text.Numbered && end < line.Length && char.IsAsciiDigit(line[end])) { end++; }
            if (text.Numbered)
            {
                sites.Add(new(BasicSiteKind.LineNumber, index, start, end, line[start..end]) { Number = number });
            }

            List<(int Start, int End)>? skip = null;
            if (labels.Count > 0)
            {
                foreach ((int from, int to, string name, _, string word) in BasicProgram.LabelReferences(dialect, text.Statements, labels))
                {
                    if (!labels.TryGetValue(name, out BasicLabel? label)) { continue; }
                    int column = text.Column + from;
                    skip ??= [];
                    skip.Add((column, text.Column + to));
                    sites.Add(new(BasicSiteKind.LineReference, index, column, text.Column + to, line[column..(text.Column + to)])
                    {
                        Number = label.Number,
                        Via = word
                    });
                }
            }

            byte[] scanned = ScanLine(
                dialect,
                index,
                line,
                text.Statements,
                sites,
                diagnostics,
                foreign,
                skip,
                ref assembling,
                out List<BasicStatement> starts);

            byte[] tokens = Stored(dialect, tokenizer, text, labels, starts, scanned);
            if (number < 0) { continue; }
            BasicSourceLine entry = new(index, number, start, end, tokens, starts);
            numbered.Add(entry);
            _numbered.TryAdd(number, entry);
            if (line.TrimEnd().Length > dialect.InputLimit)
            {
                diagnostics.Add(new(
                    index,
                    BasicSeverity.Warning,
                    $"The line is longer than the {dialect.InputLimit} characters {dialect.DisplayName} lets you type; it can be stored, but not {(dialect is TiExtendedBasicDialect ? "typed" : "typed or edited")} on the machine.",
                    dialect.InputLimit,
                    line.Length));
            }
        }

        foreach (BasicSite site in sites)
        {
            if (site.Kind == BasicSiteKind.LineReference && !_numbered.ContainsKey(site.Number))
            {
                diagnostics.Add(new(site.Line, BasicSeverity.Warning, $"There is no line {site.Number}.", site.Start, site.End));
            }
        }

        Sites = [.. sites.OrderBy(site => site.Line).ThenBy(site => site.Start)];
        NumberedLines = numbered;
        Diagnostics = [.. diagnostics.OrderBy(diagnostic => diagnostic.Line).ThenBy(diagnostic => diagnostic.Start)];
    }

    // Words other dialects reserve that this one does not, which this one reads as variable names. Integer BASIC's
    // and Business BASIC's names are any length, so a word such as LOC is an ordinary name there; Integer BASIC's
    // tokenizer refuses another BASIC's statements itself.
    private static HashSet<string> ForeignWords(BasicDialect dialect) =>
        dialect is IntegerBasicDialect or AtariBasicDialect or SmartBasicDialect or TiBasicDialect or SpectrumBasicDialect
            || dialect is LocomotiveBasicDialect
            || dialect == BasicDialect.BusinessBasic
                ? s_noForeignWords
                : s_foreignWords.GetValue(dialect, BuildForeignWords);

    private static HashSet<string> BuildForeignWords(BasicDialect dialect)
    {
        HashSet<string> foreign = [with(StringComparer.Ordinal)];
        HashSet<string> own = [.. dialect.AllKeywords.Select(Letters)];
        foreach (BasicDialect other in (BasicDialect[])[BasicDialect.AppleSoft, BasicDialect.Level2])
        {
            foreach (string word in other.Keywords.Select(Letters))
            {
                if (word.Length >= 2 && !own.Contains(word)) { foreign.Add(word); }
            }
        }

        return foreign;

        static string Letters(string keyword) => new([.. keyword.Where(char.IsAsciiLetter)]);
    }

    // The line as BASIC stores it, its labels made numbers; its statements' offsets are in those bytes, which a label
    // longer or shorter than its number moves, while their columns stay the text's.
    private static byte[] Stored(
        BasicDialect dialect,
        BasicDialect tokenizer,
        BasicTextLine text,
        IReadOnlyDictionary<string, BasicLabel> labels,
        List<BasicStatement> starts,
        byte[] scanned)
    {
        string resolved = labels.Count == 0 ? text.Statements : BasicProgram.Resolved(dialect, text, labels);
        if (dialect is IntegerBasicDialect or AtariBasicDialect or SmartBasicDialect or TiBasicDialect or Level1Dialect)
        {
            // Integer BASIC's, Atari BASIC's, SmartBASIC's and TI BASIC's stored tokens, and Level I's text, are not the
            // Microsoft form the scanner read, so their offsets are found in the stored bytes themselves.
            byte[] stored;
            try
            {
                stored = tokenizer.Tokenize(resolved);
            }
            catch (FormatException)
            {
                return [];
            }

            List<int> storedOffsets = dialect switch
            {
                AtariBasicDialect => AtariBasicDialect.StatementOffsets(stored),
                SmartBasicDialect => SmartBasicDialect.StatementOffsets(stored),
                Level1Dialect => Level1Dialect.StatementOffsets(stored),

                TiExtendedBasicDialect => TiExtendedBasicDialect.StatementOffsets(stored),

                // A line has one statement.
                TiBasicDialect => [0],
                _ => IntegerBasicDialect.StatementOffsets(stored)
            };

            for (int index = 0; index < starts.Count && index < storedOffsets.Count; index++)
            {
                starts[index] = starts[index] with { Offset = storedOffsets[index] };
            }

            return stored;
        }

        if (resolved == text.Statements) { return scanned; }

        CrunchOutput output;
        try
        {
            output = dialect.Crunch(BasicText.Parse(resolved, [], dialect.LinesHoldZero));
        }
        catch (FormatException)
        {
            return [];
        }

        byte[] bytes = output.ToArray();
        int[] columns = [.. Enumerable.Range(0, resolved.Length + 1)];
        BasicLineScanner scanner = new(dialect, text.Line, resolved, bytes, output.Positions, columns, []);
        List<BasicStatement> offsets = scanner.Statements();
        for (int index = 0; index < starts.Count && index < offsets.Count; index++)
        {
            starts[index] = starts[index] with { Offset = offsets[index].Offset };
        }

        return bytes;
    }

    private static byte[] ScanLine(
        BasicDialect dialect,
        int index,
        string line,
        string statements,
        List<BasicSite> sites,
        List<BasicDiagnostic> diagnostics,
        HashSet<string> foreign,
        List<(int Start, int End)>? skip,
        ref bool assembling,
        out List<BasicStatement> starts)
    {
        int offset = line.Length - statements.Length;
        starts = [new(0, offset + (statements.Length - statements.TrimStart(' ').Length))];
        List<int> columns = [];
        CrunchOutput output;
        try
        {
            output = dialect.Crunch(BasicText.Parse(statements, columns, dialect.LinesHoldZero));
        }
        catch (FormatException)
        {
            return [];
        }

        byte[] bytes = output.ToArray();
        IReadOnlyList<int> positions = output.Positions;
        int[] at = new int[columns.Count];
        for (int unit = 0; unit < at.Length; unit++)
        {
            at[unit] = columns[unit] + offset;
        }

        BasicLineScanner scanner = new(dialect, index, line, bytes, positions, at, foreign, skip);
        scanner.Assembling = assembling;
        scanner.Run(sites, diagnostics);
        assembling = scanner.Assembling;
        starts = scanner.Statements();
        return bytes;
    }
}
