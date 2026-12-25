// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Basic;

/// <summary>
///  MSX BASIC, Microsoft's BASIC in every MSX's ROM, with MSX Disk BASIC's words, which the ROM has too.
/// </summary>
/// <remarks>
///  <para>
///   It stores a line as <see cref="MbasicDialect"/> does, with tokens of its own and decimal numbers
///   (<see cref="MsxNumbers"/>), and like the Altair's BASICs finds a reserved word anywhere in a name and lists a line as
///   it was typed. The <i>MSX2 Technical Handbook</i>'s chapter 2 has the tokens (table 2.20) and the program's format,
///   and its appendix the work area. The words' order and what CRUNCH does with each character are the SVI-728's
///   ROM's, from <c>$3A72</c> and <c>$42B2</c>.
///  </para>
///  <para>
///   What follows <c>CALL</c>, or <c>_</c>, its short form, is a cartridge's or the disk interface's statement: its name
///   is kept in capitals, up to a parenthesis or colon. <c>&amp;B</c> and its digits stay as they are typed.
///  </para>
/// </remarks>
internal sealed class MsxBasicDialect : MbasicDialect
{
    /// <summary>
    ///  SAVTXT: the text pointer NEWSTT keeps for CONT and RESUME.
    /// </summary>
    internal const int SavedText = 0xF6AF;

    /// <summary>
    ///  SAVSTK: the stack pointer NEWSTT keeps for an error to go back to.
    /// </summary>
    internal const int SavedStack = 0xF6B1;

    // Where the program starts with 32K of RAM or more, past the zero before it.
    private const int ProgramStart = 0x8001;

    private const byte DoubleType = 8;
    // INTERVAL as the line keeps it: INT, ER and VAL.
    private static readonly byte[] s_interval = [0xFF, 0x85, (byte)'E', (byte)'R', 0xFF, 0x94];

    private const byte CallToken = 0xCA;
    private const char ShortCall = '_';

    // The words by token from $80; an empty string is a token MSX BASIC does not use.
    private static readonly string[] s_keywords =
    [
        "", "END", "FOR", "NEXT", "DATA", "INPUT", "DIM", "READ", "LET", "GOTO", "RUN", "IF", "RESTORE", "GOSUB",
        "RETURN", "REM", "STOP", "PRINT", "CLEAR", "LIST", "NEW", "ON", "WAIT", "DEF", "POKE", "CONT", "CSAVE", "CLOAD",
        "OUT", "LPRINT", "LLIST", "CLS", "WIDTH", "ELSE", "TRON", "TROFF", "SWAP", "ERASE", "ERROR", "RESUME", "DELETE",
        "AUTO", "RENUM", "DEFSTR", "DEFINT", "DEFSNG", "DEFDBL", "LINE", "OPEN", "FIELD", "GET", "PUT", "CLOSE", "LOAD",
        "MERGE", "FILES", "LSET", "RSET", "SAVE", "LFILES", "CIRCLE", "COLOR", "DRAW", "PAINT", "BEEP", "PLAY", "PSET",
        "PRESET", "SOUND", "SCREEN", "VPOKE", "SPRITE", "VDP", "BASE", "CALL", "TIME", "KEY", "MAX", "MOTOR", "BLOAD",
        "BSAVE", "DSKO$", "SET", "NAME", "KILL", "IPL", "COPY", "CMD", "LOCATE", "TO", "THEN", "TAB(", "STEP", "USR",
        "FN", "SPC(", "NOT", "ERL", "ERR", "STRING$", "USING", "INSTR", "'", "VARPTR", "CSRLIN", "ATTR$", "DSKI$",
        "OFF", "INKEY$", "POINT", ">", "=", "<", "+", "-", "*", "/", "^", "AND", "OR", "XOR", "EQV", "IMP", "MOD", "\\",
        "", "", ""
    ];

