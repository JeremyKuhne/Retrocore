// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Chips;

public sealed partial class FxPrinter
{
    private const int MaximumTabs = 32;
    private const int MaximumVerticalTabs = 16;
    private const int Channels = 8;
    private const int LongestLineSpacing = 85;
    private const int LongestPageLines = 127;
    private const int LongestPageInches = 22;

    // How long the head takes over a picture: at 16, 12 and 8 inches a second on the FX-80.
    private const int FullSpeed = 3;
    private const int ThreeQuarterSpeed = 4;
    private const int HalfSpeed = 6;

    // What the picture commands print with at first: the densities 0 to 3 of ESC *.
    private const string PictureCodes = "KLYZ";

    // Each density's dots to the inch, and whether a pin can strike in one column after another. The FX-80 has the
    // first seven.
    private static readonly (int Dots, bool CanRepeat, int Slowness)[] s_densities =
    [
        (60, true, FullSpeed), (120, true, HalfSpeed), (120, false, FullSpeed), (240, false, HalfSpeed),
        (80, true, HalfSpeed), (72, true, ThreeQuarterSpeed), (90, true, HalfSpeed), (144, true, HalfSpeed)
    ];

    private readonly List<byte> _numbers = [];
    private readonly byte[] _pictureDensities = new byte[PictureCodes.Length];
    private readonly List<int> _tabs = [];
    private bool _hasDefaultTabs;
    private readonly List<int>[] _verticalTabs = new List<int>[Channels];
    private InputPhase _phase;
    private char _code;
    private int _numbersNeeded;
    private int _listed;
    private int _tabChannel;
    private int _verticalChannel;

    private int _pictureColumns;
    private int _pictureWidth;
    private int _pictureSlowness;
    private bool _canRepeatDots;
    private bool _hasNinthPin;
    private int _firstPins;
    private int _lastPins;

    // What ESC > and ESC = have the eighth bit be, or null to take it as it comes.
    private bool? _eighthBit;

    private int _language;
    private bool _hasExtendedGraphics;
    private bool _printsLowCodes;
    private bool _printsHighCodes;
    private bool _isDeselected;
    private bool _isOneWay;
    private bool _isLineOneWay;

    // Everything as the printer is when it is turned on, with the top of the page where the paper is. What is gathered
    // is lost, and on the FX-80 so are the characters that a program made (volume 1, chapter 15; FX-850 manual, A-9).
    private void Reset()
    {
        _line.Clear();
        ResetPage();
        _isElite = false;
        _isProportional = false;
        _isCompressed = false;
        _isEmphasized = false;
        _isDoubleStrike = false;
        _isItalic = false;
        _isUnderlined = false;
        _ink = PrinterInk.Black;
        _isLineWide = false;
        _isWide = false;
        _isTall = false;
        _notTallFeed = -1;
        _script = LineStyles.None;
        _isQuality = false;
        _qualityTypeface = FxTypeface.Roman;
        _isHalfSpeed = false;
        _justification = Justification.Left;
        _characterSpace = 0;
        _leftPlace = 0;
        _rightPlace = EpsonPaper.LineLength;
        _hasRightMargin = false;
        _place = 0;
        SetDefaultTabs();
        for (int channel = 0; channel < Channels; channel++)
        {
            _verticalTabs[channel] = [];
        }

        _verticalChannel = 0;
        if (!IsFx850)
        {
            SetDefaultVerticalTabs();
            _definitions.Clear();
            _copiedTypeface = null;
        }

        _printsDefinitions = false;
        _eighthBit = null;
        _language = 0;
        _hasExtendedGraphics = false;
        _printsLowCodes = false;
        _printsHighCodes = false;
        _isOneWay = false;
        _isLineOneWay = false;
        for (byte density = 0; density < _pictureDensities.Length; density++)
        {
            _pictureDensities[density] = density;
        }
    }

