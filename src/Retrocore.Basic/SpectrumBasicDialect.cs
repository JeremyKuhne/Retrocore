// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Text;

namespace Retrocore.Basic;

/// <summary>
///  Spectrum BASIC, the ZX Spectrum's, with the two words that 128K BASIC adds.
/// </summary>
/// <remarks>
///  <para>
///   A line is its number, high byte first, the length of the rest, low byte first, the text, and ENTER. A reserved word
///   is one byte, from <c>$A3</c> (<c>SPECTRUM</c> and <c>PLAY</c>, 128K BASIC's) or <c>$A5</c> (<c>RND</c>). A number
///   stays as it was typed, with <c>$0E</c> and its value in five bytes after it and any spaces
///   (<see cref="SpectrumNumber"/>), which is what the program calculates with. Each argument of a <c>DEF FN</c> has the
///   same room after its name, for the value that <c>FN</c> gives it.
///  </para>
///  <para>
///   The 48K's keys give whole words, so that it never looks for one in text. Here a word is found where it stands
///   alone, in either case, as in 128K BASIC: <c>go to</c> and <c>GOTO</c> are <c>GO TO</c>, and <c>total</c> is a name.
///   A space is taken out where a listing puts one: after most words, and before those from <c>OR</c> on. So a
///   listing reads back as it was.
///  </para>
///  <para>
///   The text form writes a hidden value only where it isn't the one that the digits give, as a program that hides its
///   numbers has: <c>0{$0E}{$00}{$00}{$0A}{$00}{$00}</c> shows 0 and is 10.
///  </para>
/// </remarks>
internal sealed class SpectrumBasicDialect : BasicDialect
{
    /// <summary>
    ///  VARS: the variables, after the program (2 bytes).
    /// </summary>
    internal const int Vars = 0x5C4B;

    /// <summary>
    ///  PROG: the program (2 bytes).
    /// </summary>
    internal const int Prog = 0x5C53;

    /// <summary>
    ///  DATADD: the end of the last DATA that was read (2 bytes).
    /// </summary>
    internal const int DataAddress = 0x5C57;

    /// <summary>
    ///  E_LINE: the line that is typed, after the variables (2 bytes).
    /// </summary>
    internal const int EditLine = 0x5C59;

    /// <summary>
    ///  WORKSP: the workspace, after the line that is typed (2 bytes).
    /// </summary>
    internal const int Workspace = 0x5C61;

    /// <summary>
    ///  STKBOT: the calculator's stack (2 bytes).
    /// </summary>
    internal const int CalculatorStack = 0x5C63;

    /// <summary>
    ///  STKEND: the calculator's stack's end, and the free memory (2 bytes).
    /// </summary>
    internal const int CalculatorTop = 0x5C65;

    /// <summary>
    ///  ERR_SP: where the machine's stack has the address that an error returns to (2 bytes).
    /// </summary>
    internal const int ErrorStack = 0x5C3D;

    /// <summary>
    ///  PPC: the line that runs (2 bytes).
    /// </summary>
    internal const int CurrentLine = 0x5C45;

    /// <summary>
    ///  RAMTOP: the last byte that BASIC uses (2 bytes).
    /// </summary>
    internal const int LastRamByte = 0x5CB2;

    /// <summary>
    ///  How many pointers there are from <see cref="Vars"/> to <see cref="CalculatorTop"/>, which move with what they
    ///  point to.
    /// </summary>
    internal const int PointerCount = 14;

    /// <summary>
    ///  The byte that ends the variables.
    /// </summary>
    internal const byte VariablesEnd = 0x80;

    /// <summary>
    ///  ENTER, which ends a line.
    /// </summary>
    internal const byte Enter = 0x0D;

    /// <summary>
    ///  The byte before a number's value.
    /// </summary>
    internal const byte NumberMark = 0x0E;

    /// <summary>
    ///  The tokens that the format itself depends on.
    /// </summary>
    internal const byte FunctionCall = 0xA8;

    /// <summary>
    ///  BIN.
    /// </summary>
    internal const byte Binary = 0xC4;

    /// <summary>
    ///  THEN, which starts a statement.
    /// </summary>
    internal const byte Then = 0xCB;

    /// <summary>
    ///  DEF FN.
    /// </summary>
    internal const byte DefineFunction = 0xCE;

    private const byte Data = 0xE4;
    private const byte Remark = 0xEA;

