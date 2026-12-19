// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;

namespace Retrocore.Basic;

/// <summary>
///  Commodore BASIC for the PET, the VIC-20, the 64 and the 128: BASIC 1, the 2001's first ROMs; BASIC 2, the 2001-N's
///  and the upgrade ROMs, and the VIC-20's and the 64's; BASIC 4, the 4000 series', with its disk commands; and BASIC
///  7.0, the 128's. All derive from Microsoft's 6502 BASIC; all but BASIC 7.0 use the shared native interpreter or the
///  corresponding <c>m6502.asm</c> MACRO-10 overlay.
/// </summary>
/// <remarks>
///  <para>
///   The tokenizer is the ROM's <c>CRUNCH</c>. Spaces are kept as typed; reserved words are found anywhere, so
///   <c>SCORE</c> is <c>SC</c>, <c>OR</c>, <c>E</c>; <c>?</c> is <c>PRINT</c>; and DATA, REM and strings are stored as
///   typed. BASIC 1 skips spaces inside reserved words, so <c>GO TO</c> is <c>GOTO</c> and <c>S TO P</c> is
///   <c>STOP</c>; BASIC 2 does not, and has <c>GO</c> as a word of its own, so <c>GO TO</c> is <c>GO</c>, a space and
///   <c>TO</c>. BASIC 4 tokenizes as BASIC 2 does, with fifteen disk commands after <c>GO</c>, from <c>CONCAT</c>
///   (<c>$CC</c>) to <c>DIRECTORY</c> (<c>$DA</c>); its <c>DS</c> and <c>DS$</c> are variables, not words.
///  </para>
///  <para>
///   BASIC 7.0 keeps BASIC 2's words and gives <c>$CC</c> to <c>$FD</c> its own, from <c>RGR</c> to <c>WHILE</c>, and
///   stores the rest as two bytes: <c>$CE</c> and a function's token, from <c>POT</c> (<c>$02</c>) to
///   <c>POINTER</c> (<c>$0A</c>), and <c>$FE</c> and a statement's, from <c>BANK</c> (<c>$02</c>) to <c>SLOW</c>
///   (<c>$26</c>). Its <c>CRUNCH</c> searches the <c>$FE</c> statements first, then the <c>$CE</c> functions, then the
///   one-byte words, so <c>DOPEN</c> is one word, not <c>DO</c> and <c>PEN</c>. It also has <c>ER</c> and
///   <c>EL</c>, the last error's number and line, as variables.
///  </para>
///  <para>
///   The text is PETSCII. The keyboard types unshifted letters as uppercase ASCII, which is all <c>CRUNCH</c> takes
///   as reserved words, so lowercase letters outside strings, DATA and REM become uppercase; inside them they are
///   stored as typed. Cursor and screen codes, reverse video, graphics characters and pi (<c>$FF</c>) are written as
///   escapes, such as <c>{$93}</c> for clear screen.
///  </para>
///  <para>
///   Programs start at <c>$0401</c> on the PET; on the VIC-20 where its RAM puts them, <c>$1001</c> unexpanded, and
///   its page-zero pointers are three bytes above BASIC 2's; on the 128 at <c>$1C01</c> in RAM bank 0, with the
///   variables, arrays and strings in bank 1 from <c>$0400</c>. Variables are laid out as AppleSoft's are: two name
///   characters whose high bits give the type, and five-byte floats, two-byte integers high byte first, and three-byte
///   string descriptors.
///  </para>
/// </remarks>
internal sealed class PetBasicDialect : BasicDialect
{
    private const byte PrintToken = 0x99;

    // BASIC 2's words: BASIC 1's and GO.
    private const int Basic2Words = 76;

    // The reserved words in token order from $80: BASIC 1's, then GO, which BASIC 2 adds, then BASIC 4's disk
    // commands.
    private static readonly string[] s_keywords =
    [
        "END", "FOR", "NEXT", "DATA", "INPUT#", "INPUT", "DIM", "READ", "LET", "GOTO", "RUN", "IF", "RESTORE", "GOSUB",
        "RETURN", "REM", "STOP", "ON", "WAIT", "LOAD", "SAVE", "VERIFY", "DEF", "POKE", "PRINT#", "PRINT", "CONT",
        "LIST", "CLR", "CMD", "SYS", "OPEN", "CLOSE", "GET", "NEW", "TAB(", "TO", "FN", "SPC(", "THEN", "NOT", "STEP",
        "+", "-", "*", "/", "^", "AND", "OR", ">", "=", "<", "SGN", "INT", "ABS", "USR", "FRE", "POS", "SQR", "RND",
        "LOG", "EXP", "COS", "SIN", "TAN", "ATN", "PEEK", "LEN", "STR$", "VAL", "ASC", "CHR$", "LEFT$", "RIGHT$",
        "MID$", "GO", "CONCAT", "DOPEN", "DCLOSE", "RECORD", "HEADER", "COLLECT", "BACKUP", "COPY", "APPEND", "DSAVE",
        "DLOAD", "CATALOG", "RENAME", "SCRATCH", "DIRECTORY"
    ];

