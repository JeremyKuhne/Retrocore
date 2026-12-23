// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Basic;

/// <summary>
///  TI Extended BASIC, the TI-99/4A cartridge's, as it tokenizes, lists and keeps a program.
/// </summary>
/// <remarks>
///  <para>
///   Its tokens and its storage are TI BASIC's with more words, as TI planned the two to share them; the cartridge's
///   ROMs have what the documents don't say. A line can have more than one statement, with <c>::</c> between them, and
///   a remark after a <c>!</c>.
///  </para>
///  <para>
///   With the 32K memory expansion the program is in its upper 24K, from $FFE7 down, and the numeric variables' values
///   are below it; the strings stay in VDP RAM. BREAK's mark is on a line's number, not on its text's address, whose
///   high bit is set in that memory anyway. SAVE writes a program that fits in VDP RAM as TI BASIC does, with the
///   addresses it would have there.
///  </para>
/// </remarks>
internal sealed class TiExtendedBasicDialect : TiBasicDialect
{
    /// <summary>
    ///  The last token of a command, MERGE, which can't be in a line with a number.
    /// </summary>
    internal const byte LastExtendedCommand = 0x08;

    /// <summary>
    ///  The token of <c>IMAGE</c>.
    /// </summary>
    internal const byte ImageText = 0xA3;

    /// <summary>
    ///  The token of <c>ERROR</c>.
    /// </summary>
    internal const byte Error = 0xA5;

    /// <summary>
    ///  The token of <c>RUN</c>, which a line can have.
    /// </summary>
    internal const byte Run = 0xA9;

    /// <summary>
    ///  The token of <c>USING</c>.
    /// </summary>
    internal const byte Using = 0xED;

    /// <summary>
    ///  The last address of the 32K memory expansion's part that has the program, or 0 without one (2 bytes).
    /// </summary>
    internal const int ExpansionTop = 0x8384;

    /// <summary>
    ///  The address below the program, and below the variables' values once it runs, in the 32K memory expansion
    ///  (2 bytes).
    /// </summary>
    internal const int ExpansionFreeEnd = 0x8386;

    /// <summary>
    ///  The address of a statement's first token, set as each starts, one after THEN or ELSE too (2 bytes).
    /// </summary>
    internal const int StatementPointer = 0x831E;

    // Where CONTINUE goes on from, or 0, in VDP RAM.
    private const int ExtendedContinuePlace = 0x0386;

    // The value stack's start, $0958, with 320 bytes above it, and the expansion's first address with 64. The check
    // doesn't count a new text's length byte.
    private const int LowestInVideoMemory = 0x0958 + 0x0140 - 1;
    private const int LowestInExpansion = 0xA040 - 1;

    // The expansion's upper part
    private const int Expansion = 0xA000;

    // The input line's five rows of 28 characters, as the manual has it; edited lines can be longer.
    private const int LineCharacters = 140;

