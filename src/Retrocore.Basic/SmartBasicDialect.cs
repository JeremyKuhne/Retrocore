// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Text;

namespace Retrocore.Basic;

/// <summary>
///  Coleco's SmartBASIC 1.0 for the Adam, as it tokenizes, lists and keeps a program.
/// </summary>
/// <remarks>
///  <para>
///   SmartBASIC keeps its pointers in its own program, from LINE_INDEX ($3ED9); the SDK's <c>SmartBasic.asm</c> names
///   them, and a test checks these addresses against it. The symbol table starts at LOMEM ($6B0F): five bytes an
///   entry, its flags (<see cref="SmartBasicSymbol"/>), a pointer to its value and the first two characters of its
///   name; a built-in function's name is a counted text from ARRAYS_START, at the offset in the entry's last two
///   bytes. The program grows down from HIMEM ($D180): LINE_INDEX points at an index of four bytes a line, each its
///   number and a pointer to its tokens, in order, and the lines' tokens lie between the index and HIMEM. The values
///   grow down from below the index.
///  </para>
///  <para>
///   A line is its statements and a 0; a statement is its length, its token and its tokens
///   (<see cref="SmartBasicSyntax"/>). A variable is its number in the symbol table, so a line means nothing without
///   the table: each program has its own dialect, which carries the symbols (<see cref="Symbols"/>), and tokenizing a
///   program's lines in order adds their variables as typing them would. A new program starts, as NEW and LOAD leave
///   one, with the 29 built-in functions.
///  </para>
///  <para>
///   <see cref="BasicDialect.Tokenize(string)"/> gives the stored tokens, checked as SmartBASIC checks a typed line.
///   <see cref="BasicDialect.Detokenize(ReadOnlySpan{byte})"/> gives LIST's spelling in text that reads back to the
///   same tokens (<see cref="SmartBasicListing.Source"/>). For the analysis the other dialects share,
///   <see cref="Crunch"/> gives the line in the Microsoft form, as Atari BASIC's does: each statement's name,
///   operator (words and symbols) and built-in function as a token from $80, in the order of <see cref="Keywords"/>,
///   and everything else as plain characters.
///  </para>
///  <para>
///   SAVE writes a program as text, each line as SmartBASIC lists it with LIST_SPACE 0, and LOAD types the file's
///   lines in after a NEW (<see cref="FromImage"/>, <see cref="Image"/>). Writing a program into memory, clearing the
///   variables and the running line are left for BASIC-level debugging, which needs SmartBASIC's run-time state.
///  </para>
/// </remarks>
internal sealed class SmartBasicDialect : BasicDialect
{
    /// <summary>
    ///  LINE_INDEX: the program's line index, its lowest byte (2 bytes).
    /// </summary>
    internal const int LineIndex = 0x3ED9;

    /// <summary>
    ///  LINE_COUNT: the program's lines (2 bytes).
    /// </summary>
    internal const int LineCount = 0x3EDB;

    /// <summary>
    ///  LINE_INDEX_SIZE: the index's bytes, four a line (2 bytes).
    /// </summary>
    internal const int LineIndexSize = 0x3EDD;

    /// <summary>
    ///  SYMBOL_TABLE: the symbol table, at LOMEM (2 bytes).
    /// </summary>
    internal const int SymbolTable = 0x3EDF;

    /// <summary>
    ///  ARRAYS_START: just past the symbol table, where the built-in functions' names start (2 bytes).
    /// </summary>
    internal const int ArraysStart = 0x3EE1;

    /// <summary>
    ///  ARRAYS_END: just past the arrays (2 bytes).
    /// </summary>
    internal const int ArraysEnd = 0x3EE3;

    /// <summary>
    ///  SYMBOL_COUNT: the symbol table's entries (2 bytes).
    /// </summary>
    internal const int SymbolCount = 0x3EEB;

    /// <summary>
    ///  VARIABLES_BOTTOM: the top of the values, which grow down; CLEAR sets it just below the line index, and HIMEM:
    ///  sets it (2 bytes).
    /// </summary>
    internal const int VariablesBottom = 0x3EED;

