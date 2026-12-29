// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Chips;

public sealed partial class ImageWriter
{
    private const int LineLength = ImageWriterPaper.LineLength;
    private const int DefaultLanguage = 0;
    private const int EighthBit = 0x80;

    // The bottom wire, which underlines, and the one that underlines text of half the height.
    private const uint UnderlineWire = 0x100;
    private const uint ShortUnderlineWire = 0x40;

    /// <summary>
    ///  The first wire that prints the subscripts. The superscripts have the top one.
    /// </summary>
    internal const int SubscriptWire = 4;

    // The first wire that prints the characters of half the height.
    private const int ShortWire = 3;

    // How many columns of dots the head passes in a second.
    private const int FirstPrinterSpeed = 960;
    private const int DraftSpeed = 250 * ImageWriterGlyph.StandardColumns;
    private const int CorrespondenceSpeed = 180 * ImageWriterGlyph.StandardColumns;
    private const int NearLetterSpeed = 2 * 45 * ImageWriterGlyph.StandardColumns;

    // The charts' languages by the three bits that ESC D and ESC Z set, which the first three switches have closed.
    private static ReadOnlySpan<byte> LanguageOrder => [DefaultLanguage, 1, DefaultLanguage, 2, 3, 4, 5, 6];

    private static ReadOnlySpan<byte> SecondLanguageOrder => [DefaultLanguage, 1, 7, 2, 3, 4, 5, 6];

    private readonly Dictionary<byte, uint[]> _customCharacters = [];

    // The wires that strike in each column of the paper's grid, in the line that is gathered, and the places of its
    // first and last dots, the last one's below 0 while there is none.
    private readonly Dictionary<LinePass, ushort[]> _passes = [];
    private readonly Stack<ushort[]> _blankPasses = [];
    private readonly List<LineText> _texts = [];
    private int _firstPlace = LineLength;
    private int _lastPlace = -1;
    private int _lineSpeed = int.MaxValue;

    private ImageWriterPitch _pitch = ImageWriterPitch.Elite;
    private ImageWriterQuality _quality;
    private FontKind _font;
    private PrinterInk _ink = PrinterInk.Black;
    private int _place;
    private int _lastWidth;
    private int _margin;
    private int _spacing;
    private bool _isBold;
    private bool _isUnderlined;
    private bool _isWide;
    private bool _isShort;
    private bool _isLineBold;

    // Superscript or Subscript, or None.
    private PrintedStyles _script;

    private bool IsLineEmpty => _lastPlace < 0;

    private bool IsLineFeedAfterReturn => (_switchesA & 0x80) != 0;

    private bool IsVerticalTabLineEnd => !IsSecond && (_switchesA & 0x40) != 0;

    // Whether only a carriage return prints the line. A feed of any kind then counts only right after one:
    // the manual says so of LF and FF, and a feed of several lines is taken here as that many of LF.
    private bool IsReturnOnly => IsSecond && (_switchesA & 0x40) == 0;

    private bool IsLineFeedWhenFull => (_switchesA & 0x20) != 0;

    private bool HasSlashedZero => (_switchesB & 1) != 0;

    private int Language => (IsSecond ? SecondLanguageOrder : LanguageOrder)[_switchesA & 7];

    private int DotWidth => LineLength / _pitch.DotsPerLine;

    // The space of a character that margins and tabs count.
    private int CharacterWidth => DotWidth * (_pitch.IsProportional ? 16 : 8);

    // What the characters print in: the draft and the near letter quality don't have everything (chapter 4).
    private ImageWriterQuality CurrentQuality
    {
        get
        {
            bool isSpecial = _isShort || _script != PrintedStyles.None || _font is FontKind.Custom or FontKind.CustomHigh;
            bool isStandard = !IsSecond || (_quality == ImageWriterQuality.Draft
                ? isSpecial || _isBold || _isWide || _pitch.IsProportional
                : isSpecial);

            return isStandard ? ImageWriterQuality.Correspondence : _quality;
        }
    }

