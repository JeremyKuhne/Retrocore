// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Text;

namespace Retrocore.Basic;

/// <summary>
///  Locomotive BASIC, the Amstrad CPC's: 1.1, the 664's and the 6128's, or 1.0, the 464's, which has seven words fewer
///  and no <c>=&lt;</c>.
/// </summary>
/// <remarks>
///  <para>
///   A line is its length, its number, its tokens and a zero (<i>The Anatomy of the CPC's</i>, chapter 3.1). A word is a
///   byte from <c>$80</c>, and a function <c>$FF</c> and a byte below that. A number is a token and its value: a byte, a
///   word, or a real (<see cref="LocomotiveNumber"/>). A variable is its type, two bytes where the program notes its
///   place as it runs, and its name in the case it was typed in, whose last character has bit 7 set. A line's number
///   after <c>GOTO</c> and the like is a number until the program first uses it, and then the line's place.
///  </para>
///  <para>
///   The order of the words, and what is done with each character, are those of the ROMs' code, from <c>$DFA4</c> in 1.1
///   and <c>$DEBB</c> in 1.0. A word is one only if no letter, digit or point follows it: <c>PRINTa</c> is a name.
///  </para>
///  <para>
///   Spaces are stored as they are typed. <c>LIST</c> also shows some that aren't there, such as before the <c>THEN</c>
///   of <c>IF a=1THEN</c>, which would be stored if the listing were typed again, so the text form leaves them out.
///  </para>
/// </remarks>
internal sealed partial class LocomotiveBasicDialect : BasicDialect
{
    /// <summary>
    ///  The byte between two statements.
    /// </summary>
    internal const byte Separator = 0x01;

    /// <summary>
    ///  The type of a variable without a type's sign.
    /// </summary>
    internal const byte Untyped = 0x0D;

    /// <summary>
    ///  The place of a line, which takes a <see cref="LineNumber"/>'s place as the program runs.
    /// </summary>
    internal const byte LinePlace = 0x1D;

    /// <summary>
    ///  A line's number.
    /// </summary>
    internal const byte LineNumber = 0x1E;

    /// <summary>
    ///  Before a function's token.
    /// </summary>
    internal const byte Function = 0xFF;

    /// <summary>
    ///  Before another ROM's command.
    /// </summary>
    internal const byte Bar = (byte)'|';

    /// <summary>
    ///  ELSE.
    /// </summary>
    internal const byte Else = 0x97;

    /// <summary>
    ///  FN.
    /// </summary>
    internal const byte FunctionCall = 0xE4;

    /// <summary>
    ///  THEN.
    /// </summary>
    internal const byte Then = 0xEB;

    private const byte Apostrophe = 0xC0;
    private const byte Remark = 0xC5;
    private const byte Data = 0x8C;
    private const byte Print = 0xBF;

    // The types of variables with a sign: %, $ and !. The names from Untyped's place down to FirstUntyped had none, and
    // have been given a type by the program.
    private const byte IntegerVariable = 0x02;
    private const byte StringVariable = 0x03;
    private const byte RealVariable = 0x04;
    private const byte FirstUntyped = 0x0B;

    /// <summary>
    ///  The number 0; those to 10 follow it, and are a byte alone.
    /// </summary>
    internal const byte Zero = 0x0E;

    /// <summary>
    ///  A number in the next byte.
    /// </summary>
    internal const byte ByteNumber = 0x19;

    /// <summary>
    ///  A real in the next five bytes.
    /// </summary>
    internal const byte RealNumber = 0x1F;

    // The words that call machine code and that start a condition.
    private const byte MachineCall = 0x83;
    private const byte Condition = 0xA1;

    // Numbers in the next two bytes.
    private const byte WordNumber = 0x1A;
    private const byte BinaryNumber = 0x1B;
    private const byte HexadecimalNumber = 0x1C;

    // A line of tokens is less than this.
    private const int MaximumTokens = 300;

    // What the numbers in a line are taken for: numbers, lines after a word such as GOTO, or characters after a name.
    private const int NumbersAreValues = 0;
    private const int NumbersAreLines = 1;
    private const int NumbersAreCharacters = 2;

