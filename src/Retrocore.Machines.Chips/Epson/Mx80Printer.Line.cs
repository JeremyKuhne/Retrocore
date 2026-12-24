// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;

namespace Retrocore.Machines.Chips;

public sealed partial class Mx80Printer
{
    // Half a dot at 10 characters to the inch and in the compressed mode, whose 17.16 to the inch come out as 17.14,
    // and how many of them a character is wide.
    private const int PicaHalfDot = EpsonPaper.PlacesPerInch / 120;
    private const int CompressedHalfDot = 7;
    private const int CharacterHalfDots = 12;

    private const int CompressedColumns = 132;

    // The bottom pin, which underlines, and the first pin that prints a subscript.
    private const int UnderlinePin = 0x100;
    private const int SubscriptPin = 4;

    // The characters, tabs and pictures of the line that is gathered, and the pins that strike in each column of the
    // paper's grid in the head's two passes over them. Pictures are in the first.
    private readonly List<LineItem> _line = [];
    private readonly ushort[] _firstPass = new ushort[EpsonPaper.LineColumns];
    private readonly ushort[] _secondPass = new ushort[EpsonPaper.LineColumns];
    private readonly ushort[] _pictures = new ushort[EpsonPaper.LineColumns];

    private int _place;
    private int _marginPlace;
    private bool _isCompressed;
    private bool _isEmphasized;
    private bool _isDoubleStrike;
    private bool _isItalic;
    private bool _isUnderlined;
    private bool _isLineWide;
    private bool _isWide;
    private LineStyles _script;
    private bool _isBackspaced;

    // How far double strikes have the paper below where the line is.
    private int _sag;

    private int HalfDot => _isCompressed && !_isEmphasized ? CompressedHalfDot : PicaHalfDot;

    // The space of a character that margins and tabs count.
    private int CharacterWidth => CharacterHalfDots * HalfDot;

    private bool PrintsWide => _isWide || _isLineWide;

    // The right margin, or the end of the head's 8 inches, which compressed characters stop short of.
    private int LineEnd => Math.Min(
        _marginPlace,
        HalfDot == CompressedHalfDot ? CompressedColumns * CharacterWidth : EpsonPaper.LineLength);

    private LineStyles Styles
    {
        get
        {
            LineStyles styles = _script != 0 || _isDoubleStrike ? LineStyles.DoubleStrike : 0;
            if (PrintsWide) { styles |= LineStyles.Wide; }
            if (_isEmphasized) { styles |= LineStyles.Emphasized; }
            if (_isUnderlined) { styles |= LineStyles.Underlined; }

            // Wide and emphasized characters aren't made small, but are struck twice (appendix T).
            return PrintsWide || _isEmphasized ? styles : styles | _script;
        }
    }

    private void AddCharacter(byte character)
    {
        if (_isItalic && character is >= 0x20 and < 0x80) { character |= 0x80; }
        if (Mx80Font.Columns(character).IsEmpty)
        {
            return;
        }

        int width = Width();
        if (_place + width > LineEnd)
        {
            // The next line isn't wide with this one.
            EndLine();
            FeedLine();
            width = Width();
        }

        _line.Add(new(_place, width, character, HalfDot, Styles));
        _place += width;
        _isBackspaced = false;

        int Width() => CharacterWidth * (PrintsWide ? 2 : 1);
    }

    // The dots of a picture that don't fit on the line aren't printed.
    private void AddColumn(byte dots, int width)
    {
        if (_place + width <= EpsonPaper.LineLength)
        {
            int pins = 0;
            for (int pin = 0; pin < 8; pin++)
            {
                if ((dots & (0x80 >> pin)) != 0) { pins |= 1 << pin; }
            }

            _line.Add(new(_place, width, Character: null, HalfDot: width / 2, LineStyles.None, (ushort)pins));
            _place += width;
            _isBackspaced = false;
        }
    }

    // A tab past the right margin has the next character start a line, as the last one of chapter 9's program does.
    private void Tab()
    {
        int column = _place / CharacterWidth;
        foreach (int tab in _tabs)
        {
            int place = Math.Min(tab * CharacterWidth, LineEnd);
            if (tab > column && place > _place)
            {
                _line.Add(new(_place, place - _place, Character: null, HalfDot, Styles));
                _place = place;
                _isBackspaced = false;
                break;
            }
        }
    }

    // Prints the line and goes back by a character. After the first of several, the width of wide ones doesn't count.
    private void Backspace()
    {
        PrintLine();
        _place = Math.Max(0, _place - (CharacterWidth * (PrintsWide && !_isBackspaced ? 2 : 1)));
        _isBackspaced = true;
    }

    private void DeleteCharacter()
    {
        if (_line is [.., { Character: not null } last])
        {
            _line.RemoveAt(_line.Count - 1);
            _place = last.Place;
            _isBackspaced = false;
        }
    }

    // Prints what is gathered before a change out of double strike or into another kind of it: the paper has then
    // moved.
    private void EndDoubleStrike()
    {
        foreach (LineItem item in _line)
        {
            if ((item.Styles & LineStyles.DoubleStrike) != 0)
            {
                PrintLine();
                return;
            }
        }
    }

