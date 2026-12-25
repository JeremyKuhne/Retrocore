// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;

namespace Retrocore.Basic;

/// <summary>
///  Altair BASIC, Microsoft's first, in its 4K and 8K versions for the MITS Altair 8800.
/// </summary>
/// <remarks>
///  <para>
///   Each release puts its pointers elsewhere, and crunches a line its own way, so 3.2 and 4.0 are instances of their
///   own under one name: a program's tokens are the same in both. The 1975 <i>Altair BASIC Reference Manual</i> gives
///   the words, the names, and the six bytes a variable takes; the addresses and the order of the bytes were read from
///   MITS's tapes, and are checked by running them.
///  </para>
///  <para>
///   Spaces are kept as typed, but those after the line number are dropped. 3.2, and 4K BASIC 4.0, take a reserved word
///   with spaces inside it; 8K BASIC 4.0 only <c>GOTO</c>, and it alone makes lowercase letters uppercase. 4K BASIC
///   crunches the text of <c>DATA</c> as it does the rest of a line, and has no <c>?</c> for <c>PRINT</c>.
///  </para>
/// </remarks>
internal sealed class AltairBasicDialect : BasicDialect
{
    private const byte Data = 0x83;
    private const byte Goto = 0x88;
    private const byte Rem = 0x8E;
    private const byte Print = 0x96;

    // Room for BASIC's own calls below the stack's top at the prompt, where nothing else is on it.
    private const int PromptStackRoom = 0x40;

    // Room for a running program's loops, GOSUBs and expressions.
    private const int RunningStackRoom = 0x100;

    private static readonly string[] s_words4K =
    [
        "END", "FOR", "NEXT", "DATA", "INPUT", "DIM", "READ", "LET", "GOTO", "RUN", "IF", "RESTORE", "GOSUB", "RETURN",
        "REM", "STOP", "PRINT", "LIST", "CLEAR", "NEW", "TAB(", "TO", "THEN", "STEP", "+", "-", "*", "/", ">", "=", "<",
        "SGN", "INT", "ABS", "USR", "SQR", "RND", "SIN"
    ];

    private static readonly string[] s_words8K =
    [
        "END", "FOR", "NEXT", "DATA", "INPUT", "DIM", "READ", "LET", "GOTO", "RUN", "IF", "RESTORE", "GOSUB", "RETURN",
        "REM", "STOP", "OUT", "ON", "NULL", "WAIT", "DEF", "POKE", "PRINT", "CONT", "LIST", "CLEAR", "CLOAD", "CSAVE",
        "NEW", "TAB(", "TO", "FN", "SPC(", "THEN", "NOT", "STEP", "+", "-", "*", "/", "^", "AND", "OR", ">", "=", "<",
        "SGN", "INT", "ABS", "USR", "FRE", "INP", "POS", "SQR", "RND", "LOG", "EXP", "COS", "SIN", "TAN", "ATN", "PEEK",
        "LEN", "STR$", "VAL", "ASC", "CHR$", "LEFT$", "RIGHT$", "MID$"
    ];

    private AltairBasicDialect(bool eightK, int release, int loadAddress, BasicPointers pointers)
    {
        EightK = eightK;
        Release = release;
        DefaultLoadAddress = loadAddress;
        Pointers = pointers;
    }

    /// <summary>
    ///  Gets 4K BASIC 3.2, of 1975.
    /// </summary>
    internal static AltairBasicDialect FourK32 { get; } =
        new(eightK: false, release: 32, 0x0D18, FourKPointers(0x0161, 0x0163, 0x0165, 0x0167));

    /// <summary>
    ///  Gets 4K BASIC 4.0, of 1976.
    /// </summary>
    internal static AltairBasicDialect FourK40 { get; } =
        new(eightK: false, release: 40, 0x0D23, FourKPointers(0x011A, 0x0118, 0x011C, 0x016F));

    /// <summary>
    ///  Gets 8K BASIC 3.2, of 1975.
    /// </summary>
    internal static AltairBasicDialect EightK32 { get; } = new(eightK: true, release: 32, 0x1775, new BasicPointers
    {
        ProgramStart = 0x0243,
        Variables = 0x0245,
        Arrays = 0x0247,
        FreeStart = 0x0249,
        StringBottom = 0x022F,
        MemoryTop = 0x021B,
        CurrentLine = 0x023B,
        ContinueText = 0x023F,
        DataPointer = 0x024B,
        StackTop = 0x0241
    });

    /// <summary>
    ///  Gets 8K BASIC 4.0, of 1976.
    /// </summary>
    internal static AltairBasicDialect EightK40 { get; } = new(eightK: true, release: 40, 0x1939, new BasicPointers
    {
        ProgramStart = 0x01D6,
        Variables = 0x024B,
        Arrays = 0x024D,
        FreeStart = 0x024F,
        StringBottom = 0x023A,
        MemoryTop = 0x0226,
        CurrentLine = 0x01D4,
        ContinueText = 0x0249,
        DataPointer = 0x0251,
        StackTop = 0x01D2
    });

    /// <summary>
    ///  Gets whether this is 8K BASIC, with strings, functions and the logical operators, rather than 4K BASIC.
    /// </summary>
    internal bool EightK { get; }

    /// <summary>
    ///  Gets the release: 32 for 3.2, 40 for 4.0.
    /// </summary>
    internal int Release { get; }

    /// <inheritdoc/>
    public override string Name => EightK ? "altair8k" : "altair4k";

    /// <inheritdoc/>
    public override string DisplayName => EightK ? "Altair 8K BASIC" : "Altair 4K BASIC";

