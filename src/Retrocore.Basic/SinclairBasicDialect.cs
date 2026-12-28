// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Text;

namespace Retrocore.Basic;

/// <summary>
///  What the ZX81's BASIC and the ZX Spectrum's, which grew out of it, have in common.
/// </summary>
/// <remarks>
///  <para>
///   A line is its number, high byte first, the length of the rest, low byte first, the text, and a byte that ends it. A
///   reserved word is one byte. A number stays as it was typed, with a mark and its value in five bytes after it and any
///   spaces, which is what the program calculates with.
///  </para>
///  <para>
///   The keys give whole words, so that the ROM never looks for one in text. Here a word is found where it stands alone, in
///   either case: <c>total</c> is a name. A space is taken out where a listing puts one, so that a listing reads back as
///   it was.
///  </para>
///  <para>
///   The text form writes a hidden value only where it isn't the one that the digits give, as a program that hides its
///   numbers has.
///  </para>
///  <para>
///   The ZX81 has character codes of its own. A line's bytes, and a string's, are kept here with others that are ASCII's
///   where they can be, one for one, so that the same code reads both machines' programs: <see cref="FromMachine(byte)"/>
///   and <see cref="ToMachine(byte)"/> change one to the other. The Spectrum's are the same in both.
///  </para>
/// </remarks>
internal abstract class SinclairBasicDialect : BasicDialect
{
    /// <summary>
    ///  Ends a line: the Spectrum's ENTER, and here the ZX81's NEWLINE too.
    /// </summary>
    internal const byte Enter = 0x0D;

    /// <summary>
    ///  The byte before a number's value.
    /// </summary>
    internal const byte NumberMark = 0x0E;

    /// <summary>
    ///  The byte that ends the variables.
    /// </summary>
    internal const byte VariablesEnd = 0x80;

    /// <summary>
    ///  The bytes before a line's text: its number and its length.
    /// </summary>
    protected const int LineSize = 4;

    private string[] _keywords = [];

    // The words and their tokens, longest first, as one can start another.
    private (string Word, byte Token)[] _search = [];

    /// <summary>
    ///  Sets the reserved words.
    /// </summary>
    /// <param name="keywords">The words by token, from the first token on; an empty string where there is none.</param>
    protected void SetKeywords(string[] keywords)
    {
        _keywords = keywords;
        _search =
        [
            .. keywords.Select((word, index) => (word, (byte)(FirstToken + index)))
                .Where(entry => entry.word.Length > 0)
                .OrderByDescending(entry => entry.word.Length)
        ];
    }

    /// <inheritdoc/>
    public override IReadOnlyList<string> Keywords => _keywords;

    /// <inheritdoc/>
    public override IEnumerable<string> AllKeywords => _keywords.Where(word => word.Length > 0);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The key R, which gives the whole word where a statement starts.
    ///  </para>
    /// </remarks>
    public override string RunCommand => "r";

    /// <inheritdoc/>
    internal override bool LinesHoldZero => true;

    /// <inheritdoc/>
    internal override bool ListingSpaces => false;

    /// <summary>
    ///  Gets where the system variables and the program are.
    /// </summary>
    internal abstract SinclairLayout Layout { get; }

    /// <summary>
    ///  Gets the token of <c>BIN</c>, or -1 if there is none.
    /// </summary>
    internal virtual int BinaryToken => -1;

    /// <summary>
    ///  Gets the token of <c>DEF FN</c>, or -1 if there is none.
    /// </summary>
    internal virtual int DefineToken => -1;

    /// <summary>
    ///  Gets whether a plus sign can stand before an operand.
    /// </summary>
    internal virtual bool HasPlusSign => true;

    /// <summary>
    ///  Gets whether ^ is the power operator. Where it isn't, ** is.
    /// </summary>
    internal virtual bool HasArrow => true;

    /// <summary>
    ///  Gets whether a number just below 0, as -0.2, is 0 where a whole one is needed, rather than out of range.
    /// </summary>
    internal virtual bool RoundsToZero => true;

    /// <summary>
    ///  Reads the five bytes of a number.
    /// </summary>
    /// <param name="bytes">The bytes.</param>
    /// <returns>The number.</returns>
    internal virtual SpectrumNumber ReadNumber(ReadOnlySpan<byte> bytes) => SpectrumNumber.Read(bytes);