    // BASIC 7.0's words from $CC, after BASIC 2's (the one-byte list's $CC to $FD); $CE, which starts a function's two
    // bytes, has no word.
    private static readonly string[] s_basic7Words =
    [
        "RGR", "RCLR", "", "JOY", "RDOT", "DEC", "HEX$", "ERR$", "INSTR", "ELSE", "RESUME", "TRAP", "TRON", "TROFF",
        "SOUND", "VOL", "AUTO", "PUDEF", "GRAPHIC", "PAINT", "CHAR", "BOX", "CIRCLE", "GSHAPE", "SSHAPE", "DRAW",
        "LOCATE", "COLOR", "SCNCLR", "SCALE", "HELP", "DO", "LOOP", "EXIT", "DIRECTORY", "DSAVE", "DLOAD", "HEADER",
        "SCRATCH", "COLLECT", "COPY", "RENAME", "BACKUP", "DELETE", "RENUMBER", "KEY", "MONITOR", "USING", "UNTIL",
        "WHILE"
    ];

    // BASIC 7.0's $FE statements from $02. The ROM's list holds a lone shifted space at $20 and $22, the codes of a
    // space and a quote, which no typed line can match, so those have no word.
    private static readonly string[] s_basic7Statements =
    [
        "BANK", "FILTER", "PLAY", "TEMPO", "MOVSPR", "SPRITE", "SPRCOLOR", "RREG", "ENVELOPE", "SLEEP", "CATALOG",
        "DOPEN", "APPEND", "DCLOSE", "BSAVE", "BLOAD", "RECORD", "CONCAT", "DVERIFY", "DCLEAR", "SPRSAV", "COLLISION",
        "BEGIN", "BEND", "WINDOW", "BOOT", "WIDTH", "SPRDEF", "QUIT", "STASH", "", "FETCH", "", "SWAP", "OFF", "FAST",
        "SLOW"
    ];

    // BASIC 7.0's $CE functions from $02.
    private static readonly string[] s_basic7Functions =
    [
        "POT", "BUMP", "PEN", "RSPPOS", "RSPRITE", "RSPCOLOR", "XOR", "RWINDOW", "POINTER"
    ];

    // The name the PET gave the dialect before the VIC-20 shared it, which files and pragmas may still use.
    private static readonly string[] s_aliases = ["petbasic"];

    // BASIC 1 keeps its input buffer, BUF, in page zero ahead of its pointers.
    private static readonly BasicPointers s_basic1Pointers = new()
    {
        ProgramStart = 0x7A,
        Variables = 0x7C,
        Arrays = 0x7E,
        FreeStart = 0x80,
        StringBottom = 0x82,
        MemoryTop = 0x86,
        CurrentLine = 0x88,
        ContinueText = 0x8C,
        DataPointer = 0x90
    };

    // BASIC 2 and 4 keep BUF at $0200.
    private static readonly BasicPointers s_basic2Pointers = new()
    {
        ProgramStart = 0x28,
        Variables = 0x2A,
        Arrays = 0x2C,
        FreeStart = 0x2E,
        StringBottom = 0x30,
        MemoryTop = 0x34,
        CurrentLine = 0x36,
        ContinueText = 0x3A,
        DataPointer = 0x3E
    };

    // The VIC-20's and the 64's BASIC 2 keep the same pointers three bytes higher, after their kernal's page zero.
    private static readonly BasicPointers s_vic20Pointers = new()
    {
        ProgramStart = 0x2B,
        Variables = 0x2D,
        Arrays = 0x2F,
        FreeStart = 0x31,
        StringBottom = 0x33,
        MemoryTop = 0x37,
        CurrentLine = 0x39,
        ContinueText = 0x3D,
        DataPointer = 0x41
    };

