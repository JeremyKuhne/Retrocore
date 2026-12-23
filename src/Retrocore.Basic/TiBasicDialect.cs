// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Text;
using Touki.Text;

namespace Retrocore.Basic;

/// <summary>
///  TI BASIC, the TI-99/4A's, as it tokenizes, lists and keeps a program.
/// </summary>
/// <remarks>
///  <para>
///   The SDK's <c>Ti99Basic.asm</c> has the code this follows. A line has one statement. Its reserved words, operators
///   and separators are tokens from $81, and a variable is its name. A string in quotes is $C7, its length and its
///   characters; one without them, which a number, an item of DATA and the name after CALL are, is $C8 with the same;
///   and a line's number is $C9 and a word. Words have their high byte first.
///  </para>
///  <para>
///   The program is in VDP RAM, from its end (<see cref="MemoryTop"/>) down: the lines' texts, each with its length
///   before it and a 0 at its end, and below them the line number table, which has the last line first: four bytes a
///   line, its number and its text's address. A set high bit of the text's address is a breakpoint. A text's place
///   comes from when the line was typed: a new one goes below the others. The pointers are in the scratchpad, so that
///   an address here is VDP RAM's below $4000 and the processor's from there, where the console has no RAM but the
///   scratchpad's.
///  </para>
///  <para>
///   For the analysis the other dialects share, <see cref="Crunch"/> gives a line in the Microsoft form: strings in
///   their quotes, numbers as digits, and commas, semicolons and parentheses as characters. The other tokens are the
///   stored ones.
///  </para>
/// </remarks>
internal partial class TiBasicDialect : BasicDialect
{
    /// <summary>
    ///  The token of a string in quotes: its length and its characters follow.
    /// </summary>
    internal const byte Quoted = 0xC7;

    /// <summary>
    ///  The token of a string without quotes, or a number: its length and its characters follow.
    /// </summary>
    internal const byte Unquoted = 0xC8;

    /// <summary>
    ///  The token of a line's number, a word that follows.
    /// </summary>
    internal const byte LineNumber = 0xC9;

    /// <summary>
    ///  The last token of a command, EDIT, which can't be in a line with a number.
    /// </summary>
    internal const byte LastCommand = 0x09;

    /// <summary>
    ///  The highest number of a line.
    /// </summary>
    internal const int LastLineNumber = 32767;

    /// <summary>
    ///  The token of <c>ELSE</c>.
    /// </summary>
    internal const byte Else = 0x81;

    /// <summary>
    ///  Extended BASIC's token of <c>::</c>, between two statements. TI BASIC has none like it.
    /// </summary>
    internal const byte Separator = 0x82;

    /// <summary>
    ///  Extended BASIC's token of <c>!</c>, a remark after a statement. TI BASIC has none like it.
    /// </summary>
    internal const byte TailRemark = 0x83;

    /// <summary>
    ///  The token of <c>GO</c>.
    /// </summary>
    internal const byte Go = 0x85;

    /// <summary>
    ///  The token of <c>GOTO</c>.
    /// </summary>
    internal const byte Goto = 0x86;

    /// <summary>
    ///  The token of <c>GOSUB</c>.
    /// </summary>
    internal const byte Gosub = 0x87;

    /// <summary>
    ///  The token of <c>RETURN</c>.
    /// </summary>
    internal const byte Return = 0x88;

    /// <summary>
    ///  The token of <c>BREAK</c>.
    /// </summary>
    internal const byte Break = 0x8E;

    /// <summary>
    ///  The token of <c>UNBREAK</c>.
    /// </summary>
    internal const byte Unbreak = 0x8F;

    /// <summary>
    ///  The token of <c>DATA</c>.
    /// </summary>
    internal const byte Data = 0x93;

    /// <summary>
    ///  The token of <c>RESTORE</c>.
    /// </summary>
    internal const byte Restore = 0x94;

    /// <summary>
    ///  The token of <c>REM</c>.
    /// </summary>
    internal const byte Rem = 0x9A;

    /// <summary>
    ///  The token of <c>CALL</c>.
    /// </summary>
    internal const byte Call = 0x9D;

