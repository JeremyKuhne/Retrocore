// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;
using System.Text;

namespace Retrocore.Basic;

/// <summary>
///  Microsoft's BASIC-80 5.21 for CP/M, MBASIC: its CRUNCH and LIST.
/// </summary>
/// <remarks>
///  <para>
///   <see cref="AltairExtendedDialect"/> is the earlier BASIC it grew from, which crunches and lists the same way but for
///   what <see cref="Basic80"/> says.
///  </para>
///  <para>
///   Statements and operators are one-byte tokens from <c>$81</c>, and functions two bytes, <c>$FF</c> then the
///   function's number with bit 7 set. A reserved word followed by a letter or digit is part of a variable's name, so
///   words must be set apart (<c>FOR I</c>, not <c>FORI</c>), except <c>FN</c>, <c>USR</c>, <c>TAB(</c> and
///   <c>SPC(</c>. Variable names are stored in uppercase. <c>ELSE</c> is stored as <c>:ELSE</c>, an apostrophe as
///   <c>:REM'</c>, and <c>WHILE</c> with a plus after it, which LIST leaves out.
///  </para>
///  <para>
///   Unlike earlier Microsoft BASICs, CRUNCH stores numbers in binary: a line number after <c>GOTO</c>, <c>THEN</c>
///   and the other words that take one as <c>$0E</c> and a word (which RUN may turn into <c>$0D</c> and the line's
///   address), <c>&amp;O</c> and <c>&amp;H</c> constants as <c>$0B</c> and <c>$0C</c> and a word, an integer from 0
///   to 9 as <c>$11</c>-<c>$1A</c>, one to 255 as <c>$0F</c> and a byte, a larger one as <c>$1C</c> and a word, a
///   single-precision number as <c>$1D</c> and four bytes and a double-precision one as <c>$1F</c> and eight, in
///   Microsoft's binary format with the exponent last. LIST writes them back, a single with <c>!</c> and a double
///   with <c>#</c> when nothing else in it says its type.
///  </para>
/// </remarks>
internal class MbasicDialect : BasicDialect
{
    private const byte OctalConstant = 0x0B;
    private const byte HexConstant = 0x0C;
    private const byte LinePointer = 0x0D;
    private const byte LineConstant = 0x0E;
    private const byte ByteConstant = 0x0F;
    private const byte FirstDigit = 0x11;
    private const byte IntegerConstant = 0x1C;
    private const byte SingleConstant = 0x1D;
    private const byte DoubleConstant = 0x1F;
    private const byte FunctionPrefixByte = 0xFF;
    private const byte DataTokenByte = 0x84;
    private const byte GotoToken = 0x89;
    private const byte RunToken = 0x8A;
    private const byte GosubToken = 0x8D;
    private const byte RemTokenByte = 0x8F;
    private const byte PrintToken = 0x91;
    private const byte WhileToken = 0xB4;
    private const byte PlusToken = 0xF2;
    private const byte UsrToken = 0xD2;
    private const byte FnToken = 0xD3;
    private const byte FirstOperator = 0xEF;

    // The words by token from $80; an empty string is a token BASIC-80 5.21 does not use.
    private static readonly string[] s_keywords =
    [
        "", "END", "FOR", "NEXT", "DATA", "INPUT", "DIM", "READ", "LET", "GOTO", "RUN", "IF", "RESTORE", "GOSUB",
        "RETURN", "REM", "STOP", "PRINT", "CLEAR", "LIST", "NEW", "ON", "NULL", "WAIT", "DEF", "POKE", "CONT", "", "",
        "OUT", "LPRINT", "LLIST", "", "WIDTH", "ELSE", "TRON", "TROFF", "SWAP", "ERASE", "EDIT", "ERROR", "RESUME",
        "DELETE", "AUTO", "RENUM", "DEFSTR", "DEFINT", "DEFSNG", "DEFDBL", "LINE", "", "", "WHILE", "WEND", "CALL",
        "WRITE", "COMMON", "CHAIN", "OPTION", "RANDOMIZE", "", "SYSTEM", "", "OPEN", "FIELD", "GET", "PUT", "CLOSE",
        "LOAD", "MERGE", "FILES", "NAME", "KILL", "LSET", "RSET", "SAVE", "RESET", "", "TO", "THEN", "TAB(", "STEP",
        "USR", "FN", "SPC(", "NOT", "ERL", "ERR", "STRING$", "USING", "INSTR", "'", "VARPTR", "INKEY$", "", "", "", "",
        "", "", "", "", "", "", "", "", "", "", "", "", "", ">", "=", "<", "+", "-", "*", "/", "^", "AND", "OR",
        "XOR", "EQV", "IMP", "MOD", "\\", "", ""
    ];

    // The functions by their byte after $FF, from $80.
    private static readonly string[] s_functions =
    [
        "", "LEFT$", "RIGHT$", "MID$", "SGN", "INT", "ABS", "SQR", "RND", "SIN", "LOG", "EXP", "COS", "TAN", "ATN",
        "FRE", "INP", "POS", "LEN", "STR$", "VAL", "ASC", "CHR$", "PEEK", "SPACE$", "OCT$", "HEX$", "LPOS", "CINT",
        "CSNG", "CDBL", "FIX", "", "", "", "", "", "", "", "", "", "", "", "CVI", "CVS", "CVD", "", "EOF", "LOC",
        "LOF", "MKI$", "MKS$", "MKD$"
    ];