    /// <inheritdoc/>
    private protected override void Take(byte value)
    {
        switch (_phase)
        {
            case InputPhase.Picture:
                TakePicture(value);
                return;
            case InputPhase.Definition when IsFx850:
                Define(value);
                return;
            case InputPhase.Numbers when _code is 'K' or 'L' or 'Y' or 'Z' or '*' or '^':
                break;
            default:
                if (_eighthBit is { } isSet) { value = (byte)(isSet ? value | 0x80 : value & 0x7F); }
                break;
        }

        switch (_phase)
        {
            case InputPhase.Text:
                TakeText(value);
                break;
            case InputPhase.Code:
                _phase = InputPhase.Text;
                TakeCode((char)(value & 0x7F));
                break;
            case InputPhase.Numbers:
                _numbers.Add(value);
                if (_numbers.Count == _numbersNeeded)
                {
                    _phase = InputPhase.Text;
                    TakeCommand();
                }

                break;
            case InputPhase.Tabs:
                TakeTab(value);
                break;
            case InputPhase.Definition:
                Define(value);
                break;
        }
    }

    private void TakeText(byte value)
    {
        if (_isDeselected)
        {
            if ((value & 0x7F) == 0x11) { _isDeselected = false; }
            return;
        }

        // The codes from 128 to 159 are the control codes with their eighth bit set, or characters, and so is 255 on
        // the FX-80. Those that do something are control codes even when ESC I has the lower ones print. The FX-850's
        // table with italics has no characters there, but a program's can be (ESC/P Reference Manual, ESC 6 and ESC I).
        bool isControl = (value & 0x7F) < 0x20 || value == 0x7F || (value == 0xFF && !IsFx850);
        bool hasCharacter = !IsFx850 || _hasExtendedGraphics || _printsDefinitions;
        bool isPrinted = value < 0x80 ? _printsLowCodes && !IsLowControl(value) : _printsHighCodes;
        if (isControl && !(isPrinted && hasCharacter))
        {
            TakeControl(value & 0x7F);
            return;
        }

        AddCharacter(Character(value));
    }

    private static bool IsLowControl(int code) => code is (>= 7 and <= 15) or (>= 17 and <= 20) or 24 or 27 or 127;

    private void TakeControl(int code)
    {
        switch (code)
        {
            case 0x08:
                Backspace();
                break;
            case 0x09:
                Tab();
                break;
            case 0x0A:
                EndLine();
                FeedLine();
                break;
            case 0x0B:
                EndLine();
                TabDown();
                break;
            case 0x0C:
                EndLine();
                FeedPage();
                break;
            case 0x0D:
                EndLine();
                if (FeedsAfterReturn) { FeedLine(); }
                break;
            case 0x0E:
                _isLineWide = true;
                break;
            case 0x0F:
                EmptyBuffer();
                _isCompressed = true;
                break;
            case 0x12:
                _isCompressed = false;
                break;
            case 0x13:
                _isDeselected = true;
                break;
            case 0x14:
                _isLineWide = false;
                break;
            case 0x18:
                CancelLine();
                break;
            case 0x1B:
                _phase = InputPhase.Code;
                break;
            case 0x7F:
                DeleteCharacter();
                break;
        }
    }