    // The first token that has a space before it in a listing, and the first with one after it.
    private const byte FirstWithSpaceBefore = 0xC5;
    private const byte FirstWithSpaceAfter = FunctionCall;
    private const int EmptyTokens = 0xA3 - FirstToken;
    private const int LineSize = 4;

    // The other system variables that a new program changes, and the line for CONTINUE, which it doesn't.
    private const int EditedLine = 0x5C49;
    private const int NextLine = 0x5C55;
    private const int Cursor = 0x5C5B;
    private const int TextPointer = 0x5C5D;
    private const int ErrorPosition = 0x5C5F;
    private const int TopLine = 0x5C6C;
    private const int ContinueLine = 0x5C6E;

    // The words in token order, from $A3.
    private static readonly string[] s_words =
    [
        "SPECTRUM", "PLAY",
        "RND", "INKEY$", "PI", "FN", "POINT", "SCREEN$", "ATTR", "AT", "TAB", "VAL$", "CODE", "VAL", "LEN", "SIN", "COS",
        "TAN", "ASN", "ACS", "ATN", "LN", "EXP", "INT", "SQR", "SGN", "ABS", "PEEK", "IN", "USR", "STR$", "CHR$", "NOT",
        "BIN", "OR", "AND", "<=", ">=", "<>", "LINE", "THEN", "TO", "STEP", "DEF FN", "CAT", "FORMAT", "MOVE", "ERASE",
        "OPEN #", "CLOSE #", "MERGE", "VERIFY", "BEEP", "CIRCLE", "INK", "PAPER", "FLASH", "BRIGHT", "INVERSE", "OVER",
        "OUT", "LPRINT", "LLIST", "STOP", "READ", "DATA", "RESTORE", "NEW", "BORDER", "CONTINUE", "DIM", "REM", "FOR",
        "GO TO", "GO SUB", "INPUT", "LOAD", "LIST", "LET", "PAUSE", "NEXT", "POKE", "PRINT", "PLOT", "RUN", "SAVE",
        "RANDOMIZE", "IF", "CLS", "DRAW", "CLEAR", "RETURN", "COPY"
    ];

    private static readonly string[] s_keywords = [.. Enumerable.Repeat("", EmptyTokens), .. s_words];

    // The words and their tokens, longest first, as one can start another.
    private static readonly (string Word, byte Token)[] s_search =
        [.. s_words.Select((word, index) => (word, (byte)(FirstToken + EmptyTokens + index))).OrderByDescending(entry => entry.word.Length)];

    private SpectrumBasicDialect()
    {
    }

    /// <summary>
    ///  Gets the dialect.
    /// </summary>
    internal static SpectrumBasicDialect Instance { get; } = new();

    /// <inheritdoc/>
    public override string Name => "spectrum";

    /// <inheritdoc/>
    public override string DisplayName => "Spectrum BASIC";

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The key R, which gives the whole word where a statement starts.
    ///  </para>
    /// </remarks>
    public override string RunCommand => "r";

    /// <inheritdoc/>
    public override IReadOnlyList<string> Keywords => s_keywords;

    /// <inheritdoc/>
    public override IEnumerable<string> AllKeywords => s_words;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A line typed with number 0 runs at once, but many programs have a line 0, which a POKE made of another so that
    ///   it can't be edited.
    ///  </para>
    /// </remarks>
    public override int MaximumLineNumber => 9999;

    /// <inheritdoc/>
    public override int DefaultLoadAddress => 0x5CCB;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The arrays are among the other variables, which end where the typed line starts.
    ///  </para>
    /// </remarks>
    public override BasicPointers Pointers { get; } = new()
    {
        ProgramStart = Prog,
        Variables = Vars,
        Arrays = EditLine,
        FreeStart = CalculatorTop,
        StringBottom = ErrorStack,
        MemoryTop = LastRamByte,
        CurrentLine = CurrentLine,
        ContinueText = ContinueLine,
        DataPointer = DataAddress
    };

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The editor takes a line until it fills the screen: 23 rows of 32 characters.
    ///  </para>
    /// </remarks>
    public override int InputLimit => 23 * 32;

    /// <inheritdoc/>
    internal override bool LinesHoldZero => true;

    /// <inheritdoc/>
    internal override byte RemToken => Remark;

    /// <inheritdoc/>
    internal override byte DataToken => Data;