    /// <summary>
    ///  The token of <c>SUB</c>.
    /// </summary>
    internal const byte Sub = 0xA1;

    /// <summary>
    ///  The token of <c>THEN</c>.
    /// </summary>
    internal const byte Then = 0xB0;

    /// <summary>
    ///  The token of <c>TO</c>.
    /// </summary>
    internal const byte To = 0xB1;

    /// <summary>
    ///  The token of the comma.
    /// </summary>
    internal const byte Comma = 0xB3;

    /// <summary>
    ///  The token of <c>+</c>.
    /// </summary>
    internal const byte Plus = 0xC1;

    /// <summary>
    ///  The token of <c>-</c>.
    /// </summary>
    internal const byte Minus = 0xC2;

    /// <summary>
    ///  The token of <c>=</c>, the first operator's.
    /// </summary>
    internal const byte Equal = 0xBE;

    /// <summary>
    ///  The token of <c>^</c>, the last operator's.
    /// </summary>
    internal const byte Power = 0xC5;

    /// <summary>
    ///  The token of <c>&amp;</c>.
    /// </summary>
    internal const byte Concatenate = 0xB8;

    /// <summary>
    ///  The token of the semicolon.
    /// </summary>
    internal const byte Semicolon = 0xB4;

    /// <summary>
    ///  The token of <c>)</c>.
    /// </summary>
    internal const byte RightParenthesis = 0xB6;

    /// <summary>
    ///  The token of <c>(</c>.
    /// </summary>
    internal const byte LeftParenthesis = 0xB7;

    // The screen's four rows of 28 characters, the line's number with them.
    private const int LineCharacters = 112;

    // The words by their length, as the console has them and searches them (WordLists). The commands' tokens are below
    // $80.
    private static readonly (string Word, byte Token)[] s_words =
    [
        (")", 0xB6), ("(", 0xB7), ("&", 0xB8), ("^", 0xC5), ("=", 0xBE), ("*", 0xC3), ("/", 0xC4), ("+", 0xC1),
        ("-", 0xC2), ("<", 0xBF), (">", 0xC0), (":", 0xB5), (";", 0xB4), ("#", 0xFD), (",", 0xB3), ("GO", 0x85),
        ("IF", 0x84), ("ON", 0x9B), ("TO", 0xB1), ("DEF", 0x89), ("DIM", 0x8A), ("END", 0x8B), ("EOF", 0xCA),
        ("FOR", 0x8C), ("LET", 0x8D), ("REM", 0x9A), ("SUB", 0xA1), ("TAB", 0xFC), ("ABS", 0xCB), ("ATN", 0xCC),
        ("COS", 0xCD), ("EXP", 0xCE), ("INT", 0xCF), ("LOG", 0xD0), ("RND", 0xD7), ("SGN", 0xD1), ("SIN", 0xD2),
        ("SQR", 0xD3), ("TAN", 0xD4), ("LEN", 0xD5), ("POS", 0xD9), ("VAL", 0xDA), ("ASC", 0xDC), ("REC", 0xDE),
        ("NEW", 0x01), ("RUN", 0x00), ("CON", 0x02), ("NUM", 0x05), ("RES", 0x07), ("BYE", 0x04), ("OLD", 0x06),
        ("BASE", 0xF1), ("DATA", 0x93), ("EDIT", 0x09), ("ELSE", 0x81), ("GOTO", 0x86), ("NEXT", 0x96),
        ("READ", 0x97), ("STEP", 0xB2), ("STOP", 0x98), ("THEN", 0xB0), ("CHR$", 0xD6), ("SEG$", 0xD8),
        ("STR$", 0xDB), ("LIST", 0x03), ("SAVE", 0x08), ("CALL", 0x9D), ("OPEN", 0x9F), ("BREAK", 0x8E),
        ("GOSUB", 0x87), ("FIXED", 0xFA), ("INPUT", 0x92), ("PRINT", 0x9C), ("TRACE", 0x90), ("CLOSE", 0xA0),
        ("OPTION", 0x9E), ("RETURN", 0x88), ("NUMBER", 0x05), ("OUTPUT", 0xF7), ("APPEND", 0xF9),
        ("UPDATE", 0xF8), ("DELETE", 0x99), ("UNTRACE", 0x91), ("UNBREAK", 0x8F), ("RESTORE", 0x94),
        ("DISPLAY", 0xA2), ("CONTINUE", 0x02), ("VARIABLE", 0xF3), ("INTERNAL", 0xF5), ("RELATIVE", 0xF4),
        ("RANDOMIZE", 0x95), ("PERMANENT", 0xFB), ("SEQUENTIAL", 0xF6), ("RESEQUENCE", 0x07)
    ];

