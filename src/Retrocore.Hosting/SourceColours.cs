// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;

namespace Retrocore.Hosting;

/// <summary>
///  Colours a BASIC program's listing. Its BASIC's own analysis says where the words are, as a name can have one in it in
///  some BASICs and not in others.
/// </summary>
internal static class SourceColours
{
    /// <summary>
    ///  Colours a listing.
    /// </summary>
    /// <param name="text">The listing, its lines ending in line feeds.</param>
    /// <param name="dialect">The BASIC's name, as <see cref="BasicDialect.FromName"/> takes it.</param>
    /// <returns>Each line's characters' colours, or none for a BASIC that isn't known.</returns>
    internal static SourceColour[][] Of(string text, string? dialect)
    {
        if (BasicDialect.FromName(dialect) is not { } basic) { return []; }
        BasicSource source = BasicSource.Analyze(text, basic);
        string[] lines = text.Split('\n');
        SourceColour[][] colours = [.. lines.Select(line => new SourceColour[line.Length])];
        foreach (BasicSite site in source.Sites)
        {
            if (site.Kind != BasicSiteKind.Keyword || site.Line < 0 || site.Line >= lines.Length) { continue; }
            string line = lines[site.Line];
            int start = Math.Clamp(site.Start, 0, line.Length);
            int end = Math.Clamp(site.End, start, line.Length);
            ReadOnlySpan<char> word = line.AsSpan(start, end - start).Trim();
            bool isRemark = IsRemark(basic, site.Word, word);
            if (isRemark) { end = line.Length; }
            else if (word.IndexOfAnyInRange('A', 'Z') < 0 && word.IndexOfAnyInRange('a', 'z') < 0) { continue; }
            colours[site.Line].AsSpan(start, end - start).Fill(isRemark ? SourceColour.Remark : SourceColour.Keyword);
        }

        for (int index = 0; index < lines.Length; index++) { Rest(lines[index], colours[index]); }
        return colours;
    }

    // A German Amstrad's or a TI's remark can be another word or sign, so what is written decides too.
    private static bool IsRemark(BasicDialect dialect, string word, ReadOnlySpan<char> written) =>
        written is "'" or "!" || dialect.EnglishWord(word) == "REM" || written.Equals("REM", StringComparison.OrdinalIgnoreCase);

    private static bool IsInNumber(char character) => char.IsAsciiDigit(character) || character == '.';

    private static bool IsInName(char character) => char.IsAsciiLetterOrDigit(character) || character is '_' or '.';

    // The strings and numbers between the words.
    private static void Rest(string line, SourceColour[] colours)
    {
        int at = 0;
        while (at < line.Length && line[at] == ' ') { at++; }
        int number = at;
        while (at < line.Length && char.IsAsciiDigit(line[at])) { at++; }
        colours.AsSpan(number, at - number).Fill(SourceColour.LineNumber);
        while (at < line.Length)
        {
            if (colours[at] != SourceColour.Plain)
            {
                at++;
                continue;
            }

            int start = at++;
            if (line[start] == '"')
            {
                while (at < line.Length && line[at] != '"') { at++; }
                at = Math.Min(at + 1, line.Length);
                colours.AsSpan(start, at - start).Fill(SourceColour.String);
            }
            else if (char.IsAsciiLetter(line[start]))
            {
                // A name's digits are no number.
                while (at < line.Length && colours[at] == SourceColour.Plain && IsInName(line[at])) { at++; }
            }
            else if (char.IsAsciiDigit(line[start]) || (line[start] == '.' && at < line.Length && char.IsAsciiDigit(line[at])))
            {
                while (at < line.Length && colours[at] == SourceColour.Plain && IsInNumber(line[at])) { at++; }
                colours.AsSpan(start, at - start).Fill(SourceColour.Number);
            }
        }
    }
}
