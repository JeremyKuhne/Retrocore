// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;

namespace Retrocore.Basic;

/// <summary>
///  A BASIC interpreter's program format: its reserved words and tokens, how it tokenizes a typed line, and where it
///  keeps the program in memory.
/// </summary>
/// <remarks>
///  <para>
///   Each dialect's tokenizer follows its ROM's <c>CRUNCH</c> step by step, quirks included, so text tokenizes to
///   the bytes the machine would store had the line been typed. <see cref="Detokenize(ReadOnlySpan{byte})"/> always
///   gives text that tokenizes back to the same bytes.
///  </para>
/// </remarks>
public abstract partial class BasicDialect
{
    /// <summary>
    ///  The first token.
    /// </summary>
    internal const int FirstToken = 0x80;

    private static readonly BasicDialect[] s_named =
    [
        AppleSoftDialect.Enhanced,
        Level2Dialect.Instance,
        Level1Dialect.Instance,
        Model100Dialect.Instance,
        IntegerBasicDialect.Instance,
        IntegerBasicDialect.Apple1Basic,
        BusinessBasicDialect.Instance,
        ColorBasicDialect.SuperDisk,
        DragonBasicDialect.DragonDos,
        MbasicDialect.Instance,
        PetBasicDialect.Basic4,
        PetBasicDialect.C128,
        BbcBasicDialect.Instance,
        AtariBasicDialect.Instance,
        SmartBasicDialect.Instance,
        TiBasicDialect.Instance,
        TiExtendedBasicDialect.Instance,
        AltairBasicDialect.FourK40,
        AltairBasicDialect.EightK40,
        AltairExtendedDialect.Extended41,
        AltairExtendedDialect.Disk50,
        MsxBasicDialect.Instance,
        SpectrumBasicDialect.Instance,
        Zx81BasicDialect.Instance,
        LocomotiveBasicDialect.Version11
    ];

    /// <summary>
    ///  Gets AppleSoft as the Enhanced IIe's ROM tokenizes it: lowercase outside strings, DATA and REM becomes
    ///  uppercase.
    /// </summary>
    public static BasicDialect AppleSoft => AppleSoftDialect.Enhanced;

    /// <summary>
    ///  Gets AppleSoft as the original IIe's ROM tokenizes it, which leaves lowercase as typed.
    /// </summary>
    public static BasicDialect AppleSoftOriginal => AppleSoftDialect.Original;

    /// <summary>
    ///  Gets the TRS-80 Model I's Level II BASIC.
    /// </summary>
    public static BasicDialect Level2 => Level2Dialect.Instance;

    /// <summary>
    ///  Gets the TRS-80 Model 100's BASIC, the Tandy 102's too.
    /// </summary>
    public static BasicDialect Model100 => Model100Dialect.Instance;

    /// <summary>
    ///  Gets the TRS-80's Level I BASIC, the Model I's first BASIC and the Model III's other ROM.
    /// </summary>
    public static BasicDialect Level1 => Level1Dialect.Instance;

    /// <summary>
    ///  Gets the Apple II's Integer BASIC.
    /// </summary>
    public static BasicDialect Integer => IntegerBasicDialect.Instance;

    /// <summary>
    ///  Gets Apple Business BASIC, the Apple III's.
    /// </summary>
    public static BasicDialect BusinessBasic => BusinessBasicDialect.Instance;

    /// <summary>
    ///  Gets BBC BASIC II, the BBC Micro's.
    /// </summary>
    public static BasicDialect BbcBasic => BbcBasicDialect.Instance;

    /// <summary>
    ///  Gets Apple-1 BASIC, the first form of Integer BASIC.
    /// </summary>
    public static BasicDialect Apple1 => IntegerBasicDialect.Apple1Basic;

    /// <summary>
    ///  Gets the TRS-80 Color Computer's BASIC with every word its ROMs add: Color, Extended and Disk Extended Color
    ///  BASIC 1.1, and the CoCo 3's Super Extended Color BASIC.
    /// </summary>
    public static BasicDialect ColorBasic => ColorBasicDialect.SuperDisk;

