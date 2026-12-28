// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Text;

namespace Retrocore.Basic;

/// <summary>
///  ZX81 BASIC: the 8K ROM's, which the Timex Sinclair 1000 and 1500 have too, and the ZX80 as an upgrade.
/// </summary>
/// <remarks>
///  <para>
///   A line has one statement, but for the one after a THEN. Its text ends with NEWLINE, <c>$76</c>, and a number's value
///   has <c>$7E</c> before it (<see cref="Zx81Number"/>). A reserved word is a byte from <c>$C0</c> on, but <c>RND</c>,
///   <c>INKEY$</c> and <c>PI</c> are <c>$40</c> to <c>$42</c>. One of them, <c>$C0</c>, is a quote in a string, which the
///   listing shows as two.
///  </para>
///  <para>
///   The machine has its own character codes, without lower case and without ASCII's other signs. The text form takes lower
///   case letters for capitals. The pound sign, the graphics and the inverse characters are escapes with the machine's
///   code: <c>{$0C}</c> is a pound sign and <c>{$A6}</c> an inverse A.
///  </para>
///  <para>
///   The program is always at <c>$407D</c>, with the screen after it, and then the variables, so that a program of another
///   length moves both.
///  </para>
/// </remarks>
internal sealed class Zx81BasicDialect : SinclairBasicDialect
{
    /// <summary>
    ///  ERR_NR: the last error's number, less 1 (1 byte).
    /// </summary>
    internal const int ErrorNumber = 0x4000;

    /// <summary>
    ///  FLAGS (1 byte).
    /// </summary>
    internal const int Flags = 0x4001;

    /// <summary>
    ///  ERR_SP: where the machine's stack has the address that an error returns to (2 bytes).
    /// </summary>
    internal const int ErrorStack = 0x4002;

    /// <summary>
    ///  RAMTOP: the byte after the last that BASIC uses (2 bytes).
    /// </summary>
    internal const int MemoryEnd = 0x4004;

    /// <summary>
    ///  PPC: the line that runs, or the last one that did (2 bytes).
    /// </summary>
    internal const int CurrentLine = 0x4007;

    /// <summary>
    ///  D_FILE: the screen, after the program (2 bytes).
    /// </summary>
    internal const int Screen = 0x400C;

    /// <summary>
    ///  VARS: the variables, after the screen (2 bytes).
    /// </summary>
    internal const int Vars = 0x4010;

    /// <summary>
    ///  E_LINE: the line that is typed, after the variables (2 bytes).
    /// </summary>
    internal const int EditLine = 0x4014;

    /// <summary>
    ///  CH_ADD: the character that BASIC reads (2 bytes).
    /// </summary>
    internal const int TextPointer = 0x4016;

    /// <summary>
    ///  STKBOT: the calculator's stack (2 bytes).
    /// </summary>
    internal const int CalculatorStack = 0x401A;

    /// <summary>
    ///  STKEND: the calculator's stack's end, and the free memory (2 bytes).
    /// </summary>
    internal const int CalculatorTop = 0x401C;

    /// <summary>
    ///  FLAGX (1 byte).
    /// </summary>
    internal const int AssignmentFlags = 0x402D;

    /// <summary>
    ///  The program's first line.
    /// </summary>
    internal const int Program = 0x407D;

    // The other system variables that a new program changes, and the line for CONT, which it doesn't.
    private const int EditedLine = 0x400A;
    private const int ErrorPosition = 0x4018;
    private const int TopLine = 0x4023;
    private const int NextLine = 0x4029;
    private const int ContinueLine = 0x402B;

    private const byte MachineEnter = 0x76;
    private const byte MachineNumberMark = 0x7E;
    private const byte CursorCode = 0x7F;
    private const byte FirstWord = 0xC0;
    private const byte Quote = FirstWord;
    private const byte MachineCall = 0xD4;
    private const byte Power = 0xD8;
    private const byte Remark = 0xEA;

    // RND, INKEY$ and PI, here and in the machine, and how many they are.
    private const byte FirstLowWord = FirstToken;
    private const byte MachineFirstLowWord = 0x40;
    private const int LowWords = 3;