    // The functions by their byte after $FF, from $80.
    private static readonly string[] s_functions =
    [
        "", "LEFT$", "RIGHT$", "MID$", "SGN", "INT", "ABS", "SQR", "RND", "SIN", "LOG", "EXP", "COS", "TAN", "ATN",
        "FRE", "INP", "POS", "LEN", "STR$", "VAL", "ASC", "CHR$", "PEEK", "VPEEK", "SPACE$", "OCT$", "HEX$", "LPOS",
        "BIN$", "CINT", "CSNG", "CDBL", "FIX", "STICK", "STRIG", "PDL", "PAD", "DSKF", "FPOS", "CVI", "CVS", "CVD",
        "EOF", "LOC", "LOF", "MKI$", "MKS$", "MKD$"
    ];

    // The reserved word tables in their order: each letter's words and their tokens, where one below $80 is a
    // function's.
    private static readonly (string Word, byte Token)[][] s_letters =
    [
        [("AUTO", 0xA9), ("AND", 0xF6), ("ABS", 0x06), ("ATN", 0x0E), ("ASC", 0x15), ("ATTR$", 0xE9)],
        [("BASE", 0xC9), ("BSAVE", 0xD0), ("BLOAD", 0xCF), ("BEEP", 0xC0), ("BIN$", 0x1D)],
        [
            ("CALL", 0xCA), ("CLOSE", 0xB4), ("COPY", 0xD6), ("CONT", 0x99), ("CLEAR", 0x92), ("CLOAD", 0x9B),
            ("CSAVE", 0x9A), ("CSRLIN", 0xE8), ("CINT", 0x1E), ("CSNG", 0x1F), ("CDBL", 0x20), ("CVI", 0x28),
            ("CVS", 0x29), ("CVD", 0x2A), ("COS", 0x0C), ("CHR$", 0x16), ("CIRCLE", 0xBC), ("COLOR", 0xBD),
            ("CLS", 0x9F), ("CMD", 0xD7)
        ],
        [
            ("DELETE", 0xA8), ("DATA", 0x84), ("DIM", 0x86), ("DEFSTR", 0xAB), ("DEFINT", 0xAC), ("DEFSNG", 0xAD),
            ("DEFDBL", 0xAE), ("DSKO$", 0xD1), ("DEF", 0x97), ("DSKI$", 0xEA), ("DSKF", 0x26), ("DRAW", 0xBE)
        ],
        [
            ("ELSE", 0xA1), ("END", 0x81), ("ERASE", 0xA5), ("ERROR", 0xA6), ("ERL", 0xE1), ("ERR", 0xE2),
            ("EXP", 0x0B), ("EOF", 0x2B), ("EQV", 0xF9)
        ],
        [("FOR", 0x82), ("FIELD", 0xB1), ("FILES", 0xB7), ("FN", 0xDE), ("FRE", 0x0F), ("FIX", 0x21), ("FPOS", 0x27)],
        [("GOTO", 0x89), ("GO TO", 0x89), ("GOSUB", 0x8D), ("GET", 0xB2)],
        [("HEX$", 0x1B)],
        [
            ("INPUT", 0x85), ("IF", 0x8B), ("INSTR", 0xE5), ("INT", 0x05), ("INP", 0x10), ("IMP", 0xFA),
            ("INKEY$", 0xEC), ("IPL", 0xD5)
        ],
        [],
        [("KILL", 0xD4), ("KEY", 0xCC)],
        [
            ("LPRINT", 0x9D), ("LLIST", 0x9E), ("LPOS", 0x1C), ("LET", 0x88), ("LOCATE", 0xD8), ("LINE", 0xAF),
            ("LOAD", 0xB5), ("LSET", 0xB8), ("LIST", 0x93), ("LFILES", 0xBB), ("LOG", 0x0A), ("LOC", 0x2C),
            ("LEN", 0x12), ("LEFT$", 0x01), ("LOF", 0x2D)
        ],
        [
            ("MOTOR", 0xCE), ("MERGE", 0xB6), ("MOD", 0xFB), ("MKI$", 0x2E), ("MKS$", 0x2F), ("MKD$", 0x30),
            ("MID$", 0x03), ("MAX", 0xCD)
        ],
        [("NEXT", 0x83), ("NAME", 0xD3), ("NEW", 0x94), ("NOT", 0xE0)],
        [("OPEN", 0xB0), ("OUT", 0x9C), ("ON", 0x95), ("OR", 0xF7), ("OCT$", 0x1A), ("OFF", 0xEB)],
        [
            ("PRINT", 0x91), ("PUT", 0xB3), ("POKE", 0x98), ("POS", 0x11), ("PEEK", 0x17), ("PSET", 0xC2),
            ("PRESET", 0xC3), ("POINT", 0xED), ("PAINT", 0xBF), ("PDL", 0x24), ("PAD", 0x25), ("PLAY", 0xC1)
        ],
        [],
        [
            ("RETURN", 0x8E), ("READ", 0x87), ("RUN", 0x8A), ("RESTORE", 0x8C), ("REM", 0x8F), ("RESUME", 0xA7),
            ("RSET", 0xB9), ("RIGHT$", 0x02), ("RND", 0x08), ("RENUM", 0xAA)
        ],
        [
            ("SCREEN", 0xC5), ("SPRITE", 0xC7), ("STOP", 0x90), ("SWAP", 0xA4), ("SET", 0xD2), ("SAVE", 0xBA),
            ("SPC(", 0xDF), ("STEP", 0xDC), ("SGN", 0x04), ("SQR", 0x07), ("SIN", 0x09), ("STR$", 0x13),
            ("STRING$", 0xE3), ("SPACE$", 0x19), ("SOUND", 0xC4), ("STICK", 0x22), ("STRIG", 0x23)
        ],
        [("THEN", 0xDA), ("TRON", 0xA2), ("TROFF", 0xA3), ("TAB(", 0xDB), ("TO", 0xD9), ("TIME", 0xCB), ("TAN", 0x0D)],
        [("USING", 0xE4), ("USR", 0xDD)],
        [("VAL", 0x14), ("VARPTR", 0xE7), ("VDP", 0xC8), ("VPOKE", 0xC6), ("VPEEK", 0x18)],
        [("WIDTH", 0xA0), ("WAIT", 0x96)],
        [("XOR", 0xF8)],
        [],
        []
    ];

