// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Text;

namespace Retrocore.Basic;

/// <summary>
///  SmartBASIC's lister, LIST_STATEMENTS: a line's tokens as LIST shows them, as SAVE writes them, and as text that
///  tokenizes back to the same bytes.
/// </summary>
/// <remarks>
///  <para>
///   This follows the SDK's <c>SmartBasic.asm</c> (LIST_KEYWORD, LIST_TOKEN, LIST_OPERATOR and LIST_STATEMENT).
///   LIST_SPACE decides the two forms the program prints: a space, for LIST, puts one before each statement's word
///   and pads a line's number to five places with spaces; a 0, for SAVE (LIST_PROGRAM), prints nothing for either and
///   writes PRINT as <c>?</c>. Both spell a word operator, <c>AND</c> to <c>TO</c>, with a space on each side, LIST the
///   comparisons too, and both put a space after a statement's word when tokens follow it, and after a comma or a
///   semicolon.
///  </para>
///  <para>
///   LIST puts that space between REM, DATA or <c>&amp;</c> and their text, which keeps every character typed after
///   the word, so a listing typed back in has one space more; and a number with a fraction lists in nine digits,
///   which can read back as another number. The source form (<see cref="Source"/>) writes the text right after the
///   word and each number in as many digits as it takes, so it reads back to the same tokens.
///  </para>
/// </remarks>
internal static class SmartBasicListing
{
    // The widest line number, 65535, as PRINT_DECIMAL's five powers of ten print it.
    private const int LineNumberWidth = 5;

    // The token a statement takes from a THEN that a statement follows, and the comma and semicolon.
    private const byte Comma = 0xB9;
    private const byte Semicolon = 0xBA;

    // The first word operator, and the comparisons before it that only LIST spaces.
    private const byte FirstWordOperator = 0xAB;
    private const byte FirstComparison = 0xA5;
    private const byte AfterSpacedOperators = 0xB5;

    /// <summary>
    ///  Gets a line's number as LIST prints it, padded on the left with spaces to five places.
    /// </summary>
    /// <param name="number">The line number, 0-65535.</param>
    /// <returns>The text.</returns>
    internal static string ListedLineNumber(int number) =>
        number.ToString(CultureInfo.InvariantCulture).PadLeft(LineNumberWidth);

    /// <summary>
    ///  Gets a line's statements as LIST prints them after the line's number, from the space before the first.
    /// </summary>
    /// <param name="tokens">The line's tokens, without the ending 0.</param>
    /// <param name="symbols">The program's symbols, which the line's variables number.</param>
    /// <returns>The text.</returns>
    /// <exception cref="InvalidDataException">The tokens are not a line SmartBASIC could have stored.</exception>
    internal static string List(ReadOnlySpan<byte> tokens, IReadOnlyList<SmartBasicSymbol> symbols) =>
        Write(tokens, symbols, spaced: true, source: false);

    /// <summary>
    ///  Gets a line's statements as SAVE writes them after the line's number.
    /// </summary>
    /// <param name="tokens">The line's tokens, without the ending 0.</param>
    /// <param name="symbols">The program's symbols, which the line's variables number.</param>
    /// <returns>The text.</returns>
    /// <exception cref="InvalidDataException">The tokens are not a line SmartBASIC could have stored.</exception>
    internal static string Save(ReadOnlySpan<byte> tokens, IReadOnlyList<SmartBasicSymbol> symbols) =>
        Write(tokens, symbols, spaced: false, source: false);

    /// <summary>
    ///  Gets a line's statements as LIST spells them, but in text that tokenizes back to the same bytes: without the
    ///  space before the first statement or LIST's space before a REM's, DATA's or <c>&amp;</c>'s text, and with each
    ///  number in the digits it takes.
    /// </summary>
    /// <param name="tokens">The line's tokens, without the ending 0.</param>
    /// <param name="symbols">The program's symbols, which the line's variables number.</param>
    /// <returns>The text.</returns>
    /// <exception cref="InvalidDataException">The tokens are not a line SmartBASIC could have stored.</exception>
    internal static string Source(ReadOnlySpan<byte> tokens, IReadOnlyList<SmartBasicSymbol> symbols)
    {
        string text = Write(tokens, symbols, spaced: true, source: true);
        return text.StartsWith(' ') ? text[1..] : text;
    }

    // LIST_STATEMENTS: each statement, a colon between them.
    private static string Write(ReadOnlySpan<byte> tokens, IReadOnlyList<SmartBasicSymbol> symbols, bool spaced, bool source)
    {
        StringBuilder text = new(tokens.Length * 2);
        int at = 0;
        while (at < tokens.Length)
        {
            if (at > 0) { text.Append(':'); }
            int end = at + 1 + tokens[at];
            if (end > tokens.Length) { throw Bad(at); }
            Statement(tokens, ref at, end, symbols, spaced, source, text);
        }

        return text.ToString();
    }

    // LIST_STATEMENT: the statement's word, then a space and its tokens; at is on its length byte, and is left at end.
    private static void Statement(
        ReadOnlySpan<byte> tokens,
        ref int at,
        int end,
        IReadOnlyList<SmartBasicSymbol> symbols,
        bool spaced,
        bool source,
        StringBuilder text)
    {
        at++;
        if (at >= end) { throw Bad(at); }
        byte statement = tokens[at++];
        Keyword(statement, spaced, text);
        if (at == end) { return; }
        text.Append(' ');
        if (source && at < end && tokens[at] == SmartBasicSyntax.Text && text[^1] == ' ')
        {
            // The text keeps the characters typed after the word, its spaces too.
            text.Length--;
        }

        while (at < end) { Token(tokens, ref at, end, symbols, spaced, source, text); }
        if (at != end) { throw Bad(at); }
    }