    /// <summary>
    ///  Gets the Dragon's Extended Color BASIC with DragonDOS's words, every word its ROMs know.
    /// </summary>
    public static BasicDialect DragonBasic => DragonBasicDialect.DragonDos;

    /// <summary>
    ///  Gets MBASIC, Microsoft's BASIC-80 5.21 for CP/M.
    /// </summary>
    public static BasicDialect Mbasic => MbasicDialect.Instance;

    /// <summary>
    ///  Gets the Altair 8800's 4K BASIC 4.0. 3.2's programs have the same tokens.
    /// </summary>
    public static BasicDialect Altair4K => AltairBasicDialect.FourK40;

    /// <summary>
    ///  Gets the Altair 8800's 8K BASIC 4.0. 3.2's programs have the same tokens.
    /// </summary>
    public static BasicDialect Altair8K => AltairBasicDialect.EightK40;

    /// <summary>
    ///  Gets the Altair 8800's Extended BASIC 4.1. 4.0's programs have the same tokens.
    /// </summary>
    public static BasicDialect AltairExtended => AltairExtendedDialect.Extended41;

    /// <summary>
    ///  Gets the Altair 8800's Disk Extended BASIC 5.0. The programs of the others from 4.0 on have the same tokens.
    /// </summary>
    public static BasicDialect AltairDisk => AltairExtendedDialect.Disk50;

    /// <summary>
    ///  Gets MSX BASIC, with Disk BASIC's words.
    /// </summary>
    public static BasicDialect Msx => MsxBasicDialect.Instance;

    /// <summary>
    ///  Gets Spectrum BASIC, the ZX Spectrum's.
    /// </summary>
    public static BasicDialect Spectrum => SpectrumBasicDialect.Instance;

    /// <summary>
    ///  Gets ZX81 BASIC, the 8K ROM's, which the Timex Sinclair 1000 and 1500 have too.
    /// </summary>
    public static BasicDialect Zx81 => Zx81BasicDialect.Instance;

    /// <summary>
    ///  Gets Locomotive BASIC 1.1, the Amstrad CPC 664's and 6128's.
    /// </summary>
    public static BasicDialect Locomotive => LocomotiveBasicDialect.Version11;

    /// <summary>
    ///  Gets Locomotive BASIC 1.0, the Amstrad CPC 464's, without seven of 1.1's words and its <c>=&lt;</c>. A program
    ///  with none of them has the same tokens in both.
    /// </summary>
    public static BasicDialect Locomotive10 => LocomotiveBasicDialect.Version10;

    /// <summary>
    ///  Gets Atari BASIC, as rev. C tokenizes it.
    /// </summary>
    public static BasicDialect AtariBasic => AtariBasicDialect.Instance;

    /// <summary>
    ///  Gets TI BASIC, the TI-99/4A's.
    /// </summary>
    public static BasicDialect TiBasic => TiBasicDialect.Instance;

    /// <summary>
    ///  Gets TI Extended BASIC, the TI-99/4A cartridge's.
    /// </summary>
    public static BasicDialect TiExtendedBasic => TiExtendedBasicDialect.Instance;

    /// <summary>
    ///  Gets the Color Computer's BASIC as the ROMs fitted know it, which crunch only their own words.
    /// </summary>
    /// <param name="extended">Whether Extended Color BASIC is fitted.</param>
    /// <param name="disk">Disk Extended Color BASIC's version, 10 or 11, or 0 for none.</param>
    /// <returns>The dialect.</returns>
    public static BasicDialect ColorBasicWith(bool extended, int disk) => (extended, disk) switch
    {
        (false, _) => ColorBasicDialect.Color,
        (true, 0) => ColorBasicDialect.Extended,
        (true, 10) => ColorBasicDialect.Disk10,
        _ => ColorBasicDialect.Disk
    };