    private static readonly (char Character, byte Token)[] s_operators =
    [
        ('+', 0xF1), ('-', 0xF2), ('*', 0xF3), ('/', 0xF4), ('^', 0xF5), ('\\', 0xFC), ('\'', 0xE6), ('>', 0xEE),
        ('=', 0xEF), ('<', 0xF0)
    ];

    // The words a line number follows: RESTORE, AUTO, RENUM, DELETE, RESUME, ERL, ELSE, RUN, LIST, LLIST, GOTO, RETURN,
    // THEN and GOSUB.
    private static readonly byte[] s_lineWords =
        [0x8C, 0xA9, 0xAA, 0xA8, 0xA7, 0xE1, 0xA1, 0x8A, 0x93, 0x9E, 0x89, 0x8E, 0xDA, 0x8D];

    private MsxBasicDialect()
    {
    }

    /// <summary>
    ///  Gets the dialect.
    /// </summary>
    internal static new MsxBasicDialect Instance { get; } = new();

    /// <inheritdoc/>
    public override string Name => "msx";

    /// <inheritdoc/>
    public override string DisplayName => "MSX BASIC";

    /// <inheritdoc/>
    public override IReadOnlyList<string> Keywords => s_keywords;

    /// <inheritdoc/>
    public override IReadOnlyList<string> Functions => s_functions;

    /// <inheritdoc/>
    public override int DefaultLoadAddress => ProgramStart;

    /// <inheritdoc/>
    public override BasicPointers Pointers { get; } = new()
    {
        ProgramStart = 0xF676,
        Variables = 0xF6C2,
        Arrays = 0xF6C4,
        FreeStart = 0xF6C6,
        StringBottom = 0xF69B,
        MemoryTop = 0xF672,
        CurrentLine = 0xF41C,
        ContinueText = 0xF6C0,
        DataPointer = 0xF6C8,
        StackTop = 0xF674
    };

    /// <summary>
    ///  Where the stack, and so string space's floor, starts.
    /// </summary>
    internal const int StackTop = 0xF674;