    // Commands without numbers are carried out here, and those with some once they are there.
    private void TakeCode(char code)
    {
        _code = code;
        int numbers = code switch
        {
            '!' or '-' or '/' or '3' or 'A' or 'C' or 'I' or 'J' or 'N' or 'Q' or 'R' or 'S' or 'U' or 'W' => 1,
            'l' or 'p' or 's' => 1,
            'K' or 'L' or 'Y' or 'Z' or '?' => 2,
            '*' or '&' or ':' or '^' => 3,
            '%' => IsFx850 ? 1 : 2,
            'i' or 'j' when !IsFx850 => 1,
            'r' when _model == FxPrinterModel.Jx80 => 1,
            ' ' or 'a' or 'k' or 't' or 'w' or 'x' or '\x19' when IsFx850 => 1,
            '$' or '\\' when IsFx850 => 2,
            _ => 0
        };

        if (numbers != 0)
        {
            _numbers.Clear();
            _numbersNeeded = numbers;
            _phase = InputPhase.Numbers;
            return;
        }

        switch (code)
        {
            case '\x0E' when IsFx850:
                _isLineWide = true;
                break;
            case '\x0F' when IsFx850:
                _isCompressed = true;
                break;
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
                EmptyBuffer();
                _isItalic = true;
                break;
            case '5':
                _isItalic = false;
                break;
            case '6':
                _printsHighCodes = true;
                break;
            case '7':
                _printsHighCodes = false;
                break;
            case '<':
                // A carriage return without a line feed, and the line after it from left to right.
                EndLine();
                _isLineOneWay = true;
                break;
            case '@':
                Reset();
                break;
            case 'B':
                StartVerticalTabs(channel: 0);
                break;
            case 'D':
                _tabs.Clear();
                _hasDefaultTabs = false;
                _listed = 0;
                _phase = InputPhase.Tabs;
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
                _isDoubleStrike = false;
                break;
            case 'M':
                _isElite = true;
                break;
            case 'O':
                _skippedLines = 0;
                break;
            case 'P':
                _isElite = false;
                break;
            case 'T':
                _script = LineStyles.None;
                break;
            case 'b':
                _numbers.Clear();
                _numbersNeeded = 1;
                _phase = InputPhase.Numbers;
                break;
        }
    }

    private void TakeCommand()
    {
        byte value = _numbers[0];
        int low = value & 0x7F;
        int digit = low is >= '0' and <= '9' ? low - '0' : low;
        switch (_code)
        {
            case '\\':
                MoveBy(BinaryPrimitives.ReadInt16LittleEndian([.. _numbers]) * PicaHalfDot);
                break;
            case '$':
                MoveTo(_leftPlace + (Word(0) * 2 * PicaHalfDot));
                break;
            case ' ':
                _characterSpace = low * PicaHalfDot;
                break;
            case '!':
                SelectModes(value);
                break;
            case '%':
                Switch(ref _printsDefinitions);
                break;
            case '&':
                // Then the characters come.
                _definedCode = _numbers[1];
                _lastDefinedCode = _numbers[2];
                _definitionCount = 0;
                if (_definedCode <= _lastDefinedCode) { _phase = InputPhase.Definition; }
                break;
            case '-':
                Switch(ref _isUnderlined);
                break;
            case '/':
                if (digit < Channels) { _verticalChannel = digit; }
                break;
            case '3':
                _lineSteps = value;
                break;
            case ':':
                // The printer's characters, for a program to change some. The FX-850 takes those of a typeface.
                int typeface = IsFx850 ? _numbers[1] & 0x7F : 0;
                if (typeface <= 1)
                {
                    _definitions.Clear();
                    _copiedTypeface = typeface == 0 ? FxTypeface.Roman : FxTypeface.SansSerif;
                }

                break;
            case '?':
                int picture = PictureCodes.IndexOf((char)low);
                int density = _numbers[1] & 0x7F;
                if (density >= '0') { density -= '0'; }
                if (picture >= 0 && density < Densities) { _pictureDensities[picture] = (byte)density; }
                break;
            case 'A':
                // The FX-80 takes the longest for a longer one (volume 1, chapter 7), and ESC/P has none.
                if (low <= LongestLineSpacing || !IsFx850)
                {
                    _lineSteps = Math.Min(low, LongestLineSpacing) * StepsPerDot;
                }

                break;
            case 'C':
                SetPageLength(low);
                break;
            case 'I':
                Switch(ref _printsLowCodes);
                if (IsFx850) { _printsHighCodes = _printsLowCodes; }
                break;
            case 'J':
                PrintPart();
                FeedPast(value);
                break;
            case 'K' or 'L' or 'Y' or 'Z':
                StartPicture(_pictureDensities[PictureCodes.IndexOf(_code)], Word(0));
                break;
            case '*' or '^':
                _hasNinthPin = _code == '^';
                StartPicture(digit, Word(1));
                break;
            case 'N':
                if (low != 0 && low * _lineSteps < PageSteps) { _skippedLines = low; }
                break;
            case 'Q':
                if (SetMargins(_leftPlace, value * MarginWidth)) { _hasRightMargin = true; }
                break;
            case 'R':
                if (low < Languages)
                {
                    EmptyBuffer();
                    _language = low;
                }

                break;
            case 'S':
                if (digit <= 1) { _script = digit == 0 ? LineStyles.Superscript : LineStyles.Subscript; }
                break;
            case 'U':
                Switch(ref _isOneWay);
                break;
            case 'W':
                Switch(ref _isWide);
                if (digit == 0) { _isLineWide = false; }
                break;
            case 'a':
                if (digit <= (int)Justification.Full) { _justification = (Justification)digit; }
                break;
            case 'b':
                if (digit < Channels) { StartVerticalTabs(digit); }
                break;
            case 'j':
                PrintLine();
                FeedOn(-value);
                break;
            case 'k':
                if (digit <= 1 && !_printsDefinitions)
                {
                    _qualityTypeface = digit == 0 ? FxTypeface.Roman : FxTypeface.SansSerif;
                }

                break;
            case 'l':
                SetMargins(value * MarginWidth, _rightPlace);
                break;
            case 'p':
                Switch(ref _isProportional);
                break;
            case 'r':
                if (low < Inks.Length) { _ink = Inks[low]; }
                break;
            case 's':
                Switch(ref _isHalfSpeed);
                break;
            case 't':
                if (low <= 1) { _hasExtendedGraphics = low == 1; }
                break;
            case 'w':
                // A page's first line isn't doubled when this comes in it, as there is nothing above (ESC/P Reference
                // Manual, ESC w).
                Switch(ref _isTall);
                if (digit <= 1) { _notTallFeed = IsAtTop ? Feeds : -1; }
                break;
            case 'x':
                Switch(ref _isQuality);
                break;
        }

        // Turns a mode on for 1 and off for 0, and takes the digits for them too.
        void Switch(ref bool mode)
        {
            if (digit <= 1) { mode = digit == 1; }
        }
    }

