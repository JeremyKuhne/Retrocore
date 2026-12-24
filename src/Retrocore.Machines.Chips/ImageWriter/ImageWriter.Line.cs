// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class ImageWriter
{
    private const int LineLength = ImageWriterPaper.LineLength;
    private const int DefaultLanguage = 0;

    // The bottom wire, which underlines.
    private const int UnderlineWire = 0x100;

    // The charts' languages by the three bits that ESC D and ESC Z set, which the first three switches have closed.
    private static ReadOnlySpan<byte> LanguageOrder => [DefaultLanguage, 1, DefaultLanguage, 2, 3, 4, 5, 6];

    private readonly Dictionary<byte, ushort[]> _customCharacters = [];

    // The wires that strike in each column of the paper's picture, in the line that is gathered, and the places of its
    // first and last dots, the last one's below 0 while there is none.
    private readonly ushort[] _line = new ushort[ImageWriterPaper.LineColumns];
    private int _firstPlace = LineLength;
    private int _lastPlace = -1;

    private ImageWriterPitch _pitch = ImageWriterPitch.Elite;
    private FontKind _font;
    private int _place;
    private int _lastWidth;
    private int _margin;
    private int _spacing;
    private bool _isBold;
    private bool _isUnderlined;
    private bool _isWide;
    private bool _isLineBold;

    private bool IsLineEmpty => _lastPlace < 0;

    private bool IsLineFeedAfterReturn => (_switchesA & 0x80) != 0;

    private bool IsVerticalTabLineEnd => (_switchesA & 0x40) != 0;

    private bool IsLineFeedWhenFull => (_switchesA & 0x20) != 0;

    private int DotWidth => LineLength / _pitch.DotsPerLine;

    // The space of a character that margins and tabs count.
    private int CharacterWidth => DotWidth * (_pitch.IsProportional ? 16 : 8);

    // Prints a character's dots at the head's place, or has a blank for one that there isn't.
    private void PrintCharacter(byte character)
    {
        ReadOnlySpan<ushort> columns = Columns(character);
        if (columns.IsEmpty)
        {
            return;
        }

        int repeats = _isWide ? 2 : 1;
        int dot = DotWidth;
        int count = (columns.Length * repeats) + (_pitch.IsProportional ? _spacing : 0);
        MakeRoom(count * dot);
        for (int column = 0; column < count; column++)
        {
            int index = column / repeats;
            int wires = index < columns.Length ? columns[index] : 0;
            if (_isUnderlined) { wires |= UnderlineWire; }
            AddDots(_place + (column * dot), wires);
        }

        _lastWidth = count * dot;
        _place += _lastWidth;
    }

    private ReadOnlySpan<ushort> Columns(byte character)
    {
        const int EighthBit = 0x80;
        if (_font == FontKind.Normal)
        {
            return character >= EighthBit
                ? []
                : ImageWriterFont.Columns(
                    character,
                    _pitch.IsProportional,
                    LanguageOrder[_switchesA & 7],
                    slashedZero: (_switchesB & 1) != 0);
        }

        // The high font has the characters from $A0 to $EF in place of those 128 lower. The other has only up to $BF.
        byte key = _font == FontKind.CustomHigh ? (byte)(character | EighthBit) : character;
        if (_font == FontKind.Custom && character >= 0xC0)
        {
            return [];
        }

        return _customCharacters.TryGetValue(key, out ushort[]? custom) ? custom : new ushort[8];
    }

    // Prints a column of dots of a picture, which starts at the head's place.
    private void PrintColumn(int wires)
    {
        int dot = DotWidth;
        MakeRoom(dot);
        AddDots(_place, wires);
        _place += dot;
        _lastWidth = dot;
    }

    private void AddDots(int place, int wires)
    {
        if (wires == 0)
        {
            return;
        }

        AddStrike(place, wires);
        if (_isBold)
        {
            AddStrike(place + (_pitch.IsProportional ? DotWidth : DotWidth / 2), wires);
            _isLineBold = true;
        }
    }

    // The head goes no further than the line's end, whatever a margin near it leaves of a wide character.
    private void AddStrike(int place, int wires)
    {
        if (place >= LineLength)
        {
            return;
        }

        _line[ImageWriterPaper.Column(place)] |= (ushort)wires;
        _firstPlace = Math.Min(_firstPlace, place);
        _lastPlace = Math.Max(_lastPlace, place);
    }

    // Prints the line when what comes next doesn't fit on it.
    private void MakeRoom(int width)
    {
        if (_place + width > LineLength)
        {
            PrintLine();
            _place = _margin;
            if (IsLineFeedWhenFull) { FeedLine(); }
        }
    }

    // Has the head pass over the line that was gathered.
    private void PrintLine()
    {
        if (!IsLineEmpty)
        {
            for (int column = 0; column < _line.Length; column++)
            {
                if (_line[column] != 0) { _paper.Strike(column, _line[column]); }
            }

            int columns = ((_lastPlace - _firstPlace) / DotWidth) + 1;
            Work(_isLineBold ? 2 * columns : columns, ColumnsPerSecond);
            Work(1, PausesPerSecond);
            _paper.TearOff();
        }

        ClearLine();
    }

    private void ClearLine()
    {
        Array.Clear(_line);
        _firstPlace = LineLength;
        _lastPlace = -1;
        _isLineBold = false;
        _lastWidth = 0;
    }

    private void CancelLine()
    {
        ClearLine();
        _place = _margin;
    }
}
