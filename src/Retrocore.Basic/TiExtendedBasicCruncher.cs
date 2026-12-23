// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;
using System.Text;

namespace Retrocore.Basic;

/// <summary>
///  Changes a typed line to TI Extended BASIC's tokens as the console does.
/// </summary>
/// <remarks>
///  <para>
///   This follows the cartridge's own routine (at <c>&gt;7B88</c> in its ROM's second bank) step by step. A line
///   number is a number after one of the words that take one, and stays one past commas, until another word, symbol or
///   variable: in <c>ON X GOTO 10,20 30</c> all three are lines. Spaces at the end of a remark, of an item of DATA or
///   of an IMAGE are left out. <c>::</c> is one symbol, and an exponent's sign can be any operator, so that
///   <c>5E*3</c> is one number. A line that starts with <c>{</c>, <c>|</c>, <c>}</c> or <c>~</c> has it as a
///   variable, as the routine still has another value where that character's kind should be.
///  </para>
///  <para>
///   An escaped byte (<see cref="BasicText.Raw"/>) goes into the tokens as it is: it is in no word, name or number, and
///   ends no string.
///  </para>
/// </remarks>
internal sealed class TiExtendedBasicCruncher
{
    // From $0820 in VDP RAM to $08BE, the 0 at the line's end among them.
    private const int BufferSize = 159;

    private const int LongestName = 15;

    // Past the text's last character
    private const int End = -1;

    private readonly int[] _text;
    private readonly List<byte> _tokens = [];
    private readonly List<int> _sources = [];

    // The next character's place.
    private int _next;

    // Whether a number is a line's.
    private bool _lineNumbers;

    private TiExtendedBasicCruncher(ReadOnlySpan<int> text) => _text = [.. text];

    /// <summary>
    ///  Changes the text after a line's number to tokens.
    /// </summary>
    /// <param name="text">The characters, and escaped bytes marked with <see cref="BasicText.Raw"/>.</param>
    /// <param name="sources">For each byte, the place in the text it came from.</param>
    /// <returns>The tokens, without the 0 that ends them.</returns>
    /// <exception cref="BasicSyntaxException">Extended BASIC refuses the line, with its message.</exception>
    internal static byte[] Crunch(ReadOnlySpan<int> text, out int[] sources)
    {
        TiExtendedBasicCruncher cruncher = new(text);
        cruncher.Line();

        // The 0 at the end has to fit too.
        if (cruncher._tokens.Count >= BufferSize) { throw cruncher.Refused("LINE TOO LONG"); }
        sources = [.. cruncher._sources];
        return [.. cruncher._tokens];
    }

    private int Current => _next < _text.Length ? _text[_next] : End;

    private void Line()
    {
        // Whether the last thing but numbers and strings was a variable's name.
        bool afterName = false;
        SkipBlanks();
        if (Current is >= '{' and <= '~')
        {
            Put(_text[_next++]);
            afterName = true;
        }

        while (true)
        {
            SkipBlanks();
            int current = Current;
            if (current == End) { return; }
            if (TiBasicCruncher.IsEscaped(current))
            {
                Put(_text[_next++]);
                afterName = false;
                _lineNumbers = false;
                continue;
            }

            if (current == '"')
            {
                Quoted();
                continue;
            }

            if (current == '.') { _lineNumbers = false; }
            if (current == '.' || char.IsAsciiDigit((char)current))
            {
                if (_lineNumbers) { LineNumber(); }
                else { Number(); }
                continue;
            }

            int start = _tokens.Count;
            int from = _next;
            NameOrSymbol();
            if (_tokens.Count - start > LongestName) { throw Refused("NAME TOO LONG", from); }
            if (Find(start) is not { } word)
            {
                // Two names with nothing between them
                if (afterName) { throw Refused("SYNTAX ERROR", from); }
                afterName = true;
                _lineNumbers = false;
                continue;
            }

            afterName = false;
            if (!Word(start, from, word)) { return; }
        }
    }

    // A name's characters, as capitals, with its $; or a symbol's.
    private void NameOrSymbol()
    {
        int current = Current;
        if (TiBasicCruncher.IsNameCharacter(current))
        {
            Name();
            if (Current == '$') { Put(_text[_next++]); }
            return;
        }

        if (current != ':' && !IsOperator(current) && current is not ('(' or ')' or ',' or ';'))
        {
            throw Refused("UNRECOGNIZED CHARACTER");
        }

        Put(_text[_next++]);
        if (current == ':' && Current == ':') { Put(_text[_next++]); }
    }

    private void Name()
    {
        while (TiBasicCruncher.IsNameCharacter(Current)) { Put(TiBasicCruncher.Capital(_text[_next++])); }
    }

    // The characters that can be a number's sign after its E, which are more than the two that make sense.
    private static bool IsOperator(int character) =>
        character is '!' or '#' or '&' or '*' or '/' or '<' or '=' or '>' or '^' or '+' or '-';