    /// <inheritdoc/>
    internal override bool ListingSpaces => false;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   <c>FN</c> writes the arguments' values into the <c>DEF FN</c>.
    ///  </para>
    /// </remarks>
    internal override bool RewritesLines => true;

    /// <inheritdoc/>
    public override string EnglishWord(string word) => word switch
    {
        "GO TO" => "GOTO",
        "GO SUB" => "GOSUB",
        "DEF FN" => "FN",
        "CONTINUE" => "CONT",
        _ => word
    };

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The line that was typed runs as number -2.
    ///  </para>
    /// </remarks>
    public override bool InDirectMode(IBasicMemory memory) => BasicProgram.Word(memory, CurrentLine) > MaximumLineNumber;

    /// <summary>
    ///  Gets how many bytes from a place are passed over without being read as text: a number's mark and value.
    /// </summary>
    /// <param name="value">The byte there.</param>
    /// <returns>The bytes, or 1 for a character or a token.</returns>
    internal static int LengthAt(byte value) => value == NumberMark ? 1 + SpectrumNumber.Size : 1;

    /// <inheritdoc/>
    public override string Detokenize(ReadOnlySpan<byte> line)
    {
        string text = List(line);
        try
        {
            if (Tokenize(text).AsSpan().SequenceEqual(line)) { return text; }
        }
        catch (FormatException)
        {
        }

        StringBuilder raw = new();
        foreach (byte value in line) { BasicText.AppendEscape(raw, value); }
        return raw.ToString();
    }

    /// <inheritdoc/>
    internal override string AfterLineNumber(string line, int index) =>
        index < line.Length && line[index] == ' ' ? line[(index + 1)..] : line[index..];

    /// <inheritdoc/>
    internal override void AppendKeyword(StringBuilder builder, string keyword, out bool spaceAfter)
    {
        builder.Append(keyword);
        spaceAfter = char.IsAsciiLetter(keyword[^1]);
    }

