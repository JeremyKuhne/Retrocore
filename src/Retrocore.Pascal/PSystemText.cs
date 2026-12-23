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
    /// <returns>Its code.</returns>
    internal PSystemCode Read(string line)
    {
        string code = Strip(line).Trim();
        string declarations = InBlock ? "" : code;
        bool starts = false;
        bool ends = false;
        bool endsUnit = false;
        foreach (Match match in Word().Matches(code))
        {
            string word = match.Value.ToUpperInvariant();
            if (word == "END")
            {
                endsUnit |= !_open.TryPop(out string? closed);
                ends |= _open.Count == 0 && closed == "BEGIN";
            }
            else if (word != "CASE" || !_open.TryPeek(out string? outer) || outer != "RECORD")
            {
                // A record's CASE ends with the record.
                if (_open.Count == 0 && word == "BEGIN" && !starts)
                {
                    starts = true;
                    if (declarations.Length != 0) { declarations = code[..match.Index].Trim(); }
                }

                _open.Push(word);
            }
        }

        return new(code, declarations, starts, ends, endsUnit);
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

    [GeneratedRegex(@"\b(?:BEGIN|CASE|RECORD|END)\b", RegexOptions.IgnoreCase)]
    private static partial Regex Word();
}
