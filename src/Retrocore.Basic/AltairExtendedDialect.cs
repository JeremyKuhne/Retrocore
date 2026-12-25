// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Basic;

/// <summary>
///  Altair Extended BASIC and Disk Extended BASIC, 4.0 to 5.0, Microsoft's for the MITS Altair 8800.
/// </summary>
/// <remarks>
///  <para>
///   MBASIC grew from these: the tokens and the binary numbers are its own, and these crunch a line alike, but for the
///   number after a file's name in RUN, which 300-5-F takes as a number rather than a line's. A reserved word is found
///   anywhere, though, in <c>SCORE</c> too, and a name counts for its first two characters. Disk BASIC adds the words
///   for files to Extended BASIC's. A variable has Level II's layout.
///  </para>
///  <para>
///   The words, the types and the statements are those of MITS's 1977 <i>Altair BASIC Reference Manual</i>; the addresses
///   were read from the tapes and disks, and are checked by running them.
///  </para>
/// </remarks>
internal sealed class AltairExtendedDialect : MbasicDialect
{
    // The tokens only Disk BASIC has: the statements, and the functions by their number.
    private const byte FirstDiskStatement = 0xBC;
    private const byte LastDiskStatement = 0xCC;
    private const byte FirstDiskFunction = 0x2A;
    private const byte LastDiskFunction = 0x34;

    // Room for BASIC's own calls below the stack's top at the prompt, where nothing else is on it.
    private const int PromptStackRoom = 0x40;

    // Room for a running program's loops, GOSUBs and expressions.
    private const int RunningStackRoom = 0x100;