    // The words by their length, as the cartridge has them. The commands' tokens are below $80.
    private static readonly (string Word, byte Token)[] s_words =
    [
        ("!", 0x83), ("#", 0xFD), ("&", 0xB8), ("(", 0xB7), (")", 0xB6), ("*", 0xC3), ("+", 0xC1), (",", 0xB3),
        ("-", 0xC2), ("/", 0xC4), (":", 0xB5), (";", 0xB4), ("<", 0xBF), ("=", 0xBE), (">", 0xC0), ("^", 0xC5),
        ("::", 0x82), ("AT", 0xF0), ("GO", 0x85), ("IF", 0x84), ("ON", 0x9B), ("OR", 0xBA), ("PI", 0xDD),
        ("TO", 0xB1), ("ABS", 0xCB), ("ALL", 0xEC), ("AND", 0xBB), ("ASC", 0xDC), ("ATN", 0xCC), ("BYE", 0x03),
        ("CON", 0x01), ("COS", 0xCD), ("DEF", 0x89), ("DIM", 0x8A), ("END", 0x8B), ("EOF", 0xCA), ("EXP", 0xCE),
        ("FOR", 0x8C), ("INT", 0xCF), ("LEN", 0xD5), ("LET", 0x8D), ("LOG", 0xD0), ("MAX", 0xDF), ("MIN", 0xE0),
        ("NEW", 0x00), ("NOT", 0xBD), ("NUM", 0x04), ("OLD", 0x05), ("POS", 0xD9), ("REC", 0xDE), ("REM", 0x9A),
        ("RES", 0x06), ("RND", 0xD7), ("RUN", 0xA9), ("SGN", 0xD1), ("SIN", 0xD2), ("SQR", 0xD3), ("SUB", 0xA1),
        ("TAB", 0xFC), ("TAN", 0xD4), ("VAL", 0xDA), ("XOR", 0xBC), ("BASE", 0xF1), ("BEEP", 0xEE), ("CALL", 0x9D),
        ("CHR$", 0xD6), ("DATA", 0x93), ("ELSE", 0x81), ("GOTO", 0x86), ("LIST", 0x02), ("NEXT", 0x96),
        ("OPEN", 0x9F), ("READ", 0x97), ("RPT$", 0xE1), ("SAVE", 0x07), ("SEG$", 0xD8), ("SIZE", 0xEB),
        ("STEP", 0xB2), ("STOP", 0x98), ("STR$", 0xDB), ("THEN", 0xB0), ("BREAK", 0x8E), ("CLOSE", 0xA0),
        ("DIGIT", 0xE9), ("ERASE", 0xEF), ("ERROR", 0xA5), ("FIXED", 0xFA), ("GOSUB", 0x87), ("IMAGE", 0xA3),
        ("INPUT", 0x92), ("MERGE", 0x08), ("PRINT", 0x9C), ("TRACE", 0x90), ("USING", 0xED), ("ACCEPT", 0xA4),
        ("APPEND", 0xF9), ("DELETE", 0x99), ("LINPUT", 0xAA), ("NUMBER", 0x04), ("OPTION", 0x9E), ("OUTPUT", 0xF7),
        ("RETURN", 0x88), ("SUBEND", 0xA8), ("UALPHA", 0xEA), ("UPDATE", 0xF8), ("DISPLAY", 0xA2), ("NUMERIC", 0xE8),
        ("RESTORE", 0x94), ("SUBEXIT", 0xA7), ("UNBREAK", 0x8F), ("UNTRACE", 0x91), ("WARNING", 0xA6),
        ("CONTINUE", 0x01), ("INTERNAL", 0xF5), ("RELATIVE", 0xF4), ("VALIDATE", 0xFE), ("VARIABLE", 0xF3),
        ("PERMANENT", 0xFB), ("RANDOMIZE", 0x95), ("RESEQUENCE", 0x06), ("SEQUENTIAL", 0xF6)
    ];

    private TiExtendedBasicDialect() : base(s_words)
    {
    }

    /// <summary>
    ///  Gets TI Extended BASIC.
    /// </summary>
    internal static new TiExtendedBasicDialect Instance { get; } = new();

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Only the first byte says whether a program runs: the next has TRACE's, NUM's, ON BREAK's and the protection's
    ///   flags.
    ///  </para>
    /// </remarks>
    public override bool InDirectMode(IBasicMemory memory) => memory.Read(ProgramRuns) == 0;

    /// <summary>
    ///  Tests whether a stored statement has a CALL, which can be after THEN or ELSE.
    /// </summary>
    /// <param name="memory">The machine's memory.</param>
    /// <param name="address">The address of the statement's first token.</param>
    /// <returns>Whether there is one before the statement's end.</returns>
    internal static bool Calls(IBasicMemory memory, int address)
    {
        for (int at = address; at < address + byte.MaxValue; at++)
        {
            switch (memory.Read(at))
            {
                case Call:
                    return true;
                case 0 or Separator or TailRemark or Rem or Data or ImageText:
                    return false;
                case Quoted or Unquoted:
                    at += 1 + memory.Read(at + 1);
                    break;
                case LineNumber:
                    at += 2;
                    break;
            }
        }

        return false;
    }