    /// <summary>
    ///  Gets how much more than its place in the alphabet a letter is, in the five bits that a variable's first byte has
    ///  of it.
    /// </summary>
    internal virtual int LetterOffset => 0;

    /// <summary>
    ///  Gets the token of <c>USR</c>.
    /// </summary>
    protected abstract byte MachineCallToken { get; }

    /// <summary>
    ///  Gets the one character that stands for a quote in a string, or -1 if two quotes do.
    /// </summary>
    internal virtual int QuoteToken => -1;

    /// <summary>
    ///  Gets the first word of what a listing gives as an error in an expression.
    /// </summary>
    internal abstract string Nonsense { get; }

    /// <summary>
    ///  Gets the byte that stands here for one of the machine's characters or tokens.
    /// </summary>
    /// <param name="value">The machine's byte.</param>
    /// <returns>The byte here.</returns>
    internal virtual byte FromMachine(byte value) => value;

    /// <summary>
    ///  Gets the machine's byte for one from here.
    /// </summary>
    /// <param name="value">The byte here.</param>
    /// <returns>The machine's.</returns>
    internal virtual byte ToMachine(byte value) => value;

    /// <summary>
    ///  Gets whether a byte is a character that a name can start with.
    /// </summary>
    /// <param name="value">The byte.</param>
    /// <returns>Whether it is.</returns>
    internal virtual bool IsLetter(byte value) => char.IsAsciiLetter((char)value);

    /// <summary>
    ///  Gets a name as the variables have it, without spaces.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <returns>The other form.</returns>
    internal abstract string VariableName(string name);

    /// <summary>
    ///  Reads a number as the ROM does when a line is typed.
    /// </summary>
    /// <param name="text">The number, without spaces.</param>
    /// <param name="binary">Whether it follows <c>BIN</c>.</param>
    /// <returns>The number, in the form that the machine keeps.</returns>
    /// <exception cref="FormatException">It isn't a number.</exception>
    /// <exception cref="OverflowException">It is too large.</exception>
    internal abstract SpectrumNumber ParseNumber(string text, bool binary);

    /// <summary>
    ///  Writes a number as PRINT does.
    /// </summary>
    /// <param name="value">The number.</param>
    /// <returns>The text.</returns>
    internal abstract string FormatNumber(double value);

    /// <summary>
    ///  Gets a number's five bytes in the form that the machine gives them.
    /// </summary>
    /// <param name="value">The number.</param>
    /// <returns>The bytes.</returns>
    /// <exception cref="OverflowException">It is too large.</exception>
    internal abstract byte[] NumberBytes(double value);

    /// <summary>
    ///  Gets the run of characters that starts at one and that BASIC passes over, such as a space.
    /// </summary>
    /// <param name="value">The character.</param>
    /// <returns>How many bytes it is, or 0 if it counts.</returns>
    protected virtual int Skipped(byte value) => value == ' ' ? 1 : 0;

    /// <summary>
    ///  Gets whether spaces in a number's first digits and in its exponent's are passed over, rather than end it.
    /// </summary>
    protected virtual bool SpacedDigits => false;

    /// <summary>
    ///  Gets whether a listing puts a space before a word, unless there is one.
    /// </summary>
    /// <param name="token">The word's token.</param>
    /// <returns>Whether it does.</returns>
    protected abstract bool HasSpaceBefore(byte token);

    /// <summary>
    ///  Gets whether a listing puts a space after a word.
    /// </summary>
    /// <param name="token">The word's token.</param>
    /// <returns>Whether it does.</returns>
    protected abstract bool HasSpaceAfter(byte token);

    /// <summary>
    ///  Gets how many bytes from a place are passed over without being read as text: a number's mark and value.
    /// </summary>
    /// <param name="value">The byte there.</param>
    /// <returns>The bytes, or 1 for a character or a token.</returns>
    internal static int LengthAt(byte value) => value == NumberMark ? 1 + SpectrumNumber.Size : 1;

