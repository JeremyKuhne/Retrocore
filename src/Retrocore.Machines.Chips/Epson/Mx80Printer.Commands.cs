// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Mx80Printer
{
    private const int DefaultLineSteps = EpsonPaper.StepsPerInch / 6;
    private const int StepsPerDot = EpsonPaper.StepsPerInch / 72;
    private const int DefaultPageSteps = 11 * EpsonPaper.StepsPerInch;
    private const int MaximumTabs = 28;
    private const int LongestLineSpacing = 85;
    private const int LongestPageInches = 22;

    private readonly List<int> _tabs = [];
    private InputPhase _phase;
    private char _code;
    private int _pictureColumns;
    private int _pictureWidth;

    // What ESC > and ESC = have the eighth bit be, or null to take it as it comes.
    private bool? _eighthBit;

    private bool _isOneWay;
    private bool _isLineOneWay;
    private int _lineSteps;
    private int _pageSteps;
    private int _pagePlace;
    private int _skippedLines;

    // Everything as the printer is when it is turned on, with the top of the page where the paper is. What is gathered
    // is lost.
    private void Reset()
    {
        _line.Clear();
        _place = 0;
        _marginPlace = EpsonPaper.LineLength;
        _isCompressed = false;
        _isEmphasized = false;
        _isDoubleStrike = false;
        _isItalic = false;
        _isUnderlined = false;
        _isLineWide = false;
        _isWide = false;
        _script = LineStyles.None;
        _isBackspaced = false;
        _eighthBit = null;
        _isOneWay = false;
        _isLineOneWay = false;
        _lineSteps = DefaultLineSteps;
        _pageSteps = DefaultPageSteps;
        _pagePlace = 0;
        _skippedLines = 0;
        _tabs.Clear();
        for (int tab = 8; tab < CompressedColumns; tab += 8)
        {
            _tabs.Add(tab);
        }
    }

    private void Take(byte value)
    {
        if (_phase == InputPhase.Picture)
        {
            AddColumn(value, _pictureWidth);
            if (--_pictureColumns == 0) { _phase = InputPhase.Text; }
            return;
        }

        if (_eighthBit is { } isSet) { value = (byte)(isSet ? value | 0x80 : value & 0x7F); }
        switch (_phase)
        {
            case InputPhase.Text:
                TakeText(value);
                break;
            case InputPhase.Code:
                _phase = InputPhase.Text;
                TakeCode(value);
                break;
            case InputPhase.Number:
                _phase = InputPhase.Text;
                TakeNumber(value);
                break;
            case InputPhase.PageInches:
                _phase = InputPhase.Text;
                int inches = value & 0x7F;
                if (inches is > 0 and <= LongestPageInches) { SetPage(inches * EpsonPaper.StepsPerInch); }
                break;
            case InputPhase.Tabs:
                if ((value & 0x7F) == 0) { _phase = InputPhase.Text; }
                else if (_tabs.Count < MaximumTabs) { _tabs.Add(value); }
                break;
            case InputPhase.PictureLow:
                _pictureColumns = value;
                _phase = InputPhase.PictureHigh;
                break;
            case InputPhase.PictureHigh:
                _pictureColumns += (value & 7) << 8;
                _phase = _pictureColumns == 0 ? InputPhase.Text : InputPhase.Picture;
                break;
        }
    }

    private void TakeText(byte value)
    {
        switch (value & 0x7F)
        {
            case 0x08:
                Backspace();
                return;
            case 0x09:
                Tab();
                return;
            case 0x0A or 0x0B:
                EndLine();
                FeedLine();
                return;
            case 0x0C:
                EndLine();
                FeedPage();
                return;
            case 0x0D:
                EndLine();
                if (FeedsAfterReturn) { FeedLine(); }
                return;
            case 0x0E:
                _isLineWide = true;
                return;
            case 0x0F:
                _isCompressed = true;
                return;
            case 0x12:
                PrintLine();
                _isCompressed = false;
                return;
            case 0x14:
                _isLineWide = false;
                return;
            case 0x1B:
                _phase = InputPhase.Code;
                return;
            case 0x7F:
                DeleteCharacter();
                return;
        }

        // The lines and symbols from 129 to 159 are characters; the other codes here do nothing.
        AddCharacter(value);
    }

    private void TakeCode(byte value)
    {
        // The manual's example of a list of tabs with the eighth bit set fails.
        _code = (char)(value & 0x7F);
        if (value >= 0x80 && _code == 'D')
        {
            return;
        }

        switch (_code)
        {
            case '#':
                _eighthBit = null;
                break;
            case '=':
                _eighthBit = false;
                break;
            case '>':
                _eighthBit = true;
                break;
            case '0':
                _lineSteps = 9 * StepsPerDot;
                break;
            case '1':
                _lineSteps = 7 * StepsPerDot;
                break;
            case '2':
                _lineSteps = DefaultLineSteps;
                break;
            case '4':
                _isItalic = true;
                break;
            case '5':
                _isItalic = false;
                break;
            case '<':
                _isLineOneWay = true;
                break;
            case '@':
                Reset();
                break;
            case 'E':
                _isEmphasized = true;
                break;
            case 'F':
                _isEmphasized = false;
                break;
            case 'G':
                _isDoubleStrike = true;
                break;
            case 'H':
                EndDoubleStrike();
                _isDoubleStrike = false;
                _script = LineStyles.None;
                break;
            case 'O':
                _skippedLines = 0;
                break;
            case 'T':
                EndDoubleStrike();
                _script = LineStyles.None;
                _isOneWay = false;
                break;
            case 'D':
                _tabs.Clear();
                _phase = InputPhase.Tabs;
                break;
            case 'K' or 'L':
                // Small characters end with a picture, but the double strike goes on (chapter 14).
                _script = LineStyles.None;
                _pictureWidth = _code == 'K' ? 2 * PicaHalfDot : PicaHalfDot;
                _phase = InputPhase.PictureLow;
                break;
            case '-' or '3' or 'A' or 'C' or 'J' or 'N' or 'Q' or 'S' or 'U' or 'W':
                _phase = InputPhase.Number;
                break;
        }
    }

    private void TakeNumber(byte value)
    {
        int low = value & 0x7F;
        switch (_code)
        {
            case '-':
                PrintLine();
                _isUnderlined = value != 0;
                break;
            case '3':
                _lineSteps = value;
                break;
            case 'A':
                if (low <= LongestLineSpacing) { _lineSteps = low * StepsPerDot; }
                break;
            case 'C':
                if (low == 0) { _phase = InputPhase.PageInches; }
                else { SetPage(low * _lineSteps); }
                break;
            case 'J':
                PrintLine();
                FeedPast(value);
                break;
            case 'N':
                _skippedLines = low;
                break;
            case 'Q':
                if (value != 0) { _marginPlace = Math.Min(value * CharacterWidth, EpsonPaper.LineLength); }
                break;
            case 'S':
                // The printer strikes small characters twice, one way, and stays in both modes after them.
                EndDoubleStrike();
                _script = value == 0 ? LineStyles.Superscript : LineStyles.Subscript;
                _isDoubleStrike = true;
                _isOneWay = true;
                break;
            case 'U':
                _isOneWay = value != 0;
                break;
            case 'W':
                _isWide = value != 0;
                break;
        }
    }

    private void SetPage(int steps)
    {
        if (steps > 0)
        {
            _pageSteps = steps;
            _pagePlace = 0;
        }
    }

    private void FeedLine() => FeedPast(_lineSteps);

    private void FeedPage() => FeedOn(_pageSteps - _pagePlace);

    // Feeds the paper, and past the end of the page from the lines that ESC N skips.
    private void FeedPast(int steps)
    {
        FeedOn(steps);
        int skipped = _skippedLines * _lineSteps;
        if (skipped > 0 && skipped < _pageSteps && _pagePlace >= _pageSteps - skipped) { FeedPage(); }
    }

    // Feeds the paper by steps, less those that double strikes have made already.
    private void FeedOn(int steps)
    {
        _pagePlace = (_pagePlace + steps) % _pageSteps;
        Feed(Math.Max(0, steps - _sag));
        _sag = Math.Max(0, _sag - steps);
    }

    private void Feed(int steps)
    {
        _paper.Feed(steps);
        Work(steps, StepsPerSecond);
    }
}
