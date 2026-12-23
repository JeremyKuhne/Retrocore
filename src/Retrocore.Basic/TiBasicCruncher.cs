// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;
using System.Text;

namespace Retrocore.Basic;

/// <summary>
///  Changes a typed line to TI BASIC's tokens as the console does.
/// </summary>
/// <remarks>
///  <para>
///   This follows <c>CrunchLine</c> in <c>Ti99Basic.asm</c>, and the routines it calls, step by step. A line on the
///   screen has a blank after its last character, which TI BASIC reads too: it ends a name or a number, and REM keeps
///   it. Two cases that depend on the line's place on the screen aren't followed here: a line that fills its four rows,
///   112 characters with its number, has no blank; and one whose last row, after a full one, has fewer than four
///   characters has blanks up to the row's fifth, as <c>ReadLine</c> puts the line's end four too far when it scrolls.
///  </para>
///  <para>
///   An escaped byte (<see cref="BasicText.Raw"/>) goes into the tokens as it is: it is in no word, name or number, and
///   ends no string. A remark that ends with one has no blank after it, so that a remark that filled its rows can be
///   written.
///  </para>
/// </remarks>
internal sealed class TiBasicCruncher
{
    // From CrunchBuffer ($0320) past CrunchBufferEnd ($03BE): the 0 at the line's end and its length are among them.
    private const int BufferSize = 160;

    private const int LongestWord = 10;
    private const int LongestName = 15;

    private readonly int[] _text;
    private readonly List<byte> _tokens = [];
    private readonly List<int> _sources = [];

    // The next character's place, and the one before it.
    private int _next;
    private int _current;

    private TiBasicCruncher(ReadOnlySpan<int> text)
    {
        _text = [.. text, ' '];
        GetCharacter();
    }

    /// <summary>
    ///  Changes the text after a line's number to tokens.
    /// </summary>
    /// <param name="text">The characters, and escaped bytes marked with <see cref="BasicText.Raw"/>.</param>
    /// <param name="sources">For each byte, the place in the text it came from.</param>
    /// <returns>The tokens, without the 0 that ends them.</returns>
    /// <exception cref="BasicSyntaxException">TI BASIC refuses the line, with its message.</exception>
    internal static byte[] Crunch(ReadOnlySpan<int> text, out int[] sources)
    {
        TiBasicCruncher cruncher = new(text);
        cruncher.Line();

        // EndCrunch's 0 and length have to fit too.
        if (cruncher._tokens.Count > BufferSize - 2) { throw cruncher.Refused("LINE TOO LONG"); }
        sources = [.. cruncher._sources];
        return [.. cruncher._tokens];
    }

    private void Line()
    {
        bool afterName = false;
        while (_next < _text.Length)
        {
            if (!SkipBlanks()) { return; }
            if (IsEscaped(_current))
            {
                Put(_current);
                GetCharacter();
                afterName = false;
                continue;
            }

            if (char.IsAsciiDigit((char)_current) || _current == '.')
            {
                int number = _next - 1;
                Number();
                AfterName(ref afterName, number);
                continue;
            }

            if (_current == '"')
            {
                Quoted();
                GetCharacter();
                afterName = false;
                continue;
            }

            int start = _tokens.Count;
            int from = _next - 1;
            if (IsNameCharacter(_current))
            {
                Name();
                int length = _tokens.Count - start;
                if (length > LongestName) { throw Refused("BAD NAME", from); }
                if (length == 1 || length > LongestWord || Find(start) is not { } word)
                {
                    AfterName(ref afterName, from);
                    continue;
                }

                if (!Word(start, from, word)) { return; }
            }
            else if (!OneCharacter())
            {
                return;
            }

            afterName = false;
        }
    }

    // Two names, or numbers, with nothing between them.
    private void AfterName(ref bool afterName, int at)
    {
        if (afterName) { throw Refused("INCORRECT STATEMENT", at); }
        afterName = true;
    }