    // The reserved word tables, ALPTAB's, in their order: each letter's words and their tokens, where one below $80
    // is a function's.
    private static readonly (string Word, byte Token)[][] s_letters =
    [
        [("AUTO", 0xAB), ("AND", 0xF7), ("ABS", 0x06), ("ATN", 0x0E), ("ASC", 0x15)],
        [],
        [
            ("CLOSE", 0xC3), ("CONT", 0x9A), ("CLEAR", 0x92), ("CINT", 0x1C), ("CSNG", 0x1D), ("CDBL", 0x1E),
            ("CVI", 0x2B), ("CVS", 0x2C), ("CVD", 0x2D), ("COS", 0x0C), ("CHR$", 0x16), ("CALL", 0xB6),
            ("COMMON", 0xB8), ("CHAIN", 0xB9)
        ],
        [
            ("DELETE", 0xAA), ("DATA", 0x84), ("DIM", 0x86), ("DEFSTR", 0xAD), ("DEFINT", 0xAE), ("DEFSNG", 0xAF),
            ("DEFDBL", 0xB0), ("DEF", 0x98)
        ],
        [
            ("ELSE", 0xA2), ("END", 0x81), ("ERASE", 0xA6), ("EDIT", 0xA7), ("ERROR", 0xA8), ("ERL", 0xD6),
            ("ERR", 0xD7), ("EXP", 0x0B), ("EOF", 0x2F), ("EQV", 0xFA)
        ],
        [("FOR", 0x82), ("FIELD", 0xC0), ("FILES", 0xC6), ("FN", 0xD3), ("FRE", 0x0F), ("FIX", 0x1F)],
        [("GOTO", 0x89), ("GO TO", 0x89), ("GOSUB", 0x8D), ("GET", 0xC1)],
        [("HEX$", 0x1A)],
        [("INPUT", 0x85), ("IF", 0x8B), ("INSTR", 0xDA), ("INT", 0x05), ("INP", 0x10), ("IMP", 0xFB), ("INKEY$", 0xDD)],
        [],
        [("KILL", 0xC8)],
        [
            ("LPRINT", 0x9E), ("LLIST", 0x9F), ("LPOS", 0x1B), ("LET", 0x88), ("LINE", 0xB1), ("LOAD", 0xC4),
            ("LSET", 0xC9), ("LIST", 0x93), ("LOG", 0x0A), ("LOC", 0x30), ("LEN", 0x12), ("LEFT$", 0x01),
            ("LOF", 0x31)
        ],
        [("MERGE", 0xC5), ("MOD", 0xFC), ("MKI$", 0x32), ("MKS$", 0x33), ("MKD$", 0x34), ("MID$", 0x03)],
        [("NEXT", 0x83), ("NULL", 0x96), ("NAME", 0xC7), ("NEW", 0x94), ("NOT", 0xD5)],
        [("OPEN", 0xBF), ("OUT", 0x9D), ("ON", 0x95), ("OR", 0xF8), ("OCT$", 0x19), ("OPTION", 0xBA)],
        [("PRINT", 0x91), ("PUT", 0xC2), ("POKE", 0x99), ("POS", 0x11), ("PEEK", 0x17)],
        [],
        [
            ("RETURN", 0x8E), ("READ", 0x87), ("RUN", 0x8A), ("RESTORE", 0x8C), ("REM", 0x8F), ("RESUME", 0xA9),
            ("RSET", 0xCA), ("RIGHT$", 0x02), ("RND", 0x08), ("RENUM", 0xAC), ("RESET", 0xCC), ("RANDOMIZE", 0xBB)
        ],
        [
            ("STOP", 0x90), ("SWAP", 0xA5), ("SAVE", 0xCB), ("SPC(", 0xD4), ("STEP", 0xD1), ("SGN", 0x04),
            ("SQR", 0x07), ("SIN", 0x09), ("STR$", 0x13), ("STRING$", 0xD8), ("SPACE$", 0x18), ("SYSTEM", 0xBD)
        ],
        [("THEN", 0xCF), ("TRON", 0xA3), ("TROFF", 0xA4), ("TAB(", 0xD0), ("TO", 0xCE), ("TAN", 0x0D)],
        [("USING", 0xD9), ("USR", 0xD2)],
        [("VAL", 0x14), ("VARPTR", 0xDC)],
        [("WIDTH", 0xA1), ("WAIT", 0x97), ("WHILE", 0xB4), ("WEND", 0xB5), ("WRITE", 0xB7)],
        [("XOR", 0xF9)],
        [],
        []
    ];

    // SPCTAB: the characters that are operators.
    private static readonly (char Character, byte Token)[] s_operators =
    [
        ('+', 0xF2), ('-', 0xF3), ('*', 0xF4), ('/', 0xF5), ('^', 0xF6), ('\\', 0xFD), ('\'', 0xDB),
        ('>', 0xEF), ('=', 0xF0), ('<', 0xF1)
    ];

    // LINRES: the words a line number follows.
    private static readonly byte[] s_lineWords =
        [0x8C, 0xAB, 0xAC, 0xAA, 0xA7, 0xA9, 0xD6, 0xA2, 0x8A, 0x93, 0x9F, GotoToken, 0x8E, 0xCF, GosubToken];

    /// <summary>
    ///  Creates the dialect, or one that crunches and lists as it does.
    /// </summary>
    private protected MbasicDialect()
    {
    }

    /// <summary>
    ///  Gets the dialect.
    /// </summary>
    internal static MbasicDialect Instance { get; } = new();

    /// <summary>
    ///  Gets the reserved word tables, by each word's first letter.
    /// </summary>
    private protected virtual (string Word, byte Token)[][] Words => s_letters;

    /// <summary>
    ///  Gets the words a line number follows.
    /// </summary>
    private protected virtual ReadOnlySpan<byte> LineWords => s_lineWords;

    /// <summary>
    ///  Gets the characters that are operators, and their tokens.
    /// </summary>
    private protected virtual ReadOnlySpan<(char Character, byte Token)> Operators => s_operators;

    /// <summary>
    ///  Gets the token of <c>ELSE</c>, which is stored after a colon.
    /// </summary>
    private protected virtual byte ElseToken => 0xA2;

    /// <summary>
    ///  Gets the token of an apostrophe, which is stored after a colon and <c>REM</c>'s.
    /// </summary>
    private protected virtual byte ApostropheToken => 0xDB;

    /// <summary>
    ///  Gets whether numbers are decimal, in the format of <see cref="Model100Numbers"/>, and arithmetic keeps an integer
    ///  one.
    /// </summary>
    private protected virtual bool DecimalNumbers => false;

    /// <summary>
    ///  Gets whether a line number ends before a digit that would make it too large, where another starts.
    /// </summary>
    private protected virtual bool SplitsLineNumbers => false;