    /// <summary>
    ///  Gets the CP 400's BASIC with Prológica's CP 450 disk controller fitted, whose Disk BASIC adds a word to Tandy's.
    /// </summary>
    public static BasicDialect Cp450DiskBasic => ColorBasicDialect.Cp450;

    /// <summary>
    ///  Gets the CD-6809's BASIC with Codimex's disk controller fitted, whose Disk BASIC adds nine words to Tandy's.
    /// </summary>
    public static BasicDialect CodimexDiskBasic => ColorBasicDialect.Codimex;

    /// <summary>
    ///  Gets the Micro-SEP 1600's BASIC, Color BASIC with Spanish words. With Tandy's disk controller fitted the machine
    ///  runs <see cref="ColorBasicWith"/>'s instead.
    /// </summary>
    public static BasicDialect MicrosepBasic => ColorBasicDialect.Microsep;

    /// <summary>
    ///  Gets the Dragon's Extended Color BASIC as the ROMs fitted know it, which crunch only their own words.
    /// </summary>
    /// <param name="dragonDos">Whether DragonDOS, or SuperDOS, whose words are the same, is fitted.</param>
    /// <returns>The dialect.</returns>
    public static BasicDialect DragonBasicWith(bool dragonDos) => dragonDos ? DragonBasicDialect.DragonDos : DragonBasicDialect.Rom;

    /// <summary>
    ///  Gets the CoCo 3's Super Extended Color BASIC as its ROM knows it, with Disk BASIC's words when the disk
    ///  controller is fitted. Its own words have the same tokens either way, past Disk BASIC's.
    /// </summary>
    /// <param name="disk">Disk Extended Color BASIC's version, 10 or 11, or 0 for none.</param>
    /// <returns>The dialect.</returns>
    public static BasicDialect SuperExtendedColorBasicWith(int disk) => disk switch
    {
        0 => ColorBasicDialect.SuperExtended,
        10 => ColorBasicDialect.SuperDisk10,
        _ => ColorBasicDialect.SuperDisk
    };

    /// <summary>
    ///  Gets the Commodore PET's BASIC 2, the 2001-N's and the upgrade ROMs'.
    /// </summary>
    public static BasicDialect PetBasic => PetBasicDialect.Basic2;

    /// <summary>
    ///  Gets the PET 2001's first BASIC, BASIC 1, which skips spaces inside reserved words and has no <c>GO</c>.
    /// </summary>
    public static BasicDialect PetBasic1 => PetBasicDialect.Basic1;

    /// <summary>
    ///  Gets the PET 4000 series' BASIC 4, which adds the disk commands; <c>cbmbasic</c> (or <c>petbasic</c>) names it,
    ///  since it has every word of the others.
    /// </summary>
    public static BasicDialect PetBasic4 => PetBasicDialect.Basic4;

    /// <summary>
    ///  Gets the VIC-20's BASIC 2: the PET's BASIC 2 with its page zero three bytes higher.
    /// </summary>
    public static BasicDialect Vic20Basic => PetBasicDialect.Vic20;

    /// <summary>
    ///  Gets the 64's BASIC 2: the VIC-20's, with its programs from <c>$0801</c>.
    /// </summary>
    public static BasicDialect C64Basic => PetBasicDialect.C64;

    /// <summary>
    ///  Gets the 128's BASIC 7.0, whose programs start at <c>$1C01</c> in RAM bank 0 and whose variables are in bank 1.
    /// </summary>
    public static BasicDialect Basic7 => PetBasicDialect.C128;

    /// <summary>
    ///  Gets the PET's BASIC by its version.
    /// </summary>
    /// <param name="version">1 for the PET 2001's first ROMs, 4 for the 4000 series', else BASIC 2.</param>
    /// <returns>The dialect.</returns>
    public static BasicDialect PetBasicVersion(int version) => version switch
    {
        1 => PetBasicDialect.Basic1,
        4 => PetBasicDialect.Basic4,
        _ => PetBasicDialect.Basic2
    };