    // LIST_KEYWORD: LIST_SPACE and the statement's name, nothing for the implied LET, and ? for PRINT when saving.
    private static void Keyword(byte statement, bool spaced, StringBuilder text)
    {
        if (!spaced && statement == 0x07)
        {
            text.Append('?');
            return;
        }

        if (statement == SmartBasicSyntax.ImpliedLet) { return; }
        string name = SmartBasicSyntax.StatementName(statement)
            ?? throw new InvalidDataException($"${statement:X2} is not a SmartBASIC statement.");

        if (spaced) { text.Append(' '); }
        text.Append(name);
    }

    // LIST_TOKEN: a number, variable, text, string, float or operator.
    private static void Token(
        ReadOnlySpan<byte> tokens,
        ref int at,
        int end,
        IReadOnlyList<SmartBasicSymbol> symbols,
        bool spaced,
        bool source,
        StringBuilder text)
    {
        byte token = tokens[at++];
        if (token < SmartBasicSyntax.SmallNumber) { throw Bad(at - 1); }
        if (token >= SmartBasicSyntax.FirstOperator)
        {
            Operator(tokens, ref at, end, token, symbols, spaced, source, text);
            return;
        }

        if (token < SmartBasicSyntax.ByteNumber)
        {
            text.Append((char)('0' + (token & 0x0F)));
            return;
        }

        switch (token)
        {
            case SmartBasicSyntax.ByteNumber:
                Need(at, 1, end);
                text.Append(tokens[at++].ToString(CultureInfo.InvariantCulture));
                return;
            case SmartBasicSyntax.WordNumber:
                Need(at, 2, end);
                text.Append((tokens[at] | (tokens[at + 1] << 8)).ToString(CultureInfo.InvariantCulture));
                at += 2;
                return;
            case SmartBasicSyntax.Text:
            case SmartBasicSyntax.QuotedString:
                Need(at, 1, end);
                int length = tokens[at++];
                Need(at, length, end);
                if (token == SmartBasicSyntax.QuotedString) { text.Append('"'); }
                foreach (byte character in tokens.Slice(at, length)) { text.Append((char)character); }
                if (token == SmartBasicSyntax.QuotedString) { text.Append('"'); }
                at += length;
                return;
            case SmartBasicSyntax.Float:
                Need(at, SmartBasicNumbers.Size, end);
                ReadOnlySpan<byte> value = tokens.Slice(at, SmartBasicNumbers.Size);
                text.Append(source ? SmartBasicNumbers.FormatExact(value) : SmartBasicNumbers.Format(value));
                at += SmartBasicNumbers.Size;
                return;
        }

        if ((token & ~0x03) != SmartBasicSyntax.Variable) { throw Bad(at - 1); }
        Variable(tokens, ref at, end, token, symbols, text);
    }

    // LIST_VARIABLE: FN, the symbol's name, the characters the line keeps past it, and $ or %.
    private static void Variable(
        ReadOnlySpan<byte> tokens,
        ref int at,
        int end,
        byte token,
        IReadOnlyList<SmartBasicSymbol> symbols,
        StringBuilder text)
    {
        Need(at, 2, end);
        int index = ((token & 0x03) << 8) | tokens[at++];
        if (index >= symbols.Count)
        {
            throw new InvalidDataException($"The line names symbol {index}, of {symbols.Count}.");
        }

        SmartBasicSymbol symbol = symbols[index];
        if ((symbol.Flags & SmartBasicSymbol.UserFunction) != 0) { text.Append("FN "); }
        text.Append(symbol.Name);
        int extra = tokens[at++];
        Need(at, extra, end);
        foreach (byte character in tokens.Slice(at, extra)) { text.Append((char)character); }
        at += extra;
        switch (symbol.Flags & (SmartBasicSymbol.String | SmartBasicSymbol.Integer))
        {
            case SmartBasicSymbol.String:
                text.Append('$');
                break;
            case SmartBasicSymbol.Integer:
                text.Append('%');
                break;
        }
    }

    // LIST_OPERATOR: its name, spaced as IS_SPACED_OPERATOR says; THEN's statement; a space after a comma or semicolon.
    private static void Operator(
        ReadOnlySpan<byte> tokens,
        ref int at,
        int end,
        byte token,
        IReadOnlyList<SmartBasicSymbol> symbols,
        bool spaced,
        bool source,
        StringBuilder text)
    {
        string name = SmartBasicSyntax.OperatorName(token) ?? throw Bad(at - 1);
        bool space = token >= (spaced ? FirstComparison : FirstWordOperator) && token < AfterSpacedOperators;
        if (space) { text.Append(' '); }
        text.Append(name);
        if (space) { text.Append(' '); }
        if (token == SmartBasicSyntax.ThenStatement)
        {
            // The statement after THEN has its own length, which ends where the outer statement does.
            int nested = at + 1 + (at < end ? tokens[at] : 0);
            if (nested != end) { throw Bad(at); }
            Statement(tokens, ref at, end, symbols, spaced, source, text);
        }
        else if (token is Comma or Semicolon)
        {
            text.Append(' ');
        }
    }

    // Throws unless count more bytes are in the statement.
    private static void Need(int at, int count, int end)
    {
        if (at + count > end) { throw Bad(at); }
    }

    private static InvalidDataException Bad(int at) => new($"The line's tokens are not SmartBASIC's at byte {at}.");
}