    /// <summary>
    ///  Gets whether a floating point zero's other bytes are zeros too. The Altair's FIN leaves what was there before.
    /// </summary>
    private protected virtual bool ClearsZeros => Basic80;

    /// <summary>
    ///  Gets whether a character of code 1 and the one after it are one graphic character, which outside strings, remarks
    ///  and DATA is left out.
    /// </summary>
    private protected virtual bool GraphicCharacters => false;

    /// <summary>
    ///  Gets the type each letter's variables have after CLEAR, as <c>DEFTBL</c> has it: a value's size.
    /// </summary>
    private protected virtual byte DefaultType => 4;

    /// <summary>
    ///  Gets whether a line number is read after RUN only right after it, so not after a file's name.
    /// </summary>
    private protected virtual bool RunNeedsDigit => false;

    /// <summary>
    ///  Gets whether this is BASIC-80 5.0 or later, rather than the Altair's BASICs it came from.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Those find a reserved word anywhere in a name, where these need it set apart from what follows, and list words as
    ///   they were typed, without the spaces that set them apart. They also have no <c>GO SUB</c>, make a number with an
    ///   <c>E</c> a single however many digits it has, take only a whole number up to 32767 with <c>%</c>, divide a
    ///   double by ten exactly, and list every number under .01 with an exponent.
    ///  </para>
    /// </remarks>
    private protected virtual bool Basic80 => true;

    /// <summary>
    ///  Gets where DEFTBL, each letter's default type, is.
    /// </summary>
    internal virtual int DefaultTypes => MbasicMemory.DEFTBL;

    /// <summary>
    ///  Gets where ONELIN, the address of the line <c>ON ERROR GOTO</c> names, is.
    /// </summary>
    internal virtual int ErrorLine => MbasicMemory.ONELIN;

    /// <summary>
    ///  Gets where ONEFLG, which is not zero while an error is being handled, is.
    /// </summary>
    internal virtual int ErrorFlag => MbasicMemory.ONEFLG;

    /// <inheritdoc/>
    public override string Name => "mbasic";

    /// <inheritdoc/>
    public override string DisplayName => "MBASIC (BASIC-80 5.21)";

    /// <inheritdoc/>
    public override IReadOnlyList<string> Keywords => s_keywords;

    /// <inheritdoc/>
    public override IReadOnlyList<string> Functions => s_functions;

    /// <inheritdoc/>
    public override int MaximumLineNumber => 65529;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Where MBASIC's program text starts on a 64K CP/M system with its three default file buffers.
    ///  </para>
    /// </remarks>
    public override int DefaultLoadAddress => MbasicMemory.ProgramStart;

    /// <inheritdoc/>
    public override BasicPointers Pointers { get; } = new()
    {
        ProgramStart = MbasicMemory.TXTTAB,
        Variables = MbasicMemory.VARTAB,
        Arrays = MbasicMemory.ARYTAB,
        FreeStart = MbasicMemory.STREND,
        StringBottom = MbasicMemory.FRETOP,
        MemoryTop = MbasicMemory.MEMSIZ,
        CurrentLine = MbasicMemory.CURLIN,
        ContinueText = MbasicMemory.OLDTXT,
        DataPointer = MbasicMemory.DATPTR,
        StackTop = MbasicMemory.SAVSTK
    };

    /// <inheritdoc/>
    public override int InputLimit => 255;

    /// <inheritdoc/>
    internal override byte RemToken => RemTokenByte;

    /// <inheritdoc/>
    internal override byte DataToken => DataTokenByte;

    /// <inheritdoc/>
    internal override int FunctionPrefix => FunctionPrefixByte;

    /// <inheritdoc/>
    internal override bool ListingSpaces => false;

    /// <inheritdoc/>
    internal override bool IsRemark(byte token) => token == RemTokenByte || token == ApostropheToken;

    /// <inheritdoc/>
    internal override string AfterLineNumber(string line, int index) => line[index..].TrimStart(' ');

    /// <inheritdoc/>
    internal override bool StartsSearch(byte value) => value is not (byte)' ' and not (byte)'"' and not (>= (byte)'0' and <= (byte)'9');

    /// <inheritdoc/>
    internal override void AppendKeyword(StringBuilder builder, string keyword, out bool spaceAfter)
    {
        builder.Append(keyword);
        spaceAfter = false;
    }

    /// <inheritdoc/>
    public override string Detokenize(ReadOnlySpan<byte> line)
    {
        if (List(line, escapes: false) is { } text && TokenizesTo(text, line)) { return text; }
        if (List(line, escapes: true) is { } escaped && TokenizesTo(escaped, line)) { return escaped; }
        StringBuilder raw = new();
        foreach (byte value in line) { BasicText.AppendEscape(raw, value); }
        return raw.ToString();
    }