    // BASIC 7.0's pointers, in bank 0's page zero, but for OLDTXT and TEXT_TOP, the program's end, after its
    // kernal's and editor's pages. VARTAB is where bank 1's variables start, not the program's end.
    private static readonly BasicPointers s_basic7Pointers = new()
    {
        ProgramStart = 0x2D,
        Variables = 0x2F,
        Arrays = 0x31,
        FreeStart = 0x33,
        StringBottom = 0x35,
        MemoryTop = 0x39,
        CurrentLine = 0x3B,
        ContinueText = 0x1202,
        DataPointer = 0x43,
        ProgramEnd = Basic7TextTop
    };

    // BASIC 7.0's TEXT_TOP, the program's end in bank 0, and MAX_MEM_0, the top of the room for it.
    private const int Basic7TextTop = 0x1210;
    private const int Basic7MaximumText = 0x1212;

    // BASIC 7.0's TRAPNO (its high byte $FF: no TRAP), ERRNUM and ERRLIN, and TOS, the top of its own stack for FOR,
    // GOSUB and DO, which is empty at STKBOT.
    private const int Basic7TrapLine = 0x120B;
    private const int Basic7ErrorNumber = 0x1208;
    private const int Basic7ErrorLine = 0x1209;
    private const int Basic7StackTop = 0x7D;

    /// <summary>
    ///  BASIC 7.0's STKBOT, where TOS stands while its stack for FOR, GOSUB and DO is empty.
    /// </summary>
    internal const int Basic7StackBottom = 0x09FF;

    /// <summary>
    ///  The token a DO entry on BASIC 7.0's stack starts with, DO's.
    /// </summary>
    internal const byte Basic7DoToken = 0xEB;

    /// <summary>
    ///  The bytes of a DO entry on BASIC 7.0's stack: the token, the line and the text pointer.
    /// </summary>
    internal const int Basic7DoSize = 5;

    private const byte FunctionPrefixByte = 0xCE;
    private const byte StatementPrefixByte = 0xFE;
    private const int FirstPrefixedToken = 0x02;

    private readonly string[] _keywords;
    private readonly bool _spacesInWords;

    private PetBasicDialect(int version, bool vic20 = false, bool c64 = false)
    {
        IsVic20 = vic20;
        IsC64 = c64;
        Version = version;
        _spacesInWords = version == 1;
        _keywords = version switch
        {
            1 => s_keywords[..(Basic2Words - 1)],
            2 => s_keywords[..Basic2Words],
            7 => [.. s_keywords[..Basic2Words], .. s_basic7Words],
            _ => s_keywords
        };

        string machine = vic20 ? "VIC-20" : c64 ? "64" : "PET";
        DisplayName = version == 7 ? "Commodore BASIC 7.0 (128)" : $"Commodore BASIC {version} ({machine})";
        Pointers = version switch
        {
            7 => s_basic7Pointers,
            _ when vic20 || c64 => s_vic20Pointers,
            1 => s_basic1Pointers,
            _ => s_basic2Pointers
        };
    }

    /// <summary>
    ///  Gets BASIC 1, the PET 2001's first ROMs.
    /// </summary>
    internal static PetBasicDialect Basic1 { get; } = new(version: 1);

    /// <summary>
    ///  Gets BASIC 2, the 2001-N's ROMs and the 2001's upgrade.
    /// </summary>
    internal static PetBasicDialect Basic2 { get; } = new(version: 2);

    /// <summary>
    ///  Gets BASIC 4, the 4000 series' ROMs.
    /// </summary>
    internal static PetBasicDialect Basic4 { get; } = new(version: 4);

    /// <summary>
    ///  Gets the VIC-20's BASIC 2, whose words and tokens are the PET's BASIC 2's, its page zero moved.
    /// </summary>
    internal static PetBasicDialect Vic20 { get; } = new(version: 2, vic20: true);

    /// <summary>
    ///  Gets the 64's BASIC 2, the VIC-20's moved to <c>$A000</c>, with the same words, tokens and page zero.
    /// </summary>
    internal static PetBasicDialect C64 { get; } = new(version: 2, c64: true);

    /// <summary>
    ///  Gets the 128's BASIC 7.0.
    /// </summary>
    internal static PetBasicDialect C128 { get; } = new(version: 7);

    private bool IsBasic7 => Version == 7;

