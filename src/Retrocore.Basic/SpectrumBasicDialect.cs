// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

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
internal sealed class SpectrumBasicDialect : SinclairBasicDialect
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
    ///  FN.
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
    private const byte MachineCall = 0xC0;

    // The first token that has a space before it in a listing, and the first with one after it.
    private const byte FirstWithSpaceBefore = 0xC5;
    private const byte FirstWithSpaceAfter = FunctionCall;
    private const int EmptyTokens = 0xA3 - FirstToken;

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

    private SpectrumBasicDialect() => SetKeywords([.. Enumerable.Repeat("", EmptyTokens), .. s_words]);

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
    internal override byte RemToken => Remark;

    /// <inheritdoc/>
    internal override byte DataToken => Data;

    /// <inheritdoc/>
    internal override SinclairLayout Layout { get; } = new()
    {
        ProgramEnd = Vars,
        Variables = Vars,
        EditLine = EditLine,
        CalculatorTop = CalculatorTop,
        ErrorStack = ErrorStack,
        FirstPointer = Vars,
        PointerCount = 14,
        LowestProgram = CurrentLine,
        StackRoom = 80,
        LoopSize = 18,
        LoopLineOffset = 0,
        ProgramStart = Prog,
        ProgramStartIsPointer = true
    };

    /// <inheritdoc/>
    internal override int BinaryToken => Binary;

    /// <inheritdoc/>
    internal override int DefineToken => DefineFunction;

    /// <inheritdoc/>
    internal override string Nonsense => "C Nonsense in BASIC:";

    /// <inheritdoc/>
    protected override byte MachineCallToken => MachineCall;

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

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   In lower case.
    ///  </para>
    /// </remarks>
    internal override string VariableName(string name) =>
        string.Concat(name.Where(character => character != ' ')).ToLowerInvariant();

    /// <inheritdoc/>
    internal override SpectrumNumber ParseNumber(string text, bool binary) => SpectrumNumber.Parse(text, binary);

    /// <inheritdoc/>
    internal override string FormatNumber(double value) => SpectrumNumber.FromDouble(value).ToString();

    /// <inheritdoc/>
    internal override byte[] NumberBytes(double value) => SpectrumNumber.FromDouble(value).ToBytes();

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The values that <c>FN</c> left in a <c>DEF FN</c>, or that the ROM left there when the line was typed, are made
    ///   zeros.
    ///  </para>
    /// </remarks>
    internal override byte[] FromMemory(byte[] tokens, IBasicMemory memory) => WithoutArguments(tokens);

    /// <inheritdoc/>
    protected override byte[] Stored(byte[] tokens) => WithoutArguments(tokens);

    /// <inheritdoc/>
    internal override void Write(BasicProgram program, IBasicMemory memory)
    {
        int start = BasicProgram.Word(memory, Prog);
        byte[] image = Image(program);
        int end = start + image.Length;
        int limit = BasicProgram.Word(memory, ErrorStack) - Layout.StackRoom;
        if (start < CurrentLine || end + 3 > limit)
        {
            throw new InvalidOperationException(
                $"4 Out of memory: the program needs {image.Length} bytes from ${start:X4}, but BASIC has room up to ${limit:X4}.");
        }

        for (int index = 0; index < image.Length; index++) { memory.Write(start + index, image[index]); }
        BasicProgram.WriteWord(memory, Vars, end);
        Clear(memory);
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

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Spaces, and the codes for colors and places with the bytes after them.
    ///  </para>
    /// </remarks>
    protected override int Skipped(byte value) => value switch
    {
        Enter or NumberMark or > (byte)' ' => 0,
        >= 0x10 and <= 0x15 => 2,
        0x16 or 0x17 => 3,
        _ => 1
    };

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   At the first character that counts of the line, and after each colon and THEN.
    ///  </para>
    /// </remarks>
    internal override List<int> StatementStarts(ReadOnlySpan<byte> line)
    {
        List<int> starts = [SkipSpaces(line, 0)];
        bool inString = false;
        for (int at = 0; at < line.Length; at += LengthAt(line[at]))
        {
            byte value = line[at];
            if (value == '"') { inString = !inString; }
            if (inString) { continue; }
            if (value == Remark) { break; }
            if (EndsStatement(value)) { starts.Add(SkipSpaces(line, at + 1)); }
        }

        return starts;
    }

    /// <inheritdoc/>
    protected override bool EndsStatement(byte value) => value is (byte)':' or Then;

    // The line with zeros for the values of the arguments of each DEF FN, which mean nothing in a program that isn't in
    // an FN.
    private byte[] WithoutArguments(byte[] tokens)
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

    /// <inheritdoc/>
    protected override List<int> Arguments(ReadOnlySpan<byte> bytes, int at)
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

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Not before &lt;=.
    ///  </para>
    /// </remarks>
    protected override bool HasSpaceBefore(byte token) =>
        token >= FirstWithSpaceBefore && char.IsAsciiLetter(Keywords[token - FirstToken][0]);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Not after &lt;= and OPEN #.
    ///  </para>
    /// </remarks>
    protected override bool HasSpaceAfter(byte token) =>
        token >= FirstWithSpaceAfter && Keywords[token - FirstToken][^1] is '$' or (>= 'A' and <= 'Z');
}