    /// <inheritdoc/>
    public override IReadOnlyList<string> Keywords => EightK ? s_words8K : s_words4K;

    /// <inheritdoc/>
    public override int MaximumLineNumber => 65529;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   With every function kept; BASIC gives the room of those its first questions drop to the program.
    ///  </para>
    /// </remarks>
    public override int DefaultLoadAddress { get; }

    /// <inheritdoc/>
    public override BasicPointers Pointers { get; }

    /// <inheritdoc/>
    public override int InputLimit => 71;

    /// <inheritdoc/>
    internal override byte RemToken => Rem;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   None, zero, in 4K BASIC, which crunches a <c>DATA</c> statement's items too.
    ///  </para>
    /// </remarks>
    internal override byte DataToken => EightK ? Data : (byte)0;

    /// <inheritdoc/>
    internal override bool ListingSpaces => false;

    /// <inheritdoc/>
    internal override string AfterLineNumber(string line, int index) => line[index..].TrimStart(' ');

    /// <inheritdoc/>
    internal override bool StartsSearch(byte value) => value is not (byte)' ' and not (byte)'"' and (< (byte)'0' or >= (byte)'<');

    /// <inheritdoc/>
    internal override void AppendKeyword(StringBuilder builder, string keyword, out bool spaceAfter)
    {
        builder.Append(keyword);
        spaceAfter = false;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   <c>$FFFE</c> too, as the 4.0 images have it before BASIC starts.
    ///  </para>
    /// </remarks>
    public override bool InDirectMode(IBasicMemory memory) => BasicProgram.Word(memory, Pointers.CurrentLine) >= 0xFFFE;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The stack grows down toward the program, from string space in 8K BASIC and from the top of memory in 4K BASIC.
    ///  </para>
    /// </remarks>
    internal override int WriteLimit(IBasicMemory memory) => StackTopOf(memory) - PromptStackRoom;

    /// <inheritdoc/>
    internal override int VariableLimit(IBasicMemory memory) => StackTopOf(memory) - RunningStackRoom;

    /// <inheritdoc/>
    internal override int StringFloorOf(IBasicMemory memory) => StackTopOf(memory);

    /// <inheritdoc/>
    internal override void Clear(IBasicMemory memory)
    {
        if (EightK)
        {
            base.Clear(memory);
            return;
        }

        // 4K BASIC has no strings and no CONT.
        int variables = BasicProgram.Word(memory, Pointers.Variables);
        BasicProgram.WriteWord(memory, Pointers.Arrays, variables);
        BasicProgram.WriteWord(memory, Pointers.FreeStart, variables);
        BasicProgram.WriteWord(memory, Pointers.DataPointer, BasicProgram.Word(memory, Pointers.ProgramStart) - 1);
    }

    /// <inheritdoc/>
    internal override CrunchOutput Crunch(ReadOnlySpan<int> text)
    {
        // 8K BASIC 4.0 changes the first letter of a reserved word search to uppercase in the line itself.
        int[] line = text.ToArray();
        CrunchOutput output = new(line.Length);
        bool data = false;
        for (int x = 0; x < line.Length; x++)
        {
            int unit = line[x];
            if (unit is >= BasicText.Raw or ' ')
            {
                output.Add(unit, x);
                continue;
            }

            if (unit == '"')
            {
                output.Add(unit, x);
                while (++x < line.Length && line[x] != '"') { output.Add(line[x], x); }
                if (x < line.Length) { output.Add('"', x); }
                continue;
            }

            int at = x;
            bool kept = EightK && (data || unit is >= '0' and < '<');
            int stored = kept ? unit : EightK && unit == '?' ? Print : Search(line, ref x);
            output.Add(stored, at);
            if (stored == ':')
            {
                data = false;
            }
            else if (stored == Data)
            {
                data = true;
            }
            else if (stored == Rem)
            {
                while (++x < line.Length) { output.Add(line[x], x); }
            }
        }

        return output;
    }

    // The reserved word search, first match in the table's order. Leaves x on the last character used and returns the
    // byte to store.
    private int Search(int[] line, ref int x)
    {
        bool folds = EightK && Release >= 40;
        if (folds && line[x] is >= 'a' and <= 'z') { line[x] &= 0x5F; }
        IReadOnlyList<string> words = Keywords;
        for (int count = 0; count < words.Count; count++)
        {
            string word = words[count];
            if (word[0] != line[x]) { continue; }
            int at = x;
            int matched = 1;
            while (matched < word.Length)
            {
                at++;
                if (!folds || FirstToken + count == Goto)
                {
                    while (At(line, at) == ' ') { at++; }
                }

                int unit = At(line, at);
                if ((folds ? Fold(unit) : unit) != word[matched]) { break; }
                matched++;
            }

            if (matched == word.Length)
            {
                x = at;
                return FirstToken + count;
            }
        }

        return line[x];
    }

    private int StackTopOf(IBasicMemory memory) =>
        BasicProgram.Word(memory, Pointers.StackTop ?? throw new InvalidOperationException("Altair BASIC has a stack top."));

    // 4K BASIC's pointers: those to the arrays, the free memory and the DATA follow the variables'. With no strings,
    // string space is an empty one at the stack's top; with no CONT, there is no text to continue from.
    private static BasicPointers FourKPointers(int currentLine, int stackTop, int program, int variables) => new()
    {
        ProgramStart = program,
        Variables = variables,
        Arrays = variables + 2,
        FreeStart = variables + 4,
        StringBottom = stackTop,
        MemoryTop = stackTop,
        CurrentLine = currentLine,
        ContinueText = 0,
        DataPointer = variables + 6,
        StackTop = stackTop
    };
}