    /// <summary>
    ///  Gets a line's text from the machine's bytes. A number's value stays as it is.
    /// </summary>
    /// <param name="bytes">The machine's bytes.</param>
    /// <returns>The bytes here.</returns>
    internal byte[] FromMachine(ReadOnlySpan<byte> bytes)
    {
        byte[] text = bytes.ToArray();
        for (int at = 0; at < text.Length; at += LengthAt(text[at])) { text[at] = FromMachine(text[at]); }
        return text;
    }

    /// <summary>
    ///  Gets the machine's bytes for a line's text. A number's value stays as it is.
    /// </summary>
    /// <param name="text">The bytes here.</param>
    /// <returns>The machine's bytes.</returns>
    internal byte[] ToMachine(ReadOnlySpan<byte> text)
    {
        byte[] bytes = text.ToArray();
        for (int at = 0; at < text.Length; at += LengthAt(text[at])) { bytes[at] = ToMachine(text[at]); }
        return bytes;
    }

    /// <summary>
    ///  Gets a string from the machine's bytes, all of which are characters.
    /// </summary>
    /// <param name="text">The machine's bytes.</param>
    /// <returns>The bytes here.</returns>
    internal byte[] FromMachineText(byte[] text) => Array.ConvertAll(text, FromMachine);

    /// <summary>
    ///  Gets the machine's bytes for a string.
    /// </summary>
    /// <param name="text">The bytes here.</param>
    /// <returns>The machine's bytes.</returns>
    internal byte[] ToMachineText(byte[] text) => Array.ConvertAll(text, ToMachine);

    /// <inheritdoc/>
    public override string Detokenize(ReadOnlySpan<byte> line)
    {
        string text = List(line);
        try
        {
            if (Tokenize(text).AsSpan().SequenceEqual(line)) { return text; }
        }
        catch (FormatException)
        {
        }

        StringBuilder raw = new();
        foreach (byte value in ToMachine(line)) { AppendCode(raw, value); }
        return raw.ToString();
    }

    /// <inheritdoc/>
    internal override string AfterLineNumber(string line, int index) =>
        index < line.Length && line[index] == ' ' ? line[(index + 1)..] : line[index..];

    /// <inheritdoc/>
    internal override void AppendKeyword(StringBuilder builder, string keyword, out bool spaceAfter)
    {
        builder.Append(keyword);
        spaceAfter = char.IsAsciiLetter(keyword[^1]);
    }

    /// <inheritdoc/>
    internal override bool StartsSearch(byte value) => char.IsAsciiLetter((char)value);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The stored line: the words first, and then the numbers' values.
    ///  </para>
    /// </remarks>
    internal override CrunchOutput Crunch(ReadOnlySpan<int> text)
    {
        List<(int Unit, int At)> words = FindWords(Typed(text));
        CrunchOutput output = new(text.Length * 2);
        AddNumbers(words, output);
        return output;
    }

    /// <summary>
    ///  Gets the characters of a text as they are here: the escapes give the machine's bytes.
    /// </summary>
    /// <param name="text">The text's units.</param>
    /// <returns>The units.</returns>
    /// <exception cref="BasicSyntaxException">The machine doesn't have a character.</exception>
    protected virtual int[] Typed(ReadOnlySpan<int> text) => text.ToArray();

    /// <summary>
    ///  Writes a byte as the text form shows it: itself if it can be typed so, else an escape.
    /// </summary>
    /// <param name="builder">The text being built.</param>
    /// <param name="value">The byte.</param>
    internal virtual void AppendCharacter(StringBuilder builder, byte value) => BasicText.AppendCharacter(builder, value);

    /// <summary>
    ///  Writes a byte of a number's value, or one of the machine's, as an escape.
    /// </summary>
    /// <param name="builder">The text being built.</param>
    /// <param name="value">The byte.</param>
    protected virtual void AppendCode(StringBuilder builder, byte value) => BasicText.AppendEscape(builder, value);

    /// <inheritdoc/>
    internal override (int Start, int End) ProgramBounds(IBasicMemory memory) =>
        (Layout.Start(memory), BasicProgram.Word(memory, Layout.ProgramEnd));

    /// <inheritdoc/>
    internal override byte[] MemoryImage(BasicProgram program, int start) => Image(program);