    // Each letter's words in the order they are searched for. A space can be any number of spaces, or none. A token below
    // $80 is a function's.
    private static readonly (string Word, byte Token)[][] s_letters =
    [
        [("AUTO", 0x81), ("ATN", 0x02), ("ASC", 0x01), ("AND", 0xFA), ("AFTER", 0x80), ("ABS", 0x00)],
        [("BORDER", 0x82), ("BIN$", 0x71)],
        [
            ("CURSOR", 0xE1), ("CREAL", 0x06), ("COS", 0x05), ("COPYCHR$", 0x7E), ("CONT", 0x8B), ("CLS", 0x8A),
            ("CLOSEOUT", 0x89), ("CLOSEIN", 0x88), ("CLG", 0x87), ("CLEAR", 0x86), ("CINT", 0x04), ("CHR$", 0x03),
            ("CHAIN", 0x85), ("CAT", 0x84), ("CALL", 0x83)
        ],
        [
            ("DRAWR", 0x95), ("DRAW", 0x94), ("DIM", 0x93), ("DI", 0xDB), ("DERR", 0x49), ("DELETE", 0x92),
            ("DEG", 0x91), ("DEFSTR", 0x90), ("DEFREAL", 0x8F), ("DEFINT", 0x8E), ("DEF", 0x8D), ("DEC$", 0x72),
            ("DATA", 0x8C)
        ],
        [
            ("EXP", 0x07), ("EVERY", 0x9D), ("ERROR", 0x9C), ("ERR", 0x41), ("ERL", 0xE3), ("ERASE", 0x9B),
            ("EOF", 0x40), ("ENV", 0x9A), ("ENT", 0x99), ("END", 0x98), ("ELSE", 0x97), ("EI", 0xDC), ("EDIT", 0x96)
        ],
        [("FRE", 0x09), ("FRAME", 0xE0), ("FOR", 0x9E), ("FN", 0xE4), ("FIX", 0x08), ("FILL", 0xDD)],
        [("GRAPHICS", 0xDE), ("GO TO", 0xA0), ("GO SUB", 0x9F)],
        [("HIMEM", 0x42), ("HEX$", 0x73)],
        [
            ("INT", 0x0C), ("INSTR", 0x74), ("INPUT", 0xA3), ("INP", 0x0B), ("INKEY$", 0x43), ("INKEY", 0x0A),
            ("INK", 0xA2), ("IF", 0xA1)
        ],
        [("JOY", 0x0D)],
        [("KEY", 0xA4)],
        [
            ("LOWER$", 0x11), ("LOG10", 0x10), ("LOG", 0x0F), ("LOCATE", 0xA9), ("LOAD", 0xA8), ("LIST", 0xA7),
            ("LINE", 0xA6), ("LET", 0xA5), ("LEN", 0x0E), ("LEFT$", 0x75)
        ],
        [
            ("MOVER", 0xAF), ("MOVE", 0xAE), ("MODE", 0xAD), ("MOD", 0xFB), ("MIN", 0x77), ("MID$", 0xAC),
            ("MERGE", 0xAB), ("MEMORY", 0xAA), ("MAX", 0x76), ("MASK", 0xDF)
        ],
        [("NOT", 0xFE), ("NEW", 0xB1), ("NEXT", 0xB0)],
        [
            ("OUT", 0xB9), ("ORIGIN", 0xB8), ("OR", 0xFC), ("OPENOUT", 0xB7), ("OPENIN", 0xB6), ("ON SQ", 0xB5),
            ("ON ERROR GO TO 0", 0xB4), ("ON BREAK", 0xB3), ("ON", 0xB2)
        ],
        [
            ("PRINT", 0xBF), ("POS", 0x78), ("POKE", 0xBE), ("PLOTR", 0xBD), ("PLOT", 0xBC), ("PI", 0x44),
            ("PEN", 0xBB), ("PEEK", 0x12), ("PAPER", 0xBA)
        ],
        [],
        [
            ("RUN", 0xCA), ("ROUND", 0x7A), ("RND", 0x45), ("RIGHT$", 0x79), ("RETURN", 0xC9), ("RESUME", 0xC8),
            ("RESTORE", 0xC7), ("RENUM", 0xC6), ("REMAIN", 0x13), ("REM", 0xC5), ("RELEASE", 0xC4), ("READ", 0xC3),
            ("RANDOMIZE", 0xC2), ("RAD", 0xC1)
        ],
        [
            ("SYMBOL", 0xCF), ("SWAP", 0xE7), ("STRING$", 0x7B), ("STR$", 0x19), ("STOP", 0xCE), ("STEP", 0xE6),
            ("SQR", 0x18), ("SQ", 0x17), ("SPEED", 0xCD), ("SPC", 0xE5), ("SPACE$", 0x16), ("SOUND", 0xCC),
            ("SIN", 0x15), ("SGN", 0x14), ("SAVE", 0xCB)
        ],
        [
            ("TRON", 0xD3), ("TROFF", 0xD2), ("TO", 0xEC), ("TIME", 0x46), ("THEN", 0xEB), ("TESTR", 0x7D),
            ("TEST", 0x7C), ("TAN", 0x1A), ("TAGOFF", 0xD1), ("TAG", 0xD0), ("TAB", 0xEA)
        ],
        [("USING", 0xED), ("UPPER$", 0x1C), ("UNT", 0x1B)],
        [("VPOS", 0x7F), ("VAL", 0x1D)],
        [("WRITE", 0xD9), ("WINDOW", 0xD8), ("WIDTH", 0xD7), ("WHILE", 0xD6), ("WEND", 0xD5), ("WAIT", 0xD4)],
        [("XPOS", 0x47), ("XOR", 0xFD)],
        [("YPOS", 0x48)],
        [("ZONE", 0xDA)]
    ];