    private readonly (string Word, byte Token)[] _vocabulary;

    // The tokens from $80, with "" for one that is no word.
    private readonly string[] _keywords;

    private TiBasicDialect() : this(s_words)
    {
    }

    /// <summary>
    ///  Constructs a TI BASIC with its words.
    /// </summary>
    /// <param name="words">The words and their tokens.</param>
    protected TiBasicDialect((string Word, byte Token)[] words)
    {
        _vocabulary = words;
        _keywords = BuildKeywords(words);
    }

    /// <summary>
    ///  Gets TI BASIC.
    /// </summary>
    internal static TiBasicDialect Instance { get; } = new();

    /// <summary>
    ///  Gets TI BASIC's words and their tokens, the commands' too, by their length, as the console has them.
    /// </summary>
    internal static ReadOnlySpan<(string Word, byte Token)> Words => s_words;

    /// <inheritdoc/>
    public override string Name => "tibasic";

    /// <inheritdoc/>
    public override string DisplayName => "TI BASIC";

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A place is empty for a token that is no word: a string's or a line number's, and those TI BASIC doesn't have.
    ///   The commands, such as RUN, which a program can't have, aren't here.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<string> Keywords => _keywords;

    /// <inheritdoc/>
    public override IEnumerable<string> AllKeywords => _keywords.Where(word => word.Length > 0);

    /// <inheritdoc/>
    public override bool BigEndian => true;

    /// <inheritdoc/>
    public override int MaximumLineNumber => LastLineNumber;

    /// <inheritdoc/>
    public override int MinimumLineNumber => 1;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A program has no fixed start: it goes down from the memory's end, which this is without a disk controller.
    ///  </para>
    /// </remarks>
    public override int DefaultLoadAddress => 0x3FFF;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   TI BASIC's pointers are not Microsoft's, so these name the nearest: the line number table for the program's
    ///   start, the first symbol for the variables and the arrays, the value stack's top for the first free byte, and
    ///   the strings' next free address for their bottom. The current line is the place of its text's
    ///   address in the table, after its number.
    ///  </para>
    /// </remarks>
    public override BasicPointers Pointers { get; } = new()
    {
        ProgramStart = FirstLine,
        Variables = SymbolTable,
        Arrays = SymbolTable,
        FreeStart = ValueStack,
        StringBottom = ValueStackLimit,
        MemoryTop = MemoryTop,
        CurrentLine = LinePointer,
        ContinueText = ContinuePlace,
        DataPointer = DataPointer
    };

    /// <inheritdoc/>
    public override int InputLimit => LineCharacters;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A line's address, in the table with its number, is its first token's, after the text's length.
    ///  </para>
    /// </remarks>
    internal override int LineHeader => 0;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The length, the 0 at the text's end, and the four bytes in the line number table.
    ///  </para>
    /// </remarks>
    internal override int LineOverhead => 6;

    /// <inheritdoc/>
    internal override bool LinesHoldZero => true;

    /// <inheritdoc/>
    internal override byte RemToken => Rem;

    /// <inheritdoc/>
    internal override byte DataToken => Data;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   DATA takes the rest of its line too, colons with it, as a line has one statement.
    ///  </para>
    /// </remarks>
    internal override bool IsRemark(byte token) => token is Rem or Data;