    /// <summary>
    ///  Gets the name pragmas, extensions and settings use, such as <c>applesoft</c>.
    /// </summary>
    public abstract string Name { get; }

    /// <summary>
    ///  Gets the name to show, such as <c>AppleSoft</c>.
    /// </summary>
    public abstract string DisplayName { get; }

    /// <summary>
    ///  Gets the other names the dialect is known by, which <see cref="FromName"/> finds it by as well, such as
    ///  <c>petbasic</c> for <c>cbmbasic</c>, its name before the VIC-20 shared it.
    /// </summary>
    public virtual IReadOnlyList<string> Aliases => [];

    /// <summary>
    ///  Gets the command typed to run the program in memory: <c>RUN</c>, unless the dialect's words are another
    ///  language's.
    /// </summary>
    public virtual string RunCommand => "RUN";

    /// <summary>
    ///  Gets the reserved words in token order: the first is token $80.
    /// </summary>
    public abstract IReadOnlyList<string> Keywords { get; }

    /// <summary>
    ///  Gets the functions that are stored as <see cref="FunctionPrefix"/> and a token, in token order from $80; none
    ///  in a dialect whose functions are one byte, among its <see cref="Keywords"/>.
    /// </summary>
    public virtual IReadOnlyList<string> Functions => [];

    /// <summary>
    ///  Gets every reserved word: the <see cref="Keywords"/>, then the <see cref="Functions"/>.
    /// </summary>
    public virtual IEnumerable<string> AllKeywords => Keywords.Concat(Functions);

    /// <summary>
    ///  Gets whether the machine keeps words high byte first, as the 6809 does, rather than low byte first.
    /// </summary>
    public virtual bool BigEndian => false;

    /// <summary>
    ///  Gets the highest line number the interpreter accepts.
    /// </summary>
    public abstract int MaximumLineNumber { get; }

    /// <summary>
    ///  Gets the lowest line number the interpreter accepts.
    /// </summary>
    public virtual int MinimumLineNumber => 0;

    /// <summary>
    ///  Gets where the interpreter normally puts a program's first line.
    /// </summary>
    public abstract int DefaultLoadAddress { get; }

    /// <summary>
    ///  Gets where the interpreter keeps its pointers.
    /// </summary>
    public abstract BasicPointers Pointers { get; }

    /// <summary>
    ///  Gets the most characters the interpreter lets you type in one line.
    /// </summary>
    public abstract int InputLimit { get; }

    /// <summary>
    ///  Gets the bytes before a line's tokens in memory: the Microsoft BASICs' link and number.
    /// </summary>
    internal virtual int LineHeader => 4;

    /// <summary>
    ///  Gets the bytes of a line in memory besides its tokens: its header and the byte that ends it.
    /// </summary>
    internal virtual int LineOverhead => 5;

    /// <summary>
    ///  Gets whether a line can hold a zero byte, as one ended by its length and a carriage return can; a line a zero
    ///  ends cannot.
    /// </summary>
    internal virtual bool LinesHoldZero => false;

    /// <summary>
    ///  Gets the REM token.
    /// </summary>
    internal abstract byte RemToken { get; }

    /// <summary>
    ///  Gets the DATA token.
    /// </summary>
    internal abstract byte DataToken { get; }

    /// <summary>
    ///  Tests whether a token starts a remark that runs to the line's end: REM, and in Color BASIC the apostrophe.
    /// </summary>
    /// <param name="token">The token.</param>
    /// <returns>Whether it starts a remark.</returns>
    internal virtual bool IsRemark(byte token) => token == RemToken;

    /// <summary>
    ///  Gets the byte before a <see cref="Functions"/> token, or -1 when the dialect has none.
    /// </summary>
    internal virtual int FunctionPrefix => -1;

