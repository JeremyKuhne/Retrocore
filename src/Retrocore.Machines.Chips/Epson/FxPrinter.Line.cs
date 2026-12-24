// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Chips;

public sealed partial class FxPrinter
{
    private const int PicaWidth = CharacterHalfDots * PicaHalfDot;
    private const int EliteHalfDot = 10;
    private const int CompressedEliteHalfDot = 6;

    // How many compressed characters the FX-80 has in a line until ESC Q has it take the 137 that fit.
    private const int CompressedColumns = 132;

    private int _place;
    private int _leftPlace;
    private int _rightPlace;
    private bool _hasRightMargin;
    private Justification _justification;
    private int _characterSpace;

    private bool _isElite;
    private bool _isProportional;
    private bool _isCompressed;
    private bool _isEmphasized;
    private bool _isDoubleStrike;
    private bool _isItalic;
    private bool _isUnderlined;
    private PrinterInk _ink = PrinterInk.Black;
    private bool _isLineWide;
    private bool _isWide;
    private bool _isTall;

    // How often the paper was fed when ESC w came in a page's first line, or -1.
    private int _notTallFeed = -1;
    private LineStyles _script;
    private FxTypeface _qualityTypeface;
    private bool _isQuality;
    private bool _isHalfSpeed;

    private bool IsProportional => _isProportional && (IsFx850 || !_isElite);

    private bool IsEmphasized => IsFx850 ? _isEmphasized : !_isElite && (_isEmphasized || _isProportional);

    private bool IsWide => _isWide || _isLineWide;

    private bool IsTall => _isTall && _notTallFeed != Feeds;

    private FxTypeface Typeface => !_isQuality
        ? FxTypeface.Draft
        : _printsDefinitions && _copiedTypeface is { } copied ? copied : _qualityTypeface;

    private int HalfDot
    {
        get
        {
            bool isCompressed = _isCompressed && !IsTall;
            if (!IsFx850)
            {
                return _isElite ? EliteHalfDot : isCompressed && !IsEmphasized ? CompressedHalfDot : PicaHalfDot;
            }

            return (_isProportional, _isElite, isCompressed) switch
            {
                (true, _, _) => PicaHalfDot,
                (_, true, true) => CompressedEliteHalfDot,
                (_, true, _) => EliteHalfDot,
                (_, _, true) => CompressedHalfDot,
                _ => PicaHalfDot
            };
        }
    }

    // The space of a character that tabs count: proportional ones are taken for pica.
    private int ColumnWidth => CharacterHalfDots * HalfDot;

    // The one that margins count: the FX-850's are in the current size, with its double width and space between
    // characters (FX-850 manual, 8-19; ESC/P Reference Manual, ESC l).
    private int MarginWidth => IsFx850 ? (ColumnWidth + _characterSpace) * (IsWide ? 2 : 1) : ColumnWidth;

    private int LineEnd => !IsFx850 && !_hasRightMargin && HalfDot == CompressedHalfDot
        ? CompressedColumns * ColumnWidth
        : _rightPlace;

    private int CharacterWidth(EpsonCharacter character) =>
        (((IsProportional ? character.Width : CharacterHalfDots) * HalfDot) + _characterSpace) * (IsWide ? 2 : 1);

    private LineStyles Styles
    {
        get
        {
            // The FX-80 strikes proportional characters once and never makes them small.
            bool isSingle = IsProportional && !IsFx850;
            LineStyles script = IsTall || isSingle ? LineStyles.None : _script;
            LineStyles styles = script;
            if (script != 0 || (_isDoubleStrike && !isSingle && !_isQuality)) { styles |= LineStyles.DoubleStrike; }
            if (IsWide) { styles |= LineStyles.Wide; }
            if (IsEmphasized) { styles |= LineStyles.Emphasized; }
            if (_isUnderlined) { styles |= LineStyles.Underlined; }
            return IsTall ? styles | LineStyles.Tall : styles;
        }
    }

    /// <inheritdoc/>
    private protected override void EndLine() => EndLine(isFull: false);

    private void EndLine(bool isFull)
    {
        Justify(isFull);
        PrintLine();
        _place = _leftPlace;
        _isLineWide = false;
        _isLineOneWay = false;
    }

    // The FX-80 prints what is gathered before it changes some modes (volume 2, appendix B and D).
    private void EmptyBuffer()
    {
        if (!IsFx850) { PrintLine(); }
    }

    // Prints what is gathered before a command that goes on from there. A line that is to be justified stays whole.
    private void PrintPart()
    {
        if (_justification == Justification.Left) { PrintLine(); }
    }

    private void AddCharacter(EpsonCharacter character)
    {
        int width = CharacterWidth(character);
        if (_place + width > LineEnd)
        {
            WrapLine(goesOn: !character.IsBlank);
            if (_justification == Justification.Full && character.IsBlank)
            {
                return;
            }

            width = CharacterWidth(character);
        }

        LineStyles styles = Styles;
        bool isWide = IsWide;
        int halfDot = HalfDot;
        int start = IsProportional ? character.Start : 0;
        _line.Add(new(_place, width, character, halfDot, styles, Work(width, styles))
        {
            Shift = -start * halfDot * (isWide ? 2 : 1),
            Face = FxFont.Face(Typeface, IsProportional),
            Pitch = (ColumnWidth + _characterSpace) * (isWide ? 2 : 1),
            Ink = _ink
        });

        _place += width;
    }