    // Prints a character's dots at the head's place, or has a blank for one that there isn't.
    private void PrintCharacter(byte character)
    {
        if (Glyph(character) is not { } glyph)
        {
            return;
        }

        int repeats = _isWide ? 2 : 1;
        int dot = DotWidth;
        int step = glyph.IsProportional ? dot : ImageWriterGlyph.StandardColumns * dot / glyph.ColumnsPerCell;
        int spacing = _pitch.IsProportional ? _spacing * dot : 0;
        int width = (glyph.Columns.Length * repeats * step) + spacing;
        MakeRoom(width);
        ReadOnlySpan<uint> columns = glyph.Columns;
        for (int column = 0; column < columns.Length * repeats; column++)
        {
            AddRows(_place + (column * step), columns[column / repeats], glyph.IsFine);
        }

        if (_isUnderlined)
        {
            // The draft has no two dots side by side.
            int space = CurrentQuality == ImageWriterQuality.Draft ? 2 * step : step;
            uint wire = _isShort && _script == PrintedStyles.None ? ShortUnderlineWire : UnderlineWire;
            for (int place = 0; place < width; place += space)
            {
                AddDots(new(0, _ink), _place + place, wire);
            }
        }

        int blank = glyph.IsProportional ? BlankWidth() * repeats * dot : 0;
        _texts.Add(new(_place, width, glyph.Symbol, Styles(), glyph.Face, blank, _ink));
        _lastWidth = width;
        _place += width;
    }

    private int StandardSpacing => IsSecond ? 0 : ImageWriterFont.StandardSpacing;

    // The width of a blank that stands beside a proportional character: the space between characters makes it as much
    // wider as it does the usual one of 12 dots.
    private int BlankWidth()
    {
        const int UsualDots = 12;
        int dots = StandardSpacing + (IsSecond
            ? ImageWriter2Font.Get(' ', CurrentQuality, isProportional: true, slashedZero: false).Columns.Length
            : ImageWriterFont.Columns((byte)' ', proportional: true, DefaultLanguage, slashedZero: false).Length);

        return dots * (UsualDots + _spacing) / (UsualDots + StandardSpacing);
    }

    private PrintedStyles Styles()
    {
        PrintedStyles styles = _script;
        if (_isBold) { styles |= PrintedStyles.Bold; }
        if (_isUnderlined) { styles |= PrintedStyles.Underline; }
        if (_isShort && _script == PrintedStyles.None) { styles |= PrintedStyles.Short; }
        return styles;
    }

    private ImageWriterGlyph? Glyph(byte character)
    {
        if (_font is FontKind.Custom or FontKind.CustomHigh)
        {
            return CustomGlyph(character);
        }

        if (!IsSecond)
        {
            return character >= EighthBit
                ? null
                : new(
                    ImageWriterFont.Symbol(character, Language),
                    ImageWriterFont.Columns(character, _pitch.IsProportional, Language, HasSlashedZero),
                    IsProportional: _pitch.IsProportional,
                    Face: _pitch.IsProportional ? 1 : 0);
        }

        // MouseText has the codes from $C0 to $DF, or those of the capital letters.
        const int MouseTextBase = 0x40;
        int mouse = character - (_font == FontKind.MouseText && character < EighthBit ? MouseTextBase : MouseTextBase | EighthBit);
        bool isMouse = mouse >= 0 && mouse < ImageWriter2Font.MouseText.Length;
        return !isMouse && character >= EighthBit
            ? null
            : ImageWriter2Font.Get(
                isMouse ? ImageWriter2Font.MouseText[mouse] : ImageWriterFont.Symbol(character, Language),
                CurrentQuality,
                _pitch.IsProportional,
                HasSlashedZero);
    }

    private ImageWriterGlyph? CustomGlyph(byte character)
    {
        // The high font has the characters from $A0 to $EF in place of those 128 lower. The other has only up to $BF on
        // the first printer.
        if (!IsSecond && _font == FontKind.Custom && character >= 0xC0)
        {
            return null;
        }

        byte key = _font == FontKind.CustomHigh ? (byte)(character | EighthBit) : character;
        bool isLoaded = _customCharacters.TryGetValue(key, out uint[]? columns);

        // What a custom character looks like isn't known: in text it is the one that it was loaded for.
        char symbol = isLoaded ? ImageWriterFont.Symbol((byte)(character & 0x7F), Language) : ' ';
        int face = IsSecond ? ImageWriter2Font.Face(ImageWriterQuality.Correspondence, _pitch.IsProportional) : _pitch.IsProportional ? 1 : 0;
        return new(symbol, columns ?? new uint[ImageWriterGlyph.StandardColumns], IsProportional: _pitch.IsProportional, Face: face);
    }