    /// <summary>
    ///  STRINGS_TOP: just past the strings (2 bytes).
    /// </summary>
    internal const int StringsTop = 0x3EEF;

    /// <summary>
    ///  STRINGS_START: the strings' start, just past the arrays (2 bytes).
    /// </summary>
    internal const int StringsStart = 0x3EF3;

    /// <summary>
    ///  DATA_POINTER: where READ reads next, 0 after RESTORE (2 bytes).
    /// </summary>
    internal const int DataPointer = 0x3EF7;

    /// <summary>
    ///  CONTINUE_POINTER: the token pointer CONT goes on from, 0 when it cannot (2 bytes).
    /// </summary>
    internal const int ContinuePointer = 0x3EFA;

    /// <summary>
    ///  CONTINUE_LINE: what CONT puts in the alternate HL, which points just past the line's index entry (2 bytes).
    /// </summary>
    internal const int ContinueLine = 0x3EFC;

    /// <summary>
    ///  HIMEM in the manual's memory map (53632): the top the lines grow down from. The HIMEM: statement does not move
    ///  it; it sets VARIABLES_BOTTOM.
    /// </summary>
    internal const int ProgramTop = 0xD180;

    /// <summary>
    ///  The bytes of a symbol table entry.
    /// </summary>
    internal const int SymbolSize = 5;

    /// <summary>
    ///  The bytes of a line index entry.
    /// </summary>
    internal const int IndexEntrySize = 4;

    /// <summary>
    ///  The symbols NEW keeps: the built-in functions.
    /// </summary>
    internal const int BuiltinCount = 29;

    // The most lines the index can hold: a line is at least 4 bytes of index and 3 of tokens.
    private const int MaximumLines = 0x10000 / 7;

    // The & statement, which takes the rest of the line as its text.
    private const byte AmpersandStatement = SmartBasicSyntax.AmpersandStatement;

    // The keyboard gives characters below $80; INPUT_LINE stops at 128.
    private const int LineBufferLength = 128;

    // The built-in functions, in the symbol table's order, as INITIALIZE and NEW leave them: numbers are flagged
    // $88, strings $A8.
    private static readonly SmartBasicSymbol[] s_builtins =
    [
        Number("SPC"), Number("TAB"), Number("ERRNUM"), Number("ABS"), Number("ASC"), Number("ATN"), Text("CHR"),
        Number("COS"), Number("EXP"), Number("FRE"), Number("INT"), Text("LEFT"), Number("LEN"), Number("LOG"),
        Text("MID"), Number("PDL"), Number("PEEK"), Number("POS"), Text("RIGHT"), Number("RND"), Number("SCRN"),
        Number("SGN"), Number("SIN"), Number("SQR"), Text("STR"), Number("TAN"), Number("USR"), Number("VAL"),
        Number("VPOS")
    ];

    // The reserved words of Crunch's Microsoft form, in token order from $80: the statements in STATEMENT_TABLE's
    // order, without the implied LET; the operator words and symbols; FN; then the built-in functions. A test checks
    // them against the program's tables.
    private static readonly string[] s_keywords =
    [
        "GOSUB", "GOTO", "INPUT", "LET", "NEXT", "PRINT", "READ", "REM", "FOR", "IF", "DATA", "DIM", "ON", "ONERR",
        "STOP", "RETURN", "END", "DEF", "CLEAR", "RESUME", "NEW", "POP", "RUN", "LIST", "TRACE", "NOTRACE", "DEL",
        "CALL", "CONT", "CLRERR", "GET", "POKE", "RESTORE", "HOME", "DRAW", "XDRAW", "FLASH", "INVERSE", "NORMAL",
        "TEXT", "GR", "HGR", "HGR2", "HLIN", "VLIN", "HPLOT", "PLOT", "HTAB", "VTAB", "SHLOAD", "RECALL", "STORE",
        "WAIT", "SPEED", "ROT", "SCALE", "COLOR", "HCOLOR", "IN", "PR", "HIMEM", "LOMEM", "BREAK", "NOBREAK", "&",
        "AND", "OR", "NOT", "STEP", "AT", "THEN", "TO", "<=", ">=", "<>", "<", ">", "=", "+", "-", "*", "/", "^",
        "FN",
        "SPC", "TAB", "ERRNUM", "ABS", "ASC", "ATN", "CHR$", "COS", "EXP", "FRE", "INT", "LEFT$", "LEN", "LOG", "MID$",
        "PDL", "PEEK", "POS", "RIGHT$", "RND", "SCRN", "SGN", "SIN", "SQR", "STR$", "TAN", "USR", "VAL", "VPOS"
    ];