    // The colors of ESC r, of the ribbon's inks: black, magenta, blue, violet, yellow, orange and green.
    private static ReadOnlySpan<PrinterInk> Inks =>
    [
        PrinterInk.Black,
        PrinterInk.Magenta,
        PrinterInk.Cyan,
        PrinterInk.Magenta | PrinterInk.Cyan,
        PrinterInk.Yellow,
        PrinterInk.Yellow | PrinterInk.Magenta,
        PrinterInk.Yellow | PrinterInk.Cyan
    ];

    // How many languages ESC R has: the FX-80's nine, and with Norway's and Denmark's second the JX-80's eleven.
    private int Languages => _model switch
    {
        FxPrinterModel.Fx80 => 9,
        FxPrinterModel.Jx80 => 11,
        _ => FxFont.Languages
    };

    private int Densities => IsFx850 ? s_densities.Length : 7;

    private int Word(int index) => _numbers[index] | (_numbers[index + 1] << 8);

    // The modes that ESC ! has a bit for: the first five on the FX-80, and three more on the FX-850.
    private void SelectModes(int modes)
    {
        _isElite = (modes & 0x01) != 0;
        _isCompressed = (modes & 0x04) != 0;
        _isEmphasized = (modes & 0x08) != 0;
        _isDoubleStrike = (modes & 0x10) != 0;
        _isWide = (modes & 0x20) != 0;
        if (!_isWide) { _isLineWide = false; }
        if (IsFx850)
        {
            _isProportional = (modes & 0x02) != 0;
            _isItalic = (modes & 0x40) != 0;
            _isUnderlined = (modes & 0x80) != 0;
        }
    }