    /// <inheritdoc/>
    internal override bool StartsSearch(byte value) => char.IsAsciiLetter((char)value);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The stored line: the words first, and then the numbers' values.
    ///  </para>
    /// </remarks>
    internal override CrunchOutput Crunch(ReadOnlySpan<int> text)
    {
        List<(int Unit, int At)> words = FindWords(text);
        CrunchOutput output = new(text.Length * 2);
        AddNumbers(words, output);
        return output;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The values that <c>FN</c> left in a <c>DEF FN</c>, or that the ROM left there when the line was typed, are made
    ///   zeros.
    ///  </para>
    /// </remarks>
    internal override byte[] FromMemory(byte[] tokens, IBasicMemory memory) => WithoutArguments(tokens);

    /// <inheritdoc/>
    internal override byte[] MemoryImage(BasicProgram program, int start) => Image(program);

    /// <summary>
    ///  Reads the program in a machine's memory.
    /// </summary>
    /// <param name="memory">The memory.</param>
    /// <returns>The program.</returns>
    /// <exception cref="InvalidDataException">The pointers or a line's length do not describe a program.</exception>
    internal static BasicProgram Read(IBasicMemory memory)
    {
        int start = BasicProgram.Word(memory, Prog);
        int end = BasicProgram.Word(memory, Vars);
        if (start < CurrentLine || end < start)
        {
            throw new InvalidDataException($"BASIC is not set up: its program is at ${start:X4} and ends at ${end:X4}.");
        }

        byte[] bytes = new byte[end - start];
        for (int index = 0; index < bytes.Length; index++) { bytes[index] = memory.Read(start + index); }
        return FromImage(bytes, whole: true);
    }

    /// <summary>
    ///  Reads a program as it is in memory, and as SAVE writes it.
    /// </summary>
    /// <param name="bytes">The lines, and the variables after them if there are any.</param>
    /// <param name="whole">Whether every byte has to be a line's.</param>
    /// <returns>The program.</returns>
    /// <exception cref="InvalidDataException">A line isn't one.</exception>
    internal static BasicProgram FromImage(ReadOnlySpan<byte> bytes, bool whole = false)
    {
        List<BasicLine> lines = [];
        int at = 0;

        // A variable's first byte is $40 or more, as is the byte that ends them.
        while (at < bytes.Length && (whole || (bytes[at] & 0xC0) == 0))
        {
            int length = at + LineSize <= bytes.Length ? bytes[at + 2] | (bytes[at + 3] << 8) : 0;
            int end = at + LineSize + length;
            if (length == 0 || end > bytes.Length || bytes[end - 1] != Enter)
            {
                throw new InvalidDataException($"There is no line of Spectrum BASIC at offset {at}.");
            }

            byte[] tokens = WithoutArguments(bytes[(at + LineSize)..(end - 1)].ToArray());
            lines.Add(new((bytes[at] << 8) | bytes[at + 1], tokens));
            at = end;
        }

        return new BasicProgram(Instance, lines);
    }

    /// <summary>
    ///  Gets a program as it is in memory, and as SAVE writes one without variables.
    /// </summary>
    /// <param name="program">The program.</param>
    /// <returns>The lines' bytes.</returns>
    internal static byte[] Image(BasicProgram program)
    {
        List<byte> bytes = [];
        foreach (BasicLine line in program.Lines)
        {
            int length = line.Tokens.Length + 1;
            bytes.AddRange([(byte)(line.Number >> 8), (byte)line.Number, (byte)length, (byte)(length >> 8)]);
            bytes.AddRange(line.Tokens.Span);
            bytes.Add(Enter);
        }

        return [.. bytes];
    }

    /// <summary>
    ///  Writes a program into memory in place of the one that is there, and leaves no variables and an empty typed line,
    ///  as they are after NEW.
    /// </summary>
    /// <param name="program">The program.</param>
    /// <param name="memory">The memory.</param>
    /// <exception cref="InvalidOperationException">There is no room for it.</exception>
    internal static void Write(BasicProgram program, IBasicMemory memory)
    {
        int start = BasicProgram.Word(memory, Prog);
        byte[] image = Image(program);
        int end = start + image.Length;
        int limit = BasicProgram.Word(memory, ErrorStack) - BasicVariables.SpectrumStackRoom;
        if (start < CurrentLine || end + 3 > limit)
        {
            throw new InvalidOperationException(
                $"4 Out of memory: the program needs {image.Length} bytes from ${start:X4}, but BASIC has room up to ${limit:X4}.");
        }

        for (int index = 0; index < image.Length; index++) { memory.Write(start + index, image[index]); }
        BasicProgram.WriteWord(memory, Vars, end);
        Instance.Clear(memory);
        BasicProgram.WriteWord(memory, NextLine, start);
        BasicProgram.WriteWord(memory, EditedLine, 0);
        BasicProgram.WriteWord(memory, TopLine, 0);
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   As the ROM's <c>CLEAR</c> takes them out, with the typed line and the workspace, which follow them, empty.
    ///  </para>
    /// </remarks>
    internal override void Clear(IBasicMemory memory)
    {
        int at = BasicProgram.Word(memory, Vars);
        memory.Write(at, VariablesEnd);
        memory.Write(at + 1, Enter);
        memory.Write(at + 2, VariablesEnd);
        foreach (int pointer in (ReadOnlySpan<int>)[EditLine, Cursor, TextPointer])
        {
            BasicProgram.WriteWord(memory, pointer, at + 1);
        }

        foreach (int pointer in (ReadOnlySpan<int>)[Workspace, CalculatorStack, CalculatorTop])
        {
            BasicProgram.WriteWord(memory, pointer, at + 3);
        }

        BasicProgram.WriteWord(memory, ErrorPosition, 0);
        BasicProgram.WriteWord(memory, DataAddress, BasicProgram.Word(memory, Prog) - 1);
    }

    /// <summary>
    ///  Finds the end of the run of characters that BASIC passes over: spaces, and the codes for colors and places with
    ///  the bytes after them.
    /// </summary>
    /// <param name="bytes">The line.</param>
    /// <param name="at">Where the run could start.</param>
    /// <returns>The first byte that counts, or the line's end.</returns>
    internal static int SkipSpaces(ReadOnlySpan<byte> bytes, int at)
    {
        while (at < bytes.Length && bytes[at] <= ' ' && bytes[at] is not (Enter or NumberMark))
        {
            at += bytes[at] switch
            {
                >= 0x10 and <= 0x15 => 2,
                0x16 or 0x17 => 3,
                _ => 1
            };
        }

        return Math.Min(at, bytes.Length);
    }

    /// <summary>
    ///  Finds where a line's statements start: at the first character that counts of the line, and after each colon and
    ///  THEN, which are also how the ROM numbers them.
    /// </summary>
    /// <param name="line">The line's text.</param>
    /// <returns>Each statement's offset.</returns>
    internal static List<int> StatementStarts(ReadOnlySpan<byte> line)
    {
        List<int> starts = [SkipSpaces(line, 0)];
        bool inString = false;
        for (int at = 0; at < line.Length; at += LengthAt(line[at]))
        {
            byte value = line[at];
            if (value == '"') { inString = !inString; }
            if (inString) { continue; }
            if (value == Remark) { break; }
            if (value is (byte)':' or Then) { starts.Add(SkipSpaces(line, at + 1)); }
        }

        return starts;
    }

    /// <summary>
    ///  Finds a line of the program in memory.
    /// </summary>
    /// <param name="memory">The memory.</param>
    /// <param name="number">The line's number.</param>
    /// <returns>
    ///  Where its text starts, and the text without the ENTER; or <see langword="null"/> if there is none.
    /// </returns>
    internal static (int Address, byte[] Text)? FindLine(IBasicMemory memory, int number)
    {
        int at = BasicProgram.Word(memory, Prog);
        int end = BasicProgram.Word(memory, Vars);
        while (at + LineSize < end)
        {
            int length = BasicProgram.Word(memory, at + 2);
            if (length == 0 || at + LineSize + length > end) { return null; }
            if (((memory.Read(at) << 8) | memory.Read(at + 1)) == number)
            {
                byte[] text = new byte[length - 1];
                for (int index = 0; index < text.Length; index++) { text[index] = memory.Read(at + LineSize + index); }
                return (at + LineSize, text);
            }

            at += LineSize + length;
        }

        return null;
    }

    /// <summary>
    ///  Gets whether a statement in memory calls machine code: <c>USR</c> of anything but a string in quotes, which is a
    ///  character's place.
    /// </summary>
    /// <param name="memory">The memory.</param>
    /// <param name="address">The statement's first character.</param>
    /// <returns>Whether it does.</returns>
    internal static bool CallsMachine(IBasicMemory memory, int address)
    {
        const byte MachineCall = 0xC0;
        bool inString = false;
        for (int at = address; at < address + ushort.MaxValue; at += LengthAt(memory.Read(at)))
        {
            byte value = memory.Read(at);
            if (value == Enter) { return false; }
            if (value == '"') { inString = !inString; }
            if (inString) { continue; }
            if (value is (byte)':' or Then or Remark) { return false; }
            if (value != MachineCall) { continue; }
            int next = at + 1;
            while (memory.Read(next) == ' ') { next++; }
            if (memory.Read(next) != '"') { return true; }
        }

        return false;
    }

    // The line with zeros for the values of the arguments of each DEF FN, which mean nothing in a program that isn't in
    // an FN.
    private static byte[] WithoutArguments(byte[] tokens)
    {
        bool inString = false;
        for (int at = 0; at < tokens.Length; at += LengthAt(tokens[at]))
        {
            byte value = tokens[at];
            if (value == '"') { inString = !inString; }
            if (inString) { continue; }
            if (value == Remark) { break; }
            if (value != DefineFunction) { continue; }
            foreach (int place in Arguments(tokens, at + 1))
            {
                if (place + SpectrumNumber.Size < tokens.Length && tokens[place] == NumberMark)
                {
                    tokens.AsSpan(place + 1, SpectrumNumber.Size).Clear();
                }
            }
        }

        return tokens;
    }

    // Where the marks of a DEF FN's arguments are, or would go: right after each name.
    private static List<int> Arguments(ReadOnlySpan<byte> bytes, int at)
    {
        List<int> places = [];
        at = SkipSpaces(bytes, at);
        if (at >= bytes.Length || !char.IsAsciiLetter((char)bytes[at])) { return places; }
        at = SkipSpaces(bytes, at + 1);
        if (at < bytes.Length && bytes[at] == '$') { at = SkipSpaces(bytes, at + 1); }
        if (at >= bytes.Length || bytes[at] != '(') { return places; }
        do
        {
            at = SkipSpaces(bytes, at + 1);
            if (at >= bytes.Length || !char.IsAsciiLetter((char)bytes[at])) { break; }
            int end = at + 1;
            at = SkipSpaces(bytes, end);
            if (at < bytes.Length && bytes[at] == '$') { end = at + 1; }
            places.Add(end);
            at = end;
            if (at < bytes.Length && bytes[at] == NumberMark) { at += LengthAt(NumberMark); }
            at = SkipSpaces(bytes, at);
        }
        while (at < bytes.Length && bytes[at] == ',');

        return places;
    }

    // Turns the words of a line into tokens, without the spaces that a listing puts around them. Each entry is a byte,
    // with BasicText.Raw if it was an escape, and the text unit it came from.
    private static List<(int Unit, int At)> FindWords(ReadOnlySpan<int> text)
    {
        List<(int Unit, int At)> output = [with(text.Length)];
        bool inString = false;
        bool inName = false;
        for (int index = 0; index < text.Length; index++)
        {
            int unit = text[index];
            byte value = (byte)unit;
            if (value == '"') { inString = !inString; }
            if (!inString
                && unit < BasicText.Raw
                && !(inName && char.IsAsciiLetter((char)value))
                && WordAt(text, index, out byte token, out int length))
            {
                if (HasSpaceBefore(token) && output.Count > 0 && output[^1].Unit == ' ')
                {
                    output.RemoveAt(output.Count - 1);
                }

                output.Add((token, index));
                index += length - 1;
                if (HasSpaceAfter(token) && At(text, index + 1) == ' ') { index++; }
                inName = false;
                if (token != Remark) { continue; }
                for (index++; index < text.Length; index++) { output.Add((text[index], index)); }
                break;
            }

            output.Add((unit, index));

            // The E of a number is no name's, so a word can come after its digits.
            if (!inString && !inName && value is (byte)'.' or (>= (byte)'0' and <= (byte)'9'))
            {
                for (int end = NumberEnd(text, index); index < end;) { output.Add((text[++index], index)); }
                continue;
            }

            inName = char.IsAsciiLetter((char)value) || (inName && char.IsAsciiDigit((char)value));
        }

        return output;
    }

    // The last character of a number that starts with a digit or a point: digits, a point and an exponent.
    private static int NumberEnd(ReadOnlySpan<int> text, int at)
    {
        while (At(text, at + 1) == '.' || IsDigit(At(text, at + 1))) { at++; }
        if (At(text, at + 1) is not ('E' or 'e')) { return at; }
        int digits = At(text, at + 2) is '+' or '-' ? at + 3 : at + 2;
        if (!IsDigit(At(text, digits))) { return at; }
        for (at = digits; IsDigit(At(text, at + 1)); at++) { }
        return at;

        static bool IsDigit(int unit) => unit is >= '0' and <= '9';
    }

    // Whether a listing puts a space before a word, unless there is one: not before <=.
    private static bool HasSpaceBefore(byte token) =>
        token >= FirstWithSpaceBefore && char.IsAsciiLetter(s_keywords[token - FirstToken][0]);

    // And after it: not after <= and OPEN #.
    private static bool HasSpaceAfter(byte token) =>
        token >= FirstWithSpaceAfter && s_keywords[token - FirstToken][^1] is '$' or (>= 'A' and <= 'Z');

    // Finds a reserved word that stands alone: the letter or digit before it isn't a name's, and there is none after it.
    // The space in a word such as GO TO can be left out, or be more than one.
    private static bool WordAt(ReadOnlySpan<int> text, int start, out byte token, out int length)
    {
        foreach ((string word, byte value) in s_search)
        {
            int at = start;
            int matched = 0;
            foreach (char character in word)
            {
                if (character == ' ')
                {
                    while (At(text, at) == ' ') { at++; }
                }
                else if (Upper(At(text, at)) == character)
                {
                    at++;
                }
                else
                {
                    break;
                }

                matched++;
            }

            if (matched < word.Length) { continue; }
            int next = At(text, at);
            if (char.IsAsciiLetter(word[^1])
                && next < BasicText.Raw
                && (char.IsAsciiLetterOrDigit((char)next) || next == '$'))
            {
                continue;
            }

            (token, length) = (value, at - start);
            return true;
        }

        (token, length) = (0, 0);
        return false;
    }

    private static int Upper(int unit) => unit is >= 'a' and <= 'z' ? unit - ('a' - 'A') : unit;

    /// <summary>
    ///  Puts the value of each number in a text after it, as VAL does, up to an ENTER, and leaves the letters as they are.
    /// </summary>
    /// <param name="text">The text.</param>
    /// <returns>The text with the values.</returns>
    /// <exception cref="FormatException">A number is wrong, or too big.</exception>
    internal static byte[] WithNumbers(byte[] text)
    {
        CrunchOutput output = new(text.Length * 2);
        AddNumbers([.. text.TakeWhile(value => value != Enter).Select((value, index) => ((int)value, index))], output);
        return output.ToArray();
    }

    // Puts the value of each number after it, and room after each argument of a DEF FN, as the ROM's syntax check does.
    private static void AddNumbers(List<(int Unit, int At)> words, CrunchOutput output)
    {
        byte[] bytes = [.. words.Select(word => (byte)word.Unit)];
        Queue<int> arguments = [];
        int at = 0;
        bool inString = false;
        bool inRemark = false;
        void Copy(int end)
        {
            for (; at < end; at++) { output.Add(bytes[at], words[at].At); }
        }

        void AddValue(byte[] value)
        {
            int from = words[at - 1].At;
            output.Add(NumberMark, from);
            foreach (byte part in value) { output.Add(part, from); }
        }

        while (at < bytes.Length)
        {
            byte value = bytes[at];
            if (value == '"') { inString = !inString; }
            if (inString || inRemark || words[at].Unit >= BasicText.Raw && value != NumberMark && !char.IsAsciiLetter((char)value))
            {
                Copy(at + 1);
            }
            else if (value == NumberMark)
            {
                Copy(Math.Min(at + LengthAt(value), bytes.Length));
            }
            else if (value == Remark)
            {
                inRemark = true;
                Copy(at + 1);
            }
            else if (value == DefineFunction)
            {
                foreach (int place in Arguments(bytes, at + 1)) { arguments.Enqueue(place); }
                Copy(at + 1);
            }
            else if (char.IsAsciiLetter((char)value))
            {
                // A name goes on after spaces, so that the digits of a 1 are its own.
                int end = at + 1;
                for (int next = end; next < bytes.Length && char.IsAsciiLetterOrDigit((char)bytes[next]);)
                {
                    end = next + 1;
                    next = SkipSpaces(bytes, end);
                }

                if (arguments.TryPeek(out int place) && place <= SkipSpaces(bytes, end) + 1)
                {
                    arguments.Dequeue();
                    Copy(place);
                    if (at >= bytes.Length || bytes[at] != NumberMark) { AddValue(new byte[SpectrumNumber.Size]); }
                    continue;
                }

                Copy(end);
            }
            else if (value == Binary || value == '.' || char.IsAsciiDigit((char)value))
            {
                int start = at;
                string digits = Number(bytes, start, out int end);
                Copy(end);

                // A value that the text gives, in escapes, stays as it is.
                if (at < bytes.Length && bytes[at] == NumberMark) { continue; }
                try
                {
                    AddValue(SpectrumNumber.Parse(digits, binary: value == Binary).ToBytes());
                }
                catch (Exception exception) when (exception is FormatException or OverflowException)
                {
                    throw new BasicSyntaxException(exception.Message, words[start].At);
                }
            }
            else
            {
                Copy(at + 1);
            }
        }
    }

    // The characters of the number at a place, without the spaces in it, and where the first character after it and its
    // spaces is. BIN's token is not among them.
    private static string Number(ReadOnlySpan<byte> bytes, int at, out int end)
    {
        StringBuilder text = new();
        if (bytes[at] == Binary)
        {
            at = SkipSpaces(bytes, at + 1);
            while (at < bytes.Length && bytes[at] is (byte)'0' or (byte)'1') { Take(bytes); }
            end = at;
            return text.ToString();
        }

        TakeWhole(bytes);
        if (at < bytes.Length && bytes[at] == '.')
        {
            Take(bytes);
            while (at < bytes.Length && char.IsAsciiDigit((char)bytes[at])) { Take(bytes); }
        }

        if (at < bytes.Length && bytes[at] is (byte)'E' or (byte)'e')
        {
            Take(bytes);
            if (at < bytes.Length && bytes[at] is (byte)'+' or (byte)'-') { Take(bytes); }
            TakeWhole(bytes);
        }

        end = SkipSpaces(bytes, at);
        return text.ToString();

        // The digits before a point and of an exponent end at a space, which ends the number. Those after a point don't.
        void TakeWhole(ReadOnlySpan<byte> bytes)
        {
            for (; at < bytes.Length && char.IsAsciiDigit((char)bytes[at]); at++) { text.Append((char)bytes[at]); }
        }

        void Take(ReadOnlySpan<byte> bytes)
        {
            text.Append((char)bytes[at]);
            at = SkipSpaces(bytes, at + 1);
        }
    }

    // The line as LIST shows it, but with another space where the line itself has one next to a word. The letters of
    // names that would be read as words, and digits without a value, are escaped.
    private static string List(ReadOnlySpan<byte> line)
    {
        int[] units = new int[line.Length];
        for (int index = 0; index < units.Length; index++) { units[index] = line[index]; }
        StringBuilder text = new(line.Length * 2);
        List<int> arguments = [];
        bool inString = false;
        bool inRemark = false;

        // Whether the last thing written was a word with its space.
        bool spaced = true;
        for (int at = 0; at < line.Length; at++)
        {
            byte value = line[at];
            if (inRemark || inString || value == '"')
            {
                if (value == '"' && !inRemark) { inString = !inString; }
                BasicText.AppendCharacter(text, value);
                spaced = false;
                continue;
            }

            if (value >= FirstToken && s_keywords[value - FirstToken] is { Length: > 0 } word)
            {
                if (HasSpaceBefore(value) && !spaced) { text.Append(' '); }
                text.Append(word);
                spaced = HasSpaceAfter(value);
                if (spaced) { text.Append(' '); }
                if (value == DefineFunction) { arguments.AddRange(Arguments(line, at + 1)); }
                inRemark = value == Remark;
                if (value == Binary)
                {
                    int before = text.Length;
                    ListNumber(line, ref at, text, start: at + 1);
                    spaced &= text.Length == before;
                }

                continue;
            }

            spaced = false;
            if (value == NumberMark && arguments.Contains(at) && at + SpectrumNumber.Size < line.Length)
            {
                at += SpectrumNumber.Size;
            }
            else if (char.IsAsciiLetter((char)value))
            {
                // Past the name, with its spaces, digits and all.
                int end = at + 1;
                for (int next = end; next < line.Length && char.IsAsciiLetterOrDigit((char)line[next]);)
                {
                    end = next + 1;
                    next = SkipSpaces(line, end);
                }

                bool first = true;
                for (; at < end; at++)
                {
                    if (first && WordAt(units, at, out _, out _)) { BasicText.AppendEscape(text, line[at]); }
                    else { BasicText.AppendCharacter(text, line[at]); }
                    first = !char.IsAsciiLetterOrDigit((char)line[at]);
                }

                at--;
            }
            else if (value == '.' || char.IsAsciiDigit((char)value))
            {
                ListNumber(line, ref at, text, at);
            }
            else if (value >= FirstToken)
            {
                BasicText.AppendEscape(text, value);
            }
            else
            {
                BasicText.AppendCharacter(text, value);
            }
        }

        // The last word's space.
        if (spaced && text.Length > 0) { text.Length--; }
        return text.ToString();
    }

    // Writes the number at a place, with its value in escapes if it isn't the one that the digits give, and the digits in
    // escapes if they have none.
    private static void ListNumber(ReadOnlySpan<byte> line, ref int at, StringBuilder text, int start)
    {
        bool binary = start > at;
        string digits = Number(line, at, out int end);
        bool marked = end + SpectrumNumber.Size < line.Length && line[end] == NumberMark;
        for (int index = start; index < end; index++)
        {
            if (marked || binary) { BasicText.AppendCharacter(text, line[index]); }
            else { BasicText.AppendEscape(text, line[index]); }
        }

        at = end - 1;
        if (!marked) { return; }
        ReadOnlySpan<byte> value = line.Slice(end + 1, SpectrumNumber.Size);
        bool same = false;
        try
        {
            same = SpectrumNumber.Parse(digits, binary).ToBytes().AsSpan().SequenceEqual(value);
        }
        catch (Exception exception) when (exception is FormatException or OverflowException)
        {
        }

        if (!same)
        {
            text.Append(CultureInfo.InvariantCulture, $"{{${NumberMark:X2}}}");
            foreach (byte part in value) { text.Append(CultureInfo.InvariantCulture, $"{{${part:X2}}}"); }
        }

        at += LengthAt(NumberMark);
    }
}