    private static readonly (string Word, byte Token)[] s_operators =
    [
        ("^", 0xF8), ("\\", 0xF9), ("> =", 0xF0), ("= >", 0xF0), (">", 0xEE), ("< >", 0xF2), ("< =", 0xF3), ("= <", 0xF3),
        ("=", 0xEF), ("<", 0xF1), ("/", 0xF7), (":", Separator), ("*", 0xF6), ("-", 0xF5), ("+", 0xF4), ("'", Apostrophe)
    ];

    // The operator that BASIC 1.1 added, though 1.0 has the other way around of it.
    private const string AddedOperator = "= <";

    // The words that BASIC 1.1 added.
    private static readonly HashSet<string> s_added = ["COPYCHR$", "CURSOR", "DERR", "FILL", "FRAME", "GRAPHICS", "MASK"];

    // The words a line's number follows: RESTORE, AUTO, RENUM, DELETE, EDIT, RESUME, ERL, ELSE, RUN, LIST, GOTO, THEN and
    // GOSUB.
    private static readonly byte[] s_lineWords =
        [0xC7, 0x81, 0xC6, 0x92, 0x96, 0xC8, 0xE3, Else, 0xCA, 0xA7, 0xA0, Then, 0x9F];

    private readonly (string Word, byte Token)[][] _letters;
    private readonly (string Word, byte Token)[] _operators;
    private readonly string[] _keywords = [.. Enumerable.Repeat("", 0x80)];
    private readonly string[] _functions = [.. Enumerable.Repeat("", 0x80)];

    private LocomotiveBasicDialect(LocomotiveLayout layout, bool added)
    {
        Layout = layout;
        _letters = [.. s_letters.Select(words => words.Where(entry => added || !s_added.Contains(entry.Word)).ToArray())];
        _operators = [.. s_operators.Where(entry => added || entry.Word != AddedOperator)];
        foreach ((string word, byte token) in _letters.SelectMany(words => words))
        {
            string shown = word.Replace("GO ", "GO", StringComparison.Ordinal);
            if (token < FirstToken)
            {
                _functions[token] = shown;
            }
            else
            {
                _keywords[token - FirstToken] = shown;
            }
        }

        // The first of two that have the same token is the one that is listed.
        foreach ((string word, byte token) in _operators.Reverse())
        {
            if (token < FirstToken) { continue; }
            _keywords[token - FirstToken] = word.Replace(" ", "", StringComparison.Ordinal);
        }

        Pointers = new()
        {
            ProgramStart = layout.ProgramBase,
            Variables = layout.Variables,
            Arrays = layout.Arrays,
            FreeStart = layout.FreeStart,
            StringBottom = layout.StringBottom,
            MemoryTop = layout.LastByte,
            CurrentLine = layout.CurrentLine,
            ContinueText = layout.ContinueText,
            DataPointer = layout.DataText,
            ProgramEnd = layout.ProgramEnd
        };
    }