    // The characters that the machine has of those that can be typed, from its code $0B on and from $1C on, but for the
    // pound sign, $0C.
    private const string Signs = "\"$:?()><=+-*/;,.";
    private const string DigitsAndLetters = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ";

    // The words in token order, from $C0. The first has no place in a text outside strings, and $C3 lists as a question
    // mark.
    private static readonly string[] s_words =
    [
        "", "AT", "TAB", "", "CODE", "VAL", "LEN", "SIN", "COS", "TAN", "ASN", "ACS", "ATN", "LN", "EXP", "INT", "SQR",
        "SGN", "ABS", "PEEK", "USR", "STR$", "CHR$", "NOT", "**", "OR", "AND", "<=", ">=", "<>", "THEN", "TO", "STEP",
        "LPRINT", "LLIST", "STOP", "SLOW", "FAST", "NEW", "SCROLL", "CONT", "DIM", "REM", "FOR", "GOTO", "GOSUB", "INPUT",
        "LOAD", "LIST", "LET", "PAUSE", "NEXT", "POKE", "PRINT", "PLOT", "RUN", "SAVE", "RAND", "IF", "CLS", "UNPLOT",
        "CLEAR", "RETURN", "COPY"
    ];

    private static readonly byte[] s_fromMachine = Characters();
    private static readonly byte[] s_toMachine = Inverse(s_fromMachine);

    private Zx81BasicDialect() => SetKeywords(
    [
        "RND", "INKEY$", "PI",
        .. Enumerable.Repeat("", FirstWord - FirstToken - LowWords),
        .. s_words
    ]);

    /// <summary>
    ///  Gets the dialect.
    /// </summary>
    internal static Zx81BasicDialect Instance { get; } = new();

    /// <inheritdoc/>
    public override string Name => "zx81";

    /// <inheritdoc/>
    public override string DisplayName => "ZX81 BASIC";

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A number is needed to type a line, but a POKE can make it 0, so that the line can't be edited.
    ///  </para>
    /// </remarks>
    public override int MaximumLineNumber => 9999;

    /// <inheritdoc/>
    public override int DefaultLoadAddress => Program;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The program's start is not a pointer, so <see cref="BasicPointers.ProgramStart"/> is <c>D_FILE</c>, where the
    ///   program ends. The arrays are among the other variables, which end where the typed line starts.
    ///  </para>
    /// </remarks>
    public override BasicPointers Pointers { get; } = new()
    {
        ProgramStart = Screen,
        Variables = Vars,
        Arrays = EditLine,
        FreeStart = CalculatorTop,
        StringBottom = ErrorStack,
        MemoryTop = MemoryEnd,
        CurrentLine = CurrentLine,
        ContinueText = ContinueLine,
        DataPointer = TextPointer
    };

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The editor takes a line until it fills the screen: 24 rows of 32 characters.
    ///  </para>
    /// </remarks>
    public override int InputLimit => 24 * 32;

    /// <inheritdoc/>
    internal override byte RemToken => Remark;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   There is no DATA.
    ///  </para>
    /// </remarks>
    internal override byte DataToken => 0;

    /// <inheritdoc/>
    internal override int QuoteToken => Quote;

    /// <inheritdoc/>
    internal override SinclairLayout Layout { get; } = new()
    {
        ProgramEnd = Screen,
        Variables = Vars,
        EditLine = EditLine,
        CalculatorTop = CalculatorTop,
        ErrorStack = ErrorStack,
        FirstPointer = Screen,
        PointerCount = 9,
        LowestProgram = Program,
        StackRoom = 36,
        LoopSize = 17,
        LoopLineOffset = 1,
        ProgramStart = Program,
        ProgramStartIsPointer = false
    };

    /// <inheritdoc/>
    internal override string Nonsense => "C Nonsense in BASIC:";

    /// <inheritdoc/>
    internal override bool HasPlusSign => false;

    /// <inheritdoc/>
    internal override bool HasArrow => false;

    /// <inheritdoc/>
    internal override bool RoundsToZero => false;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   An exponent of 0 is 0, whatever follows it: there is no form for whole numbers, as the Spectrum has.
    ///  </para>
    /// </remarks>
    internal override SpectrumNumber ReadNumber(ReadOnlySpan<byte> bytes) =>
        bytes[0] == 0 ? SpectrumNumber.FromDouble(0) : base.ReadNumber(bytes);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A is <c>$26</c>, of which 6 is left.
    ///  </para>
    /// </remarks>
    internal override int LetterOffset => 5;