    /// <summary>
    ///  Tests whether a byte starts a two-byte token, the prefix in its high byte and the token in its low.
    /// </summary>
    /// <param name="value">The byte.</param>
    /// <returns>Whether it is a prefix: by default, the <see cref="FunctionPrefix"/>.</returns>
    internal virtual bool IsPrefix(byte value) => value == FunctionPrefix;

    private int _stackForToken = -2;
    private int _stackGosubToken = -2;
    private HashSet<string>? _allKeywordSet;

    /// <summary>
    ///  Tests whether a word is among <see cref="AllKeywords"/>.
    /// </summary>
    /// <param name="word">The word to check.</param>
    /// <returns>Whether the dialect reserves it.</returns>
    internal bool HasKeyword(string word)
    {
        HashSet<string>? set = Volatile.Read(ref _allKeywordSet);
        if (set is null)
        {
            HashSet<string> built = [.. AllKeywords];
            set = Interlocked.CompareExchange(ref _allKeywordSet, built, comparand: null) ?? built;
        }

        return set.Contains(word);
    }

    /// <summary>
    ///  Gets the English word for one of this dialect's, which says what it does whatever language it is in.
    /// </summary>
    /// <param name="word">The word, as <see cref="KeywordAt"/> gives it.</param>
    /// <returns>The English word, or <paramref name="word"/> itself when it is one or has none.</returns>
    public virtual string EnglishWord(string word) => word;

    /// <summary>
    ///  Gets the token that marks a FOR entry on BASIC's stack.
    /// </summary>
    internal virtual int StackForToken =>
        _stackForToken != -2 ? _stackForToken : (_stackForToken = FirstToken + IndexOfKeyword(Keywords, "FOR"));

    /// <summary>
    ///  Gets the token that marks a GOSUB entry on BASIC's stack.
    /// </summary>
    internal virtual int StackGosubToken =>
        _stackGosubToken != -2 ? _stackGosubToken : (_stackGosubToken = FirstToken + IndexOfKeyword(Keywords, "GOSUB"));

    private static int IndexOfKeyword(IReadOnlyList<string> keywords, string target)
    {
        for (int index = 0; index < keywords.Count; index++)
        {
            if (keywords[index] == target) { return index; }
        }

        return -1;
    }

    /// <summary>
    ///  Finds a dialect by its <see cref="Name"/> or one of its <see cref="Aliases"/>.
    /// </summary>
    /// <param name="name">The name, in any case.</param>
    /// <returns>The dialect, or null when there is none of that name.</returns>
    public static BasicDialect? FromName(string? name) =>
        s_named.FirstOrDefault(dialect => string.Equals(dialect.Name, name, StringComparison.OrdinalIgnoreCase)
            || dialect.Aliases.Any(alias => string.Equals(alias, name, StringComparison.OrdinalIgnoreCase)));

    /// <summary>
    ///  Gets the reserved word a token stands for.
    /// </summary>
    /// <param name="token">The token.</param>
    /// <returns>
    ///  The word, or null when the byte is not one of this dialect's tokens or is an empty place in its table.
    /// </returns>
    public string? Keyword(byte token) => token >= FirstToken && token - FirstToken < Keywords.Count
        ? NullIfEmpty(Keywords[token - FirstToken])
        : null;

    /// <summary>
    ///  Gets the reserved word a whole token stands for: a byte, or a two-byte token, such as a
    ///  <see cref="Functions"/> token, as the prefix in the high byte and the token in the low.
    /// </summary>
    /// <param name="token">The token.</param>
    /// <returns>
    ///  The word, or null when it is not one of this dialect's tokens or is an empty place in its tables.
    /// </returns>
    public virtual string? Word(int token)
    {
        if (token <= 0xFF) { return Keyword((byte)token); }
        int function = (token & 0xFF) - FirstToken;
        return token >> 8 == FunctionPrefix && function >= 0 && function < Functions.Count ? NullIfEmpty(Functions[function]) : null;
    }

    // An empty place in a table, a token no ROM gives, stands for no word.
    private static string? NullIfEmpty(string word) => word.Length == 0 ? null : word;