    /// <summary>
    ///  Gets BASIC 1.1, the 664's and the 6128's.
    /// </summary>
    internal static LocomotiveBasicDialect Version11 { get; } = new(LocomotiveLayout.Version11, added: true);

    /// <summary>
    ///  Gets BASIC 1.0, the 464's.
    /// </summary>
    internal static LocomotiveBasicDialect Version10 { get; } = new(LocomotiveLayout.Version10, added: false);

    /// <summary>
    ///  Gets where this version keeps what it works with.
    /// </summary>
    internal LocomotiveLayout Layout { get; }

    /// <inheritdoc/>
    public override string Name => "locomotive";

    /// <inheritdoc/>
    public override string DisplayName => this == Version10 ? "Locomotive BASIC 1.0" : "Locomotive BASIC";

    /// <inheritdoc/>
    public override IReadOnlyList<string> Keywords => _keywords;

    /// <inheritdoc/>
    public override IReadOnlyList<string> Functions => _functions;

    /// <inheritdoc/>
    public override IEnumerable<string> AllKeywords => _keywords.Concat(_functions).Where(word => word.Length != 0);

    /// <inheritdoc/>
    public override int MaximumLineNumber => 65535;

    /// <inheritdoc/>
    public override int MinimumLineNumber => 1;

    /// <inheritdoc/>
    public override int DefaultLoadAddress => ProgramStart;

    /// <inheritdoc/>
    public override BasicPointers Pointers { get; }

    /// <inheritdoc/>
    public override int InputLimit => 255;

    /// <inheritdoc/>
    internal override bool LinesHoldZero => true;

    /// <inheritdoc/>
    internal override byte RemToken => Remark;

    /// <inheritdoc/>
    internal override byte DataToken => Data;

    /// <inheritdoc/>
    internal override bool ListingSpaces => false;

    /// <inheritdoc/>
    internal override int FunctionPrefix => Function;

    /// <inheritdoc/>
    internal override bool IsRemark(byte token) => token is Remark or Apostrophe;

    /// <inheritdoc/>
    public override string? Word(int token)
    {
        if (token <= 0xFF) { return Keyword((byte)token); }
        int function = token & 0xFF;
        if (token >> 8 != Function || function >= _functions.Length) { return null; }
        string word = _functions[function];
        return word.Length == 0 ? null : word;
    }

    /// <inheritdoc/>
    internal override string AfterLineNumber(string line, int index) =>
        index < line.Length && line[index] == ' ' ? line[(index + 1)..] : line[index..];

    /// <inheritdoc/>
    internal override void AppendKeyword(StringBuilder builder, string keyword, out bool spaceAfter)
    {
        builder.Append(keyword);
        spaceAfter = IsNameCharacter(keyword[^1]) && keyword != "FN";
    }

    /// <inheritdoc/>
    internal override bool StartsSearch(byte value) => char.IsAsciiLetter((char)value);

    /// <summary>
    ///  Finds the parts of a line, up to its end or a zero that isn't in one.
    /// </summary>
    /// <param name="line">The line's tokens.</param>
    /// <returns>The parts, in order.</returns>
    internal static List<LocomotiveElement> Elements(ReadOnlySpan<byte> line)
    {
        List<LocomotiveElement> elements = [];
        bool inData = false;
        for (int at = 0; at < line.Length && line[at] != 0; at = elements[^1].End)
        {
            byte value = line[at];
            if (value == Separator) { inData = false; }
            (LocomotiveElementKind kind, int length) = value switch
            {
                (byte)'"' => (LocomotiveElementKind.String, StringLength(line[at..])),
                Separator => (LocomotiveElementKind.Separator, 1),
                _ when inData => (LocomotiveElementKind.Data, 1),
                <= Untyped => (LocomotiveElementKind.Variable, 3 + NameLength(line[Math.Min(at + 3, line.Length)..])),
                < ByteNumber => (LocomotiveElementKind.Number, 1),
                ByteNumber => (LocomotiveElementKind.Number, 2),
                WordNumber or BinaryNumber or HexadecimalNumber => (LocomotiveElementKind.Number, 3),
                LinePlace or LineNumber => (LocomotiveElementKind.LineNumber, 3),
                RealNumber => (LocomotiveElementKind.Number, 1 + LocomotiveNumber.Size),
                Bar => (LocomotiveElementKind.Command, 1 + NameLength(line[(at + 1)..])),
                Function => (LocomotiveElementKind.Word, 2),
                >= FirstToken => (LocomotiveElementKind.Word, 1),
                _ => (LocomotiveElementKind.Character, 1)
            };

            elements.Add(new(kind, at, Math.Min(length, line.Length - at)));
            if (kind != LocomotiveElementKind.Word) { continue; }
            inData = CopiesText(value);
            if (value is not (Remark or Apostrophe)) { continue; }
            int rest = line[(at + 1)..].IndexOf((byte)0);
            if (rest < 0) { rest = line.Length - at - 1; }
            if (rest > 0) { elements.Add(new(LocomotiveElementKind.Remark, at + 1, rest)); }
        }

        return elements;
    }