    private static readonly Dictionary<string, int> s_keywordIndex = s_keywords
        .Select((word, index) => (word, index))
        .ToDictionary(entry => entry.word, entry => entry.index, StringComparer.Ordinal);

    private readonly List<SmartBasicSymbol> _symbols;

    private SmartBasicDialect(List<SmartBasicSymbol> symbols) => _symbols = symbols;

    /// <summary>
    ///  Gets SmartBASIC with the built-in functions alone: tokenizing with it numbers a line's new variables after
    ///  them, without keeping them.
    /// </summary>
    internal static SmartBasicDialect Instance { get; } = new([.. s_builtins]);

    /// <summary>
    ///  Gets the built-in functions, as a new program starts with them.
    /// </summary>
    internal static IReadOnlyList<SmartBasicSymbol> Builtins => s_builtins;

    /// <summary>
    ///  Gets the symbols this program's tokens number, in the symbol table's order.
    /// </summary>
    internal IReadOnlyList<SmartBasicSymbol> Symbols => _symbols;

    /// <summary>
    ///  Gets a dialect for a new program, as NEW leaves one, whose lines add their variables as they are tokenized.
    /// </summary>
    /// <returns>The dialect.</returns>
    internal static SmartBasicDialect Fresh() => new([.. s_builtins]);

    /// <summary>
    ///  Gets a dialect for a program whose symbols are already known.
    /// </summary>
    /// <param name="symbols">The symbols, in the symbol table's order.</param>
    /// <returns>The dialect.</returns>
    internal static SmartBasicDialect WithSymbols(IEnumerable<SmartBasicSymbol> symbols) => new([.. symbols]);

    /// <inheritdoc/>
    public override string Name => "smartbasic";

    /// <inheritdoc/>
    public override string DisplayName => "SmartBASIC";

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   These are the tokens of <see cref="Crunch"/>'s Microsoft form. SmartBASIC's own statement tokens are $01-$42
    ///   and its operators' $A0-$BA; its functions are symbols.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<string> Keywords => s_keywords;

    /// <inheritdoc/>
    public override int MaximumLineNumber => 65535;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   SmartBASIC's program has no fixed start: its lines grow down from HIMEM, which this is.
    ///  </para>
    /// </remarks>
    public override int DefaultLoadAddress => ProgramTop;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   SmartBASIC's pointers are not Microsoft's, so these name the nearest: the line index for the program's start,
    ///   the symbol table for the variables, ARRAYS_START, STRINGS_TOP for the first free byte, STRINGS_START,
    ///   VARIABLES_BOTTOM for the top of what the variables use, DATA_POINTER, and CONTINUE_LINE and CONTINUE_POINTER
    ///   for the line and text CONT goes on from. The running line is in the Z80's alternate HL, not in memory.
    ///  </para>
    /// </remarks>
    public override BasicPointers Pointers { get; } = new()
    {
        ProgramStart = LineIndex,
        Variables = SymbolTable,
        Arrays = ArraysStart,
        FreeStart = StringsTop,
        StringBottom = StringsStart,
        MemoryTop = VariablesBottom,
        CurrentLine = ContinueLine,
        ContinueText = ContinuePointer,
        DataPointer = DataPointer
    };

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   INPUT_LINE ends a line by itself at its 128th character.
    ///  </para>
    /// </remarks>
    public override int InputLimit => LineBufferLength;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A line in memory is its tokens alone: its number and where it is are in the line index.
    ///  </para>
    /// </remarks>
    internal override int LineHeader => 0;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The 0 that ends the line's tokens.
    ///  </para>
    /// </remarks>
    internal override int LineOverhead => 1;

