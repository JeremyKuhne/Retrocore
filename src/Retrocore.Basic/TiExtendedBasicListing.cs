// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;

namespace Retrocore.Basic;

/// <summary>
///  Lists a line of TI Extended BASIC as the console does.
/// </summary>
/// <remarks>
///  <para>
///   This follows the cartridge's own routine (at <c>&gt;6E8A</c> in its GROMs), after the line's number. It is TI
///   BASIC's, with a space also around <c>::</c>, OR, AND, XOR and NOT, before a second colon, and after USING, and
///   none of its own after REM and <c>!</c>.
///  </para>
/// </remarks>
internal static class TiExtendedBasicListing
{
    private const byte Colon = 0xB5;
    private const byte Or = 0xBA;
    private const byte Not = 0xBD;
    private const byte FileNumber = 0xFD;

    /// <summary>
    ///  Lists a line's tokens.
    /// </summary>
    /// <param name="line">The tokens, without the 0 that ends them.</param>
    /// <param name="source">
    ///  Whether the text is to give the same tokens when it is typed again, with the spaces that takes and without the
    ///  one after the line's number.
    /// </param>
    /// <returns>
    ///  The characters after the line's number, or null for tokens Extended BASIC doesn't have or a text that is cut
    ///  off.
    /// </returns>
    internal static byte[]? List(ReadOnlySpan<byte> line, bool source = false)
    {
        List<byte> listed = [];
        bool spaceBefore = true;
        bool afterWord = false;

        // The token before, or 0 after a name or a text
        byte last = 0;
        bool afterQuoted = false;
        int at = 0;
        while (at < line.Length)
        {
            byte token = line[at];
            if (spaceBefore) { listed.Add((byte)' '); }

            // Not an operator, a separator or a quoted string
            bool word = token is < TiBasicDialect.Comma or (>= Or and <= Not) or >= TiBasicDialect.Unquoted;
            if (token is TiBasicDialect.Separator or Colon && last == Colon)
            {
                listed.Add((byte)' ');
                word = false;
            }
            else if (word && afterWord && listed is not [.., (byte)' '])
            {
                listed.Add((byte)' ');
            }

            if (source && NeedsSpace(token, afterQuoted, listed)) { listed.Add((byte)' '); }
            spaceBefore = false;
            afterWord = word;
            afterQuoted = token == TiBasicDialect.Quoted;
            if (token < BasicDialect.FirstToken)
            {
                while (at < line.Length && line[at] < BasicDialect.FirstToken) { listed.Add(line[at++]); }
                last = 0;
                continue;
            }

            at++;
            if (token is TiBasicDialect.Quoted or TiBasicDialect.Unquoted)
            {
                if (at >= line.Length || at + 1 + line[at] > line.Length) { return null; }
                ReadOnlySpan<byte> text = line.Slice(at + 1, line[at]);
                at += 1 + text.Length;
                last = 0;
                if (token == TiBasicDialect.Unquoted)
                {
                    listed.AddRange(text);
                    continue;
                }

                listed.Add((byte)'"');
                foreach (byte character in text)
                {
                    if (character == '"') { listed.Add(character); }
                    listed.Add(character);
                }

                listed.Add((byte)'"');
                afterWord = true;
                continue;
            }

            if (token == TiBasicDialect.LineNumber)
            {
                if (at + 2 > line.Length) { return null; }
                foreach (char digit in ((line[at] << 8) | line[at + 1]).ToString(CultureInfo.InvariantCulture))
                {
                    listed.Add((byte)digit);
                }

                at += 2;
                continue;
            }

            if (TiExtendedBasicDialect.Instance.Keyword(token) is not { } keyword) { return null; }
            foreach (char character in keyword) { listed.Add((byte)character); }
            last = token;
            if (token is TiBasicDialect.Rem or TiBasicDialect.TailRemark or FileNumber)
            {
                afterWord = false;
            }
            else if (token is < TiBasicDialect.Comma or TiExtendedBasicDialect.Using)
            {
                spaceBefore = true;
                afterWord = false;
            }
        }

        return source && listed is [(byte)' ', ..] ? [.. listed[1..]] : [.. listed];
    }

    // Whether a space has to be before a token, which LIST leaves out, for the text to give the same tokens.
    private static bool NeedsSpace(byte token, bool afterQuoted, List<byte> listed) => token switch
    {
        // Two strings: without it, their quotes would be one in a string.
        TiBasicDialect.Quoted => afterQuoted,

        // The operator after a number such as 1E would be its exponent's.
        TiBasicDialect.Concatenate or (>= TiBasicDialect.Equal and <= TiBasicDialect.Power) or FileNumber =>
            listed is [.., (byte)'E'],
        _ => false
    };
}