    /// <summary>
    ///  Reads the program in a machine's memory.
    /// </summary>
    /// <param name="memory">The memory.</param>
    /// <returns>The program.</returns>
    /// <exception cref="InvalidDataException">The pointers or a line's length do not describe a program.</exception>
    internal BasicProgram Read(IBasicMemory memory)
    {
        int start = Layout.Start(memory);
        int end = BasicProgram.Word(memory, Layout.ProgramEnd);
        if (start < Layout.LowestProgram || end < start)
        {
            throw new InvalidDataException($"BASIC is not set up: its program is at ${start:X4} and ends at ${end:X4}.");
        }

        byte[] bytes = new byte[end - start];
        for (int index = 0; index < bytes.Length; index++) { bytes[index] = memory.Read(start + index); }
        return FromImage(bytes, whole: true);
    }

    /// <summary>
    ///  Reads a program as it is in memory, and as SAVE writes it.
    /// </summary>
    /// <param name="bytes">The lines, and what is after them if there is anything.</param>
    /// <param name="whole">Whether every byte has to be a line's.</param>
    /// <returns>The program.</returns>
    /// <exception cref="InvalidDataException">A line isn't one.</exception>
    internal BasicProgram FromImage(ReadOnlySpan<byte> bytes, bool whole = false)
    {
        List<BasicLine> lines = [];
        int at = 0;

        // What follows, a variable's first byte or the ZX81's screen, is $40 or more.
        while (at < bytes.Length && (whole || (bytes[at] & 0xC0) == 0))
        {
            int length = at + LineSize <= bytes.Length ? bytes[at + 2] | (bytes[at + 3] << 8) : 0;
            int end = at + LineSize + length;
            if (length == 0 || end > bytes.Length || bytes[end - 1] != ToMachine(Enter))
            {
                throw new InvalidDataException($"There is no line of {DisplayName} at offset {at}.");
            }

            byte[] tokens = Stored(FromMachine(bytes[(at + LineSize)..(end - 1)]));
            lines.Add(new((bytes[at] << 8) | bytes[at + 1], tokens));
            at = end;
        }

        return new BasicProgram(this, lines);
    }

    /// <summary>
    ///  Gets whether the five bytes after a number mark are the machine's own in a string or a remark too.
    /// </summary>
    protected virtual bool HidesValuesInText => false;

    /// <summary>
    ///  Gets a line's text without what running it has left there.
    /// </summary>
    /// <param name="tokens">The text.</param>
    /// <returns>The same without it.</returns>
    protected virtual byte[] Stored(byte[] tokens) => tokens;

    /// <summary>
    ///  Gets a program as it is in memory, and as SAVE writes one without variables.
    /// </summary>
    /// <param name="program">The program.</param>
    /// <returns>The lines' bytes.</returns>
    internal byte[] Image(BasicProgram program)
    {
        List<byte> bytes = [];
        foreach (BasicLine line in program.Lines)
        {
            int length = line.Tokens.Length + 1;
            bytes.AddRange([(byte)(line.Number >> 8), (byte)line.Number, (byte)length, (byte)(length >> 8)]);
            bytes.AddRange(ToMachine(line.Tokens.Span));
            bytes.Add(ToMachine(Enter));
        }

        return [.. bytes];
    }

    /// <summary>
    ///  Writes a program into memory in place of the one that is there, and leaves no variables and an empty typed line,
    ///  as they are after NEW.
    /// </summary>
    /// <param name="program">The program.</param>
    /// <param name="memory">The memory.</param>
    /// <exception cref="InvalidOperationException">There is no room for it.</exception>
    internal abstract void Write(BasicProgram program, IBasicMemory memory);

    /// <summary>
    ///  Finds the end of the run of characters that BASIC passes over: spaces, and the Spectrum's codes for colors and
    ///  places with the bytes after them.
    /// </summary>
    /// <param name="bytes">The line.</param>
    /// <param name="at">Where the run could start.</param>
    /// <returns>The first byte that counts, or the line's end.</returns>
    internal int SkipSpaces(ReadOnlySpan<byte> bytes, int at)
    {
        while (at < bytes.Length && Skipped(bytes[at]) is > 0 and int length) { at += length; }
        return Math.Min(at, bytes.Length);
    }

