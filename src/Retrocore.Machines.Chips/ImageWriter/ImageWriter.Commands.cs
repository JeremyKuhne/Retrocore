// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class ImageWriter
{
    private const int MaximumTabs = 32;

    private const byte Backspace = 0x08;
    private const byte HorizontalTab = 0x09;
    private const byte LineFeed = 0x0A;
    private const byte VerticalTab = 0x0B;
    private const byte FormFeed = 0x0C;
    private const byte CarriageReturn = 0x0D;
    private const byte ShiftOut = 0x0E;
    private const byte ShiftIn = 0x0F;
    private const byte Select = 0x11;
    private const byte Deselect = 0x13;
    private const byte Cancel = 0x18;
    private const byte Escape = 0x1B;
    private const byte GroupSeparator = 0x1D;
    private const byte RecordSeparator = 0x1E;
    private const byte UnitSeparator = 0x1F;
    private const byte EndOfCustomCharacters = 0x04;

    private readonly List<byte> _arguments = [];
    private readonly SortedSet<int> _tabs = [];

    // The two bytes of switches that ESC D sets the bits of, and ESC Z clears.
    private byte _switchesA;
    private byte _switchesB;

    private bool _isSelected = true;
    private InputPhase _phase;
    private byte _code;
    private int _awaited;
    private int _customWidth = 8;

    // What a command prints again and again, as many times as are left: a character, or a picture's column of dots.
    private int _repeats;
    private byte _repeated;
    private bool _isColumnRepeated;

    private bool IgnoresEighthBit => (_switchesB & 0x20) != 0;

    // Sets the printer's instructions as they are at power-up, all but the vertical tabs. The custom characters stay
    // loaded.
    private void RestoreSettings()
    {
        _switchesA = 0;
        _switchesB = 0x20;
        _pitch = ImageWriterPitch.Elite;
        _font = FontKind.Normal;
        _spacing = 1;
        _isBold = false;
        _isUnderlined = false;
        _isWide = false;
        _margin = 0;
        _place = 0;
        _tabs.Clear();
        _customWidth = 8;
        _lineSteps = StepsAtSixLines;
        _isReverse = false;
        _keepsPlaceOnLineFeed = false;
    }

    // Prints once what a command repeats. The printer is busy with each line that it fills before it goes on.
    private void Repeat()
    {
        _repeats--;
        if (_isColumnRepeated) { PrintColumn(_repeated); }
        else { PrintCharacter(_repeated); }
    }

    private void Take(byte value)
    {
        byte text = IgnoresEighthBit ? (byte)(value & 0x7F) : value;
        if (!_isSelected)
        {
            _isSelected = text == Select;
            return;
        }

        switch (_phase)
        {
            case InputPhase.Text:
                TakeText(text);
                break;
            case InputPhase.Code:
                TakeCode(text);
                break;
            case InputPhase.Arguments:
                _arguments.Add(value);
                if (_arguments.Count == _awaited)
                {
                    _phase = InputPhase.Text;
                    Execute([.. _arguments]);
                }

                break;
            case InputPhase.Picture:
                PrintColumn(value);
                if (--_awaited == 0) { _phase = InputPhase.Text; }
                break;
            case InputPhase.Tabs:
                TakeTab(text);
                break;
            case InputPhase.Form:
                TakeForm(text);
                break;
            case InputPhase.LineCount:
                _phase = InputPhase.Text;
                TakeLineCount(text);
                break;
            case InputPhase.CustomCharacters:
                TakeCustomCharacter(value);
                break;
        }
    }

    private void TakeText(byte value)
    {
        switch (value)
        {
            case Backspace:
                _place = Math.Max(_place - _lastWidth, _margin);
                break;
            case HorizontalTab:
                // The paper is where it is, so a tab is a place on it, whatever the margin is by then.
                foreach (int tab in _tabs)
                {
                    if (tab > _place)
                    {
                        _place = tab;
                        break;
                    }
                }

                break;
            case LineFeed:
                EndLine();
                FeedLine();
                break;
            case VerticalTab when IsVerticalTabLineEnd:
                EndLine();
                break;
            case FormFeed:
                EndLine();
                FeedForm();
                break;
            case CarriageReturn:
                PrintLine();
                _place = _margin;
                if (IsLineFeedAfterReturn) { FeedLine(); }
                break;
            case ShiftOut:
                _isWide = true;
                break;
            case ShiftIn:
                _isWide = false;
                break;
            case Cancel:
                CancelLine();
                break;
            case Escape:
                _phase = InputPhase.Code;
                break;
            case GroupSeparator:
                _arguments.Clear();
                _phase = InputPhase.Form;
                break;
            case UnitSeparator:
                _phase = InputPhase.LineCount;
                break;
            case Deselect:
                _isSelected = false;
                break;
            case var character when IsPrinting(character):
                PrintCharacter(character);
                break;
        }
    }

    private static bool IsPrinting(byte character) => character is (>= 0x20 and < 0x7F) or (>= 0xA0 and < 0xFF);

    // Prints the line before the paper moves, and has the head back at the margin, unless ESC l1 has it stay.
    private void EndLine()
    {
        PrintLine();
        if (!_keepsPlaceOnLineFeed) { _place = _margin; }
    }

    private void TakeCode(byte code)
    {
        _code = code;
        _phase = InputPhase.Text;
        if (ImageWriterPitch.FromCode(code) is { } pitch)
        {
            _pitch = pitch;
            return;
        }

        switch ((char)code)
        {
            case 's' or 'l':
                Await(1);
                break;
            case 'D' or 'Z' or 'T':
                Await(2);
                break;
            case 'L' or 'g' or 'u':
                Await(3);
                break;
            case 'R' or 'G' or 'S' or 'F':
                Await(4);
                break;
            case 'V':
                Await(5);
                break;
            case '(' or ')':
                _arguments.Clear();
                _phase = InputPhase.Tabs;
                break;
            case 'I':
                _arguments.Clear();
                _phase = InputPhase.CustomCharacters;
                break;
            case '-':
                _customWidth = 8;
                break;
            case '+':
                _customWidth = 16;
                break;
            case '\'':
                _font = FontKind.Custom;
                break;
            case '*':
                _font = FontKind.CustomHigh;
                break;
            case '$':
                _font = FontKind.Normal;
                break;
            case 'X':
                _isUnderlined = true;
                break;
            case 'Y':
                _isUnderlined = false;
                break;
            case '!':
                _isBold = true;
                break;
            case '"':
                _isBold = false;
                break;
            case 'A':
                _lineSteps = StepsAtSixLines;
                break;
            case 'B':
                _lineSteps = StepsAtEightLines;
                break;
            case 'f':
                _isReverse = false;
                break;
            case 'r':
                _isReverse = true;
                break;
            case 'v':
                _formLine = 0;
                break;
            case '0':
                _tabs.Clear();
                break;
            case 'c':
                PrintLine();
                RestoreSettings();
                break;
            case >= '1' and <= '6' when _pitch.IsProportional:
                _place = Math.Min(_place + ((code - '0') * DotWidth), LineLength);
                break;
        }
    }

    private void Await(int count)
    {
        _arguments.Clear();
        _awaited = count;
        _phase = InputPhase.Arguments;
    }

    private void Execute(ReadOnlySpan<byte> arguments)
    {
        switch ((char)_code)
        {
            case 'D':
                _switchesA |= arguments[0];
                _switchesB |= arguments[1];
                break;
            case 'Z':
                _switchesA &= (byte)~arguments[0];
                _switchesB &= (byte)~arguments[1];
                break;
            case 'l':
                _keepsPlaceOnLineFeed = (arguments[0] & 0x7F) == '1';
                break;
            case 's' when Number(arguments) is { } dots:
                _spacing = dots;
                break;
            case 'T' when Number(arguments) is > 0 and { } steps:
                _lineSteps = steps;
                break;
            case 'L' when Number(arguments) is { } margin && margin * CharacterWidth < LineLength:
                // The head is still at the start of a line that nothing is on.
                bool isAtMargin = IsLineEmpty && _place == _margin;
                _margin = margin * CharacterWidth;
                if (isAtMargin) { _place = _margin; }
                break;
            case 'F' when Number(arguments) is { } dots:
                _place = Math.Min(_margin + (dots * DotWidth), LineLength);
                break;
            case 'u' when Number(arguments) is { } tab:
                SetTab(tab);
                break;
            case 'R' when Number(arguments[..3]) is { } count:
                byte character = IgnoresEighthBit ? (byte)(arguments[3] & 0x7F) : arguments[3];
                _repeats = IsPrinting(character) ? count : 0;
                _repeated = character;
                _isColumnRepeated = false;
                break;
            case 'V' when Number(arguments[..4]) is { } count:
                _repeats = count;
                _repeated = arguments[4];
                _isColumnRepeated = true;
                break;
            case 'G' or 'S' when Number(arguments) is > 0 and { } count:
                _awaited = count;
                _phase = InputPhase.Picture;
                break;
            case 'g' when Number(arguments) is > 0 and { } count:
                _awaited = 8 * count;
                _phase = InputPhase.Picture;
                break;
        }
    }

    // The digits' number, whose leading zeros may be spaces, or null when they aren't one.
    private static int? Number(ReadOnlySpan<byte> digits)
    {
        int number = 0;
        bool hasStarted = false;
        foreach (byte value in digits)
        {
            int digit = (value & 0x7F) - '0';
            if (digit is >= 0 and <= 9)
            {
                number = (number * 10) + digit;
                hasStarted = true;
            }
            else if (hasStarted || (value & 0x7F) != ' ')
            {
                return null;
            }
        }

        return number;
    }

    // A tab's number is a character's position, from 1 at the margin. The proportional pitches count 10 to the inch.
    private int? TabPlace(int number)
    {
        int width = _pitch.IsProportional ? LineLength / 80 : CharacterWidth;
        return number > 0 && _margin + ((number - 1) * width) is < LineLength and { } place ? place : null;
    }

    private void SetTab(int number)
    {
        if (_tabs.Count < MaximumTabs && TabPlace(number) is { } place)
        {
            _tabs.Add(place);
        }
    }

    // Takes the list of numbers after ESC ( or ESC ), of three digits each, with commas between and a period after them.
    // One that is wrong, or never ends, sets and clears nothing; what follows the mistake is text.
    private void TakeTab(byte value)
    {
        const int DigitsAndSeparator = 4;
        _arguments.Add(value);
        bool isSeparator = _arguments.Count % DigitsAndSeparator == 0;
        bool isDigit = value is (>= (byte)'0' and <= (byte)'9') or (byte)' ';
        bool isRight = isSeparator ? value is (byte)',' or (byte)'.' : isDigit;
        if (!isRight || _arguments.Count == BufferSize)
        {
            _phase = InputPhase.Text;
            return;
        }

        if (!isSeparator || value == ',')
        {
            return;
        }

        _phase = InputPhase.Text;
        List<int> numbers = [];
        ReadOnlySpan<byte> list = [.. _arguments];
        for (int start = 0; start < list.Length; start += DigitsAndSeparator)
        {
            if (Number(list.Slice(start, DigitsAndSeparator - 1)) is not { } number)
            {
                return;
            }

            numbers.Add(number);
        }

        if (_code == '(')
        {
            _tabs.Clear();
            numbers.ForEach(SetTab);
            return;
        }

        foreach (int number in numbers)
        {
            if (TabPlace(number) is { } place) { _tabs.Remove(place); }
        }
    }

    // Takes a character to change, its width's code, A to P for the top eight wires or a to p for the bottom eight, and
    // its columns of dots; then another, or the end.
    private void TakeCustomCharacter(byte value)
    {
        if (_arguments.Count == 0 && value == EndOfCustomCharacters)
        {
            _phase = InputPhase.Text;
            return;
        }

        _arguments.Add(value);
        if (_arguments.Count < 2)
        {
            return;
        }

        int code = _arguments[1] & 0x7F;
        int width = (code & 0x1F) is >= 1 and <= 16 and { } size && code > '@' ? size : 0;
        if (_arguments.Count < 2 + width)
        {
            return;
        }

        // Only characters of up to 8 dots can have the eighth bit, and they end at $EF.
        byte character = _arguments[0];
        if (width != 0 && IsPrinting(character) && (character < 0x80 || (_customWidth == 8 && character < 0xF0)))
        {
            int shift = code >= 'a' ? 1 : 0;
            ushort[] columns = new ushort[Math.Min(width, _customWidth)];
            for (int index = 0; index < columns.Length; index++)
            {
                columns[index] = (ushort)(_arguments[2 + index] << shift);
            }

            _customCharacters[character] = columns;
        }

        _arguments.Clear();
    }
}