    // Starts the next line, with the word that didn't fit when both ends are to be at the margins. The blank after a
    // word that did is left out.
    private void WrapLine(bool goesOn)
    {
        List<LineItem> word = [];
        if (_justification == Justification.Full && goesOn)
        {
            int start = _line.FindLastIndex(item => item.IsBlank) + 1;
            if (start > 0)
            {
                word.AddRange(_line[start..]);
                _line.RemoveRange(start, _line.Count - start);
            }
        }

        EndLine(isFull: true);
        FeedLine();
        foreach (LineItem item in word)
        {
            _line.Add(item with { Place = _place });
            _place += item.Width;
        }
    }

    // Moves what is gathered to where ESC a has it. A line that isn't full is spread over the width only when it takes
    // three quarters of it (ESC/P Reference Manual, C-72).
    private void Justify(bool isFull)
    {
        if (_justification == Justification.Left)
        {
            return;
        }

        while (_line is [.., { IsBlank: true }])
        {
            _line.RemoveAt(_line.Count - 1);
        }

        if (_line.Count == 0)
        {
            return;
        }

        Span<LineItem> line = CollectionsMarshal.AsSpan(_line);
        int width = _line.Max(item => item.Place + item.Width) - _leftPlace;
        int space = Math.Max(0, _rightPlace - _leftPlace - width);
        if (_justification != Justification.Full)
        {
            int offset = _justification == Justification.Centered ? space / 2 : space;
            foreach (ref LineItem item in line)
            {
                item = item with { Place = item.Place + offset };
            }

            return;
        }

        int blanks = 0;
        foreach (LineItem item in line)
        {
            if (item.IsBlank) { blanks++; }
        }

        if (blanks == 0 || (!isFull && 4 * width <= 3 * (_rightPlace - _leftPlace)))
        {
            return;
        }

        int passed = 0;
        foreach (ref LineItem item in line)
        {
            int before = space * passed / blanks;
            if (item.IsBlank) { passed++; }
            int after = space * passed / blanks;
            item = item with { Place = item.Place + before, Width = item.Width + after - before };
        }
    }

    // The dots of a picture that don't fit between the margins aren't printed. Of two that are side by side in a
    // density where a pin can't strike again that soon, the second isn't.
    private void AddColumn(int pins)
    {
        if (_place + _pictureWidth <= _rightPlace)
        {
            if (!_canRepeatDots)
            {
                pins &= ~_lastPins;
                _lastPins = pins;
            }

            int work = ((_pictureWidth * _pictureSlowness) + 1) / FullSpeed;
            _line.Add(new(_place, _pictureWidth, Character: null, HalfDot: 0, LineStyles.None, work)
            {
                Dots = (ushort)pins,
                Ink = _ink
            });

            _place += _pictureWidth;
        }
    }

    // The next tab, whose way isn't underlined. The FX-80's own tabs are twice as far apart in double width (volume 2,
    // appendix D).
    private void Tab()
    {
        if (_justification != Justification.Left)
        {
            return;
        }

        PrintLine();
        int scale = _hasDefaultTabs && IsWide && !IsFx850 ? 2 : 1;
        foreach (int tab in _tabs)
        {
            int place = _leftPlace + (scale * tab);
            if (place > _place)
            {
                if (place < _rightPlace) { _place = place; }
                break;
            }
        }
    }

    private void Backspace()
    {
        if (_justification is Justification.Left or Justification.Centered)
        {
            PrintPart();
            _place = Math.Max(_leftPlace, _place - ((ColumnWidth + _characterSpace) * (IsWide ? 2 : 1)));
        }
    }

    private void DeleteCharacter()
    {
        if (_line is [.., { Character: not null } last])
        {
            _line.RemoveAt(_line.Count - 1);
            _place = last.Place;
        }
    }

    // The FX-850 goes to the left margin (ESC/P Reference Manual, CAN), and the FX-80 to where the lost text started.
    private void CancelLine()
    {
        if (IsFx850) { _place = _leftPlace; }
        else if (_line.Count != 0) { _place = _line.Min(item => item.Place); }
        _line.Clear();
    }

    // Margins lose the line that is gathered, and the tabs with it. Those that can't be are left out.
    private bool SetMargins(int left, int right)
    {
        if (right > EpsonPaper.LineLength || right - left < MinimumWidth)
        {
            return false;
        }

        _leftPlace = left;
        _rightPlace = right;
        _line.Clear();
        _place = left;
        SetDefaultTabs();
        return true;
    }

    // The FX-80's margins can be as close as two pica characters, three elite ones or four compressed ones, and the
    // FX-850's as one that is twice as wide.
    private int MinimumWidth => IsFx850 ? 2 * PicaWidth : ColumnWidth * HalfDot switch
    {
        EliteHalfDot => 3,
        CompressedHalfDot => 4,
        _ => 2
    };

    // Goes left or right. The way to the right is underlined, as of those the ESC/P Reference Manual only names ESC $
    // and the way to the left as not being (ESC -).
    private void MoveBy(int distance)
    {
        int start = _place;
        MoveTo(_place + distance);
        if (_isUnderlined && _place > start)
        {
            _line.Add(new(start, _place - start, Character: null, HalfDot, Styles, Work: _place - start)
            {
                Ink = _ink
            });
        }
    }

    // Goes to a place between the margins.
    private void MoveTo(int place)
    {
        if (place >= _leftPlace && place <= _rightPlace)
        {
            PrintPart();
            _place = place;
        }
    }

    // The head goes half as fast for characters that are struck in more ways than one, and for near letter quality slow
    // enough that two passes print 45 characters a second.
    private int Work(int width, LineStyles styles)
    {
        const LineStyles Slow = LineStyles.Emphasized | LineStyles.Tall;
        if (_isQuality)
        {
            return width * 22 / 9;
        }

        return _isHalfSpeed || (styles & Slow) != 0 ? 2 * width : width;
    }
}