    /// <summary>
    ///  Finds where a line's statements start, as the ROM numbers them.
    /// </summary>
    /// <param name="line">The line's text.</param>
    /// <returns>Each statement's offset.</returns>
    internal abstract List<int> StatementStarts(ReadOnlySpan<byte> line);

    /// <summary>
    ///  Finds a line of the program in memory.
    /// </summary>
    /// <param name="memory">The memory.</param>
    /// <param name="number">The line's number.</param>
    /// <returns>
    ///  Where its text starts, and the text without the byte that ends it; or <see langword="null"/> if there is none.
    /// </returns>
    internal (int Address, byte[] Text)? FindLine(IBasicMemory memory, int number)
    {
        int at = Layout.Start(memory);
        int end = BasicProgram.Word(memory, Layout.ProgramEnd);
        while (at + LineSize < end)
        {
            int length = BasicProgram.Word(memory, at + 2);
            if (length == 0 || at + LineSize + length > end) { return null; }
            if (((memory.Read(at) << 8) | memory.Read(at + 1)) == number)
            {
                byte[] text = new byte[length - 1];
                for (int index = 0; index < text.Length; index++) { text[index] = memory.Read(at + LineSize + index); }
                return (at + LineSize, FromMachine(text));
            }

            at += LineSize + length;
        }

        return null;
    }

    /// <summary>
    ///  Gets whether a statement in memory calls machine code: <c>USR</c> of anything but a string in quotes, which is a
    ///  character's place on the Spectrum.
    /// </summary>
    /// <param name="memory">The memory.</param>
    /// <param name="address">The statement's first character.</param>
    /// <returns>Whether it does.</returns>
    internal bool CallsMachine(IBasicMemory memory, int address)
    {
        bool inString = false;
        byte value;
        for (int at = address; at < address + ushort.MaxValue; at += LengthAt(value))
        {
            value = FromMachine(memory.Read(at));
            if (value == Enter) { return false; }
            if (value == '"') { inString = !inString; }
            if (inString) { continue; }
            if (value == RemToken || EndsStatement(value)) { return false; }
            if (value != MachineCallToken) { continue; }
            int next = at + 1;
            while (FromMachine(memory.Read(next)) == ' ') { next++; }
            if (FromMachine(memory.Read(next)) != '"') { return true; }
        }

        return false;
    }

    /// <summary>
    ///  Gets whether another statement starts after a character that isn't in a string.
    /// </summary>
    /// <param name="value">The character.</param>
    /// <returns>Whether it does.</returns>
    protected abstract bool EndsStatement(byte value);

    /// <summary>
    ///  Finds where the marks of a <c>DEF FN</c>'s arguments are, or would go: right after each name.
    /// </summary>
    /// <param name="bytes">The line.</param>
    /// <param name="at">The place after the <c>DEF FN</c>.</param>
    /// <returns>The places.</returns>
    protected virtual List<int> Arguments(ReadOnlySpan<byte> bytes, int at) => [];

    // Turns the words of a line into tokens, without the spaces that a listing puts around them. Each entry is a byte,
    // with BasicText.Raw if it was an escape, and the text unit it came from.
    private List<(int Unit, int At)> FindWords(ReadOnlySpan<int> text)
    {
        List<(int Unit, int At)> output = [with(text.Length)];
        bool inString = false;
        bool inName = false;
        for (int index = 0; index < text.Length; index++)
        {
            int unit = text[index];
            byte value = (byte)unit;
            if (inString && unit == '"' && QuoteToken >= 0 && At(text, index + 1) == '"')
            {
                output.Add((BasicText.Raw | QuoteToken, index++));
                continue;
            }

            if (value == '"') { inString = !inString; }
            if (!inString
                && unit < BasicText.Raw
                && !(inName && char.IsAsciiLetter((char)value))
                && WordAt(text, index, out byte token, out int length))
            {
                if (HasSpaceBefore(token) && output.Count > 0 && output[^1].Unit == ' ')
                {
                    output.RemoveAt(output.Count - 1);
                }

                output.Add((token, index));
                index += length - 1;
                if (HasSpaceAfter(token) && At(text, index + 1) == ' ') { index++; }
                inName = false;
                if (token != RemToken) { continue; }
                for (index++; index < text.Length; index++) { output.Add((text[index], index)); }
                break;
            }

            output.Add((unit, index));

            // The bytes of a number's value aren't text.
            if (!inString && value == NumberMark)
            {
                for (int left = SpectrumNumber.Size; left > 0 && index + 1 < text.Length; left--)
                {
                    output.Add((text[++index], index));
                }

                inName = false;
                continue;
            }

            // The E of a number is no name's, so a word can come after its digits.
            if (!inString && !inName && value is (byte)'.' or (>= (byte)'0' and <= (byte)'9'))
            {
                for (int end = NumberEnd(text, index); index < end;) { output.Add((text[++index], index)); }
                continue;
            }

            inName = char.IsAsciiLetter((char)value) || (inName && char.IsAsciiDigit((char)value));
        }

        return output;
    }