    /// <inheritdoc/>
    protected override byte MachineCallToken => MachineCall;

    /// <inheritdoc/>
    protected override bool SpacedDigits => true;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A command that was typed runs as line -2.
    ///  </para>
    /// </remarks>
    public override bool InDirectMode(IBasicMemory memory) => BasicProgram.Word(memory, CurrentLine) > MaximumLineNumber;

    /// <inheritdoc/>
    internal override byte FromMachine(byte value) => s_fromMachine[value];

    /// <inheritdoc/>
    internal override byte ToMachine(byte value) => s_toMachine[value];

    /// <inheritdoc/>
    internal override bool IsLetter(byte value) => char.IsAsciiLetterUpper((char)value);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   In capitals.
    ///  </para>
    /// </remarks>
    internal override string VariableName(string name) =>
        string.Concat(name.Where(character => character != ' ')).ToUpperInvariant();

    /// <inheritdoc/>
    internal override SpectrumNumber ParseNumber(string text, bool binary) => Zx81Number.Parse(text);

    /// <inheritdoc/>
    internal override string FormatNumber(double value) => Zx81Number.Format(SpectrumNumber.FromDouble(value));

    /// <inheritdoc/>
    internal override byte[] NumberBytes(double value) => SpectrumNumber.FromDouble(value).Full().ToBytes();

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   After the number's mark, which is itself an escape, five bytes are the value as it is.
    ///  </para>
    /// </remarks>
    protected override int[] Typed(ReadOnlySpan<int> text)
    {
        int[] units = new int[text.Length];
        int value = 0;
        for (int index = 0; index < text.Length; index++)
        {
            int unit = text[index];
            bool raw = unit >= BasicText.Raw;
            if (!raw)
            {
                char character = char.ToUpperInvariant((char)unit);
                if (!IsTyped((byte)character))
                {
                    throw new BasicSyntaxException(
                        $"The ZX81 has no '{(char)unit}'; write another character's code as an escape, such as {{$A6}}.",
                        index);
                }

                unit = character;
            }

            if (value > 0)
            {
                units[index] = BasicText.Raw | (raw ? (byte)unit : ToMachine((byte)unit));
                value--;
                continue;
            }

            units[index] = raw ? BasicText.Raw | FromMachine((byte)unit) : unit;
            if ((byte)units[index] == NumberMark) { value = SpectrumNumber.Size; }
        }

        return units;
    }

    /// <inheritdoc/>
    internal override void AppendCharacter(StringBuilder builder, byte value)
    {
        if (IsTyped(value)) { builder.Append((char)value); }
        else { AppendCode(builder, ToMachine(value)); }
    }

