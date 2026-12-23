// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.RegularExpressions;
using Touki.Text;

namespace Retrocore.Pascal;

/// <summary>
///  Reads a Pascal source line by line for a listing of the p-System's version IV.0, keeping the comment and the blocks
///  a line leaves open.
/// </summary>
internal sealed partial class PSystemText
{
    // What END closes: a BEGIN, a CASE or a RECORD. The outermost, which says what the others are in, is the last a stack
    // enumerates.
    private readonly Stack<string> _open = [];

    // How many parentheses the last line left open.
    private int _parentheses;

    // What ends the comment the last line left open.
    private string? _comment;

    /// <summary>
    ///  Gets whether the next line starts inside a record's fields.
    /// </summary>
    internal bool InRecord => _open.LastOrDefault() == "RECORD";

    /// <summary>
    ///  Gets whether the next line starts inside a procedure's, unit's or program's code.
    /// </summary>
    internal bool InBlock => _open.LastOrDefault() == "BEGIN";

    /// <summary>
    ///  Reads the next line.
    /// </summary>
    /// <param name="line">The line.</param>
    /// <param name="hasCode">Whether it has more than comments.</param>
    /// <returns>Its parts, in order. What is inside a block's code, or on a record's later lines, is in none.</returns>
    internal List<PSystemPart> Read(string line, out bool hasCode)
    {
        string code = Strip(line);
        hasCode = !string.IsNullOrWhiteSpace(code);
        List<PSystemPart> parts = [];

        // Where the declarations being read start, or -1 in a block or a record of an earlier line.
        int start = _open.Count == 0 ? 0 : -1;
        bool isSegment = false;
        foreach (Match match in Word().Matches(code))
        {
            string word = match.Value.ToUpperInvariant();
            switch (word)
            {
                case "(":
                    _parentheses++;
                    break;
                case ")":
                    _parentheses = Math.Max(_parentheses - 1, 0);
                    break;
                case "END":
                    if (!_open.TryPop(out string? closed))
                    {
                        Declare(match.Index);
                        closed = "BEGIN";
                    }

                    if (_open.Count != 0) { break; }
                    if (closed == "BEGIN") { parts.Add(new(PSystemPartKind.End)); }
                    if (start < 0 || closed == "BEGIN")
                    {
                        start = match.Index + match.Length;
                        while (start < code.Length && code[start] is (' ' or ';' or '.')) { start++; }
                    }

                    break;
                case "BEGIN" or "CASE" or "RECORD":
                    // A record's CASE ends with the record.
                    if (word == "CASE" && _open.TryPeek(out string? outer) && outer == "RECORD") { break; }
                    if (word == "BEGIN" && _open.Count == 0)
                    {
                        Declare(match.Index);
                        parts.Add(new(PSystemPartKind.Begin));
                        start = -1;
                    }

                    _open.Push(word);
                    break;
                default:
                    // A heading or a section starts, but a VAR in parentheses is a parameter's.
                    if (_open.Count != 0 || _parentheses != 0) { break; }
                    if (!isSegment) { Declare(match.Index); }
                    isSegment = word == "SEGMENT";
                    break;
            }
        }

        Declare(code.Length);
        return parts;

        void Declare(int end)
        {
            if (start < 0) { return; }

            string text = code[start..end].Trim();
            if (text.Length != 0) { parts.Add(new(PSystemPartKind.Declarations, text)); }
            start = end;
        }
    }

    // A line without its comments, and with nothing in its strings.
    private string Strip(string line)
    {
        using ValueStringBuilder code = new(stackalloc char[128]);
        int at = 0;
        while (at < line.Length)
        {
            if (_comment is not null)
            {
                int end = line.IndexOf(_comment, at, StringComparison.Ordinal);
                if (end < 0) { break; }
                at = end + _comment.Length;
                _comment = null;
                code.Append(' ');
            }
            else if (line[at] == '\'')
            {
                int end = line.IndexOf('\'', at + 1);
                code.Append("''");
                at = end < 0 ? line.Length : end + 1;
            }
            else if (line[at] == '{')
            {
                _comment = "}";
                at++;
            }
            else if (line[at] == '(' && at + 1 < line.Length && line[at + 1] == '*')
            {
                _comment = "*)";
                at += 2;
            }
            else
            {
                code.Append(line[at++]);
            }
        }

        return code.ToString();
    }

    [GeneratedRegex(
        @"[()]|\b(?:BEGIN|CASE|RECORD|END|SEGMENT|PROGRAM|UNIT|PROCEDURE|PROCESS|FUNCTION|INTERFACE|IMPLEMENTATION|USES|LABEL|CONST|TYPE|VAR)\b",
        RegexOptions.IgnoreCase)]
    private static partial Regex Word();
}