    // LIST's PLOOP: expands a line, spacing words as LIST does, or null for a constant cut short or a line pointer,
    // which only memory can turn back into a number.
    private string? List(ReadOnlySpan<byte> line, bool escapes)
    {
        IReadOnlyList<string> functions = Functions;
        StringBuilder builder = new(line.Length * 2);

        // What came last: 0 a special character, 1 a name or number, -1 a reserved word.
        int last = 0;
        bool quoted = false, data = false, remark = false;
        for (int index = 0; index < line.Length; index++)
        {
            byte value = line[index];
            if (remark)
            {
                BasicText.AppendCharacter(builder, value);
                continue;
            }

            if (value == '"') { quoted = !quoted; }
            if (quoted || data)
            {
                if (value == ':' && !quoted) { data = false; }
                AppendText(builder, value, escapes);
                last = 0;
                continue;
            }

            if (value is >= OctalConstant and < 0x20 and not 0x10 and not 0x1B and not 0x1E)
            {
                string? number = Constant(line, ref index);
                if (number is null) { return null; }
                if (last == -1 && Basic80) { builder.Append(' '); }
                builder.Append(number);
                last = 1;
                continue;
            }

            if (value < 0x80)
            {
                bool named = value == '.' || char.IsAsciiLetterOrDigit((char)value);
                if (named && last == -1 && Basic80) { builder.Append(' '); }
                last = named ? 1 : 0;
                if (value == ':' && index + 1 < line.Length && line[index + 1] == ElseToken) { continue; }
                if (value == ':' && index + 2 < line.Length && line[index + 1] == RemTokenByte && line[index + 2] == ApostropheToken)
                {
                    builder.Append('\'');
                    index += 2;
                    remark = true;
                    continue;
                }

                AppendText(builder, value, escapes);
                continue;
            }

            string? word = value == FunctionPrefixByte && index + 1 < line.Length
                ? (line[index + 1] - FirstToken is >= 0 and var function && function < functions.Count ? functions[function] : null)
                : Keywords[value - FirstToken];

            if (string.IsNullOrEmpty(word))
            {
                BasicText.AppendEscape(builder, value);
                last = 0;
                continue;
            }

            if (value == FunctionPrefixByte) { index++; }

            if (!Basic80 || (value >= FirstOperator && value != FunctionPrefixByte))
            {
                last = 0;
            }
            else if (value is FnToken or UsrToken)
            {
                if (last != 0) { builder.Append(' '); }
                last = 0;
            }
            else if (value == GosubToken && index + 1 < line.Length && JoinsAWord(line[index + 1]))
            {
                // GOSUB right against a number or name, as GO  TO and GO SUB crunch: GO SUB and a space, which
                // CRUNCH skips, crunch back to it, where LIST's "GOSUB 100" would keep the space.
                if (last != 0) { builder.Append(' '); }
                builder.Append("GO SUB ");
                last = 0;
                continue;
            }
            else
            {
                if (last != 0) { builder.Append(' '); }
                last = word.EndsWith('(') ? 0 : -1;
            }

            builder.Append(word);
            if (Basic80 && value == WhileToken && index + 1 < line.Length && line[index + 1] == PlusToken) { index++; }
            if (value == DataTokenByte) { data = true; }
            if (value == RemTokenByte) { remark = true; }
        }

        return builder.ToString();
    }

    // Whether LIST would set a byte apart from a reserved word before it with a space: a constant, or a name's
    // character.
    private static bool JoinsAWord(byte value)
    {
        bool constant = value is >= OctalConstant and < 0x20 and not 0x10 and not 0x1B and not 0x1E;
        return constant || value == '.' || char.IsAsciiLetterOrDigit((char)value);
    }

    private static void AppendText(StringBuilder builder, byte value, bool escapes)
    {
        if (escapes && value >= 0x80) { BasicText.AppendEscape(builder, value); }
        else { BasicText.AppendCharacter(builder, value); }
    }

    /// <summary>
    ///  Gets how many bytes follow a crunched constant's type byte, which hold its value.
    /// </summary>
    /// <param name="type">The byte.</param>
    /// <returns>The value's length, or -1 when the byte starts no constant.</returns>
    internal static int ConstantLength(byte type) => type switch
    {
        >= FirstDigit and <= FirstDigit + 9 => 0,
        ByteConstant => 1,
        OctalConstant or HexConstant or LinePointer or LineConstant or IntegerConstant => 2,
        SingleConstant => 4,
        DoubleConstant => 8,
        _ => -1
    };

    /// <summary>
    ///  Gets whether a byte starts a crunched line-number constant, a number or a pointer to its line.
    /// </summary>
    /// <param name="type">The byte.</param>
    /// <returns>Whether it does.</returns>
    internal static bool IsLineConstant(byte type) => type is LineConstant or LinePointer;

    /// <summary>
    ///  Reads the crunched constant at an index, as CHRGTR does, moving the index past it.
    /// </summary>
    /// <param name="line">The crunched text.</param>
    /// <param name="index">The constant's type byte; on return, the byte after the constant.</param>
    /// <param name="result">
    ///  The constant's value and type: an &amp;H or &amp;O constant is a signed integer, as MBASIC reads it.
    /// </param>
    /// <returns>
    ///  Whether a constant is there and has a value: not for a line pointer, which only memory can turn back into a
    ///  number, or a constant cut short.
    /// </returns>
    internal bool TryReadConstant(ReadOnlySpan<byte> line, ref int index, out BasicResult result)
    {
        result = default;
        if (index >= line.Length) { return false; }
        byte type = line[index];
        int length = type == LinePointer ? -1 : ConstantLength(type);
        if (length < 0 || index + length >= line.Length) { return false; }
        ReadOnlySpan<byte> bytes = line.Slice(index + 1, length);
        index += length + 1;
        double value = type switch
        {
            >= FirstDigit and <= FirstDigit + 9 => type - FirstDigit,
            ByteConstant => bytes[0],
            LineConstant => bytes[0] | (bytes[1] << 8),
            OctalConstant or HexConstant or IntegerConstant => (short)(bytes[0] | (bytes[1] << 8)),
            _ => DecimalNumbers ? Model100Numbers.Read(bytes) : BasicNumbers.ReadFloat(bytes, exponentFirst: false)
        };

        result = new(
            new(value),
            Double: type == DoubleConstant,
            Integer: DecimalNumbers && type is not (LineConstant or SingleConstant or DoubleConstant));

        return true;
    }

    // A constant's text, as LIST writes it, moving the index to its last byte; null for one cut short or a pointer.
    private string? Constant(ReadOnlySpan<byte> line, ref int index)
    {
        byte type = line[index];
        int length = type switch
        {
            >= FirstDigit and <= FirstDigit + 9 => 0,
            ByteConstant => 1,
            SingleConstant => 4,
            DoubleConstant => 8,
            LinePointer => -1,
            _ => 2
        };

        if (length < 0 || index + length >= line.Length) { return null; }
        ReadOnlySpan<byte> bytes = line.Slice(index + 1, length);
        index += length;
        int word = length == 2 ? bytes[0] | (bytes[1] << 8) : 0;
        return type switch
        {
            >= FirstDigit and <= FirstDigit + 9 => ((char)('0' + type - FirstDigit)).ToString(),
            ByteConstant => bytes[0].ToString(System.Globalization.CultureInfo.InvariantCulture),
            OctalConstant => "&O" + Convert.ToString(word, 8),
            HexConstant => "&H" + word.ToString("X", System.Globalization.CultureInfo.InvariantCulture),
            LineConstant => word.ToString(System.Globalization.CultureInfo.InvariantCulture),
            IntegerConstant => ((short)word).ToString(System.Globalization.CultureInfo.InvariantCulture),
            SingleConstant => Single(bytes),
            _ => Double(bytes)
        };
    }