    /// <inheritdoc/>
    internal override bool ListingSpaces => true;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   These are the stored bytes of the line's text, without the 0 that ends it. A line TI BASIC refuses throws
    ///   <see cref="BasicSyntaxException"/>.
    ///  </para>
    /// </remarks>
    public override byte[] Tokenize(string text)
    {
        ArgumentNullException.ThrowIfNull(text);
        return CrunchLine(BasicText.Parse(text, zero: true), out _);
    }

    /// <summary>
    ///  Changes the text after a line's number to the tokens the console stores.
    /// </summary>
    /// <param name="text">The characters, and escaped bytes marked with <see cref="BasicText.Raw"/>.</param>
    /// <param name="sources">For each byte, the place in the text it came from.</param>
    /// <returns>The tokens, without the 0 that ends them.</returns>
    /// <exception cref="BasicSyntaxException">The BASIC refuses the line, with its message.</exception>
    private protected virtual byte[] CrunchLine(ReadOnlySpan<int> text, out int[] sources) =>
        TiBasicCruncher.Crunch(text, out sources);

    /// <summary>
    ///  Lists a line's tokens as text that gives them again when it is typed.
    /// </summary>
    /// <param name="line">The tokens, without the 0 that ends them.</param>
    /// <param name="blank">Whether the line, if it is a remark, had a blank at its end that was left out.</param>
    /// <returns>The characters, or null for tokens the BASIC doesn't have or a text that is cut off.</returns>
    private protected virtual byte[]? ListSource(ReadOnlySpan<byte> line, out bool blank) =>
        TiBasicListing.List(line, source: true, out blank);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The line as LIST shows it, but where that would be other tokens when it is typed: LIST puts a space after REM
    ///   besides the one the remark has, the remark ends with the blank after what was typed, and LIST leaves out the
    ///   space between two strings, for one. A remark without that blank, as one that fills four rows is, ends with an
    ///   escaped byte. Bytes that no typed line gives come back as escaped bytes.
    ///  </para>
    /// </remarks>
    public override string Detokenize(ReadOnlySpan<byte> line)
    {
        StringBuilder text = new();
        if (ListSource(line, out bool blank) is { } listed)
        {
            // A remark without a blank at its end ends with an escaped byte.
            int typed = blank ? listed.Length : listed.Length - 1;
            foreach (byte character in listed.AsSpan(0, typed)) { BasicText.AppendCharacter(text, character); }
            if (!blank) { BasicText.AppendEscape(text, listed[^1]); }
            string source = text.ToString();
            try
            {
                if (Tokenize(source).AsSpan().SequenceEqual(line)) { return source; }
            }
            catch (FormatException)
            {
                // Not a line TI BASIC makes: the bytes.
            }
        }

        text.Clear();
        foreach (byte value in line) { BasicText.AppendEscape(text, value); }
        return text.ToString();
    }

    /// <inheritdoc/>
    internal override string AfterLineNumber(string line, int index) => line[index..];

    /// <inheritdoc/>
    internal override void AppendKeyword(StringBuilder builder, string keyword, out bool spaceAfter)
    {
        builder.Append(keyword);
        spaceAfter = char.IsAsciiLetter(keyword[^1]);
    }

    /// <inheritdoc/>
    internal override bool StartsSearch(byte value) => false;