    // The token of the word from a place in the tokens, or null when it is none of Extended BASIC's.
    private byte? Find(int start)
    {
        ReadOnlySpan<byte> name = CollectionsMarshal.AsSpan(_tokens)[start..];
        foreach ((string word, byte token) in TiExtendedBasicDialect.Words)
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
        if (token <= TiExtendedBasicDialect.LastExtendedCommand)
        {
            throw Refused("COMMAND ILLEGAL IN PROGRAM", from);
        }

        bool afterGo = start > 0 && _tokens[start - 1] == TiBasicDialect.Go;
        Put(token, from);
        switch (token)
        {
            case TiBasicDialect.Rem or TiBasicDialect.TailRemark:
                Remark();
                return false;
            case TiBasicDialect.Data or TiExtendedBasicDialect.ImageText:
                if (start > 0) { throw Refused("SYNTAX ERROR", from); }
                Items(commas: token == TiBasicDialect.Data);
                return false;
            case TiBasicDialect.Sub when afterGo:
                _lineNumbers = true;
                break;
            case TiBasicDialect.Call or TiBasicDialect.Sub:
                Subprogram();
                break;
            case TiBasicDialect.Comma or TiBasicDialect.To:
                break;
            default:
                _lineNumbers = token is TiBasicDialect.Else
                    or TiBasicDialect.Go
                    or TiBasicDialect.Goto
                    or TiBasicDialect.Gosub
                    or TiBasicDialect.Return
                    or TiBasicDialect.Break
                    or TiBasicDialect.Unbreak
                    or TiBasicDialect.Restore
                    or TiExtendedBasicDialect.Error
                    or TiExtendedBasicDialect.Run
                    or TiBasicDialect.Then
                    or TiExtendedBasicDialect.Using;

                break;
        }

        return true;
    }

    // The rest of the line, without the spaces at its end.
    private void Remark()
    {
        while (_next < _text.Length) { Put(_text[_next++]); }
        while (_text[_sources[^1]] == ' ')
        {
            _tokens.RemoveAt(_tokens.Count - 1);
            _sources.RemoveAt(_sources.Count - 1);
        }
    }

    // DATA's items, with commas between them, or IMAGE's text, which can have them; either can be in quotes.
    private void Items(bool commas)
    {
        while (true)
        {
            SkipBlanks();
            int current = Current;
            if (current == End) { return; }
            if (current == '"')
            {
                Quoted();
                SkipBlanks();
                if (Current == End) { return; }
                if (!commas || Current != ',') { throw Refused("SYNTAX ERROR"); }
            }
            else if (!commas || current != ',')
            {
                Unquoted(commas);
                if (Current == End) { return; }
            }

            Put(TiBasicDialect.Comma, _next++);
        }
    }

    // A text without quotes, up to a comma or the line's end, without the spaces before that.
    private void Unquoted(bool comma)
    {
        int length = StartText(TiBasicDialect.Unquoted);
        while (true)
        {
            int blanks = _next;
            SkipBlanks();
            if (Current == End || (comma && Current == ',')) { break; }
            for (; blanks < _next; blanks++) { Put((byte)' ', blanks); }
            Put(_text[_next++]);
        }

        EndText(length);
    }

    // The subprogram's name after CALL or SUB, which is no variable's.
    private void Subprogram()
    {
        SkipBlanks();
        if (!TiBasicCruncher.IsNameCharacter(Current) || char.IsAsciiDigit((char)Current))
        {
            throw Refused("SYNTAX ERROR");
        }

        int length = StartText(TiBasicDialect.Unquoted);
        Name();
        EndText(length);
    }

    // A string in quotes, up to the second one. Two quotes are one in the string.
    private void Quoted()
    {
        int from = _next;
        int length = StartText(TiBasicDialect.Quoted);
        _next++;
        while (true)
        {
            if (Current == End) { throw Refused("UNMATCHED QUOTES", from); }
            if (Current == '"')
            {
                _next++;
                if (Current != '"') { break; }
            }

            Put(_text[_next++]);
        }

        EndText(length);
    }

    // A number, whose characters are kept: digits and points, and after an E at most one operator.
    private void Number()
    {
        int length = StartText(TiBasicDialect.Unquoted);
        bool exponent = false;
        while (true)
        {
            int current = Current;
            if (current == 'E')
            {
                if (exponent) { throw Refused("SYNTAX ERROR"); }
                exponent = true;
            }
            else if (current == '.' || char.IsAsciiDigit((char)current) || (exponent && IsOperator(current)))
            {
                exponent = false;
            }
            else
            {
                break;
            }

            Put(_text[_next++]);
        }

        EndText(length);
    }

    private void LineNumber()
    {
        int from = _next;
        int number = 0;
        do
        {
            // The product has to fit in 16 bits, but the sum is what is left in them, so 65537 is 1.
            number *= 10;
            if (number > ushort.MaxValue) { throw Refused("BAD LINE NUMBER", from); }
            number = (ushort)(number + _text[_next++] - '0');
            if (number > TiBasicDialect.LastLineNumber) { throw Refused("BAD LINE NUMBER", from); }
        }
        while (char.IsAsciiDigit((char)Current));

        if (number == 0) { throw Refused("BAD LINE NUMBER", from); }
        Put(TiBasicDialect.LineNumber, from);
        Put((byte)(number >> 8), from);
        Put((byte)number, from);
    }

    // A text's token and a byte for its length, whose place it returns.
    private int StartText(byte token)
    {
        Put(token, _next);
        Put(0, _next);
        return _tokens.Count - 1;
    }

    private void EndText(int length) => _tokens[length] = (byte)(_tokens.Count - 1 - length);

    // Puts the character that was just passed.
    private void Put(int value) => Put((byte)value, _next - 1);

    private void Put(byte value, int from)
    {
        if (_tokens.Count >= BufferSize) { throw Refused("LINE TOO LONG"); }
        _tokens.Add(value);
        _sources.Add(from);
    }

    private void SkipBlanks()
    {
        while (Current == ' ') { _next++; }
    }

    // What Extended BASIC says of the line, at a place in the text or where it stopped.
    private BasicSyntaxException Refused(string message, int at = -1) =>
        new($"TI Extended BASIC says {message}.", Math.Clamp(at < 0 ? _next : at, 0, Math.Max(0, _text.Length - 1)));
}