    /// <summary>
    ///  Gets Extended BASIC's words and their tokens, the commands' too, by their length, as the cartridge has them.
    /// </summary>
    internal static new ReadOnlySpan<(string Word, byte Token)> Words => s_words;

    /// <inheritdoc/>
    public override string Name => "tiextendedbasic";

    /// <inheritdoc/>
    public override string DisplayName => "TI Extended BASIC";

    /// <inheritdoc/>
    public override IReadOnlyList<string> Aliases => ["tixb"];

    /// <inheritdoc/>
    public override BasicPointers Pointers { get; } = TiBasicDialect.Instance.Pointers with
    {
        ContinueText = ExtendedContinuePlace
    };

    /// <inheritdoc/>
    public override int InputLimit => LineCharacters;

    /// <inheritdoc/>
    internal override bool IsRemark(byte token) => token is TailRemark or ImageText || base.IsRemark(token);

    /// <summary>
    ///  Finds where a line's statements start in its tokens.
    /// </summary>
    /// <param name="line">The tokens, without the 0 that ends them.</param>
    /// <returns>The first token's index, and that after each <c>::</c>.</returns>
    internal static List<int> StatementOffsets(ReadOnlySpan<byte> line)
    {
        List<int> offsets = [0];
        int at = 0;
        while (at < line.Length)
        {
            switch (line[at++])
            {
                case Rem or TailRemark:
                    return offsets;
                case Quoted or Unquoted when at < line.Length:
                    at += 1 + line[at];
                    break;
                case LineNumber:
                    at += 2;
                    break;
                case Separator:
                    offsets.Add(at);
                    break;
            }
        }

        return offsets;
    }

    /// <inheritdoc/>
    private protected override byte[] CrunchLine(ReadOnlySpan<int> text, out int[] sources) =>
        TiExtendedBasicCruncher.Crunch(text, out sources);

    /// <inheritdoc/>
    private protected override byte[]? ListSource(ReadOnlySpan<byte> line, out bool blank)
    {
        blank = true;
        return TiExtendedBasicListing.List(line, source: true);
    }

    /// <inheritdoc/>
    private protected override int EntryNumber(int entry) => TextAddress(entry);

    /// <inheritdoc/>
    private protected override int EntryText(int entry) => entry;

    /// <inheritdoc/>
    private protected override int ProgramTop(IBasicMemory memory) =>
        BasicProgram.Word(memory, ExpansionTop) is not 0 and var top ? top : base.ProgramTop(memory);

    /// <inheritdoc/>
    private protected override int LowestStart(int top) => top < VideoMemory ? LowestInVideoMemory : LowestInExpansion;

    /// <inheritdoc/>
    private protected override bool InProgramMemory(int address) => address is < VideoMemory or > Expansion;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   SAVE's PROTECTED negates the word.
    ///  </para>
    /// </remarks>
    private protected override bool IsCheck(int check, int expected) =>
        check == expected || check == (ushort)-expected;

    /// <inheritdoc/>
    internal override void Clear(IBasicMemory memory)
    {
        int first = BasicProgram.Word(memory, FirstLine);
        int below = first == ProgramTop(memory) ? first : first - 1;
        int free = below;
        if (BasicProgram.Word(memory, ExpansionTop) != 0)
        {
            BasicProgram.WriteWord(memory, ExpansionFreeEnd, below);
            free = BasicProgram.Word(memory, MemoryTop);
        }

        BasicProgram.WriteWord(memory, FreeEnd, free);
        BasicProgram.WriteWord(memory, StringTop, free);
        BasicProgram.WriteWord(memory, ValueStackLimit, free);
        BasicProgram.WriteWord(memory, FirstSubprogram, 0);
        BasicProgram.WriteWord(memory, FirstFile, 0);
        BasicProgram.WriteWord(memory, SymbolTable, 0);
        memory.Write(OptionBase, 0);
        BasicProgram.WriteWord(memory, ExtendedContinuePlace, 0);
    }
}
