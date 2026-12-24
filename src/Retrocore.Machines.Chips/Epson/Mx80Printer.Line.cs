// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Mx80Printer
{
    private const int CompressedColumns = 132;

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

    // Compressed characters are printed at half the speed, and so are emphasized ones.
    private int Speed => HalfDot != PicaHalfDot || _isEmphasized ? 2 : 1;

    private void AddCharacter(byte code)
    {
        if (_isItalic && code is >= 0x20 and < 0x80) { code |= 0x80; }
        if (Mx80Font.Character(code) is not { } character)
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

        _line.Add(new(_place, width, character, HalfDot, Styles, width * Speed));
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

            int halfDot = width / 2;
            int work = halfDot == PicaHalfDot ? width : 2 * width;
            _line.Add(new(_place, width, Character: null, halfDot, LineStyles.None, work) { Dots = (ushort)pins });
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
                int width = place - _place;
                _line.Add(new(_place, width, Character: null, HalfDot, Styles, width * Speed));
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

    /// <inheritdoc/>
    private protected override void EndLine()
    {
        PrintLine();
        _place = 0;
        _isLineWide = false;
        _isBackspaced = false;
        _isLineOneWay = false;
    }
}