    // The last character of a number that starts with a digit or a point: digits, a point and an exponent.
    private static int NumberEnd(ReadOnlySpan<int> text, int at)
    {
        while (At(text, at + 1) == '.' || IsDigit(At(text, at + 1))) { at++; }
        if (At(text, at + 1) is not ('E' or 'e')) { return at; }
        int digits = At(text, at + 2) is '+' or '-' ? at + 3 : at + 2;
        if (!IsDigit(At(text, digits))) { return at; }
        for (at = digits; IsDigit(At(text, at + 1)); at++) { }
        return at;

        static bool IsDigit(int unit) => unit is >= '0' and <= '9';
    }

    // Finds a reserved word that stands alone: the letter or digit before it isn't a name's, and there is none after it.
    // The space in a word such as GO TO can be left out, or be more than one.
    private bool WordAt(ReadOnlySpan<int> text, int start, out byte token, out int length)
    {
        foreach ((string word, byte value) in _search)
        {
            int at = start;
            int matched = 0;
            foreach (char character in word)
            {
                if (character == ' ')
                {
                    while (At(text, at) == ' ') { at++; }
                }
                else if (Upper(At(text, at)) == character)
                {
                    at++;
                }
                else
                {
                    break;
                }

                matched++;
            }

            if (matched < word.Length) { continue; }
            int next = At(text, at);
            if (char.IsAsciiLetter(word[^1])
                && next < BasicText.Raw
                && (char.IsAsciiLetterOrDigit((char)next) || next == '$'))
            {
                continue;
            }

            (token, length) = (value, at - start);
            return true;
        }

        (token, length) = (0, 0);
        return false;
    }

    private static int Upper(int unit) => unit is >= 'a' and <= 'z' ? unit - ('a' - 'A') : unit;

    /// <summary>
    ///  Puts the value of each number in a text after it, as VAL does, up to an ENTER, and leaves the letters as they are.
    /// </summary>
    /// <param name="text">The text.</param>
    /// <returns>The text with the values.</returns>
    /// <exception cref="FormatException">A number is wrong, or too big.</exception>
    internal byte[] WithNumbers(byte[] text)
    {
        CrunchOutput output = new(text.Length * 2);
        AddNumbers([.. text.TakeWhile(value => value != Enter).Select((value, index) => ((int)value, index))], output);
        return output.ToArray();
    }