    /// <inheritdoc/>
    internal override int DefaultTypes => 0xF6CA;

    /// <inheritdoc/>
    internal override int ErrorLine => 0xF6B9;

    /// <inheritdoc/>
    internal override int ErrorFlag => 0xF6BB;

    /// <inheritdoc/>
    private protected override byte DefaultType => DoubleType;

    /// <inheritdoc/>
    private protected override (string Word, byte Token)[][] Words => s_letters;

    /// <summary>
    ///  Gets <c>INTERVAL</c> as a line holds it: it has no token, so it is <c>INT</c>, <c>ER</c> and <c>VAL</c>.
    /// </summary>
    internal static ReadOnlySpan<byte> Interval => s_interval;

    /// <inheritdoc/>
    private protected override ReadOnlySpan<byte> LineWords => s_lineWords;

    /// <inheritdoc/>
    private protected override ReadOnlySpan<(char Character, byte Token)> Operators => s_operators;

    /// <inheritdoc/>
    private protected override byte ElseToken => 0xA1;

    /// <inheritdoc/>
    private protected override byte ApostropheToken => 0xE6;

    /// <inheritdoc/>
    private protected override bool Basic80 => false;

    /// <inheritdoc/>
    private protected override bool DecimalNumbers => true;

    /// <inheritdoc/>
    private protected override bool SplitsLineNumbers => true;

    /// <inheritdoc/>
    private protected override bool ClearsZeros => true;

    /// <inheritdoc/>
    private protected override bool GraphicCharacters => true;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The ROM keeps the space after line number 0. It is dropped here as after the others, so that a listing, which
    ///   has a space after every number, can be typed again.
    ///  </para>
    /// </remarks>
    internal override string AfterLineNumber(string line, int index) =>
        index < line.Length && line[index] == ' ' ? line[(index + 1)..] : line[index..];

    /// <inheritdoc/>
    private protected override byte[] CrunchNumber(int[] line, ref int x) => MsxNumbers.Crunch(line, ref x);

    /// <inheritdoc/>
    private protected override byte[]? CrunchRadix(int[] line, ref int x)
    {
        int at = x + 1;
        while (At(line, at) is ' ' or '\t' or '\n') { at++; }
        int letter = Fold(At(line, at));
        if (letter is not ('H' or 'O')) { return null; }
        int radix = letter == 'H' ? 16 : 8;
        int value = 0;
        while (true)
        {
            int unit = Fold(At(line, ++at));
            int digit = unit is >= '0' and <= '9' ? unit - '0' : unit is >= 'A' and <= 'F' ? unit - 'A' + 10 : radix;
            if (digit >= radix) { break; }
            value = (value * radix) + digit;
            if (value > 0xFFFF) { throw new FormatException("Overflow: a constant is at most 16 bits."); }
        }

        x = at;
        return RadixConstant(radix == 16, value);
    }

    /// <inheritdoc/>
    private protected override bool CopyOperand(int[] line, ref int x, int token, CrunchOutput output)
    {
        if (token is not (CallToken or ShortCall)) { return false; }
        while (Fold(At(line, x)) is var unit and not 0 and not ':' and not '(')
        {
            // A graphic character is two, and is left out as the others past ASCII are.
            if (unit == 1) { x++; }
            else if (unit is ' ' or (>= '0' and < 0x80) or >= BasicText.Raw) { output.Add(unit, x); }
            x++;
        }

        return true;
    }

    /// <inheritdoc/>
    private protected override string Single(ReadOnlySpan<byte> bytes) => Listed(bytes, '!', isDouble: false);

    /// <inheritdoc/>
    private protected override string Double(ReadOnlySpan<byte> bytes) => Listed(bytes, '#', isDouble: true);

    // A number as LIST writes it, but with D for a double's exponent, where LIST has E and so makes a single of it when
    // the line is typed again.
    private static string Listed(ReadOnlySpan<byte> bytes, char indicator, bool isDouble) =>
        Typed(MsxNumbers.Format(bytes, isDouble ? 'D' : 'E') ?? "0", indicator, isDouble);
}
