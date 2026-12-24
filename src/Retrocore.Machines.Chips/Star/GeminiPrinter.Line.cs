// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class GeminiPrinter
{
    private const int EliteHalfDot = 10;

    private int _place;
    private int _leftPlace;
    private int _rightPlace;
    private int _halfDot;
    private bool _isEmphasized;
    private bool _isDoubleStrike;
    private bool _isItalic;
    private bool _isUnderlined;
    private bool _isLineWide;
    private bool _isWide;
    private LineStyles _script;

    // The space of a character that margins and tabs count.
    private int ColumnWidth => CharacterHalfDots * _halfDot;

    private bool PrintsWide => _isWide || _isLineWide;

    private int CharacterWidth => PrintsWide ? 2 * ColumnWidth : ColumnWidth;

    // The other pitches print as if it was off (chapter 9, ESC E).
    private bool PrintsEmphasized => _isEmphasized && _halfDot == PicaHalfDot;

    private bool PrintsSmall => !PrintsWide && !PrintsEmphasized;

    // The right margin, or the end of the head's 8 inches, which condensed characters stop short of.
    private int LineEnd => Math.Min(_rightPlace, ColumnWidth * _halfDot switch
    {
        PicaHalfDot => 80,
        EliteHalfDot => 96,
        _ => 136
    });

    private LineStyles Styles
    {
        get
        {
            LineStyles styles = PrintsSmall ? _script : LineStyles.None;
            if (PrintsWide) { styles |= LineStyles.Wide; }
            if (PrintsEmphasized) { styles |= LineStyles.Emphasized; }
            if (_isDoubleStrike) { styles |= LineStyles.DoubleStrike; }
            if (_isUnderlined) { styles |= LineStyles.Underlined; }
            return styles;
        }
    }

    private void AddCharacter(byte code)
    {
        EpsonCharacter? own = GeminiFont.Character(code, _country, _isItalic);
        EpsonCharacter? character = _usesDefinitions ? Defined(code, own) : own;
        if (own is null || character is null)
        {
            return;
        }

        if (_place + CharacterWidth > LineEnd)
        {
            // The next line isn't wide with this one.
            EndLine();
            FeedLine();
        }

        int width = CharacterWidth;
        int speed = (PrintsWide ? 2 : 1) * (PrintsEmphasized ? 2 : 1);
        LineItem item = new(_place, width, character, _halfDot, Styles, CharacterHalfDots * PicaHalfDot * speed);
        _line.Add(item with { Code = code, Own = own });
        _place += width;
    }

    // The dots of a picture that don't fit on the line aren't printed.
    private void AddColumn(byte dots)
    {
        if (_place + _pictureWidth <= EpsonPaper.LineLength)
        {
            int pins = 0;
            for (int pin = 0; pin < 8; pin++)
            {
                if ((dots & (0x80 >> pin)) != 0) { pins |= 1 << pin; }
            }

            int work = _pictureWidth * (_isPictureSlow ? 2 : 1);
            LineItem item = new(_place, _pictureWidth, Character: null, _pictureWidth / 2, LineStyles.None, work);
            _line.Add(item with { Dots = (ushort)pins });
            _place += _pictureWidth;
        }
    }

    // A tab at a column has as many columns before it, less one.
    private void Tab()
    {
        foreach (int tab in _tabs)
        {
            int place = (tab - 1) * ColumnWidth;
            if (place > _place)
            {
                MoveTo(place);
                return;
            }
        }
    }

    // Moves right without printing; a character after the end of the line starts the next one.
    private void MoveTo(int place)
    {
        int width = Math.Min(place, LineEnd) - _place;
        if (width > 0)
        {
            _line.Add(new(_place, width, Character: null, _halfDot, Styles & ~LineStyles.Underlined, width));
            _place += width;
        }
    }

    private void Backspace()
    {
        PrintLine();
        _place = Math.Max(Math.Min(_place, _leftPlace), _place - CharacterWidth);
    }

    private void DeleteCharacter()
    {
        if (_line is [.., { Character: not null } last])
        {
            _line.RemoveAt(_line.Count - 1);
            _place = last.Place;
        }
    }

    // Takes up the pitch that a number stands for.
    private void SetPitch(int pitch) => _halfDot = pitch switch
    {
        1 => PicaHalfDot,
        2 => EliteHalfDot,
        3 => CompressedHalfDot,
        _ => _halfDot
    };

    /// <inheritdoc/>
    private protected override void EndLine()
    {
        PrintLine();
        _place = _leftPlace;
        _isLineWide = false;
    }
}