    // The page's length in lines, or after a 0 in inches.
    private void SetPageLength(int number)
    {
        if (_numbers.Count == 1)
        {
            if (number != 0)
            {
                SetPage(Math.Min(number, LongestPageLines) * _lineSteps);
            }
            else
            {
                _numbersNeeded = 2;
                _phase = InputPhase.Numbers;
                return;
            }
        }
        else if ((_numbers[1] & 0x7F) is > 0 and <= LongestPageInches and int inches)
        {
            SetPage(inches * EpsonPaper.StepsPerInch);
        }
        else
        {
            return;
        }

        _skippedLines = 0;
    }

    private void SetDefaultTabs()
    {
        _hasDefaultTabs = true;
        _tabs.Clear();
        for (int tab = 8 * PicaWidth; tab < EpsonPaper.LineLength; tab += 8 * PicaWidth)
        {
            _tabs.Add(tab);
        }
    }

    // The FX-80 has them at every other line of 1/6 inch, for as long as a page can be (volume 1, chapter 9).
    private void SetDefaultVerticalTabs()
    {
        for (int tab = 2 * DefaultLineSteps; tab < LongestPageInches * EpsonPaper.StepsPerInch; tab += 2 * DefaultLineSteps)
        {
            _verticalTabs[0].Add(tab);
        }
    }

    private void StartVerticalTabs(int channel)
    {
        _code = 'B';
        _verticalTabs[channel] = [];
        _tabChannel = channel;
        _listed = 0;
        _phase = InputPhase.Tabs;
    }

    // A list of tabs ends with a 0, or with a number that isn't greater than the one before. On the FX-80 a 128 is a 0
    // too (volume 2, appendix B), as it is when ESC > makes it of one.
    private void TakeTab(int value)
    {
        if (value <= _listed || (value == 0x80 && (!IsFx850 || _eighthBit == true)))
        {
            _phase = InputPhase.Text;
            return;
        }

        _listed = value;
        if (_code == 'D')
        {
            if (_tabs.Count < MaximumTabs) { _tabs.Add(value * ColumnWidth); }
        }
        else if (_verticalTabs[_tabChannel].Count < MaximumVerticalTabs)
        {
            _verticalTabs[_tabChannel].Add(value * _lineSteps);
        }
    }

    // Goes down to the channel's next tab, or to the next page after the last. In a channel without any a vertical tab
    // is a line feed on the FX-850, and the FX-80 stays on the line.
    private void TabDown()
    {
        List<int> tabs = _verticalTabs[_verticalChannel];
        if (tabs.Count != 0)
        {
            FeedTo(tabs);
        }
        else if (IsFx850)
        {
            FeedLine();
        }
    }

    private void StartPicture(int density, int columns)
    {
        // A density that the printer doesn't have still has its bytes taken, and nothing is printed of them.
        (int dots, bool canRepeat, int slowness) = density < Densities ? s_densities[density] : default;
        _pictureWidth = dots == 0 ? 0 : EpsonPaper.PlacesPerInch / dots;
        _pictureSlowness = slowness;
        _canRepeatDots = canRepeat;
        _lastPins = 0;
        _firstPins = -1;
        _pictureColumns = columns;
        if (columns != 0) { _phase = InputPhase.Picture; }
        else { _hasNinthPin = false; }
    }

    private void TakePicture(byte value)
    {
        if (_hasNinthPin && _firstPins < 0)
        {
            _firstPins = Pins(value);
            return;
        }

        // The ninth pin is the second byte's highest bit on the FX-80 (volume 1, chapter 11) and its lowest on later
        // printers (ESC/P Reference Manual, ESC ^).
        int ninthPin = (IsFx850 ? value & 1 : value >> 7) << 8;
        int pins = _hasNinthPin ? _firstPins | ninthPin : Pins(value);
        _firstPins = -1;
        if (_pictureWidth != 0) { AddColumn(pins); }
        if (--_pictureColumns == 0)
        {
            _phase = InputPhase.Text;
            _hasNinthPin = false;
        }
    }
}