    /// <inheritdoc/>
    internal override byte RemToken => (byte)(FirstToken + s_keywordIndex["REM"]);

    /// <inheritdoc/>
    internal override byte DataToken => (byte)(FirstToken + s_keywordIndex["DATA"]);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   <c>&amp;</c> takes the rest of its line as text, as REM does.
    ///  </para>
    /// </remarks>
    internal override bool IsRemark(byte token) => token == RemToken || token == FirstToken + s_keywordIndex["&"];

    /// <inheritdoc/>
    internal override bool ListingSpaces => true;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   SmartBASIC keeps the running line in a register, so whether it is running is left for BASIC-level debugging.
    ///  </para>
    /// </remarks>
    /// <exception cref="NotSupportedException">Always.</exception>
    public override bool InDirectMode(IBasicMemory memory) =>
        throw new NotSupportedException($"{DisplayName} keeps its running line in the Z80's alternate HL.");

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   These are the stored bytes of the line's statements, without the 0 that ends them. The text is read as
    ///   COMMAND_LOOP reads a typed line after its number: spaces (any character from $01 to $20, as SKIP_SPACES
    ///   takes them) and colons are skipped first (STATEMENT_SEPARATOR), and then TOKENIZE_LINE reads it; nothing
    ///   left gives no bytes, which deletes a line. New variables are added to
    ///   <see cref="Symbols"/>; <see cref="Instance"/> keeps none. A line SmartBASIC refuses throws
    ///   <see cref="BasicSyntaxException"/>.
    ///  </para>
    /// </remarks>
    public override byte[] Tokenize(string text)
    {
        ArgumentNullException.ThrowIfNull(text);
        List<SmartBasicSymbol> symbols = ReferenceEquals(this, Instance) ? [.. _symbols] : _symbols;
        return TokenizeText(Bytes(BasicText.Parse(text)), symbols, out _);
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The line as LIST spells it, but in text that reads back to the same bytes: see
    ///   <see cref="SmartBasicListing.Source"/>. Bytes that aren't a line SmartBASIC could store, or that name a
    ///   variable missing from <see cref="Symbols"/>, come back as escaped bytes instead.
    ///  </para>
    /// </remarks>
    public override string Detokenize(ReadOnlySpan<byte> line)
    {
        try
        {
            return SmartBasicListing.Source(line, _symbols);
        }
        catch (InvalidDataException)
        {
            // Bytes SmartBASIC could not have stored, or a variable this program has no symbol for: the bytes.
            StringBuilder raw = new();
            foreach (byte value in line) { BasicText.AppendEscape(raw, value); }
            return raw.ToString();
        }
    }

    /// <summary>
    ///  Reads the program from its line index, with the symbol table's symbols.
    /// </summary>
    /// <param name="memory">The memory.</param>
    /// <returns>The program.</returns>
    /// <exception cref="InvalidDataException">The pointers or a line do not describe a program.</exception>
    internal BasicProgram Read(IBasicMemory memory)
    {
        int index = BasicProgram.Word(memory, LineIndex);
        int count = BasicProgram.Word(memory, LineCount);
        int size = BasicProgram.Word(memory, LineIndexSize);
        if (count > MaximumLines || size != count * IndexEntrySize || index + size > 0x10000)
        {
            throw new InvalidDataException(
                $"{DisplayName} is not set up: LINE_INDEX is ${index:X4}, LINE_COUNT {count} and LINE_INDEX_SIZE {size}.");
        }

        List<SmartBasicSymbol> symbols = ReadSymbols(memory);
        List<BasicLine> lines = [];
        int previous = -1;
        for (int line = 0; line < count; line++)
        {
            int entry = index + (line * IndexEntrySize);
            int number = BasicProgram.Word(memory, entry);
            if (number <= previous)
            {
                throw new InvalidDataException($"Line {number} follows line {previous} in the index at ${entry:X4}.");
            }

            lines.Add(new(number, ReadLine(memory, BasicProgram.Word(memory, entry + 2), number)));
            previous = number;
        }

        return new BasicProgram(WithSymbols(symbols), lines);
    }

    /// <summary>
    ///  Reads the symbol table.
    /// </summary>
    /// <param name="memory">The memory.</param>
    /// <returns>The symbols, in the table's order.</returns>
    /// <exception cref="InvalidDataException">The table's pointers do not agree.</exception>
    internal static List<SmartBasicSymbol> ReadSymbols(IBasicMemory memory)
    {
        int table = BasicProgram.Word(memory, SymbolTable);
        int count = BasicProgram.Word(memory, SymbolCount);
        int arrays = BasicProgram.Word(memory, ArraysStart);
        if (table == 0 || table + (count * SymbolSize) != arrays)
        {
            throw new InvalidDataException(
                $"The symbol table at ${table:X4} has {count} entries, and ARRAYS_START is ${arrays:X4}.");
        }

        List<SmartBasicSymbol> symbols = [with(count)];
        Span<char> name = stackalloc char[256];
        for (int number = 0; number < count; number++)
        {
            int entry = table + (number * SymbolSize);
            byte flags = memory.Read(entry);
            int at;
            int length = flags & SmartBasicSymbol.NameLength;
            if (length != 0)
            {
                at = entry + 3;
            }
            else
            {
                int counted = (arrays + BasicProgram.Word(memory, entry + 3)) & 0xFFFF;
                length = memory.Read(counted);
                at = counted + 1;
            }

            for (int character = 0; character < length; character++)
            {
                name[character] = (char)memory.Read((at + character) & 0xFFFF);
            }

            symbols.Add(new SmartBasicSymbol(flags, new string(name[..length])));
        }

        return symbols;
    }

    /// <summary>
    ///  Reads a program as SAVE writes it: lines of text, each ended by a carriage return, which LOAD types in after a
    ///  NEW.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Characters up to $20 before a line's number are skipped, as SKIP_SPACES skips them, so a line feed after each
    ///   carriage return or zeros padding the file's last block make no lines. Each line is tokenized whole: where
    ///   LOAD's INPUT_LINE would stop a line at its 128th character, or act on a control character in it as an editing
    ///   key, the program read here can differ from what LOAD leaves. A line SAVE writes can be longer than the line
    ///   typed, since LIST's form adds spaces after commas, semicolons and word operators.
    ///  </para>
    /// </remarks>
    /// <param name="bytes">The file.</param>
    /// <returns>The program.</returns>
    /// <exception cref="InvalidDataException">A line has no number, or SmartBASIC refuses it.</exception>
    internal static BasicProgram FromImage(ReadOnlySpan<byte> bytes)
    {
        SmartBasicDialect dialect = Fresh();
        SortedDictionary<int, BasicLine> lines = [];
        int start = 0;
        while (start < bytes.Length)
        {
            int end = bytes[start..].IndexOf((byte)'\r');
            end = end < 0 ? bytes.Length : start + end;
            ReadOnlySpan<byte> line = bytes[start..end];
            start = end + 1;
            int at = 0;
            while (at < line.Length && line[at] <= 0x20) { at++; }
            if (at == line.Length) { continue; }
            int digits = at;
            long number = 0;
            while (at < line.Length && char.IsAsciiDigit((char)line[at]))
            {
                number = Math.Min((number * 10) + (line[at] - '0'), int.MaxValue);
                at++;
            }

            if (at == digits || number > 65535)
            {
                throw new InvalidDataException($"'{Encoding.ASCII.GetString(line)}' does not start with a line number.");
            }

            byte[] tokens;
            try
            {
                tokens = TokenizeText(line[at..], dialect._symbols, out _);
            }
            catch (BasicSyntaxException exception)
            {
                throw new InvalidDataException($"Line {number}: {exception.Message}", exception);
            }

            if (tokens.Length == 0) { lines.Remove((int)number); }
            else { lines[(int)number] = new((int)number, tokens); }
        }

        return new BasicProgram(dialect, lines.Values);
    }

    /// <summary>
    ///  Gets a program as SAVE writes it: each line's number and statements as LIST_PROGRAM prints them, and a carriage
    ///  return.
    /// </summary>
    /// <param name="program">The program.</param>
    /// <returns>The file's bytes.</returns>
    internal static byte[] Image(BasicProgram program)
    {
        IReadOnlyList<SmartBasicSymbol> symbols = program.Dialect is SmartBasicDialect smart ? smart.Symbols : s_builtins;
        List<byte> bytes = [];
        foreach (BasicLine line in program.Lines)
        {
            string text = line.Number.ToString(CultureInfo.InvariantCulture) + SmartBasicListing.Save(line.Tokens.Span, symbols);
            bytes.AddRange(Encoding.Latin1.GetBytes(text));
            bytes.Add((byte)'\r');
        }

        return [.. bytes];
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   From the line index to the end of the highest line's tokens.
    ///  </para>
    /// </remarks>
    internal override (int Start, int End) ProgramBounds(IBasicMemory memory)
    {
        int index = BasicProgram.Word(memory, LineIndex);
        int count = Math.Min(BasicProgram.Word(memory, LineCount), MaximumLines);
        int end = index + (count * IndexEntrySize);
        for (int line = 0; line < count; line++)
        {
            int at = BasicProgram.Word(memory, index + (line * IndexEntrySize) + 2);
            int limit = at + 0x10000;
            while (at < 0xFFFF && at < limit && memory.Read(at) != 0) { at += memory.Read(at) + 1; }
            end = Math.Max(end, Math.Min(at + 1, 0x10000));
        }

        return (index, end);
    }

    /// <inheritdoc/>
    /// <exception cref="NotSupportedException">Always: writing a program is left for BASIC-level debugging.</exception>
    internal override byte[] MemoryImage(BasicProgram program, int start) =>
        throw new NotSupportedException($"Laying out {DisplayName}'s program in memory is not supported yet.");

    /// <inheritdoc/>
    /// <exception cref="NotSupportedException">Always: writing a program is left for BASIC-level debugging.</exception>
    internal override int WriteLimit(IBasicMemory memory) =>
        throw new NotSupportedException($"Writing {DisplayName}'s program into memory is not supported yet.");

    /// <inheritdoc/>
    /// <exception cref="NotSupportedException">Always: clearing is left for BASIC-level debugging.</exception>
    internal override void Clear(IBasicMemory memory) =>
        throw new NotSupportedException($"Clearing {DisplayName}'s variables is not supported yet.");

    /// <inheritdoc/>
    internal override CrunchOutput Crunch(ReadOnlySpan<int> text)
    {
        // The tokenizer's symbols: this program's, then the line's new ones, which the program keeps no record of.
        List<SmartBasicSymbol> symbols = [.. _symbols];
        byte[] tokens;
        int[] sources;
        try
        {
            tokens = TokenizeText(Bytes(text), symbols, out sources);
        }
        catch (BasicSyntaxException)
        {
            return Approximate(text);
        }

        CrunchOutput output = new(tokens.Length * 2);
        int at = 0;
        while (at < tokens.Length)
        {
            // The Microsoft form separates statements with colons, as the scanner splits them.
            if (at > 0)
            {
                int colon = Math.Min(Source(sources, at), text.Length) - 1;
                while (colon > 0 && text[colon] != ':') { colon--; }
                output.Add(':', Math.Max(0, colon));
            }

            int end = Math.Min(tokens.Length, at + 1 + tokens[at]);
            CrunchStatement(tokens, sources, at + 1, end, symbols, output);
            at = end;
        }

        return output;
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

    /// <summary>
    ///  Gets the offset in a line's stored tokens where each of its statements starts: its length byte.
    /// </summary>
    /// <param name="tokens">The stored tokens, without the ending 0.</param>
    /// <returns>The offsets.</returns>
    internal static List<int> StatementOffsets(ReadOnlySpan<byte> tokens)
    {
        List<int> offsets = [];
        int at = 0;
        while (at < tokens.Length)
        {
            offsets.Add(at);
            at += 1 + tokens[at];
        }

        return offsets;
    }

    // COMMAND_NUMBERED_LINE after the number: STATEMENT_SEPARATOR's spaces ($01-$20) and colons, then TOKENIZE_LINE.
    private static byte[] TokenizeText(ReadOnlySpan<byte> text, List<SmartBasicSymbol> symbols, out int[] sources)
    {
        int start = 0;
        while (start < text.Length && text[start] is (>= 0x01 and <= 0x20) or (byte)':') { start++; }
        if (start == text.Length)
        {
            sources = [];
            return [];
        }

        byte[] tokens;
        try
        {
            tokens = SmartBasicSyntax.Tokenize(text[start..], symbols, out sources);
        }
        catch (BasicSyntaxException exception) when (start > 0)
        {
            throw new BasicSyntaxException(exception.Message, exception.Column + start);
        }

        for (int index = 0; index < sources.Length; index++)
        {
            if (sources[index] >= 0) { sources[index] += start; }
        }

        return tokens;
    }

    // A line's tokens from the 0 at an address's statements.
    private static byte[] ReadLine(IBasicMemory memory, int address, int number)
    {
        List<byte> tokens = [];
        int at = address;
        while (true)
        {
            if (at > 0xFFFF) { throw new InvalidDataException($"Line {number} at ${address:X4} runs past $FFFF."); }
            byte length = memory.Read(at);
            if (length == 0) { break; }
            if (tokens.Count + 1 + length >= SmartBasicSyntax.MaximumLength || at + length > 0xFFFF)
            {
                throw new InvalidDataException($"Line {number} at ${address:X4} is not a SmartBASIC line.");
            }

            for (int index = 0; index <= length; index++) { tokens.Add(memory.Read(at + index)); }
            at += length + 1;
        }

        return [.. tokens];
    }

    // The characters of a typed line: the keyboard's, below $80.
    private static byte[] Bytes(ReadOnlySpan<int> units)
    {
        byte[] bytes = new byte[units.Length];
        for (int index = 0; index < units.Length; index++)
        {
            int unit = units[index];
            bytes[index] = (unit & BasicText.Raw) != 0 ? (byte)unit : unit < 0x80 ? (byte)unit : (byte)'?';
        }

        return bytes;
    }

    // A statement in the Microsoft form, each character at the place it came from; from is its token.
    private static void CrunchStatement(
        byte[] tokens,
        int[] sources,
        int from,
        int end,
        List<SmartBasicSymbol> symbols,
        CrunchOutput output)
    {
        if (from >= end) { return; }
        byte statement = tokens[from];
        int source = Source(sources, from);
        if (statement != SmartBasicSyntax.ImpliedLet)
        {
            string word = statement == AmpersandStatement ? "&" : SmartBasicSyntax.StatementName(statement) ?? "";
            if (s_keywordIndex.TryGetValue(word, out int keyword)) { output.Add(FirstToken + keyword, source); }
        }

        int at = from + 1;
        while (at < end)
        {
            byte value = tokens[at];
            source = Source(sources, at);
            at++;
            if (value < SmartBasicSyntax.ByteNumber)
            {
                output.Add('0' + (value & 0x0F), source);
            }
            else if (value is SmartBasicSyntax.ByteNumber or SmartBasicSyntax.WordNumber && at < end)
            {
                int number = value == SmartBasicSyntax.ByteNumber ? tokens[at++] : tokens[at++] | (tokens[at++] << 8);
                Characters(number.ToString(CultureInfo.InvariantCulture), source, output);
            }
            else if (value is SmartBasicSyntax.Text or SmartBasicSyntax.QuotedString && at < end)
            {
                int length = Math.Min(tokens[at++], end - at);
                if (value == SmartBasicSyntax.QuotedString) { output.Add('"', source); }
                for (int index = 0; index < length; index++, at++) { output.Add(tokens[at], Source(sources, at)); }
                if (value == SmartBasicSyntax.QuotedString) { output.Add('"', source + length + 1); }
            }
            else if (value == SmartBasicSyntax.Float && at + SmartBasicNumbers.Size <= end)
            {
                Characters(SmartBasicNumbers.Format(tokens.AsSpan(at, SmartBasicNumbers.Size)), source, output);
                at += SmartBasicNumbers.Size;
            }
            else if ((value & ~0x03) == SmartBasicSyntax.Variable && at + 1 < end)
            {
                int number = ((value & 0x03) << 8) | tokens[at++];
                int extra = Math.Min(tokens[at++], end - at);
                SmartBasicSymbol symbol = number < symbols.Count ? symbols[number] : new(0, "v");
                string suffix = (symbol.Flags & (SmartBasicSymbol.String | SmartBasicSymbol.Integer)) switch
                {
                    SmartBasicSymbol.String => "$",
                    SmartBasicSymbol.Integer => "%",
                    _ => ""
                };

                if (!symbol.HasShortName && s_keywordIndex.TryGetValue(symbol.Name + suffix, out int function))
                {
                    output.Add(FirstToken + function, source);
                    at += extra;
                    continue;
                }

                if ((symbol.Flags & SmartBasicSymbol.UserFunction) != 0)
                {
                    output.Add(FirstToken + s_keywordIndex["FN"], source);
                }

                string name = (symbol.Name + Encoding.ASCII.GetString(tokens, at, extra)).ToUpperInvariant() + suffix;
                Characters(name, source, output);
                at += extra;
            }
            else if (value == SmartBasicSyntax.ThenStatement && at < end)
            {
                output.Add(FirstToken + s_keywordIndex["THEN"], source);
                CrunchStatement(tokens, sources, at + 1, end, symbols, output);
                return;
            }
            else if (value >= SmartBasicSyntax.FirstOperator && SmartBasicSyntax.OperatorName(value) is { } name)
            {
                if (s_keywordIndex.TryGetValue(name, out int keyword)) { output.Add(FirstToken + keyword, source); }
                else { Characters(name, source, output); }
            }
        }
    }

    // A token's place in the text, or 0 for one the tokenizer made up.
    private static int Source(int[] sources, int index) => index < sources.Length ? Math.Max(0, sources[index]) : 0;

    // A word's characters, from a place in the text.
    private static void Characters(string text, int source, CrunchOutput output)
    {
        for (int index = 0; index < text.Length; index++) { output.Add(text[index], source + index); }
    }

    // A refused line's statements in the Microsoft form, by its words alone, so a line being typed still has sites.
    private static CrunchOutput Approximate(ReadOnlySpan<int> text)
    {
        CrunchOutput output = new(text.Length);
        int at = 0;
        while (at < text.Length)
        {
            int unit = text[at];
            if (unit == '"')
            {
                output.Add('"', at++);
                while (at < text.Length && text[at] != '"') { output.Add(text[at], at++); }
                if (at < text.Length) { output.Add('"', at++); }
                continue;
            }

            if (unit == ' ')
            {
                at++;
                continue;
            }

            string? matched = null;
            bool letter = char.IsAsciiLetter((char)Fold(unit));
            if (!letter || at == 0 || !char.IsAsciiLetterOrDigit((char)Fold(text[at - 1])))
            {
                foreach (string word in s_keywords)
                {
                    if (char.IsAsciiLetter(word[0]) == letter && Starts(text, at, word) && word.Length > (matched?.Length ?? 0))
                    {
                        matched = word;
                    }
                }
            }

            if (matched is null)
            {
                output.Add(Fold(unit), at++);
                continue;
            }

            output.Add(FirstToken + s_keywordIndex[matched], at);
            at += matched.Length;
            if (matched is "REM" or "DATA" or "&")
            {
                while (at < text.Length) { output.Add(text[at], at++); }
            }
        }

        return output;
    }

    private static bool Starts(ReadOnlySpan<int> text, int at, string word)
    {
        if (at + word.Length > text.Length) { return false; }
        for (int index = 0; index < word.Length; index++)
        {
            if (Fold(text[at + index]) != word[index]) { return false; }
        }

        return true;
    }

    private static SmartBasicSymbol Number(string name) => new(SmartBasicSymbol.Callable | SmartBasicSymbol.Array, name);

    private static SmartBasicSymbol Text(string name) =>
        new(SmartBasicSymbol.Callable | SmartBasicSymbol.String | SmartBasicSymbol.Array, name);
}