    // Extended BASIC's words by token from $80; an empty string is a token it does not use.
    private static readonly string[] s_extendedKeywords =
    [
        "", "END", "FOR", "NEXT", "DATA", "INPUT", "DIM", "READ", "LET", "GOTO", "RUN", "IF", "RESTORE", "GOSUB",
        "RETURN", "REM", "STOP", "PRINT", "CLEAR", "LIST", "NEW", "ON", "NULL", "WAIT", "DEF", "POKE", "CONT", "CSAVE",
        "CLOAD", "OUT", "LPRINT", "LLIST", "CONSOLE", "WIDTH", "ELSE", "TRON", "TROFF", "SWAP", "ERASE", "EDIT", "ERROR",
        "RESUME", "DELETE", "AUTO", "RENUM", "DEFSTR", "DEFINT", "DEFSNG", "DEFDBL", "LINE", "", "", "", "", "", "", "",
        "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "TO", "THEN", "TAB(", "STEP",
        "USR", "FN", "SPC(", "NOT", "ERL", "ERR", "STRING$", "USING", "INSTR", "'", "VARPTR", "", "", "", "", "", "", "",
        "", "", "", "", "", "", "", "", "", "", "", ">", "=", "<", "+", "-", "*", "/", "^", "AND", "OR", "XOR", "EQV",
        "IMP", "MOD", "\\", "", ""
    ];

    // The statements Disk BASIC adds, by token from $BC.
    private static readonly string[] s_diskKeywords =
    [
        "DSKO$", "UNLOAD", "MOUNT", "OPEN", "FIELD", "GET", "PUT", "CLOSE", "LOAD", "MERGE", "FILES", "NAME", "KILL",
        "LSET", "RSET", "SAVE", "DSKINI"
    ];

    // Extended BASIC's functions by their byte after $FF, from $80.
    private static readonly string[] s_extendedFunctions =
    [
        "", "LEFT$", "RIGHT$", "MID$", "SGN", "INT", "ABS", "SQR", "RND", "SIN", "LOG", "EXP", "COS", "TAN", "ATN",
        "FRE", "INP", "POS", "LEN", "STR$", "VAL", "ASC", "CHR$", "PEEK", "SPACE$", "OCT$", "HEX$", "LPOS", "CINT",
        "CSNG", "CDBL", "FIX"
    ];

    // The functions Disk BASIC adds, by their byte after $FF, from $AA.
    private static readonly string[] s_diskFunctions =
    [
        "DSKI$", "CVI", "CVS", "CVD", "DSKF", "EOF", "LOC", "LOF", "MKI$", "MKS$", "MKD$"
    ];

    // Disk BASIC's reserved word tables, in their order: each letter's words and their tokens, where one below $80 is a
    // function's. Extended BASIC's are these without the words of files. Disk BASIC 4.0 alone has no DSKINI.
    private static readonly (string Word, byte Token)[][] s_diskWords =
    [
        [("AND", 0xF7), ("ABS", 0x06), ("ATN", 0x0E), ("ASC", 0x15), ("AUTO", 0xAB)],
        [],
        [
            ("CONSOLE", 0xA0), ("CLOSE", 0xC3), ("CONT", 0x9A), ("CLEAR", 0x92), ("CLOAD", 0x9C), ("CSAVE", 0x9B),
            ("CINT", 0x1C), ("CSNG", 0x1D), ("CDBL", 0x1E), ("CVI", 0x2B), ("CVS", 0x2C), ("CVD", 0x2D), ("COS", 0x0C),
            ("CHR$", 0x16)
        ],
        [
            ("DATA", 0x84), ("DIM", 0x86), ("DEFSTR", 0xAD), ("DEFINT", 0xAE), ("DEFSNG", 0xAF), ("DEFDBL", 0xB0),
            ("DSKO$", 0xBC), ("DEF", 0x98), ("DELETE", 0xAA), ("DSKI$", 0x2A), ("DSKF", 0x2E), ("DSKINI", 0xCC)
        ],
        [
            ("END", 0x81), ("ELSE", 0xA2), ("ERASE", 0xA6), ("EDIT", 0xA7), ("ERROR", 0xA8), ("ERL", 0xD6),
            ("ERR", 0xD7), ("EXP", 0x0B), ("EOF", 0x2F), ("EQV", 0xFA)
        ],
        [("FOR", 0x82), ("FIELD", 0xC0), ("FILES", 0xC6), ("FN", 0xD3), ("FRE", 0x0F), ("FIX", 0x1F)],
        [("GOTO", 0x89), ("GO TO", 0x89), ("GOSUB", 0x8D), ("GET", 0xC1)],
        [("HEX$", 0x1A)],
        [("INPUT", 0x85), ("IF", 0x8B), ("INSTR", 0xDA), ("INT", 0x05), ("INP", 0x10), ("IMP", 0xFB)],
        [],
        [("KILL", 0xC8)],
        [
            ("LET", 0x88), ("LINE", 0xB1), ("LOAD", 0xC4), ("LSET", 0xC9), ("LPRINT", 0x9E), ("LIST", 0x93),
            ("LLIST", 0x9F), ("LPOS", 0x1B), ("LOG", 0x0A), ("LOC", 0x30), ("LEN", 0x12), ("LEFT$", 0x01), ("LOF", 0x31)
        ],
        [
            ("MOUNT", 0xBE), ("MERGE", 0xC5), ("MOD", 0xFC), ("MKI$", 0x32), ("MKS$", 0x33), ("MKD$", 0x34),
            ("MID$", 0x03)
        ],
        [("NEXT", 0x83), ("NULL", 0x96), ("NAME", 0xC7), ("NEW", 0x94), ("NOT", 0xD5)],
        [("OUT", 0x9D), ("ON", 0x95), ("OPEN", 0xBF), ("OR", 0xF8), ("OCT$", 0x19)],
        [("PUT", 0xC2), ("POKE", 0x99), ("PRINT", 0x91), ("POS", 0x11), ("PEEK", 0x17)],
        [],
        [
            ("READ", 0x87), ("RUN", 0x8A), ("RESTORE", 0x8C), ("RETURN", 0x8E), ("REM", 0x8F), ("RESUME", 0xA9),
            ("RSET", 0xCA), ("RIGHT$", 0x02), ("RND", 0x08), ("RENUM", 0xAC)
        ],
        [
            ("STOP", 0x90), ("SWAP", 0xA5), ("SAVE", 0xCB), ("SPC(", 0xD4), ("STEP", 0xD1), ("SGN", 0x04),
            ("SQR", 0x07), ("SIN", 0x09), ("STR$", 0x13), ("STRING$", 0xD8), ("SPACE$", 0x18)
        ],
        [("TRON", 0xA3), ("TROFF", 0xA4), ("TAB(", 0xD0), ("TO", 0xCE), ("THEN", 0xCF), ("TAN", 0x0D)],
        [("UNLOAD", 0xBD), ("USING", 0xD9), ("USR", 0xD2)],
        [("VAL", 0x14), ("VARPTR", 0xDC)],
        [("WIDTH", 0xA1), ("WAIT", 0x97)],
        [("XOR", 0xF9)],
        [],
        []
    ];

    private static readonly (string Word, byte Token)[][] s_extendedWords =
        [.. s_diskWords.Select(letter => letter.Where(entry => !IsDisk(entry.Token)).ToArray())];

    // Disk BASIC 4.0's.
    private static readonly (string Word, byte Token)[][] s_disk40Words =
        [.. s_diskWords.Select(letter => letter.Where(entry => entry.Token != LastDiskStatement).ToArray())];

    private static readonly string[] s_allKeywords =
    [
        .. s_extendedKeywords[..(FirstDiskStatement - FirstToken)],
        .. s_diskKeywords,
        .. s_extendedKeywords[(LastDiskStatement + 1 - FirstToken)..]
    ];

    private static readonly string[] s_disk40Keywords =
        [.. s_allKeywords.Select(word => word == "DSKINI" ? "" : word)];

    private static readonly string[] s_allFunctions =
    [
        .. s_extendedFunctions,
        .. Enumerable.Repeat("", FirstDiskFunction - s_extendedFunctions.Length),
        .. s_diskFunctions
    ];

    // The words a line number follows: MBASIC's but for RESTORE and RETURN, which take none here.
    private static readonly byte[] s_lineWords =
        [0xAB, 0xAC, 0xAA, 0xA7, 0xA9, 0xD6, 0xA2, 0x8A, 0x93, 0x9F, 0x89, 0xCF, 0x8D];

    private AltairExtendedDialect(
        bool disk,
        string version,
        int loadAddress,
        int program,
        int variables,
        int temporaries,
        int defaultTypes)
    {
        Disk = disk;
        Version = version;
        DefaultLoadAddress = loadAddress;
        Temporaries = temporaries;
        DefaultTypes = defaultTypes;
        Pointers = new BasicPointers
        {
            ProgramStart = program,
            Variables = variables,
            Arrays = variables + 2,
            FreeStart = variables + 4,
            StringBottom = temporaries + 0x23,
            MemoryTop = temporaries - 2,
            CurrentLine = program - 2,
            ContinueText = variables - 2,
            DataPointer = variables + 6,
            StackTop = program - 4
        };
    }

    /// <summary>
    ///  Gets Extended BASIC 4.0, of 1977.
    /// </summary>
    internal static AltairExtendedDialect Extended40 { get; } =
        new(disk: false, "4.0", 0x38DC, program: 0x04BF, variables: 0x075B, temporaries: 0x0715, defaultTypes: 0x0763);

    /// <summary>
    ///  Gets Extended BASIC 4.1, of 1977.
    /// </summary>
    internal static AltairExtendedDialect Extended41 { get; } =
        new(disk: false, "4.1", 0x397C, program: 0x04C5, variables: 0x0761, temporaries: 0x071B, defaultTypes: 0x0769);

    /// <summary>
    ///  Gets Disk Extended BASIC 4.0, of 1976.
    /// </summary>
    internal static AltairExtendedDialect Disk40 { get; } =
        new(disk: true, "4.0", 0x4D87, program: 0x06DB, variables: 0x0AD8, temporaries: 0x0A92, defaultTypes: 0x0AE0);

    /// <summary>
    ///  Gets Disk Extended BASIC 4.1, of 1977.
    /// </summary>
    internal static AltairExtendedDialect Disk41 { get; } =
        new(disk: true, "4.1", 0x4EE1, program: 0x06E9, variables: 0x0AE4, temporaries: 0x0A9E, defaultTypes: 0x0AEC);

    /// <summary>
    ///  Gets Disk Extended BASIC 5.0, of 1978.
    /// </summary>
    internal static AltairExtendedDialect Disk50 { get; } =
        new(disk: true, "5.0", 0x570A, program: 0x0700, variables: 0x0C22, temporaries: 0x0BDD, defaultTypes: 0x0C2D);

    /// <summary>
    ///  Gets Disk Extended BASIC 300-5-C, of November 1978.
    /// </summary>
    internal static AltairExtendedDialect Disk300C { get; } =
        new(disk: true, "300-5-C", 0x5587, program: 0x06FC, variables: 0x0C1E, temporaries: 0x0BD9, defaultTypes: 0x0C26);

    /// <summary>
    ///  Gets Disk Extended BASIC 300-5-F, of May 1979.
    /// </summary>
    internal static AltairExtendedDialect Disk300F { get; } =
        new(disk: true, "300-5-F", 0x5892, program: 0x0736, variables: 0x0C56, temporaries: 0x0C11, defaultTypes: 0x0C5E);

    /// <summary>
    ///  Gets whether this is Disk BASIC, which has the words for files, rather than Extended BASIC.
    /// </summary>
    internal bool Disk { get; }

    /// <summary>
    ///  Gets the release's version, as BASIC prints it.
    /// </summary>
    internal string Version { get; }

    /// <summary>
    ///  Gets the last error code there is a message for; past it BASIC prints UNPRINTABLE ERROR.
    /// </summary>
    internal int LastError => !Disk ? 23 : OfDisk4 ? 69 : 70;

    /// <summary>
    ///  Gets where TEMPPT, the pointer to the first free string temporary, is, with the temporaries after it.
    /// </summary>
    internal int Temporaries { get; }

    /// <inheritdoc/>
    internal override int DefaultTypes { get; }

    /// <summary>
    ///  Gets where SAVTXT, the text pointer <c>NEWSTT</c> keeps for CONT and RESUME, is.
    /// </summary>
    internal int SavedText => Pointers.Variables - 0x13;

    /// <summary>
    ///  Gets where SAVSTK, the stack pointer <c>NEWSTT</c> keeps for an error to go back to, is.
    /// </summary>
    internal int SavedStack => Pointers.Variables - 0x11;

    /// <inheritdoc/>
    internal override int ErrorLine => Pointers.Variables - 9;

    /// <inheritdoc/>
    internal override int ErrorFlag => Pointers.Variables - 7;

    /// <summary>
    ///  Gets where SUBFLG, whether names may have subscripts now, is.
    /// </summary>
    internal int SubscriptFlag => Temporaries + 0x29;

    /// <inheritdoc/>
    public override string Name => Disk ? "altairdisk" : "altairextended";

    /// <inheritdoc/>
    public override string DisplayName => Disk ? "Altair Disk Extended BASIC" : "Altair Extended BASIC";

    /// <inheritdoc/>
    public override IReadOnlyList<string> Keywords =>
        !Disk ? s_extendedKeywords : this == Disk40 ? s_disk40Keywords : s_allKeywords;

    /// <inheritdoc/>
    public override IReadOnlyList<string> Functions => Disk ? s_allFunctions : s_extendedFunctions;

    /// <inheritdoc/>
    public override int InputLimit => 254;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   With every function kept, and in Disk BASIC with the drives and files its first questions give for a Return.
    ///  </para>
    /// </remarks>
    public override int DefaultLoadAddress { get; }

    /// <inheritdoc/>
    public override BasicPointers Pointers { get; }

    /// <inheritdoc/>
    private protected override (string Word, byte Token)[][] Words =>
        !Disk ? s_extendedWords : this == Disk40 ? s_disk40Words : s_diskWords;

    /// <inheritdoc/>
    private protected override ReadOnlySpan<byte> LineWords => s_lineWords;

    /// <inheritdoc/>
    private protected override bool RunNeedsDigit => this == Disk300F;

    /// <inheritdoc/>
    private protected override bool Basic80 => false;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The stack grows down toward the program, from string space.
    ///  </para>
    /// </remarks>
    internal override int WriteLimit(IBasicMemory memory) => StackTopOf(memory) - PromptStackRoom;

    /// <inheritdoc/>
    internal override int VariableLimit(IBasicMemory memory) => StackTopOf(memory) - RunningStackRoom;

    /// <inheritdoc/>
    internal override int StringFloorOf(IBasicMemory memory) => StackTopOf(memory);

    // Disk BASIC 4.0 or 4.1.
    private bool OfDisk4 => Version[0] == '4';

    private static bool IsDisk(byte token) =>
        token is (>= FirstDiskStatement and <= LastDiskStatement) or (>= FirstDiskFunction and <= LastDiskFunction);

    private int StackTopOf(IBasicMemory memory) =>
        BasicProgram.Word(memory, Pointers.StackTop ?? throw new InvalidOperationException("Altair BASIC has a stack top."));
}