    /// <inheritdoc/>
    protected override void AppendCode(StringBuilder builder, byte value) =>
        builder.Append(CultureInfo.InvariantCulture, $"{{${value:X2}}}");

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The screen and the machine's stack stay, but the screen moves if the program's length changes.
    ///  </para>
    /// </remarks>
    internal override void Write(BasicProgram program, IBasicMemory memory)
    {
        byte[] image = Image(program);
        int screen = BasicProgram.Word(memory, Screen);
        int variables = BasicProgram.Word(memory, Vars);
        int start = Program + image.Length;
        int distance = start - screen;
        int limit = BasicProgram.Word(memory, ErrorStack) - Layout.StackRoom;
        if (screen < Program || variables < screen)
        {
            throw new InvalidOperationException($"BASIC is not set up: its screen is at ${screen:X4}.");
        }

        // The variables' end and the typed line, with its cursor, follow the screen.
        if (variables + distance + 3 > limit)
        {
            throw new InvalidOperationException(
                $"4 Out of memory: the program needs {image.Length} bytes, but BASIC has room for {limit - 3 - (variables - screen) - Program}.");
        }

        byte[] shown = new byte[variables - screen];
        for (int index = 0; index < shown.Length; index++) { shown[index] = memory.Read(screen + index); }
        for (int index = 0; index < shown.Length; index++) { memory.Write(start + index, shown[index]); }
        for (int index = 0; index < image.Length; index++) { memory.Write(Program + index, image[index]); }
        for (int index = 0; index < Layout.PointerCount; index++)
        {
            int pointer = Layout.FirstPointer + (2 * index);
            BasicProgram.WriteWord(memory, pointer, BasicProgram.Word(memory, pointer) + distance);
        }

        Clear(memory);
        BasicProgram.WriteWord(memory, NextLine, Program);
        BasicProgram.WriteWord(memory, EditedLine, 0);
        BasicProgram.WriteWord(memory, TopLine, 0);
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   As the ROM's <c>CLEAR</c> takes them out, with an empty typed line after them.
    ///  </para>
    /// </remarks>
    internal override void Clear(IBasicMemory memory)
    {
        int at = BasicProgram.Word(memory, Vars);
        memory.Write(at, VariablesEnd);
        memory.Write(at + 1, CursorCode);
        memory.Write(at + 2, MachineEnter);
        BasicProgram.WriteWord(memory, EditLine, at + 1);
        BasicProgram.WriteWord(memory, TextPointer, at + 1);
        BasicProgram.WriteWord(memory, CalculatorStack, at + 3);
        BasicProgram.WriteWord(memory, CalculatorTop, at + 3);
        BasicProgram.WriteWord(memory, ErrorPosition, 0);
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Only the line's one, at its first character that isn't a space. The one after a THEN runs as a part of it.
    ///  </para>
    /// </remarks>
    internal override List<int> StatementStarts(ReadOnlySpan<byte> line) => [SkipSpaces(line, 0)];

    /// <inheritdoc/>
    protected override bool HidesValuesInText => true;

    /// <inheritdoc/>
    protected override bool EndsStatement(byte value) => false;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   From <c>**</c> on, if it starts with a letter.
    ///  </para>
    /// </remarks>
    protected override bool HasSpaceBefore(byte token) =>
        token >= Power && char.IsAsciiLetter(Keywords[token - FirstToken][0]);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Not after RND, INKEY$ and PI, nor after a sign.
    ///  </para>
    /// </remarks>
    protected override bool HasSpaceAfter(byte token) =>
        token >= FirstWord && Keywords[token - FirstToken][^1] is '$' or (>= 'A' and <= 'Z');

    // Whether a byte here is a character that the text form has as itself.
    private static bool IsTyped(byte value) =>
        value == ' ' || Signs.Contains((char)value) || DigitsAndLetters.Contains((char)value);

    // The byte here for each of the machine's: ASCII's where there is one, the words as they are, and for all others, in
    // order, the bytes that are left.
    private static byte[] Characters()
    {
        const byte FirstSign = 0x0B;
        const byte Pound = 0x0C;
        const byte FirstDigit = 0x1C;
        byte?[] bytes = new byte?[256];
        bytes[0] = (byte)' ';
        int code = FirstSign;
        foreach (char sign in Signs)
        {
            if (code == Pound) { code++; }
            bytes[code++] = (byte)sign;
        }

        for (int index = 0; index < DigitsAndLetters.Length; index++)
        {
            bytes[FirstDigit + index] = (byte)DigitsAndLetters[index];
        }

        for (int index = 0; index < LowWords; index++)
        {
            bytes[MachineFirstLowWord + index] = (byte)(FirstLowWord + index);
        }

        for (int token = FirstWord; token < bytes.Length; token++) { bytes[token] = (byte)token; }
        bytes[MachineEnter] = Enter;
        bytes[MachineNumberMark] = NumberMark;

        // From the highest down, so that the inverse characters and the graphics get bytes that aren't ASCII's.
        HashSet<byte> used = [.. bytes.OfType<byte>()];
        int free = byte.MaxValue;
        for (int index = bytes.Length - 1; index >= 0; index--)
        {
            if (bytes[index] is not null) { continue; }
            while (used.Contains((byte)free)) { free--; }
            bytes[index] = (byte)free--;
        }

        return [.. bytes.OfType<byte>()];
    }

    private static byte[] Inverse(byte[] bytes)
    {
        byte[] inverse = new byte[bytes.Length];
        for (int index = 0; index < bytes.Length; index++) { inverse[bytes[index]] = (byte)index; }
        return inverse;
    }
}