    /// <summary>
    ///  Gets the name of a variable or another ROM's command.
    /// </summary>
    /// <param name="line">The line's tokens.</param>
    /// <param name="element">The part.</param>
    /// <returns>The name in the case it was typed in, without a type's sign or a bar.</returns>
    internal static string NameOf(ReadOnlySpan<byte> line, LocomotiveElement element)
    {
        // A command has a zero before its name.
        int start = element.Start + (element.Kind == LocomotiveElementKind.Variable ? 3 : 2);
        ReadOnlySpan<byte> bytes = line[Math.Min(start, element.End)..element.End];
        Span<char> name = stackalloc char[bytes.Length];
        for (int at = 0; at < name.Length; at++) { name[at] = (char)(bytes[at] & 0x7F); }
        return name.ToString();
    }

    /// <summary>
    ///  Gets the sign after a variable's name that gives its type.
    /// </summary>
    /// <param name="type">The variable's first byte.</param>
    /// <returns>The sign, or an empty string for none.</returns>
    internal static string TypeSign(byte type) => type switch
    {
        IntegerVariable => "%",
        StringVariable => "$",
        RealVariable => "!",
        _ => ""
    };

    /// <summary>
    ///  Tests whether a character can be in a name, and so can't follow a word.
    /// </summary>
    /// <param name="unit">The character.</param>
    /// <returns>Whether it can.</returns>
    internal static bool IsNameCharacter(int unit) =>
        unit == '.' || (unit < BasicText.Raw && char.IsAsciiLetterOrDigit((char)unit));

    /// <inheritdoc/>
    internal override int TerminatorIn(ReadOnlySpan<byte> tokens)
    {
        List<LocomotiveElement> elements = Elements(tokens);
        int end = elements.Count == 0 ? 0 : elements[^1].End;
        return end < tokens.Length ? end : -1;
    }

    /// <inheritdoc/>
    public override string Detokenize(ReadOnlySpan<byte> line)
    {
        List<LocomotiveElement> elements = Elements(line);
        StringBuilder text = new();
        foreach (LocomotiveElement element in elements) { Append(text, line, element); }
        if (Stores(text, line)) { return text.ToString(); }

        // Some part isn't what typing it gives, so each one that isn't is written as its bytes.
        text.Clear();
        foreach (LocomotiveElement element in elements)
        {
            int length = text.Length;
            Append(text, line, element);
            if (Stores(text, line[..element.End])) { continue; }
            text.Length = length;
            AppendBytes(text, line[element.Start..element.End]);
        }

        if (Stores(text, line)) { return text.ToString(); }
        text.Clear();
        AppendBytes(text, line);
        return text.ToString();
    }

    private static void AppendBytes(StringBuilder text, ReadOnlySpan<byte> bytes)
    {
        foreach (byte value in bytes) { BasicText.AppendEscape(text, value); }
    }

    private bool Stores(StringBuilder text, ReadOnlySpan<byte> line)
    {
        try
        {
            return Tokenize(text.ToString()).AsSpan().SequenceEqual(line);
        }
        catch (FormatException)
        {
            return false;
        }
    }