    // Puts the value of each number after it, and room after each argument of a DEF FN, as the ROM's syntax check does.
    private void AddNumbers(List<(int Unit, int At)> words, CrunchOutput output)
    {
        byte[] bytes = [.. words.Select(word => (byte)word.Unit)];
        Queue<int> arguments = [];
        int at = 0;
        bool inString = false;
        bool inRemark = false;
        void Copy(int end)
        {
            for (; at < end; at++) { output.Add(bytes[at], words[at].At); }
        }

        void AddValue(byte[] value)
        {
            int from = words[at - 1].At;
            output.Add(NumberMark, from);
            foreach (byte part in value) { output.Add(part, from); }
        }

        while (at < bytes.Length)
        {
            byte value = bytes[at];
            if (value == '"') { inString = !inString; }
            if (inString || inRemark || words[at].Unit >= BasicText.Raw && value != NumberMark && !IsLetter(value))
            {
                Copy(at + 1);
            }
            else if (value == NumberMark)
            {
                Copy(Math.Min(at + LengthAt(value), bytes.Length));
            }
            else if (value == RemToken)
            {
                inRemark = true;
                Copy(at + 1);
            }
            else if (value == DefineToken)
            {
                foreach (int place in Arguments(bytes, at + 1)) { arguments.Enqueue(place); }
                Copy(at + 1);
            }
            else if (IsLetter(value))
            {
                // A name goes on after spaces, so that the digits of a 1 are its own.
                int end = NameEnd(bytes, at);
                if (arguments.TryPeek(out int place) && place <= SkipSpaces(bytes, end) + 1)
                {
                    arguments.Dequeue();
                    Copy(place);
                    if (at >= bytes.Length || bytes[at] != NumberMark) { AddValue(new byte[SpectrumNumber.Size]); }
                    continue;
                }

                Copy(end);
            }
            else if (value == BinaryToken || value == '.' || char.IsAsciiDigit((char)value))
            {
                int start = at;
                string digits = Number(bytes, start, out int end);
                Copy(end);

                // A value that the text gives, in escapes, stays as it is.
                if (at < bytes.Length && bytes[at] == NumberMark) { continue; }
                try
                {
                    AddValue(ParseNumber(digits, binary: value == BinaryToken).ToBytes());
                }
                catch (Exception exception) when (exception is FormatException or OverflowException)
                {
                    throw new BasicSyntaxException(exception.Message, words[start].At);
                }
            }
            else
            {
                Copy(at + 1);
            }
        }
    }

    /// <summary>
    ///  Finds the end of a name, which can have spaces in it.
    /// </summary>
    /// <param name="bytes">The line.</param>
    /// <param name="at">The name's first letter.</param>
    /// <returns>The place after its last letter or digit.</returns>
    internal int NameEnd(ReadOnlySpan<byte> bytes, int at)
    {
        int end = at + 1;
        for (int next = SkipSpaces(bytes, end); next < bytes.Length && IsNameCharacter(bytes[next]);)
        {
            end = next + 1;
            next = SkipSpaces(bytes, end);
        }

        return end;
    }

    /// <summary>
    ///  Gets whether a byte is a letter or a digit.
    /// </summary>
    /// <param name="value">The byte.</param>
    /// <returns>Whether it is.</returns>
    internal bool IsNameCharacter(byte value) => IsLetter(value) || char.IsAsciiDigit((char)value);

    // The characters of the number at a place, without the spaces in it, and where the first character after it and its
    // spaces is. BIN's token is not among them.
    private string Number(ReadOnlySpan<byte> bytes, int at, out int end)
    {
        StringBuilder text = new();
        if (bytes[at] == BinaryToken)
        {
            at = SkipSpaces(bytes, at + 1);
            while (at < bytes.Length && bytes[at] is (byte)'0' or (byte)'1') { Take(bytes); }
            end = at;
            return text.ToString();
        }

        TakeWhole(bytes);
        if (at < bytes.Length && bytes[at] == '.')
        {
            Take(bytes);
            while (at < bytes.Length && char.IsAsciiDigit((char)bytes[at])) { Take(bytes); }
        }

        if (at < bytes.Length && (bytes[at] == 'E' || (bytes[at] == 'e' && IsLetter(bytes[at]))))
        {
            Take(bytes);
            if (at < bytes.Length && bytes[at] is (byte)'+' or (byte)'-') { Take(bytes); }
            TakeWhole(bytes);
        }

        end = SkipSpaces(bytes, at);
        return text.ToString();

        // The Spectrum's digits before a point and of an exponent end at a space, which ends the number. Those after a
        // point don't.
        void TakeWhole(ReadOnlySpan<byte> bytes)
        {
            while (at < bytes.Length && char.IsAsciiDigit((char)bytes[at]))
            {
                if (SpacedDigits) { Take(bytes); }
                else { text.Append((char)bytes[at++]); }
            }
        }

        void Take(ReadOnlySpan<byte> bytes)
        {
            text.Append((char)bytes[at]);
            at = SkipSpaces(bytes, at + 1);
        }
    }

