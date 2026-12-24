// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class GeminiPrinter
{
    private const int MaximumTabs = 255;
    private const int LongestPageInches = 32;
    private const int MostHeaderLines = 16;

    // The columns of the tabs, from 1, and how far down the page the vertical ones are, in the paper's steps.
    private readonly List<int> _tabs = [];
    private readonly List<int> _verticalTabs = [];

    private InputPhase _phase;
    private char _code;
    private int _lastTab;
    private int _pictureColumns;
    private int _pictureWidth;
    private bool _isPictureSlow;
    private int _country;

    // How many lines ESC C gave the page, or 0, and how often the paper had been fed then.
    private int _pageLines;
    private int _pageFeeds;

    // Whether ESC = has the eighth bit of everything be 0.
    private bool _clearsEighthBit;

    // Whether DC3 has the printer wait for DC1.
    private bool _isDeselected;
    private bool _isOneWay;

    // Everything as the printer is when it is turned on, with the top of the page where the paper is, but the macro and
    // the defined characters. What is gathered is lost.
    private void Reset()
    {
        _line.Clear();
        _place = 0;
        _leftPlace = 0;
        _rightPlace = EpsonPaper.LineLength;
        _halfDot = PicaHalfDot;
        _isEmphasized = false;
        _isDoubleStrike = false;
        _isItalic = false;
        _isUnderlined = false;
        _isLineWide = false;
        _isWide = false;
        _script = LineStyles.None;
        _usesDefinitions = false;
        _country = 0;
        _clearsEighthBit = false;
        _isOneWay = false;
        ResetPage();
        _pageLines = 0;
        _tabs.Clear();
        for (int tab = 10; tab <= 130; tab += 10) { _tabs.Add(tab); }
        _verticalTabs.Clear();
        for (int line = 6; line <= 60; line += 6) { _verticalTabs.Add((line - 1) * DefaultLineSteps); }
    }

    /// <inheritdoc/>
    private protected override void Take(byte value) => Act(_clearsEighthBit ? (byte)(value & 0x7F) : value);

    private void Act(byte value)
    {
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
                if (inches is > 0 and <= LongestPageInches) { SetPage(inches * StepsPerInch); }
                _pageLines = 0;
                break;
            case InputPhase.Tabs:
                AddTab(value);
                break;
            case InputPhase.PictureLow:
                _pictureColumns = value;
                _phase = InputPhase.PictureHigh;
                break;
            case InputPhase.PictureHigh:
                _pictureColumns += value << 8;
                _phase = _pictureColumns == 0 ? InputPhase.Text : InputPhase.Picture;
                break;
            case InputPhase.Picture:
                AddColumn(value);
                if (--_pictureColumns == 0) { _phase = InputPhase.Text; }
                break;
            case InputPhase.Macro:
                AddToMacro(value);
                break;
            case InputPhase.Definition:
                AddToDefinition(value);
                break;
        }
    }

    private void TakeText(byte value)
    {
        // The codes from 128 to 159 are the control codes again.
        int code = value & 0x7F;
        if (_isDeselected)
        {
            _isDeselected = code != 0x11;
            return;
        }

        switch (code)
        {
            case 0x08:
                Backspace();
                return;
            case 0x09:
                Tab();
                return;
            case 0x0A:
                EndLine();
                FeedLine();
                return;
            case 0x0B:
                EndLine();
                VerticalTab();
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
                SetPitch(3);
                return;
            case 0x12:
                SetPitch(1);
                return;
            case 0x13:
                _isDeselected = true;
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

        AddCharacter(value);
    }

    private void TakeCode(byte value)
    {
        _code = (char)(value & 0x7F);
        switch (_code)
        {
            case '\u000E':
                _isLineWide = true;
                break;
            case '\u000F':
                SetPitch(3);
                break;
            case '!':
                RunMacro();
                break;
            case '#':
                _clearsEighthBit = false;
                break;
            case '=':
                _clearsEighthBit = true;
                break;
            case '0':
                SetSpacing(9 * StepsPerDot);
                break;
            case '1':
                SetSpacing(7 * StepsPerDot);
                break;
            case '2':
                SetSpacing(DefaultLineSteps);
                break;
            case '4':
                _isItalic = true;
                break;
            case '5':
                _isItalic = false;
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
                break;
            case 'O':
                _skippedLines = 0;
                _headerSteps = 0;
                break;
            case 'T':
                EndDoubleStrike();
                _script = LineStyles.None;
                _isOneWay = false;
                break;
            case 'D':
                _tabs.Clear();
                StartTabs();
                break;
            case 'P':
                _verticalTabs.Clear();
                StartTabs();
                break;
            case '+':
                if (!_isInMacro)
                {
                    _macro.Clear();
                    _phase = InputPhase.Macro;
                }

                break;
            case 'K':
                StartPicture(2 * PicaHalfDot, isSlow: false);
                break;
            case 'L':
                StartPicture(PicaHalfDot, isSlow: true);
                break;
            case 'y':
                StartPicture(PicaHalfDot, isSlow: false);
                break;
            case 'z':
                StartPicture(PicaHalfDot / 2, isSlow: true);
                break;
            case '$' or '*' or '-' or '3' or '7':
            case 'A' or 'B' or 'C' or 'J' or 'M' or 'N' or 'Q' or 'R' or 'S' or 'U' or 'W' or 'Y':
            case 'a' or 'b':
                _phase = InputPhase.Number;
                break;
        }
    }

    private void TakeNumber(byte value)
    {
        int low = value & 0x7F;
        bool isOn = (value & 1) != 0;
        switch (_code)
        {
            case '$':
                UseDefinitions(isOn);
                break;
            case '*':
                if (isOn)
                {
                    _definition.Clear();
                    _phase = InputPhase.Definition;
                }
                else
                {
                    CopyCharacters();
                }

                break;
            case '-':
                _isUnderlined = isOn;
                break;
            case '3':
                if (low != 0) { SetSpacing(low); }
                break;
            case '7':
                if ((value & 0x0F) < 8) { _country = value & 0x0F; }
                break;
            case 'A':
                if (low != 0) { SetSpacing(low * StepsPerDot); }
                break;
            case 'B':
                SetPitch(value & 0x0F);
                break;
            case 'C':
                if (low == 0) { _phase = InputPhase.PageInches; }
                else { SetPageLines(low); }
                break;
            case 'J':
                EndLine();
                FeedPast(low);
                break;
            case 'M':
                int left = (value - 1) * ColumnWidth;
                if (value != 0 && left < _rightPlace) { _leftPlace = left; }
                break;
            case 'N':
                _skippedLines = value;
                break;
            case 'Q':
                int right = Math.Min(value * ColumnWidth, EpsonPaper.LineLength);
                if (right > _leftPlace) { _rightPlace = right; }
                break;
            case 'R':
                if (low is > 0 and <= MostHeaderLines) { _headerSteps = low == 1 ? 0 : low * _lineSteps; }
                break;
            case 'S':
                if (PrintsSmall)
                {
                    // It is struck twice, one way, and the double strike goes on after ESC T.
                    EndDoubleStrike();
                    _script = isOn ? LineStyles.Subscript : LineStyles.Superscript;
                    _isDoubleStrike = true;
                    _isOneWay = true;
                }

                break;
            case 'U':
                _isOneWay = isOn;
                break;
            case 'W':
                _isWide = isOn;
                if (!isOn) { _isLineWide = false; }
                break;
            case 'a':
                PrintLine();
                for (int line = 0; line < low; line++) { FeedLine(); }
                break;
            case 'b':
                for (int column = 0; column < low; column++) { AddCharacter((byte)' '); }
                break;
        }
    }

    private void SetPageLines(int lines)
    {
        SetPage(lines * _lineSteps);
        _pageLines = lines;
        _pageFeeds = Feeds;
    }

    // The page's lines are as far apart as they are once the paper moves: chapter 9's example for ESC N gives the page
    // 88 lines, and only then has 8 of them in an inch.
    private void SetSpacing(int steps)
    {
        _lineSteps = steps;
        if (_pageLines != 0 && Feeds == _pageFeeds) { SetPage(_pageLines * steps); }
    }

    private void StartPicture(int width, bool isSlow)
    {
        _pictureWidth = width;
        _isPictureSlow = isSlow;
        _phase = InputPhase.PictureLow;
    }

    private void StartTabs()
    {
        _lastTab = 0;
        _phase = InputPhase.Tabs;
    }

    // The list ends with a 0, or whatever else isn't further on.
    private void AddTab(byte value)
    {
        if (value <= _lastTab)
        {
            _phase = InputPhase.Text;
            return;
        }

        _lastTab = value;
        List<int> tabs = _code == 'D' ? _tabs : _verticalTabs;
        if (tabs.Count < MaximumTabs) { tabs.Add(_code == 'D' ? value : (value - 1) * _lineSteps); }
    }

    // After the last tab the paper goes on to the first one of the next page that isn't above its header.
    private void VerticalTab()
    {
        if (!TryFeedTo(_verticalTabs))
        {
            FeedPage();
            if (!_verticalTabs.Contains(PagePlace)) { TryFeedTo(_verticalTabs); }
        }
    }
}