    private void Append(StringBuilder text, ReadOnlySpan<byte> line, LocomotiveElement element)
    {
        ReadOnlySpan<byte> bytes = line[element.Start..element.End];
        switch (element.Kind)
        {
            case LocomotiveElementKind.Word when bytes[0] == Print
                && element.End < line.Length
                && (line[element.End] is > Separator and < (byte)' ' || char.IsAsciiDigit((char)line[element.End])):

                // PRINT needs a space before a name or number, which the line doesn't have, so ? was typed.
                text.Append('?');
                break;
            case LocomotiveElementKind.Word:
                if (KeywordAt(bytes, 0, out _) is { } word)
                {
                    text.Append(word);
                }
                else
                {
                    AppendBytes(text, bytes);
                }

                break;
            case LocomotiveElementKind.Separator:
                // The one before ELSE and ' is part of them.
                if (element.End < line.Length && line[element.End] is Else or Apostrophe) { break; }
                text.Append(':');
                break;
            case LocomotiveElementKind.Variable:
                text.Append(NameOf(line, element)).Append(TypeSign(bytes[0]));
                break;
            case LocomotiveElementKind.Command:
                text.Append((char)Bar).Append(NameOf(line, element));
                break;
            case LocomotiveElementKind.Number or LocomotiveElementKind.LineNumber:
                text.Append(NumberText(bytes));
                break;
            default:
                foreach (byte value in bytes) { BasicText.AppendCharacter(text, value); }
                break;
        }
    }

    // A number that gives the same bytes when it is typed, which can take more digits than LIST shows.
    private static string NumberText(ReadOnlySpan<byte> bytes)
    {
        int value = bytes.Length switch
        {
            1 => bytes[0] - Zero,
            2 => bytes[1],
            _ => bytes[1] | (bytes[2] << 8)
        };

        return bytes[0] switch
        {
            BinaryNumber => $"&X{Convert.ToString(value, 2)}",
            HexadecimalNumber => $"&{value:X}",
            RealNumber when bytes.Length > LocomotiveNumber.Size => RealText(LocomotiveNumber.Read(bytes[1..])),
            _ => value.ToString(CultureInfo.InvariantCulture)
        };
    }

    private static string RealText(LocomotiveNumber number)
    {
        const int MostDigits = 12;
        string text = number.ToString();

        // Without a point, a small one would be an integer.
        if (text.AsSpan().IndexOfAny('.', 'E') < 0)
        {
            text += ".";
        }

        if (Gives(text)) { return text; }
        for (int digits = 10; digits <= MostDigits; digits++)
        {
            string longer = number.Value.ToString($"E{digits - 1}", CultureInfo.InvariantCulture);
            int exponent = longer.IndexOf('E', StringComparison.Ordinal);
            int power = int.Parse(longer.AsSpan(exponent + 1), NumberStyles.AllowLeadingSign, CultureInfo.InvariantCulture);
            string figures = longer[..exponent].Replace(".", "", StringComparison.Ordinal);
            string point = power switch
            {
                -1 => "0." + figures,
                >= 0 and < MostDigits - 1 => figures.Insert(power + 1, "."),
                _ => figures.Insert(1, ".")
            };

            longer = point.TrimEnd('0');
            if (power is < -1 or >= MostDigits - 1)
            {
                longer += "E" + power.ToString("+00;-00", CultureInfo.InvariantCulture);
            }

            if (Gives(longer)) { return longer; }
        }

        return text;

        bool Gives(string typed)
        {
            int at = 0;
            int[] units = [.. typed.Select(character => (int)character)];
            return LocomotiveNumber.Parse(units, ref at, out _) == number && at == units.Length;
        }
    }

    // A name's length, up to the character with bit 7 set.
    private static int NameLength(ReadOnlySpan<byte> name)
    {
        int last = name.IndexOfAnyInRange((byte)0x80, (byte)0xFF);
        return last < 0 ? name.Length : last + 1;
    }

    // A string's length with its quotes. Without the second it goes on to the line's end.
    private static int StringLength(ReadOnlySpan<byte> text)
    {
        int end = text[1..].IndexOfAny((byte)'"', (byte)0);
        if (end < 0) { return text.Length; }
        return text[end + 1] == 0 ? end + 1 : end + 2;
    }

    // DATA, DEFINT, DEFREAL and DEFSTR, whose text isn't searched for words.
    private static bool CopiesText(byte token) => token is Data or 0x8E or 0x8F or 0x90;
}
