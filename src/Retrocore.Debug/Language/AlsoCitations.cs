// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Documentation;

namespace Retrocore.Debug.Language;

/// <summary>
///  Finds the bibliography keys that <c>;; Also:</c> sections cite, as <c>M6502</c> in
///  <c>;; Also: DIM3 (M6502, HV1)</c>.
/// </summary>
internal static class AlsoCitations
{
    /// <summary>
    ///  Finds the document whose key is under the cursor in an <c>Also:</c> section.
    /// </summary>
    /// <param name="workspace">The workspace.</param>
    /// <param name="path">The source.</param>
    /// <param name="position">The cursor.</param>
    /// <returns>
    ///  The document and the key's range, or null when the cursor is not on a key the bibliography has.
    /// </returns>
    internal static (DocumentationSource Source, LspRange Range)? SourceAt(LanguageWorkspace workspace, string path, Position position)
    {
        string[] lines = workspace.LinesOf(path);
        if (KeyAt(lines, position.Line, position.Character) is not { } found) { return null; }
        DocumentationSource? source = SourceBibliography.For(path).Find(found.Key);
        if (source is null && workspace.AnalysisOf(path) is { } analysis)
        {
            source = SourceBibliography.For(analysis.Root, analysis.Members).Find(found.Key);
        }

        return source is not null
            ? (source, new LspRange(position.Line, found.Start, position.Line, found.Start + found.Key.Length))
            : null;
    }

    /// <summary>
    ///  Finds the key under the cursor, inside an <c>Also:</c> item's parentheses, on the section's heading line or
    ///  one of its indented continuation lines.
    /// </summary>
    /// <param name="lines">The source's lines.</param>
    /// <param name="line">The cursor's line.</param>
    /// <param name="column">The cursor's column.</param>
    /// <returns>The key and the column it starts at, or null when the cursor is not on one.</returns>
    internal static (string Key, int Start)? KeyAt(string[] lines, int line, int column)
    {
        if (line < 0 || line >= lines.Length) { return null; }

        // The section's heading: this line, or the one above that its indented continuation lines follow.
        int heading = line;
        while (true)
        {
            if (Body(lines[heading]) is not { } body) { return null; }
            if (!IsIndented(lines[heading], body)) { break; }
            if (--heading < 0) { return null; }
        }

        int content = AlsoContent(lines[heading]);
        if (content < 0) { return null; }
        int depth = 0;
        for (int at = heading; at <= line; at++)
        {
            string text = lines[at];
            int index = at == heading ? content : Body(text) ?? text.Length;
            while (index < text.Length)
            {
                char character = text[index];
                if (character == '(') { depth++; }
                else if (character == ')') { depth = Math.Max(0, depth - 1); }
                else if (IsKeyCharacter(character))
                {
                    int start = index;
                    while (index < text.Length && IsKeyCharacter(text[index])) { index++; }
                    if (at == line && column >= start && column < index)
                    {
                        return depth > 0 ? (text[start..index], start) : null;
                    }

                    continue;
                }

                index++;
            }
        }

        return null;
    }

    // Where a ";;" line's text starts, after the marker and its one space; null for any other line.
    private static int? Body(string line)
    {
        int marker = SourceText.CommentStart(line);
        if (marker < 0 || !line.AsSpan(marker).StartsWith(";;", StringComparison.Ordinal)) { return null; }
        int body = marker + 2;
        return body < line.Length && line[body] == ' ' ? body + 1 : body;
    }

    private static bool IsIndented(string line, int? body) =>
        body is { } start && start + 1 < line.Length && char.IsWhiteSpace(line[start]) && char.IsWhiteSpace(line[start + 1]);

    // Where an "Also:" heading's items start, or -1 when the line is not one.
    private static int AlsoContent(string line)
    {
        if (Body(line) is not { } body) { return -1; }
        ReadOnlySpan<char> text = line.AsSpan(body);
        int lead = text.Length - text.TrimStart().Length;
        text = text[lead..];
        if (!text.StartsWith("Also", StringComparison.OrdinalIgnoreCase)) { return -1; }
        int colon = text.IndexOf(':');
        if (colon < 0 || !text[..colon].TrimEnd().Equals("Also", StringComparison.OrdinalIgnoreCase)) { return -1; }
        if (colon + 1 < text.Length && text[colon + 1] is not (' ' or '\t')) { return -1; }
        return body + lead + colon + 1;
    }

    private static bool IsKeyCharacter(char character) => char.IsAsciiLetterOrDigit(character) || character is '_' or '-';
}