    /// <summary>
    ///  Writes a single as LIST does, or when that does not crunch back to its bytes, in other digits that do.
    /// </summary>
    /// <param name="bytes">Its bytes.</param>
    /// <returns>The number.</returns>
    private protected virtual string Single(ReadOnlySpan<byte> bytes)
    {
        string listed = Typed(Sign(bytes) + MbasicSingle.Read(bytes).Format(basic80: Basic80), '!', isDouble: false);
        return IsZero(bytes) || CrunchesTo(listed, SingleConstant, bytes) ? listed : Constant(bytes, SingleConstant) ?? listed;
    }

    /// <summary>
    ///  Writes a double as LIST does, or when that does not crunch back to its bytes, in other digits that do.
    /// </summary>
    /// <param name="bytes">Its bytes.</param>
    /// <returns>The number.</returns>
    private protected virtual string Double(ReadOnlySpan<byte> bytes)
    {
        string listed = Typed(Sign(bytes) + MbasicDouble.Read(bytes).Format(basic80: Basic80), '#', isDouble: true);
        return IsZero(bytes) || CrunchesTo(listed, DoubleConstant, bytes) ? listed : Constant(bytes, DoubleConstant) ?? listed;
    }

    // A zero's exponent alone says it is one.
    private static bool IsZero(ReadOnlySpan<byte> bytes) => bytes[^1] == 0;

    // No typed constant is negative, but bytes can be.
    private static string Sign(ReadOnlySpan<byte> bytes) => bytes[^1] != 0 && (bytes[^2] & 0x80) != 0 ? "-" : "";

    // Finds a constant that crunches to a single's or double's bytes, in few digits if it can.
    private string? Constant(ReadOnlySpan<byte> bytes, byte type)
    {
        if (Sign(bytes).Length != 0) { return null; }
        int mostDigits = type == SingleConstant ? 12 : 20;
        for (int digits = 1; digits <= mostDigits; digits++)
        {
            string text = Exact(bytes, digits);
            if (CrunchesTo(text, type, bytes)) { return text; }

            // A zero typed at the end of a fraction is one more division by ten, which can change the bits.
            text = Exact(bytes, digits, zeros: true);
            if (CrunchesTo(text, type, bytes)) { return text; }
        }

        // FIN's scaling is off by some of the mantissa's last bits, more than the last digits stand for, so the number
        // typed may be that far to either side. It goes a quarter of a bit at a time, 60 bits being more than FIN was
        // seen to miss by. Many numbers have no constant at all, as FIN can't reach them. A number a program has almost
        // always has one here.
        const int MostQuarters = 240;
        for (int quarters = 1; quarters <= MostQuarters; quarters++)
        {
            // A single with an exponent has at most seven digits, and is a double with more.
            if (type == SingleConstant && Offset(bytes, 7, quarters, plain: false) is string seven) { return seven; }
            for (int digits = mostDigits - 4; digits < mostDigits; digits++)
            {
                if (Offset(bytes, digits, quarters, plain: false) is string text) { return text; }
            }
        }

        // Without an exponent a number is scaled another way: a large one by its digits, and a small single from more of
        // them than it can have with an exponent.
        int before = Magnitude(bytes) + 1;
        (int first, int last) = before > 0 ? (before, before + 2) : (8, 11);
        for (int quarters = 0; quarters <= MostQuarters; quarters++)
        {
            for (int digits = first; digits <= last; digits++)
            {
                if (Offset(bytes, digits, quarters, plain: true) is string text) { return text; }
            }
        }

        return null;

        string? Offset(ReadOnlySpan<byte> bytes, int digits, int quarters, bool plain)
        {
            string above = Exact(bytes, digits, quarters, zeros: plain, plain);
            if (CrunchesTo(above, type, bytes)) { return above; }
            string below = Exact(bytes, digits, -quarters, zeros: plain, plain);
            return CrunchesTo(below, type, bytes) ? below : null;
        }
    }

    private bool CrunchesTo(string text, byte type, ReadOnlySpan<byte> bytes)
    {
        int[] units = [.. text.Select(character => (int)character)];
        int x = 0;
        try
        {
            byte[] crunched = MbasicNumbers.Crunch(units, ref x, Basic80);
            return x == units.Length && crunched[0] == type && crunched.AsSpan(1).SequenceEqual(bytes);
        }
        catch (FormatException)
        {
            // Rounded to fewer digits, the largest numbers are too large.
            return false;
        }
    }

    // A single's or double's value from its bytes, exactly, written with some significant digits (rounded half up) as LIST
    // writes numbers: plainly from .001, or .01 before BASIC-80, to the digits' reach or if asked to, else with an E or D exponent. The value can be
    // moved by some quarters of the mantissa's last bit, and the zeros at the digits' end kept.
    private string Exact(
        ReadOnlySpan<byte> bytes,
        int digits,
        int quarters = 0,
        bool zeros = false,
        bool plain = false)
    {
        bool isDouble = bytes.Length == 8;
        char indicator = isDouble ? '#' : '!';
        if (bytes[^1] == 0) { return $"0{indicator}"; }
        (BigInteger numerator, BigInteger denominator) = Value(bytes, quarters);
        int exponent = Magnitude(numerator, denominator);

        // The digits, rounded half up; rounding up to a power of ten gains a digit.
        int scale = exponent - digits + 1;
        BigInteger top = scale >= 0 ? numerator : numerator * BigInteger.Pow(10, -scale);
        BigInteger bottom = scale >= 0 ? denominator * BigInteger.Pow(10, scale) : denominator;
        BigInteger rounded = BigInteger.Divide((top * 2) + bottom, bottom * 2);
        if (rounded >= BigInteger.Pow(10, digits))
        {
            rounded /= 10;
            exponent++;
        }

        string significant = rounded.ToString(System.Globalization.CultureInfo.InvariantCulture);
        if (!zeros) { significant = significant.TrimEnd('0'); }
        if (significant.Length == 0) { significant = "0"; }
        string text;
        if (!plain && (exponent >= digits || exponent < (Basic80 ? -3 : -2)))
        {
            string fraction = significant.Length > 1 ? "." + significant[1..] : "";
            text = $"{significant[0]}{fraction}{(isDouble ? 'D' : 'E')}{(exponent < 0 ? "-" : "+")}{Math.Abs(exponent):D2}";
        }
        else if (exponent < 0)
        {
            text = $".{new string('0', -exponent - 1)}{significant}";
        }
        else
        {
            text = significant.Length <= exponent + 1
                ? significant + new string('0', exponent + 1 - significant.Length)
                : $"{significant[..(exponent + 1)]}.{significant[(exponent + 1)..]}";
        }

        // Past seven digits a point does not make a single, but its type character still does.
        text = Typed(Sign(bytes) + text, indicator, isDouble);
        return !isDouble && significant.Length > 7 && !text.Contains('E', StringComparison.Ordinal) && text[^1] != indicator
            ? text + indicator
            : text;
    }

