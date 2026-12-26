// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Basic;

internal sealed partial class LocomotiveBasicDialect
{
    /// <inheritdoc/>
    internal override CrunchOutput Crunch(ReadOnlySpan<int> text)
    {
        CrunchOutput output = new(text.Length * 2);
        int numbers = NumbersAreValues;
        for (int at = 0; at < text.Length;)
        {
            int unit = text[at];
            if (unit >= BasicText.Raw)
            {
                output.Add(unit, at++);
            }
            else if (char.IsAsciiLetter((char)unit))
            {
                CrunchName(text, ref at, output, ref numbers);
            }
            else if (unit is '.' or (>= '0' and <= '9'))
            {
                CrunchNumber(text, ref at, output, numbers);
            }
            else if (unit == '&')
            {
                CrunchRadix(text, ref at, output);
            }
            else if (unit == '"')
            {
                CopyString(text, ref at, output);
            }
            else if (unit == Bar)
            {
                output.Add(Bar, at);
                output.Add(0, at++);
                CopyName(text, ref at, output, upper: true);
                numbers = NumbersAreValues;
            }
            else if (unit is ' ' or '\t')
            {
                output.Add(' ', at++);
            }
            else
            {
                CrunchOperator(text, ref at, output, ref numbers);
            }
        }

        return output.ToArray().Length < MaximumTokens
            ? output
            : throw new FormatException("23 Line too long: its tokens don't fit in BASIC's buffer.");
    }

    // A word, or else a variable.
    private void CrunchName(ReadOnlySpan<int> text, ref int at, CrunchOutput output, ref int numbers)
    {
        int start = at;
        if (!FindWord(text, _letters[Upper(text[at]) - 'A'], ref at, out byte token))
        {
            CrunchVariable(text, ref at, output);
            numbers = NumbersAreCharacters;
            return;
        }

        if (token < FirstToken)
        {
            output.Add(Function, start);
            output.Add(token, start);
            numbers = NumbersAreValues;
            return;
        }

        numbers = s_lineWords.Contains(token) ? NumbersAreLines : NumbersAreValues;
        if (token == Else) { output.Add(Separator, start); }
        output.Add(token, start);
        if (token == Remark)
        {
            CopyRest(text, ref at, output);
        }
        else if (CopiesText(token))
        {
            // BASIC 1.1 puts a space for a tab here, and 1.0 leaves it.
            while (at < text.Length && text[at] != ':')
            {
                if (text[at] == '"') { CopyString(text, ref at, output); }
                else { output.Add(this == Version11 && text[at] < ' ' ? ' ' : text[at], at++); }
            }
        }
    }

    // The first word of a list that the text has, unless a letter, a digit or a point after it makes it a name.
    private static bool FindWord(ReadOnlySpan<int> text, (string Word, byte Token)[] words, ref int at, out byte token)
    {
        foreach ((string word, byte value) in words)
        {
            int end = at;
            bool matches = true;
            foreach (char character in word)
            {
                if (character == ' ') { end = LocomotiveNumber.SkipSpaces(text, end); }
                else if (Upper(At(text, end)) != character)
                {
                    matches = false;
                    break;
                }
                else { end++; }
            }

            if (!matches) { continue; }
            if (IsNameCharacter(word[^1]) && value != FunctionCall && IsNameCharacter(At(text, end))) { break; }
            at = end;
            token = value;
            return true;
        }

        token = 0;
        return false;
    }

    private static int Upper(int unit) => unit is >= 'a' and <= 'z' ? unit - ('a' - 'A') : unit;

    private static void CrunchVariable(ReadOnlySpan<int> text, ref int at, CrunchOutput output)
    {
        int start = at;
        int end = at;
        while (IsNameCharacter(At(text, end))) { end++; }
        byte type = At(text, end) switch
        {
            '%' => IntegerVariable,
            '$' => StringVariable,
            '!' => RealVariable,
            _ => Untyped
        };

        output.Add(type, start);
        output.Add(0, start);
        output.Add(0, start);
        CopyName(text, ref at, output, upper: false);
        if (type != Untyped) { at++; }
    }

    // The characters of a name, the last with bit 7 set. Without any, the byte before them gets it, which is a zero.
    private static void CopyName(ReadOnlySpan<int> text, ref int at, CrunchOutput output, bool upper)
    {
        if (!IsNameCharacter(At(text, at)))
        {
            output.RemoveLast();
            output.Add(0x80, at - 1);
            return;
        }

        while (IsNameCharacter(At(text, at)))
        {
            int unit = upper ? Upper(text[at]) : text[at];
            output.Add(IsNameCharacter(At(text, at + 1)) ? unit : unit | 0x80, at);
            at++;
        }
    }

