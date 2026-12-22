// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;

namespace Retrocore.Basic;

/// <summary>
///  Lists a line of TI BASIC as the console does.
/// </summary>
/// <remarks>
///  <para>
///   This follows <c>ListLine</c> in <c>Ti99Basic.asm</c>, after the line's number: a space goes between two names,
///   numbers or words, not beside an operator, and always after a statement's word.
///  </para>
/// </remarks>
internal static class TiBasicListing
{
    // The first token after those of the statements' words, THEN, TO and STEP, which always have a space after them.
    private const byte FirstSeparator = TiBasicDialect.Comma;

    private const byte FileNumber = 0xFD;

    /// <summary>
    ///  Lists a line's tokens.
    /// </summary>
    /// <param name="line">The tokens, without the 0 that ends them.</param>
    /// <param name="source">
    ///  Whether the text is to give the same tokens when it is typed again: without the space that LIST adds after REM
    ///  and the blank a remark ends with, and with the space that ends a list of lines before a number. The space
    ///  after the line's number is left out too.
    /// </param>
    /// <returns>
    ///  The characters after the line's number, or null for tokens TI BASIC doesn't have or a text that is cut off.
    /// </returns>
    internal static byte[]? List(ReadOnlySpan<byte> line, bool source = false) => List(line, source, out _);

    /// <summary>
    ///  Lists a line's tokens, and tells how a remark ends.
    /// </summary>
    /// <param name="line">The tokens, without the 0 that ends them.</param>
    /// <param name="source">Whether the text is to give the same tokens when it is typed again.</param>
    /// <param name="blank">Whether the line, if it is a remark, had a blank at its end that was left out.</param>
    /// <returns>
    ///  The characters after the line's number, or null for tokens TI BASIC doesn't have or a text that is cut off.
    /// </returns>
    internal static byte[]? List(ReadOnlySpan<byte> line, bool source, out bool blank)
    {
        blank = true;
        List<byte> listed = [];
        bool spaceBefore = true;
        bool afterWord = false;
        byte last = 0;
        int at = 0;
        while (at < line.Length)
        {
            byte token = line[at];
            if (spaceBefore) { listed.Add((byte)' '); }

            // A name, a number, a string without quotes or a word: not an operator, a separator or a quoted string
            bool word = token is < FirstSeparator or >= TiBasicDialect.Unquoted;
            if (word && afterWord && listed is not [.., (byte)' ']) { listed.Add((byte)' '); }

            if (source && NeedsSpace(line[at..], last, listed)) { listed.Add((byte)' '); }
            spaceBefore = false;
            afterWord = word;
            last = token;
            if (token < BasicDialect.FirstToken)
            {
                while (at < line.Length && line[at] < BasicDialect.FirstToken) { listed.Add(line[at++]); }
                continue;
            }

            at++;
            if (token is TiBasicDialect.Quoted or TiBasicDialect.Unquoted)
            {
                if (at >= line.Length || at + 1 + line[at] > line.Length) { return null; }
                ReadOnlySpan<byte> text = line.Slice(at + 1, line[at]);
                at += 1 + text.Length;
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

            if (TiBasicDialect.Instance.Keyword(token) is not { } keyword) { return null; }
            foreach (char character in keyword) { listed.Add((byte)character); }
            if (token < FirstSeparator)
            {
                spaceBefore = true;
                afterWord = false;
            }
            else if (token == FileNumber)
            {
                afterWord = false;
            }

            if (source && token == TiBasicDialect.Rem)
            {
                // The remark as it was typed
                ReadOnlySpan<byte> remark = line[at..];
                blank = remark is [(byte)' '] or [.., >= (byte)' ' and <= (byte)'~', (byte)' '];
                listed.AddRange(blank ? remark[..^1] : remark);
                at = line.Length;
            }
        }

        return source && listed is [(byte)' ', ..] ? [.. listed[1..]] : [.. listed];
    }

    // Whether a space has to be before a token, which LIST leaves out, for the text to give the same tokens.
    private static bool NeedsSpace(ReadOnlySpan<byte> line, byte last, List<byte> listed) => line[0] switch
    {
        // Two strings: without it, their quotes would be one in a string.
        TiBasicDialect.Quoted => last == TiBasicDialect.Quoted,

        // A line's number ends its list at a space, so that the next is a number as any other.
        TiBasicDialect.Comma => last == TiBasicDialect.LineNumber && line[1..] is [TiBasicDialect.Unquoted, ..],

        // The sign after a number such as 1E would be its exponent's.
        TiBasicDialect.Plus or TiBasicDialect.Minus => last == TiBasicDialect.Unquoted && listed is [.., (byte)'E'],
        _ => false
    };
}