    /// <summary>
    ///  Reads the reserved word at a place in a crunched line, one byte or a two-byte token's two.
    /// </summary>
    /// <param name="line">The crunched line.</param>
    /// <param name="index">Where the token starts.</param>
    /// <param name="length">The token's length in bytes: 2 after a prefix, else 1.</param>
    /// <returns>The word, or null when the byte starts none.</returns>
    public string? KeywordAt(ReadOnlySpan<byte> line, int index, out int length)
    {
        length = 1;
        if (IsPrefix(line[index]) && index + 1 < line.Length)
        {
            length = 2;
            return Word((line[index] << 8) | line[index + 1]);
        }

        return Keyword(line[index]);
    }

    /// <summary>
    ///  Tokenizes a line's statements as the interpreter would when they are typed after a line number.
    /// </summary>
    /// <param name="text">The text after the line number, in the text form.</param>
    /// <returns>The stored bytes, without the zero that ends the line.</returns>
    /// <exception cref="FormatException">
    ///  The text has a character that cannot be typed, or a bad escape; or, for a dialect that checks its syntax as it
    ///  tokenizes, a <see cref="BasicSyntaxException"/> saying where the line is wrong.
    /// </exception>
    public virtual byte[] Tokenize(string text)
    {
        ArgumentNullException.ThrowIfNull(text);
        return Crunch(BasicText.Parse(text, zero: LinesHoldZero)).ToArray();
    }

    /// <summary>
    ///  Gives a line's statements as text that tokenizes back to the same bytes.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The text reads as a listing would. Bytes that typing could not have produced are written as escapes, as
    ///   few as it takes for the line to tokenize back exactly.
    ///  </para>
    /// </remarks>
    /// <param name="line">The stored bytes, without the zero that ends the line.</param>
    /// <returns>The text.</returns>
    public virtual string Detokenize(ReadOnlySpan<byte> line)
    {
        foreach (BasicExpansion expansion in (ReadOnlySpan<BasicExpansion>)[BasicExpansion.Listing, BasicExpansion.EscapeLiterals])
        {
            string text = Expand(line, expansion);
            if (RoundTrips(line, text)) { return text; }
        }

        StringBuilder raw = new();
        foreach (byte value in line) { BasicText.AppendEscape(raw, value); }
        return raw.ToString();
    }

    /// <summary>
    ///  Splits a typed line into its line number and the text the tokenizer sees.
    /// </summary>
    /// <param name="line">The line, starting with its number after any spaces.</param>
    /// <param name="number">The line number, or -1 when the line does not start with one.</param>
    /// <returns>The text after the number.</returns>
    public string SplitLineNumber(string line, out int number)
    {
        ArgumentNullException.ThrowIfNull(line);
        int index = 0;
        while (index < line.Length && line[index] == ' ') { index++; }
        int start = index;
        long value = 0;
        while (index < line.Length && char.IsAsciiDigit(line[index]))
        {
            value = Math.Min(value * 10 + (line[index] - '0'), int.MaxValue);
            index++;
        }

        number = index == start ? -1 : (int)value;
        return AfterLineNumber(line, index);
    }

    /// <summary>
    ///  Formats a stored line the way the text form writes it: its number, a space and its statements; in BBC BASIC,
    ///  which keeps the spaces after the number, its number and its text.
    /// </summary>
    /// <param name="line">The line.</param>
    /// <returns>The text.</returns>
    public string FormatLine(BasicLine line) => $"{line.Number}{LineNumberSeparator}{Detokenize(line.Tokens.Span)}";

    /// <summary>
    ///  Gets what the text form puts between a line's number and its statements: a space, or nothing in a dialect
    ///  that keeps the spaces typed after the number in the line.
    /// </summary>
    internal virtual string LineNumberSeparator => " ";