    private void CrunchNumber(ReadOnlySpan<int> text, ref int at, CrunchOutput output, int numbers)
    {
        int start = at;
        if (numbers == NumbersAreLines && text[at] == '.' && this == Version11)
        {
            // BASIC 1.1 never gets past it, and fills its buffer with what comes after the line.
            throw new FormatException("23 Line too long: a line's number can't start with a point.");
        }

        if (numbers == NumbersAreCharacters || (numbers == NumbersAreLines && text[at] == '.'))
        {
            output.Add(text[at], at++);
            return;
        }

        if (numbers == NumbersAreLines)
        {
            int line = 0;
            for (; At(text, at) is >= '0' and <= '9'; at++) { line = Math.Min((line * 10) + text[at] - '0', 0x10000); }

            // Line 0 isn't one, and a number that is too large neither: they stay as they are typed.
            if (line is > 0 and < 0x10000) { AddWord(output, LineNumber, line, start); }
            else { CopyUnits(text, start, at, output); }
            return;
        }

        LocomotiveNumber? number;
        bool integer;
        try
        {
            number = LocomotiveNumber.Parse(text, ref at, out integer);
        }
        catch (OverflowException)
        {
            throw new FormatException("6 Overflow: a number is at most 1.70141E+38.");
        }

        if (number is not { } value)
        {
            CopyUnits(text, start, at, output);
        }
        else if (!integer)
        {
            output.Add(RealNumber, start);
            foreach (byte part in value.ToBytes()) { output.Add(part, start); }
        }
        else if (value.Value > 0xFF)
        {
            AddWord(output, WordNumber, (int)value.Value, start);
        }
        else if (value.Value >= 10)
        {
            output.Add(ByteNumber, start);
            output.Add((int)value.Value, start);
        }
        else
        {
            output.Add(Zero + (int)value.Value, start);
        }
    }

    // &X and binary digits, or &H or & and hexadecimal ones.
    private static void CrunchRadix(ReadOnlySpan<int> text, ref int at, CrunchOutput output)
    {
        int start = at;
        at = LocomotiveNumber.SkipSpaces(text, at + 1);
        int letter = Upper(At(text, at));
        int radix = letter == 'X' ? 2 : 16;
        if (letter is 'X' or 'H') { at = LocomotiveNumber.SkipSpaces(text, at + 1); }
        int digits = at;
        int value = 0;
        while (Digit(Upper(At(text, at))) is int digit && digit < radix)
        {
            value = (value * radix) + digit;
            if (value > 0xFFFF) { throw new FormatException("6 Overflow: a number after & is at most 16 bits."); }
            at++;
        }

        if (at == digits) { CopyUnits(text, start, at, output); }
        else { AddWord(output, radix == 2 ? BinaryNumber : HexadecimalNumber, value, start); }

        static int? Digit(int unit) => unit switch
        {
            >= '0' and <= '9' => unit - '0',
            >= 'A' and <= 'Z' => unit - 'A' + 10,
            _ => null
        };
    }

    private void CrunchOperator(ReadOnlySpan<int> text, ref int at, CrunchOutput output, ref int numbers)
    {
        int start = at;
        if (text[at] == '?')
        {
            output.Add(Print, at++);
            numbers = NumbersAreValues;
            return;
        }

        if (!FindWord(text, _operators, ref at, out byte token))
        {
            // A character that means nothing here, such as a comma, leaves a list of lines going.
            if (text[at] == '#' || numbers == NumbersAreCharacters) { numbers = NumbersAreValues; }
            output.Add(text[at], at++);
            return;
        }

        if (token == Separator || numbers == NumbersAreCharacters) { numbers = NumbersAreValues; }
        if (token != Apostrophe)
        {
            output.Add(token, start);
            return;
        }

        output.Add(Separator, start);
        output.Add(Apostrophe, start);
        CopyRest(text, ref at, output);
    }

    private static void CopyString(ReadOnlySpan<int> text, ref int at, CrunchOutput output)
    {
        do { output.Add(text[at], at++); }
        while (at < text.Length && text[at] != '"');

        if (at < text.Length) { output.Add(text[at], at++); }
    }

    private static void CopyRest(ReadOnlySpan<int> text, ref int at, CrunchOutput output)
    {
        CopyUnits(text, at, text.Length, output);
        at = text.Length;
    }

    private static void CopyUnits(ReadOnlySpan<int> text, int start, int end, CrunchOutput output)
    {
        for (int at = start; at < end; at++) { output.Add(text[at], at); }
    }

    private static void AddWord(CrunchOutput output, byte token, int value, int at)
    {
        output.Add(token, at);
        output.Add(value & 0xFF, at);
        output.Add(value >> 8, at);
    }
}