    /// <summary>
    ///  Gets whether this is the VIC-20's BASIC rather than a PET's.
    /// </summary>
    internal bool IsVic20 { get; }

    /// <summary>
    ///  Gets whether this is the 64's BASIC.
    /// </summary>
    internal bool IsC64 { get; }

    /// <summary>
    ///  Gets the version: 1, 2, 4 or 7.
    /// </summary>
    internal int Version { get; }

    /// <summary>
    ///  Gets whether each string in string space ends with two link bytes, as BASIC 4's and 7.0's garbage collectors
    ///  need: a pointer back to its descriptor, or for garbage its length and 255.
    /// </summary>
    internal bool LinksStrings => Version >= 4;

    /// <summary>
    ///  Gets whether a name is one the ROM answers itself rather than from the variable table: <c>ST</c>, the I/O
    ///  status, and <c>TI</c> and <c>TI$</c>, the jiffy clock; on BASIC 4 and 7.0 <c>DS</c> and <c>DS$</c>, the disk
    ///  status; and on BASIC 7.0 <c>ER</c> and <c>EL</c>, the last error's number and line. BASIC keeps a name's
    ///  first two letters, so <c>STATUS</c> is <c>ST</c>.
    /// </summary>
    /// <param name="name">The name, with its type suffix.</param>
    /// <returns>Whether it is reserved.</returns>
    internal bool IsReservedVariable(string name)
    {
        bool text = name.EndsWith('$');
        string letters = name.TrimEnd('$', '%').ToUpperInvariant();
        if (name.EndsWith('%') || letters.Length < 2) { return false; }
        return letters[..2] switch
        {
            "ST" => !text,
            "TI" => true,
            "DS" => Version >= 4,
            "ER" or "EL" => IsBasic7 && !text,
            _ => false
        };
    }