    // A single's or double's value as a fraction, moved by some quarters of the mantissa's last bit.
    private static (BigInteger Numerator, BigInteger Denominator) Value(ReadOnlySpan<byte> bytes, int quarters)
    {
        BigInteger mantissa = bytes[^2] | 0x80;
        for (int index = bytes.Length - 3; index >= 0; index--) { mantissa = (mantissa << 8) | bytes[index]; }
        mantissa = (mantissa * 4) + quarters;
        int shift = bytes[^1] - 128 - (8 * (bytes.Length - 1)) - 2;
        return shift >= 0 ? (mantissa << shift, BigInteger.One) : (mantissa, BigInteger.One << -shift);
    }

    private static int Magnitude(ReadOnlySpan<byte> bytes)
    {
        (BigInteger numerator, BigInteger denominator) = Value(bytes, quarters: 0);
        return Magnitude(numerator, denominator);
    }

    // A value's decimal exponent: 10^exponent <= value < 10^(exponent + 1).
    private static int Magnitude(BigInteger numerator, BigInteger denominator)
    {
        int exponent = (int)Math.Floor(BigInteger.Log10(numerator) - BigInteger.Log10(denominator));
        while (Below(numerator, denominator, exponent)) { exponent--; }
        while (!Below(numerator, denominator, exponent + 1)) { exponent++; }
        return exponent;
    }

    // Whether numerator / denominator is below 10^exponent.
    private static bool Below(BigInteger numerator, BigInteger denominator, int exponent) =>
        exponent >= 0
            ? numerator < denominator * BigInteger.Pow(10, exponent)
            : numerator * BigInteger.Pow(10, -exponent) < denominator;