    // An operator or a separator; false at the line's end.
    private bool OneCharacter()
    {
        int start = _tokens.Count;
        int from = _next - 1;
        Put(_current);
        GetCharacter();
        return Word(start, from, Find(start) ?? throw Refused("BAD NAME", from));
    }

    // A name's characters, as capitals, and its $.
    private void Name()
    {
        do
        {
            Put(Capital(_current));
            if (!GetCharacter()) { return; }
        }
        while (IsNameCharacter(_current));

        if (_current == '$')
        {
            Put(_current);
            GetCharacter();
        }
    }

    // The token of the word from a place in the tokens, or null when it is none of TI BASIC's.
    private byte? Find(int start)
    {
        ReadOnlySpan<byte> name = CollectionsMarshal.AsSpan(_tokens)[start..];
        foreach ((string word, byte token) in TiBasicDialect.Words)
        {
            if (word.Length == name.Length && Ascii.Equals(word, name)) { return token; }
        }

        return null;
    }

    // Puts a word's token in its place, and crunches what goes with it; false when that is the line's rest.
    private bool Word(int start, int from, byte token)
    {
        _tokens.RemoveRange(start, _tokens.Count - start);
        _sources.RemoveRange(start, _sources.Count - start);
        Put(token, from);
        switch (token)
        {
            case TiBasicDialect.Data:
                Items();
                return false;
            case TiBasicDialect.Rem:
                Remark();
                return false;
            case TiBasicDialect.Call:
                // The subprogram's name, up to its parenthesis
                SkipBlanks();
                Unquoted('(', capitals: true);
                _next--;
                if (!NextCharacter()) { return false; }
                return OneCharacter();
            case <= TiBasicDialect.LastCommand:
                // A command, which has no line number
                throw Refused(start == 0 ? "CAN'T DO THAT" : "INCORRECT STATEMENT", from);
        }

        bool numbers = token is TiBasicDialect.Then
            or TiBasicDialect.Else
            or TiBasicDialect.Sub
            or TiBasicDialect.Gosub
            or TiBasicDialect.Goto
            or TiBasicDialect.Break
            or TiBasicDialect.Unbreak
            or TiBasicDialect.Restore;

        if (token == TiBasicDialect.To) { numbers = start > 0 && _tokens[start - 1] == TiBasicDialect.Go; }

        return !numbers || LineNumbers();
    }

    // The rest of the line as it is.
    private void Remark()
    {
        do
        {
            // The blank at the end isn't there after an escaped byte.
            if (_next == _text.Length && _text.Length > 1 && IsEscaped(_text[^2])) { return; }
            Put(_current);
        }
        while (GetCharacter());
    }

    // Line numbers with commas between them; false at the line's end.
    private bool LineNumbers()
    {
        if (!SkipBlanks()) { return false; }
        while (char.IsAsciiDigit((char)_current))
        {
            int from = _next - 1;
            int number = 0;
            do
            {
                number = (number * 10) + (_current - '0');
                if (number > TiBasicDialect.LastLineNumber) { throw Refused("BAD LINE NUMBER", from); }
                GetCharacter();
            }
            while (char.IsAsciiDigit((char)_current));

            if (number == 0) { throw Refused("BAD LINE NUMBER", from); }
            Put(TiBasicDialect.LineNumber, from);
            Put((byte)(number >> 8), from);
            Put((byte)number, from);
            if (_current != ',') { return true; }
            Put(TiBasicDialect.Comma);
            if (!NextCharacter()) { return false; }
        }

        return true;
    }

    // DATA's items: strings without quotes, or in quotes, with commas between them.
    private void Items()
    {
        _next--;
        while (NextCharacter())
        {
            if (_current == '"')
            {
                Quoted();
                continue;
            }

            if (_current != ',')
            {
                Unquoted(',', capitals: false);
                if (_current != ',') { return; }
            }

            Put(TiBasicDialect.Comma);
        }
    }