    /// <inheritdoc/>
    internal override CrunchOutput Crunch(ReadOnlySpan<int> text)
    {
        byte[] tokens;
        int[] sources;
        try
        {
            tokens = CrunchLine(text, out sources);
        }
        catch (BasicSyntaxException)
        {
            return Approximate(text);
        }

        CrunchOutput output = new(tokens.Length);
        int at = 0;
        byte last = 0;
        while (at < tokens.Length)
        {
            byte value = tokens[at];
            bool afterLine = last == LineNumber;
            last = value;
            int source = sources[at];
            at++;

            // An escaped byte is nothing the analysis knows.
            if (source < text.Length && TiBasicCruncher.IsEscaped(text[source]))
            {
                output.Add(' ', source);
                continue;
            }

            switch (value)
            {
                case Quoted:
                case Unquoted:
                    int end = at + 1 + tokens[at];
                    if (value == Quoted) { output.Add('"', source); }

                    // A number after a list of lines is none of them.
                    if (value == Unquoted && afterLine) { output.Add(';', source); }
                    for (at++; at < end; at++)
                    {
                        source = sources[at];
                        if (TiBasicCruncher.IsEscaped(text[source]))
                        {
                            output.Add(' ', source);
                            continue;
                        }

                        // Two quotes, which are one in the string
                        if (value == Quoted && tokens[at] == '"') { output.Add('"', source - 1); }
                        output.Add(tokens[at], source);
                    }

                    if (value == Quoted) { output.Add('"', source + 1); }
                    break;
                case LineNumber:
                    // Extended BASIC can have two with no comma between them.
                    if (afterLine) { output.Add(';', source); }
                    Digits((tokens[at] << 8) | tokens[at + 1], text, source, output);
                    at += 2;
                    break;
                case Comma when afterLine && at < tokens.Length && tokens[at] == Unquoted:
                    output.Add(';', source);
                    break;
                case Comma or Semicolon or LeftParenthesis or RightParenthesis:
                    output.Add(_keywords[value - FirstToken][0], source);
                    break;
                case Rem or TailRemark:
                    output.Add(value, source);
                    for (; at < tokens.Length; at++) { output.Add(tokens[at], sources[at]); }
                    break;
                case Separator:
                    output.Add(':', source);
                    break;
                default:
                    output.Add(value, source);
                    break;
            }
        }

        return output;
    }

    // Whether a line can have more than one statement.
    private bool HasSeparator => _keywords[Separator - FirstToken].Length > 0;

    // The digits of a line's number as they were typed, without zeros before it.
    private static void Digits(int number, ReadOnlySpan<int> text, int source, CrunchOutput output)
    {
        while (text[source] == '0') { source++; }
        foreach (char digit in number.ToString(CultureInfo.InvariantCulture)) { output.Add(digit, source++); }
    }

    // A refused line in the Microsoft form, by its words alone, so that a line being typed still has sites.
    private CrunchOutput Approximate(ReadOnlySpan<int> text)
    {
        CrunchOutput output = new(text.Length);
        Span<char> buffer = stackalloc char[32];
        int at = 0;
        while (at < text.Length)
        {
            int unit = text[at];
            if (unit == ' ')
            {
                at++;
                continue;
            }

            if (unit == '"')
            {
                output.Add('"', at++);
                while (at < text.Length && text[at] != '"')
                {
                    output.Add(TiBasicCruncher.IsEscaped(text[at]) ? ' ' : text[at], at++);
                }

                if (at < text.Length) { output.Add('"', at++); }
                continue;
            }

            if (TiBasicCruncher.IsEscaped(unit))
            {
                output.Add(' ', at++);
                continue;
            }

            int end = at + 1;
            if (unit == ':' && end < text.Length && text[end] == ':' && HasSeparator) { end++; }
            else if (TiBasicCruncher.IsNameCharacter(unit))
            {
                while (end < text.Length && TiBasicCruncher.IsNameCharacter(text[end])) { end++; }
                if (end < text.Length && text[end] == '$') { end++; }
            }

            using ValueStringBuilder name = new(buffer);
            foreach (int character in text[at..end]) { name.Append((char)TiBasicCruncher.Capital(character)); }
            string word = name.ToString();
            byte token = 0;
            foreach ((string candidate, byte number) in _vocabulary)
            {
                if (candidate == word) { token = number; }
            }

            if (token is < FirstToken or Comma or Semicolon or LeftParenthesis or RightParenthesis)
            {
                foreach (char character in word) { output.Add(character, at++); }
                continue;
            }

            if (token == Separator)
            {
                output.Add(':', at);
                at = end;
                continue;
            }

            output.Add(token, at);
            at = end;
            if (IsRemark(token))
            {
                while (at < text.Length) { output.Add(text[at], at++); }
            }
        }

        return output;
    }

    private static string[] BuildKeywords((string Word, byte Token)[] words)
    {
        string[] keywords = new string[0x100 - FirstToken];
        Array.Fill(keywords, "");
        foreach ((string word, byte token) in words)
        {
            if (token >= FirstToken) { keywords[token - FirstToken] = word; }
        }

        return keywords;
    }
}