    private void EndLine()
    {
        PrintLine();
        _place = 0;
        _isLineWide = false;
        _isBackspaced = false;
        _isLineOneWay = false;
    }

    // Has the head pass over what is gathered. The blanks at either end of it aren't underlined.
    private void PrintLine()
    {
        ReadOnlySpan<LineItem> line = CollectionsMarshal.AsSpan(_line);
        int last = line.Length - 1;
        while (last >= 0 && line[last].IsBlank)
        {
            last--;
        }

        bool isBlank = true;
        for (int index = 0; index < line.Length; index++)
        {
            LineItem item = line[index];
            isBlank &= item.IsBlank;
            if (item.Dots != 0) { AddPins(_pictures, item.Place, item.Dots); }
            if (item.Character is { } character) { StrikeCharacter(item, Mx80Font.Columns(character)); }
            if ((item.Styles & LineStyles.Underlined) != 0 && !isBlank && index <= last)
            {
                StrikeUnderline(item, isLast: index == last);
            }
        }

        if (last >= 0) { PassOver(line); }
        _line.Clear();
    }

    private void StrikeCharacter(LineItem item, ReadOnlySpan<ushort> columns)
    {
        LineStyles styles = item.Styles;
        bool isWide = (styles & LineStyles.Wide) != 0;
        for (int column = 0; column < columns.Length; column++)
        {
            int pins = columns[column];
            int place = item.Place + (column * item.HalfDot * (isWide ? 2 : 1));
            if (pins == 0)
            {
                continue;
            }

            if ((styles & (LineStyles.Superscript | LineStyles.Subscript)) != 0)
            {
                int shift = (styles & LineStyles.Subscript) != 0 ? SubscriptPin : 0;
                AddPins(_firstPass, place, EveryOther(pins) << shift);
                AddPins(_secondPass, place, EveryOther(pins >> 1) << shift);
                continue;
            }

            bool isDouble = (styles & LineStyles.DoubleStrike) != 0;
            for (int copy = 0; copy < (isWide ? 2 : 1); copy++)
            {
                int left = place + (2 * copy * item.HalfDot);
                Strike(left, pins, isDouble);
                if ((styles & LineStyles.Emphasized) != 0) { Strike(left + item.HalfDot, pins, isDouble); }
            }
        }
    }

    // The line goes on to the next character; the last one's is as wide as its dots.
    private void StrikeUnderline(LineItem item, bool isLast)
    {
        int step = 2 * item.HalfDot;
        int space = (item.Styles & LineStyles.Wide) != 0 ? 4 * item.HalfDot : step;
        int end = isLast ? item.Width - space : item.Width;
        for (int place = 0; place < end; place += step)
        {
            bool isDouble = (item.Styles & LineStyles.DoubleStrike) != 0;
            Strike(item.Place + place, UnderlinePin, isDouble);
            if ((item.Styles & LineStyles.Emphasized) != 0)
            {
                Strike(item.Place + place + item.HalfDot, UnderlinePin, isDouble);
            }
        }
    }

    private void Strike(int place, int pins, bool isDouble)
    {
        AddPins(_firstPass, place, pins);
        if (isDouble) { AddPins(_secondPass, place, pins); }
    }

    private static void AddPins(ushort[] pass, int place, int pins) =>
        pass[EpsonPaper.Column(place)] |= (ushort)pins;

    // The rows of a character that one pass of a small one has, by the pins that strike them.
    private static int EveryOther(int rows)
    {
        int pins = 0;
        for (int pin = 0; pin < (EpsonPaper.Pins + 1) / 2; pin++)
        {
            pins |= (rows >> pin) & (1 << pin);
        }

        return pins;
    }

    private void PassOver(ReadOnlySpan<LineItem> line)
    {
        bool isDouble = false;
        long work = 0;
        foreach (LineItem item in line)
        {
            isDouble |= (item.Styles & LineStyles.DoubleStrike) != 0;
            bool isSlow = item.HalfDot != PicaHalfDot || (item.Styles & LineStyles.Emphasized) != 0;
            work += isSlow ? 2 * item.Width : item.Width;
            if (item.Character is { } character)
            {
                int column = EpsonPaper.Column(item.Place);
                _paper.Mark(
                    column,
                    EpsonPaper.Column(item.Place + item.Width) - column,
                    Mx80Font.Unicode(character),
                    item.PrintedStyles);
            }
        }

        // With one way to print, the head first goes back.
        if (_isOneWay || _isLineOneWay) { work += line[^1].Place + line[^1].Width - line[0].Place; }
        Pass(_firstPass, work);
        if (isDouble)
        {
            Feed(1);
            _sag++;
            Pass(_secondPass, work);
        }

        _paper.TearOff();
    }

    private void Pass(ushort[] pins, long work)
    {
        for (int column = 0; column < pins.Length; column++)
        {
            if (_pictures[column] != 0) { _paper.Strike(column, _pictures[column], isPicture: true); }
            if (pins[column] != 0) { _paper.Strike(column, pins[column]); }
        }

        Array.Clear(_pictures);
        Array.Clear(pins);
        Work(work, PlacesPerSecond);
    }
}