    /// <summary>
    ///  Gets the address of <c>DSDESC</c>, the disk status string <c>DS$</c>'s descriptor: its length, then where it
    ///  is. BASIC 4's is in page zero at <c>$0D</c>, BASIC 7.0's at <c>$7A</c>.
    /// </summary>
    internal int DiskStatusDescriptor => IsBasic7 ? 0x7A : 0x0D;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   BASIC 4's and 7.0's <c>CLEARC</c> also forget the disk status, whose string was in the space it frees. BASIC
    ///   7.0's turns TRAP off, forgets the last error and empties its own stack. It also restores the PRINT USING
    ///   characters from <c>PUDEFS</c>, which this does not.
    ///  </para>
    /// </remarks>
    internal override void Clear(IBasicMemory memory)
    {
        base.Clear(memory);
        if (LinksStrings) { memory.Write(DiskStatusDescriptor, 0); }
        if (!IsBasic7) { return; }
        memory.Write(Basic7TrapLine + 1, 0xFF);
        memory.Write(Basic7ErrorNumber, 0xFF);
        BasicProgram.WriteWord(memory, Basic7ErrorLine, 0xFFFF);
        BasicProgram.WriteWord(memory, Basic7StackTop, Basic7StackBottom);
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   BASIC 7.0's program ends at <c>TEXT_TOP</c>, at most <c>MAX_MEM_0</c>; its variables are in another bank.
    ///  </para>
    /// </remarks>
    internal override int WriteLimit(IBasicMemory memory) =>
        IsBasic7 ? BasicProgram.Word(memory, Basic7MaximumText) : base.WriteLimit(memory);

    /// <inheritdoc/>
    internal override (int Start, int End) ProgramBounds(IBasicMemory memory) => IsBasic7
        ? (BasicProgram.Word(memory, Pointers.ProgramStart), BasicProgram.Word(memory, Basic7TextTop))
        : base.ProgramBounds(memory);

    /// <inheritdoc/>
    internal override bool VariablesFollowProgram => !IsBasic7;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   BASIC 7.0's are in bank 1, its page zero in the common RAM both banks share.
    ///  </para>
    /// </remarks>
    internal override IBasicMemory VariableMemory(IBasicMemory memory) => IsBasic7 ? new BankMemory(memory, 1) : memory;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Commodore BASIC, which every version of it is: the PET's, the VIC-20's and the 64's; the 128's BASIC 7.0, whose
    ///   tokens from <c>$CC</c> differ from BASIC 4's, is <c>basic7</c>.
    ///  </para>
    /// </remarks>
    public override string Name => IsBasic7 ? "basic7" : "cbmbasic";

    /// <inheritdoc/>
    public override IReadOnlyList<string> Aliases => IsBasic7 ? [] : s_aliases;

    /// <inheritdoc/>
    public override string DisplayName { get; }

    /// <inheritdoc/>
    public override IReadOnlyList<string> Keywords => _keywords;

    /// <inheritdoc/>
    public override int MaximumLineNumber => 63999;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   BASIC's RAM starts at <c>$0400</c>, whose zero comes before the first line. On the VIC-20 the unexpanded
    ///   machine's starts at <c>$1000</c>; its BASIC reads where from <c>TXTTAB</c>, which the RAM decides. On the 64
    ///   it starts at <c>$0800</c>, above the screen; on the 128 at <c>$1C00</c>, above the screens and BASIC's own
    ///   pages, until GRAPHIC moves it above the bitmap.
    ///  </para>
    /// </remarks>
    public override int DefaultLoadAddress => IsBasic7 ? 0x1C01 : IsVic20 ? 0x1001 : IsC64 ? 0x0801 : 0x0401;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   BASIC 1 keeps its input buffer in page zero, so its pointers are higher there than BASIC 2's and 4's; the
    ///   VIC-20's and the 64's are three bytes above BASIC 2's.
    ///  </para>
    /// </remarks>
    public override BasicPointers Pointers { get; }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The screen editor's logical line: two rows of 40 columns, as on the 64, or on the VIC-20 four rows of 22; on
    ///   the 128 its input buffer's 160 characters, two rows of the 80-column screen.
    ///  </para>
    /// </remarks>
    public override int InputLimit => IsBasic7 ? 160 : IsVic20 ? 88 : 80;

    /// <inheritdoc/>
    internal override byte RemToken => 0x8F;

    /// <inheritdoc/>
    internal override byte DataToken => 0x83;

    /// <inheritdoc/>
    internal override bool ListingSpaces => false;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   BASIC marks direct mode with <c>$FF</c> in the line number's high byte alone.
    ///  </para>
    /// </remarks>
    public override bool InDirectMode(IBasicMemory memory) => memory.Read(Pointers.CurrentLine + 1) == 0xFF;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The line number is read with <c>CHRGET</c>, which skips the spaces after it.
    ///  </para>
    /// </remarks>
    internal override string AfterLineNumber(string line, int index) => line[index..].TrimStart(' ');

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   BASIC 7.0's <c>CRUNCH</c> also searches at a semicolon, where BASIC 2's does not; no word starts with one,
    ///   so both store it as typed, and this tells them apart nowhere.
    ///  </para>
    /// </remarks>
    internal override bool StartsSearch(byte value) => value is not (byte)' ' and not (byte)'"' and (< (byte)'0' or >= (byte)'<');

    /// <inheritdoc/>
    internal override bool IsPrefix(byte value) => IsBasic7 && value is FunctionPrefixByte or StatementPrefixByte;

    /// <inheritdoc/>
    public override string? Word(int token)
    {
        if (!IsBasic7 || token <= 0xFF) { return base.Word(token); }
        string[]? list = (token >> 8) switch
        {
            FunctionPrefixByte => s_basic7Functions,
            StatementPrefixByte => s_basic7Statements,
            _ => null
        };

        int index = (token & 0xFF) - FirstPrefixedToken;
        return list is not null && index >= 0 && index < list.Length && list[index].Length > 0 ? list[index] : null;
    }

    /// <inheritdoc/>
    public override IEnumerable<string> AllKeywords => IsBasic7
        ? Keywords.Concat(s_basic7Functions).Concat(s_basic7Statements).Where(word => word.Length > 0)
        : base.AllKeywords;

    /// <summary>
    ///  Gets the reserved words in the order <c>CRUNCH</c> searches them, each with the bytes it stores: the one-byte
    ///  words in token order, after BASIC 7.0's <c>$FE</c> statements and <c>$CE</c> functions.
    /// </summary>
    internal IEnumerable<(string Word, int Token)> SearchOrder
    {
        get
        {
            if (IsBasic7)
            {
                for (int index = 0; index < s_basic7Statements.Length; index++)
                {
                    yield return (s_basic7Statements[index], (StatementPrefixByte << 8) | (FirstPrefixedToken + index));
                }

                for (int index = 0; index < s_basic7Functions.Length; index++)
                {
                    yield return (s_basic7Functions[index], (FunctionPrefixByte << 8) | (FirstPrefixedToken + index));
                }
            }

            for (int index = 0; index < _keywords.Length; index++)
            {
                yield return (_keywords[index], FirstToken + index);
            }
        }
    }

    /// <inheritdoc/>
    internal override bool ExpandSpecial(ReadOnlySpan<byte> line, ref int index, StringBuilder builder, out bool startsRemark)
    {
        startsRemark = false;
        if (!IsPrefix(line[index]) || index + 1 >= line.Length || Word((line[index] << 8) | line[index + 1]) is not { } word)
        {
            return false;
        }

        builder.Append(word);
        index++;
        return true;
    }

    /// <inheritdoc/>
    internal override void AppendKeyword(StringBuilder builder, string keyword, out bool spaceAfter)
    {
        builder.Append(keyword);
        spaceAfter = false;
    }

    /// <inheritdoc/>
    internal override CrunchOutput Crunch(ReadOnlySpan<int> text)
    {
        CrunchOutput output = new(text.Length + 1);
        int x = 0;
        bool data = false;
        while (true)
        {
            int unit = At(text, x);
            if (unit >= BasicText.Raw)
            {
                output.Add(unit, x);
                x++;
                continue;
            }

            // The zero that ends the line is not part of its statements.
            if (unit == 0) { break; }

            // KLOOP: spaces are stored; lowercase is made uppercase except in DATA.
            int character = data ? unit : FoldLetter(unit);
            int stored;
            int at = x;
            if (character == ' ')
            {
                stored = character;
            }
            else if (character == '"')
            {
                // STRNG: copy up to the closing quote, which STUFFH stores.
                output.Add(character, x);
                x++;
                if (!CopyLiteral(text, ref x, output, '"')) { break; }
                stored = '"';
                at = x;
            }
            else if (data)
            {
                stored = character;
            }
            else if (character == '?')
            {
                stored = PrintToken;
            }
            else if (character is >= '0' and < '<')
            {
                stored = character;
            }
            else
            {
                stored = Search(text, ref x);
            }

            // BASIC 7.0's two-byte words: the prefix, then the token, which is none of the bytes checked below.
            if (stored > 0xFF)
            {
                output.Add(stored >> 8, at);
                output.Add(stored & 0xFF, at);
                x++;
                continue;
            }

            // STUFFH.
            output.Add(stored, at);
            x++;
            if (stored == ':')
            {
                data = false;
            }
            else if (stored == DataToken)
            {
                data = true;
            }

            if (stored == RemToken)
            {
                CopyLiteral(text, ref x, output, endChar: 0);
                break;
            }
        }

        return output;
    }

    // Only the letters a-z become uppercase; the other characters from $60 up are PETSCII graphics.
    private static int FoldLetter(int unit) => unit is >= 'a' and <= 'z' ? unit & 0x5F : unit;

    // STR1: copies typed characters unchanged up to the end character, leaving x on it. Returns false at the end of
    // the line.
    private static bool CopyLiteral(ReadOnlySpan<int> text, ref int x, CrunchOutput output, int endChar)
    {
        while (true)
        {
            int unit = At(text, x);
            if (unit == 0) { return false; }
            if (unit == endChar) { return true; }
            output.Add(unit, x);
            x++;
        }
    }

    // MUSTCR (BASIC 7.0's RESER on each list): the reserved word search, each word in SearchOrder; the first the text
    // starts with. Leaves x on the last character used and returns what to store: a byte, or BASIC 7.0's prefix and
    // token.
    private int Search(ReadOnlySpan<int> text, ref int x)
    {
        int start = x;
        foreach ((string keyword, int token) in SearchOrder)
        {
            if (keyword.Length == 0) { continue; }
            int at = start;
            bool matched = true;
            for (int index = 0; index < keyword.Length; index++)
            {
                if (index > 0) { at++; }

                // RESCON: BASIC 1 skips spaces inside a reserved word.
                while (_spacesInWords && At(text, at) == ' ') { at++; }
                int unit = At(text, at);
                if (unit >= BasicText.Raw || FoldLetter(unit) != keyword[index])
                {
                    matched = false;
                    break;
                }
            }

            if (matched)
            {
                x = at;
                return token;
            }
        }

        // Not a reserved word: the character itself.
        x = start;
        return FoldLetter(At(text, start));
    }
}