    // Prints a column of dots of a picture, which starts at the head's place. The ImageWriter II's double width has it
    // twice.
    private void PrintColumn(int wires)
    {
        int dot = DotWidth;
        int width = IsSecond && _isWide ? 2 * dot : dot;
        MakeRoom(width);
        for (int place = 0; place < width; place += dot)
        {
            AddDots(new(0, _ink, IsPicture: true), _place + place, (uint)wires);
        }

        _place += width;
        _lastWidth = width;
    }

    // Adds a column of a character, whose rows are as far apart as the wires or half as far. Those take two passes, one
    // of the paper's steps apart, with every other row in each.
    private void AddRows(int place, uint rows, bool isFine)
    {
        if (!isFine && !_isShort && _script == PrintedStyles.None)
        {
            AddDots(new(0, _ink), place, rows);
            return;
        }

        int shift = isFine || _script == PrintedStyles.Superscript ? 0 : _script == PrintedStyles.Subscript ? SubscriptWire : ShortWire;
        AddDots(new(0, _ink), place, DotColumns.EveryOther(rows) << shift);
        AddDots(new(1, _ink), place, DotColumns.EveryOther(rows >> 1) << shift);
    }

    private void AddDots(LinePass pass, int place, uint wires)
    {
        if (wires == 0)
        {
            return;
        }

        if (!_passes.TryGetValue(pass, out ushort[]? columns))
        {
            columns = _blankPasses.TryPop(out ushort[]? blank) ? blank : new ushort[ImageWriterPaper.LineColumns];
            _passes.Add(pass, columns);
        }

        AddStrike(columns, place, wires);
        if (_isBold)
        {
            AddStrike(columns, place + (_pitch.IsProportional ? DotWidth : DotWidth / 2), wires);
            _isLineBold = true;
        }

        // The slowest thing on a line has the head go as slowly over all of it.
        int speed = !IsSecond ? FirstPrinterSpeed : pass.IsPicture ? CorrespondenceSpeed : CurrentQuality switch
        {
            ImageWriterQuality.Draft => DraftSpeed,
            ImageWriterQuality.Correspondence => CorrespondenceSpeed,
            _ => NearLetterSpeed
        };

        _lineSpeed = Math.Min(_lineSpeed, speed);
    }

    // The head goes no further than the line's end, whatever a margin near it leaves of a wide character.
    private void AddStrike(ushort[] columns, int place, uint wires)
    {
        if (place >= LineLength)
        {
            return;
        }

        columns[ImageWriterPaper.Column(place)] |= (ushort)wires;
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

    // Has the head pass over the line that was gathered: once for each of the ribbon's bands that it needs, and again a
    // step further down when it has rows between the wires.
    private void PrintLine()
    {
        if (!IsLineEmpty)
        {
            foreach (LineText text in _texts)
            {
                int column = ImageWriterPaper.Column(text.Place);
                _paper.Mark(
                    column,
                    ImageWriterPaper.Column(text.Place + text.Width) - column,
                    text.Symbol,
                    text.Styles,
                    text.Face,
                    ImageWriterPaper.Column(text.Blank),
                    text.Ink);
            }

            int passes = PassOver(step: 0);
            if (_passes.Keys.Any(pass => pass.Step != 0))
            {
                _paper.Feed(1);
                passes += PassOver(step: 1);
                _paper.Feed(-1);
            }

            long columns = ((_lastPlace - _firstPlace) / DotWidth) + 1;
            Work(passes * (_isLineBold ? 2 * columns : columns), _lineSpeed);
            Work(1, PausesPerSecond);
            _paper.TearOff();
        }

        ClearLine();
    }

    // Prints the passes where the paper is, and gets how many times the head goes over the line for them.
    private int PassOver(int step)
    {
        PrinterInk bands = PrinterInk.None;
        foreach ((LinePass pass, ushort[] columns) in _passes)
        {
            if (pass.Step != step)
            {
                continue;
            }

            bands |= pass.Ink;
            for (int column = 0; column < columns.Length; column++)
            {
                if (columns[column] != 0) { _paper.Strike(column, columns[column], pass.IsPicture, pass.Ink); }
            }
        }

        return BitOperations.PopCount((uint)bands);
    }

    private void ClearLine()
    {
        foreach (ushort[] columns in _passes.Values)
        {
            Array.Clear(columns);
            _blankPasses.Push(columns);
        }

        _passes.Clear();
        _texts.Clear();
        _firstPlace = LineLength;
        _lastPlace = -1;
        _lineSpeed = int.MaxValue;
        _isLineBold = false;
        _lastWidth = 0;
    }

    private void CancelLine()
    {
        ClearLine();
        _place = _margin;
    }
}