    /// <summary>
    ///  Tokenizes text units as the ROM's <c>CRUNCH</c> does.
    /// </summary>
    /// <param name="text">The units, as <see cref="BasicText.Parse(string, List{int}, bool)"/> gives them.</param>
    /// <returns>The stored bytes, without the zero that ends the line, with the unit each came from.</returns>
    internal abstract CrunchOutput Crunch(ReadOnlySpan<int> text);

    /// <summary>
    ///  Finds the zero that ends a line's tokens, which a dialect that stores numbers in binary does not take from
    ///  inside a number.
    /// </summary>
    /// <param name="tokens">The bytes from the line's first token.</param>
    /// <returns>The zero's index, or -1 for none.</returns>
    internal virtual int TerminatorIn(ReadOnlySpan<byte> tokens) => tokens.IndexOf((byte)0);

    /// <summary>
    ///  Turns a line's tokens as the interpreter keeps them in memory back into those CRUNCH made, such as line
    ///  pointers back into line numbers.
    /// </summary>
    /// <param name="tokens">The tokens.</param>
    /// <param name="memory">The machine's memory.</param>
    /// <returns>The tokens CRUNCH made.</returns>
    internal virtual byte[] FromMemory(byte[] tokens, IBasicMemory memory) => tokens;

    /// <summary>
    ///  Gets whether the interpreter rewrites lines in memory as it runs (<see cref="FromMemory"/> changes them), so
    ///  that the program's identity must come from the lines read back rather than the bytes.
    /// </summary>
    internal virtual bool RewritesLines => false;

    /// <summary>
    ///  Gets the text the tokenizer sees after the line number's digits.
    /// </summary>
    /// <param name="line">The typed line.</param>
    /// <param name="index">Where the digits end.</param>
    /// <returns>The text.</returns>
    internal abstract string AfterLineNumber(string line, int index);

    /// <summary>
    ///  Writes a reserved word into the text being built.
    /// </summary>
    /// <param name="builder">The text.</param>
    /// <param name="keyword">The word.</param>
    /// <param name="spaceAfter">Set when a space should separate the word from what follows.</param>
    internal abstract void AppendKeyword(StringBuilder builder, string keyword, out bool spaceAfter);

    /// <summary>
    ///  Expands the dialect's special token sequences, such as Level II's <c>:ELSE</c>, at a position.
    /// </summary>
    /// <param name="line">The stored line.</param>
    /// <param name="index">The position; on return, the last byte used.</param>
    /// <param name="builder">The text.</param>
    /// <param name="startsRemark">Set when what follows is remark text.</param>
    /// <returns>Whether the position held a special sequence.</returns>
    internal virtual bool ExpandSpecial(ReadOnlySpan<byte> line, ref int index, StringBuilder builder, out bool startsRemark)
    {
        startsRemark = false;
        return false;
    }

    /// <summary>
    ///  Tests whether a literal character outside strings would start a reserved word search when typed, so it must
    ///  be escaped to be stored as itself.
    /// </summary>
    /// <param name="value">The character.</param>
    /// <returns>Whether it is searched.</returns>
    internal abstract bool StartsSearch(byte value);

    /// <summary>
    ///  Folds a character to uppercase as the ROM's case folding does: any character from <c>a</c> up.
    /// </summary>
    /// <param name="value">The character.</param>
    /// <returns>The folded character.</returns>
    internal static int Fold(int value) => value is >= 'a' and < BasicText.Raw ? value & 0x5F : value;

    /// <summary>
    ///  Gets a text unit, or zero past the end, as the input buffer's terminating zero.
    /// </summary>
    /// <param name="text">The units.</param>
    /// <param name="index">The position.</param>
    /// <returns>The unit.</returns>
    internal static int At(ReadOnlySpan<int> text, int index) => index < text.Length ? text[index] : 0;

    private bool RoundTrips(ReadOnlySpan<byte> line, string text)
    {
        try
        {
            return Tokenize(text).AsSpan().SequenceEqual(line);
        }
        catch (FormatException)
        {
            return false;
        }
    }
}