    // The line as LIST shows it, but with another space where the line itself has one next to a word. The letters of
    // names that would be read as words, and digits without a value, are escaped.
    private string List(ReadOnlySpan<byte> line)
    {
        int[] units = new int[line.Length];
        for (int index = 0; index < units.Length; index++) { units[index] = line[index]; }
        StringBuilder text = new(line.Length * 2);
        List<int> arguments = [];
        bool inString = false;
        bool inRemark = false;

        // Whether the last thing written was a word with its space.
        bool spaced = true;
        for (int at = 0; at < line.Length; at++)
        {
            byte value = line[at];
            if (inRemark || inString || value == '"')
            {
                spaced = false;
                if (value == '"' && !inRemark) { inString = !inString; }
                if (value == QuoteToken && !inRemark)
                {
                    text.Append("\"\"");
                    continue;
                }

                AppendCharacter(text, value);
                if (HidesValuesInText && value == NumberMark) { AppendValue(line, ref at); }
                continue;
            }

            if (value >= FirstToken && _keywords[value - FirstToken] is { Length: > 0 } word)
            {
                if (HasSpaceBefore(value) && !spaced) { text.Append(' '); }
                text.Append(word);
                spaced = HasSpaceAfter(value);
                if (spaced) { text.Append(' '); }
                if (value == DefineToken) { arguments.AddRange(Arguments(line, at + 1)); }
                inRemark = value == RemToken;
                if (value == BinaryToken)
                {
                    int before = text.Length;
                    ListNumber(line, ref at, text, start: at + 1);
                    spaced &= text.Length == before;
                }

                continue;
            }

            spaced = false;
            if (value == NumberMark && arguments.Contains(at) && at + SpectrumNumber.Size < line.Length)
            {
                at += SpectrumNumber.Size;
            }
            else if (IsLetter(value))
            {
                // Past the name, with its spaces, digits and all.
                int end = NameEnd(line, at);
                bool first = true;
                for (; at < end; at++)
                {
                    if (first && WordAt(units, at, out _, out _)) { AppendCode(text, ToMachine(line[at])); }
                    else { AppendCharacter(text, line[at]); }
                    first = !IsNameCharacter(line[at]);
                }

                at--;
            }
            else if (value == '.' || char.IsAsciiDigit((char)value))
            {
                ListNumber(line, ref at, text, at);
            }
            else if (value >= FirstToken)
            {
                AppendCode(text, ToMachine(value));
            }
            else
            {
                AppendCharacter(text, value);
                if (value != NumberMark) { continue; }
                AppendValue(line, ref at);
            }
        }

        // The last word's space.
        if (spaced && text.Length > 0) { text.Length--; }
        return text.ToString();

        // The bytes after a mark, as far as there are any.
        void AppendValue(ReadOnlySpan<byte> line, ref int at)
        {
            for (int left = SpectrumNumber.Size; left > 0 && at + 1 < line.Length; left--)
            {
                AppendCode(text, line[++at]);
            }
        }
    }

    // Writes the number at a place, with its value in escapes if it isn't the one that the digits give, and the digits in
    // escapes if they have none.
    private void ListNumber(ReadOnlySpan<byte> line, ref int at, StringBuilder text, int start)
    {
        bool binary = start > at;
        string digits = Number(line, at, out int end);
        bool marked = end + SpectrumNumber.Size < line.Length && line[end] == NumberMark;
        for (int index = start; index < end; index++)
        {
            if (marked || binary) { AppendCharacter(text, line[index]); }
            else { AppendCode(text, ToMachine(line[index])); }
        }

        at = end - 1;
        if (!marked) { return; }
        ReadOnlySpan<byte> value = line.Slice(end + 1, SpectrumNumber.Size);
        bool same = false;
        try
        {
            same = ParseNumber(digits, binary).ToBytes().AsSpan().SequenceEqual(value);
        }
        catch (Exception exception) when (exception is FormatException or OverflowException)
        {
        }

        if (!same)
        {
            text.Append(CultureInfo.InvariantCulture, $"{{${ToMachine(NumberMark):X2}}}");
            foreach (byte part in value) { text.Append(CultureInfo.InvariantCulture, $"{{${part:X2}}}"); }
        }

        at += LengthAt(NumberMark);
    }
}
