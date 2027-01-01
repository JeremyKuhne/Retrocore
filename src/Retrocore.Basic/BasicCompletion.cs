// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Text.RegularExpressions;

namespace Retrocore.Basic;

/// <summary>
///  Something that can be written at a place in a program: a reserved word, one of the program's variables, or a line's
///  number or label.
/// </summary>
/// <param name="Text">What is written.</param>
/// <param name="Kind">What it is.</param>
/// <param name="Detail">A line's text or number, or null.</param>
/// <param name="Help">A reserved word's help in Markdown, or null.</param>
/// <param name="Order">What it is sorted by among the others, or null for its text.</param>
public sealed partial record BasicCompletion(
    string Text,
    BasicSiteKind Kind,
    string? Detail = null,
    string? Help = null,
    string? Order = null)
{
    /// <summary>
    ///  Lists what can be written at a place: reserved words and the program's variables, or its lines after GOTO and the
    ///  like. After THEN and ELSE there are both, and in a string or a remark there is nothing.
    /// </summary>
    /// <param name="source">The program.</param>
    /// <param name="line">The line, from 0.</param>
    /// <param name="column">The place in the line, from 0.</param>
    /// <returns>The items.</returns>
    public static IReadOnlyList<BasicCompletion> At(BasicSource source, int line, int column)
    {
        ArgumentNullException.ThrowIfNull(source);
        if (source.Dialect is not { } dialect || line >= source.Lines.Count) { return []; }
        string text = source.Lines[line];
        string before = text[..Math.Min(column, text.Length)];
        if (before.Count(character => character == '"') % 2 == 1 || RemarkBefore().IsMatch(before)) { return []; }
        List<BasicCompletion> items = [];
        if (JumpEnds(before, dialect))
        {
            items =
            [
                .. source.Sites
                    .Where(site => site.Kind == BasicSiteKind.Label)
                    .Select(site => new BasicCompletion(
                        site.Text.TrimEnd(':'),
                        BasicSiteKind.Label,
                        $"line {site.Number}",
                        Order: $"0{site.Text}")),
                .. source.NumberedLines.Select(numbered => new BasicCompletion(
                    numbered.Number.ToString(CultureInfo.InvariantCulture),
                    BasicSiteKind.LineNumber,
                    source.Lines[numbered.Line].Trim(),
                    Order: numbered.Number.ToString("D5", CultureInfo.InvariantCulture)))
            ];

            if (!StatementBefore().IsMatch(before)) { return items; }
        }

        return
        [
            .. items,
            .. dialect.AllKeywords
                .Where(keyword => keyword.Length > 0 && char.IsAsciiLetter(keyword[0]))
                .Select(keyword => new BasicCompletion(
                    keyword,
                    BasicSiteKind.Keyword,
                    Help: BasicKeywordHelp.Markdown(dialect, keyword))),
            .. source.Sites
                .Where(site => site.Kind == BasicSiteKind.Variable)
                .Select(site => site.Name)
                .Distinct(StringComparer.Ordinal)
                .Select(name => new BasicCompletion(name, BasicSiteKind.Variable))
        ];
    }

    /// <summary>
    ///  Finds where the word that ends at a place starts: a line's number after GOTO and the like, also with no space
    ///  before it, or a name or reserved word, without the line's own number before it.
    /// </summary>
    /// <param name="line">The line's text.</param>
    /// <param name="column">The place in the line, from 0.</param>
    /// <param name="dialect">The dialect, for the characters its names have.</param>
    /// <returns>The word's first place, which is <paramref name="column"/> when there is no word.</returns>
    public static int WordStart(string line, int column, BasicDialect dialect)
    {
        ArgumentNullException.ThrowIfNull(line);
        ArgumentNullException.ThrowIfNull(dialect);
        int digits = column;
        while (digits > 0 && char.IsAsciiDigit(line[digits - 1])) { digits--; }
        if (digits < column && JumpEnds(line[..digits], dialect)) { return digits; }

        int start = column;
        while (start > 0 && IsWord(line[start - 1], dialect)) { start--; }
        if (string.IsNullOrWhiteSpace(line[..start]))
        {
            while (start < column && char.IsAsciiDigit(line[start])) { start++; }
        }

        return start;
    }

    /// <summary>
    ///  Tests whether a character can be in a name or a reserved word.
    /// </summary>
    /// <param name="character">The character.</param>
    /// <param name="dialect">The dialect.</param>
    /// <returns>Whether it can.</returns>
    public static bool IsWord(char character, BasicDialect dialect) => char.IsAsciiLetterOrDigit(character)
        || character is '$' or '%'
        || (character == '.' && (dialect == BasicDialect.BusinessBasic || dialect == BasicDialect.Mbasic))
        || (dialect is LocomotiveBasicDialect && LocomotiveBasicDialect.IsNameCharacter(character))
        || (dialect is BbcBasicDialect && BbcBasicDialect.IsNameCharacter(character))
        || (dialect is TiBasicDialect && TiBasicCruncher.IsNameCharacter(character));

    // In a BASIC whose names are words of their own, the DEL in model1 is no jump. A digit before it is the line's
    // number, as in 10GOTO.
    private static bool JumpEnds(string before, BasicDialect dialect)
    {
        Match jump = Jump(dialect).Match(before);
        if (!jump.Success) { return false; }
        bool isOwnWord = dialect is BbcBasicDialect or TiBasicDialect
            || dialect == BasicDialect.BusinessBasic
            || dialect == BasicDialect.Mbasic;

        return !isOwnWord
            || jump.Index == 0
            || char.IsAsciiDigit(before[jump.Index - 1])
            || !IsWord(before[jump.Index - 1], dialect);
    }

    private static Regex Jump(BasicDialect dialect) => dialect switch
    {
        SinclairBasicDialect => SinclairJumpBefore(),
        LocomotiveBasicDialect => LocomotiveJumpBefore(),
        _ => JumpBefore()
    };

    // A line's number or a statement can come here.
    [GeneratedRegex(@"(?i)(THEN|ELSE)\s*$")]
    private static partial Regex StatementBefore();

    [GeneratedRegex(@"(?i)(GO\s*TO|GO\s*SUB|THEN|ELSE|RUN|LIST|LLIST|DEL|DELETE|RESUME|EDIT)\s*(\d+\s*[,-]\s*)*\d*$")]
    private static partial Regex JumpBefore();

    // A statement comes after THEN, never a line.
    [GeneratedRegex(@"(?i)\b(GO\s*TO|GO\s*SUB|RESTORE|RUN|LIST|LLIST)\s*\d*$")]
    private static partial Regex SinclairJumpBefore();

    // The words the ROM takes a number after for a line's; the word stands alone.
    [GeneratedRegex(@"(?i)(?<![A-Z.])(GO\s*TO|GO\s*SUB|THEN|ELSE|RESTORE|RUN|LIST|DELETE|RESUME|EDIT|RENUM|AUTO|ERL\s*=)\s*(\d+\s*[,-]\s*)*\d*$")]
    private static partial Regex LocomotiveJumpBefore();

    [GeneratedRegex(@"(?i)(^\s*\d+\s*(REM|')|:\s*(REM|')|\bREM\b)")]
    private static partial Regex RemarkBefore();
}