    /// <summary>
    ///  Gives a number as LIST writes it its type character, unless a point (for a single) or exponent says its type.
    /// </summary>
    /// <param name="number">The number.</param>
    /// <param name="indicator">The type character.</param>
    /// <param name="isDouble">Whether it is a double.</param>
    /// <returns>The number.</returns>
    private protected static string Typed(string number, char indicator, bool isDouble)
    {
        bool exponent = number.Contains('E', StringComparison.Ordinal) || number.Contains('D', StringComparison.Ordinal);
        bool said = exponent || (!isDouble && number.Contains('.', StringComparison.Ordinal));
        return said ? number : number + indicator;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A constant's bytes, and a function's number after <c>$FF</c>, are stepped over outside strings, remarks and
    ///   DATA: a constant's may be zero, and SGN's number is DATA's token.
    ///  </para>
    /// </remarks>
    internal override int TerminatorIn(ReadOnlySpan<byte> tokens)
    {
        bool quoted = false, data = false, remark = false;
        for (int index = 0; index < tokens.Length; index++)
        {
            byte value = tokens[index];
            if (value == 0) { return index; }
            if (remark) { continue; }
            if (value == '"') { quoted = !quoted; }
            if (quoted) { continue; }
            if (data)
            {
                data = value != ':';
                continue;
            }

            if (IsRemark(value)) { remark = true; }
            else if (value == DataTokenByte) { data = true; }
            else { index += Following(value); }
        }

        return -1;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   RUN turns the line numbers after GOTO and the others into <c>$0D</c> and the address of the byte before
    ///   the line; they go back to <c>$0E</c> and the line's number, as LIST and SAVE put them back.
    ///  </para>
    /// </remarks>
    internal override byte[] FromMemory(byte[] tokens, IBasicMemory memory)
    {
        if (!tokens.Contains(LinePointer)) { return tokens; }
        byte[] result = [.. tokens];
        bool quoted = false, data = false, remark = false;
        for (int index = 0; index < result.Length; index++)
        {
            byte value = result[index];
            if (remark) { continue; }
            if (value == '"') { quoted = !quoted; }
            if (quoted) { continue; }
            if (data)
            {
                data = value != ':';
                continue;
            }

            if (IsRemark(value)) { remark = true; }
            else if (value == DataTokenByte) { data = true; }
            else if (value == LinePointer && index + 2 < result.Length)
            {
                int pointer = result[index + 1] | (result[index + 2] << 8);
                int number = memory.Read(pointer + 3) | (memory.Read(pointer + 4) << 8);
                result[index] = LineConstant;
                result[index + 1] = (byte)number;
                result[index + 2] = (byte)(number >> 8);
            }

            index += Following(value);
        }

        return result;
    }

    /// <inheritdoc/>
    internal override bool RewritesLines => true;

    // The bytes after a token that belong to it: a constant's value, or a function's number after its prefix.
    private static int Following(byte value) => value == FunctionPrefixByte ? 1 : Math.Max(0, ConstantLength(value));

    /// <inheritdoc/>
    internal override void Clear(IBasicMemory memory)
    {
        base.Clear(memory);
        for (int letter = 0; letter < 26; letter++) { memory.Write(DefaultTypes + letter, DefaultType); }
        memory.Write(ErrorFlag, 0);
        BasicProgram.WriteWord(memory, ErrorLine, 0);
    }

    private bool TokenizesTo(string text, ReadOnlySpan<byte> line)
    {
        try
        {
            return Tokenize(text).AsSpan().SequenceEqual(ClearsZeros ? line : ZerosCleared(line));
        }
        catch (FormatException)
        {
            return false;
        }
    }

    // A line with the mantissas of its floating point zeros cleared. The Altair's FIN leaves what was there before, as 0#
    // often has 10's.
    private byte[] ZerosCleared(ReadOnlySpan<byte> line)
    {
        byte[] cleared = line.ToArray();
        bool quoted = false, data = false;
        for (int index = 0; index < cleared.Length; index++)
        {
            byte value = cleared[index];
            if (value == '"') { quoted = !quoted; }
            if (quoted) { continue; }
            if (data)
            {
                data = value != ':';
                continue;
            }

            if (IsRemark(value)) { break; }
            if (value == DataTokenByte)
            {
                data = true;
                continue;
            }

            int length = Following(value);
            if (value is SingleConstant or DoubleConstant && index + length < cleared.Length && cleared[index + length] == 0)
            {
                cleared.AsSpan(index + 1, length).Clear();
            }

            index += length;
        }

        return cleared;
    }

    /// <inheritdoc/>
    internal override CrunchOutput Crunch(ReadOnlySpan<int> text)
    {
        int[] line = text.ToArray();
        CrunchOutput output = new(line.Length + 8);

        // DORES: in a DATA statement, copying as typed; DONUM: 1 where a line number may come, 0 where a number may,
        // -1 in a name, where digits are part of it.
        bool data = false;
        int numbers = 0;
        int x = 0;
        while (true)
        {
            int unit = At(line, x);
            if (unit == 0) { break; }
            if (unit >= BasicText.Raw)
            {
                output.Add(unit, x);
                x++;
                continue;
            }

            if (unit == '"')
            {
                output.Add(unit, x);
                x++;
                if (!CopyTo(line, ref x, output, '"')) { break; }
                output.Add('"', x);
                x++;
                continue;
            }

            if (unit == ' ' || data)
            {
                Stuff(unit, x, output, ref data, ref numbers);
                x++;
                continue;
            }

            if (unit >= 0x80)
            {
                // A character with bit 7 set is dropped.
                x++;
                continue;
            }

            if (unit == '?')
            {
                Word(PrintToken, x, output, ref data, ref numbers);
                x++;
                continue;
            }

            int upper = Fold(unit);
            if (upper is >= 'A' and <= 'Z')
            {
                if (Basic80 && GoSpaces(line, x) is int goEnd)
                {
                    Word(GosubToken, x, output, ref data, ref numbers);
                    x = goEnd;
                    continue;
                }

                if (Search(line, x, upper) is ({ } token, int end))
                {
                    if (token < 0x80)
                    {
                        output.Add(FunctionPrefixByte, x);
                        output.Add(token | 0x80, x);
                        numbers = 0;
                    }
                    else
                    {
                        Word((byte)token, x, output, ref data, ref numbers);
                        if (token == RunToken && RunNeedsDigit && !DigitFollows(line, end)) { numbers = 0; }
                        if (token == RemTokenByte)
                        {
                            CopyTo(line, ref end, output, -1);
                            break;
                        }
                    }

                    CopyOperand(line, ref end, token, output);
                    x = end;
                    continue;
                }

                // A name: letters, digits and dots, in uppercase.
                numbers = -1;
                while (Fold(At(line, x)) is >= 'A' and <= 'Z' or >= '0' and <= '9' or '.')
                {
                    output.Add(Fold(line[x]), x);
                    x++;
                    if (!Basic80) { break; }
                }

                continue;
            }

            if (unit == '.' || unit is >= '0' and <= '9')
            {
                if (numbers < 0 || (numbers > 0 && unit == '.'))
                {
                    Stuff(unit, x, output, ref data, ref numbers);
                    x++;
                }
                else if (numbers > 0)
                {
                    int at = x;
                    int number = LineNumber(line, ref x);
                    output.Add(LineConstant, at);
                    output.Add(number & 0xFF, at);
                    output.Add(number >> 8, at);
                }
                else
                {
                    int at = x;
                    byte[] constant = CrunchNumber(line, ref x);
                    foreach (byte value in constant) { output.Add(value, at); }
                }

                continue;
            }

            if (Operator(unit) is { } operatorToken)
            {
                if (numbers < 0) { numbers = 0; }
                if (operatorToken == ApostropheToken)
                {
                    output.Add(':', x);
                    output.Add(RemTokenByte, x);
                    output.Add(ApostropheToken, x);
                    x++;
                    CopyTo(line, ref x, output, -1);
                    break;
                }

                Stuff(operatorToken, x, output, ref data, ref numbers);
                x++;
                continue;
            }

            int start = x;
            if (unit == '&' && CrunchRadix(line, ref x) is { } based)
            {
                if (numbers < 0) { numbers = 0; }
                foreach (byte value in based) { output.Add(value, start); }
                continue;
            }

            if (GraphicCharacters && unit == 1)
            {
                x = Math.Min(x + 2, line.Length);
                continue;
            }

            // Another character: control characters but tab and line feed become spaces.
            if (unit < ' ' && unit is not '\t' and not '\n') { unit = ' '; }
            if (numbers < 0) { numbers = 0; }
            Stuff(unit, x, output, ref data, ref numbers);
            x++;
            if (CopyOperand(line, ref x, unit, output)) { numbers = 0; }
        }

        return output;
    }

    /// <summary>
    ///  Crunches the number at an index, moving the index past it.
    /// </summary>
    /// <param name="line">The line's characters.</param>
    /// <param name="x">The number's start; on return, its end.</param>
    /// <returns>The constant's bytes.</returns>
    /// <exception cref="FormatException">The number is too large.</exception>
    private protected virtual byte[] CrunchNumber(int[] line, ref int x) => MbasicNumbers.Crunch(line, ref x, Basic80);

    /// <summary>
    ///  Crunches the octal or hexadecimal constant at an ampersand, moving the index past it.
    /// </summary>
    /// <param name="line">The line's characters.</param>
    /// <param name="x">The ampersand's index; on return, the constant's end.</param>
    /// <returns>The constant's bytes, or null when the ampersand starts none and is kept as it is.</returns>
    /// <exception cref="FormatException">The number is too large.</exception>
    private protected virtual byte[]? CrunchRadix(int[] line, ref int x)
    {
        int next = x + 1;
        while (At(line, next) == ' ') { next++; }

        // The Altair's BASICs take the H, the O and the digits only in capitals.
        int radix = Basic80 ? Fold(At(line, next)) : At(line, next);
        bool hex = radix == 'H';
        x = hex ? next + 1 : x + (radix == 'O' ? next - x + 1 : 1);
        int value = MbasicNumbers.Radix(line, ref x, hex ? 16 : 8, Basic80);
        return RadixConstant(hex, value);
    }

    /// <summary>
    ///  Gives an octal or hexadecimal constant's bytes.
    /// </summary>
    /// <param name="hex">Whether it is hexadecimal.</param>
    /// <param name="value">Its value.</param>
    /// <returns>The bytes.</returns>
    private protected static byte[] RadixConstant(bool hex, int value) =>
        [hex ? HexConstant : OctalConstant, (byte)value, (byte)(value >> 8)];

    /// <summary>
    ///  Copies what follows a word that takes its operand as typed, as MSX BASIC's <c>CALL</c> does.
    /// </summary>
    /// <param name="line">The line's characters.</param>
    /// <param name="x">The index after the word; on return, after what was copied.</param>
    /// <param name="token">The word's token, or a character that stands for one.</param>
    /// <param name="output">The crunched line.</param>
    /// <returns>Whether the word is one of those.</returns>
    private protected virtual bool CopyOperand(int[] line, ref int x, int token, CrunchOutput output) => false;

    // STUFFH: stores a byte, a colon ending a DATA statement and a DATA token starting one.
    private static void Stuff(int value, int at, CrunchOutput output, ref bool data, ref int numbers)
    {
        output.Add(value, at);
        if (value == ':')
        {
            data = false;
            numbers = 0;
        }
        else if (value == DataTokenByte)
        {
            data = true;
            numbers = 1;
        }
    }

    // A statement word: a line number may follow the words in LINRES, ELSE has a colon before it.
    private void Word(byte token, int at, CrunchOutput output, ref bool data, ref int numbers)
    {
        numbers = LineWords.Contains(token) ? 1 : 0;
        if (token == ElseToken) { output.Add(':', at); }
        Stuff(token, at, output, ref data, ref numbers);

        // WHILE's condition starts with a plus, so a number after it is not read as a line number's.
        if (Basic80 && token == WhileToken) { output.Add(PlusToken, at); }
    }

    private static bool DigitFollows(int[] line, int x)
    {
        while (At(line, x) == ' ') { x++; }
        return At(line, x) is >= '0' and <= '9';
    }

    private byte? Operator(int unit)
    {
        foreach ((char character, byte token) in Operators)
        {
            if (character == unit) { return token; }
        }

        return null;
    }

    // CRUNCH's check for GO TO and GO SUB with spaces after GO, ahead of ALPTAB: after "GO " it steps over the next
    // character and any blanks, as CHRGTR does, then looks for TO or UB. Both crunch as GOSUB, since MBASIC 5.21's
    // jump for TO lands on the load of GOSUB's token: GO SUB with one space and GO TO with two or more are GOSUB,
    // while GO TO with one space is left to ALPTAB's own entry, GOTO. CRUNCH then skips the character after TO or
    // UB too, whatever it is, so GO  TO100 is GOSUB 00. The index after that character, or null.
    private static int? GoSpaces(int[] line, int x)
    {
        if (Fold(At(line, x)) != 'G' || Fold(At(line, x + 1)) != 'O' || At(line, x + 2) != ' ') { return null; }
        int at = x + 4;
        while (At(line, at) is ' ' or '\t' or '\n') { at++; }
        int first = Fold(At(line, at));
        int second = Fold(At(line, at + 1));
        if ((first, second) is not (('T', 'O') or ('U', 'B'))) { return null; }

        // MBASIC would step over the line's end too; the line ends here instead.
        return Math.Min(at + 3, line.Length);
    }

    // The reserved word at x, and the index after it, if one is there and set apart from what follows.
    private (int Token, int End)? Search(int[] line, int x, int first)
    {
        foreach ((string word, byte token) in Words[first - 'A'])
        {
            int at = x + 1;
            bool matched = true;
            for (int index = 1; index < word.Length; index++, at++)
            {
                int unit = At(line, at);
                if (unit >= BasicText.Raw || Fold(unit) != word[index])
                {
                    matched = false;
                    break;
                }
            }

            if (!matched) { continue; }

            // A word followed by a letter, digit or dot is a name's start, unless it is FN, USR, TAB( or SPC(.
            int next = Fold(At(line, at));
            bool named = next is >= 'A' and <= 'Z' or >= '0' and <= '9' or '.';
            bool apart = !Basic80 || word[^1] == '(' || token is FnToken or UsrToken || !named;
            return apart ? (token, at) : null;
        }

        return null;
    }

    // LINGET: a line number's digits, spaces between them skipped, leaving x after the last digit.
    private int LineNumber(int[] line, ref int x)
    {
        int value = 0;
        int end = x;
        while (true)
        {
            int unit = At(line, x);
            if (unit is >= '0' and <= '9')
            {
                if (SplitsLineNumbers && value > 6552) { break; }
                value = (value * 10) + (unit - '0');
                if (value > 65529) { throw new FormatException("?Syntax error: a line number is at most 65529."); }
                x++;
                end = x;
            }
            else if (unit == ' ')
            {
                x++;
            }
            else
            {
                break;
            }
        }

        x = end;
        return value;
    }

    // Copies typed characters up to the end character, leaving x on it; false at the end of the line.
    private static bool CopyTo(int[] line, ref int x, CrunchOutput output, int endChar)
    {
        while (true)
        {
            int unit = At(line, x);
            if (unit == 0) { return false; }
            if (unit == endChar) { return true; }
            output.Add(unit, x);
            x++;
        }
    }
}