    // A string in quotes, up to the second one. Two quotes are one in the string.
    private void Quoted()
    {
        int from = _next - 1;
        int length = StartText(TiBasicDialect.Quoted);
        if (!GetCharacter()) { throw Refused("INCORRECT STATEMENT", from); }
        while (true)
        {
            if (_current == '"')
            {
                if (!GetCharacter()) { return; }
                if (_current != '"')
                {
                    _next--;
                    return;
                }
            }

            if (!PutCharacter(length, _current)) { throw Refused("INCORRECT STATEMENT", from); }
        }
    }

    // A string without quotes, up to a character or the line's end, without the spaces after it.
    private void Unquoted(char terminator, bool capitals)
    {
        int length = StartText(TiBasicDialect.Unquoted);
        do
        {
            // Spaces that don't fit any more are passed.
            if (_tokens.Count >= BufferSize && (!SkipBlanks() || _current == terminator)) { break; }
        }
        while (PutCharacter(length, capitals ? Capital(_current) : _current) && _current != terminator);

        while (_tokens[^1] == ' ' && _tokens.Count - 1 > length && !IsEscaped(_text[_sources[^1]]))
        {
            _tokens.RemoveAt(_tokens.Count - 1);
            _sources.RemoveAt(_sources.Count - 1);
            _tokens[length]--;
        }
    }

    // A number, whose characters are kept: digits with a point and an exponent.
    private void Number()
    {
        int length = StartText(TiBasicDialect.Unquoted);
        SignAndDigits(length);
        if (_current == '.')
        {
            PutCharacter(length, _current);
            Digits(length);
        }

        if (_current == 'E')
        {
            PutCharacter(length, _current);
            SignAndDigits(length);
        }
    }

    private void SignAndDigits(int length)
    {
        if (_current is '+' or '-') { PutCharacter(length, _current); }
        Digits(length);
    }

    private void Digits(int length)
    {
        while (char.IsAsciiDigit((char)_current)) { PutCharacter(length, _current); }
    }

    // A text's token and a byte for its length, whose place it returns.
    private int StartText(byte token)
    {
        Put(token);
        Put(0);
        return _tokens.Count - 1;
    }

    // Puts a text's character, and gets the next.
    private bool PutCharacter(int length, int character)
    {
        _tokens[length]++;
        Put(character);
        return GetCharacter();
    }

    private void Put(int value) => Put((byte)value, _next - 1);

    private void Put(byte value, int from)
    {
        if (_tokens.Count >= BufferSize) { throw Refused("LINE TOO LONG"); }
        _tokens.Add(value);
        _sources.Add(from);
    }

    // The next character; at the line's end the last one stays.
    private bool GetCharacter()
    {
        if (_next >= _text.Length) { return false; }
        _current = _text[_next++];
        return true;
    }

    // The next character that isn't a space.
    private bool NextCharacter() => GetCharacter() && SkipBlanks();

    private bool SkipBlanks()
    {
        while (_current == ' ')
        {
            if (!GetCharacter()) { return false; }
        }

        return true;
    }

    /// <summary>
    ///  Checks for a character of a name, as CheckNameCharacter: a digit, a letter, @, [, \, ] or _.
    /// </summary>
    /// <param name="character">The character.</param>
    /// <returns>Whether a name can have it.</returns>
    internal static bool IsNameCharacter(int character) => char.IsAsciiLetterOrDigit((char)character)
        || character is '@' or '[' or '\\' or ']' or '_';

    /// <summary>
    ///  Changes a small letter to its capital.
    /// </summary>
    /// <param name="character">The character.</param>
    /// <returns>The capital, or any other character as it is.</returns>
    internal static int Capital(int character) =>
        character is >= 'a' and <= 'z' ? character - ('a' - 'A') : character;

    /// <summary>
    ///  Checks for an escaped byte.
    /// </summary>
    /// <param name="character">The character or byte.</param>
    /// <returns>Whether it is a byte that wasn't typed.</returns>
    internal static bool IsEscaped(int character) => (character & BasicText.Raw) != 0;

    // What TI BASIC says of the line, at a place in the text or where it stopped.
    private BasicSyntaxException Refused(string message, int at = -1) =>
        new($"TI BASIC says {message}.", Math.Min(at < 0 ? _next - 1 : at, _text.Length - 1));
}
