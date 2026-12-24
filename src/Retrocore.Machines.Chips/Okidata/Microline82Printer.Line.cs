// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Microline82Printer
{
    private readonly List<LineCell> _line = [];
    private LineEnd _lineEnd;

    // What the codes for the pitch and the length of lines have set last, and what the line has of them.
    private int _halfDot = PicaHalfDot;
    private bool _isWide;
    private bool _isShort;
    private int _lineHalfDot;
    private bool _isLineShort;

    // How many places the line has left for characters.
    private int _placesLeft;

    // How far the paper has moved already on its way to the next line.
    private int _fedSteps;

    // A short line starts 8 characters in from a long one's start, or 13 small ones, on the 82A, and at the same place
    // on the 83A.
    private int LineStart => (_isLineShort && _model == MicrolineModel.Ml82A, _lineHalfDot) switch
    {
        (false, _) => 0,
        (_, PicaHalfDot) => 8 * CharacterHalfDots * PicaHalfDot,
        _ => 13 * CharacterHalfDots * CondensedHalfDot
    };

    private int Capacity => (_model, _isLineShort, _lineHalfDot) switch
    {
        (MicrolineModel.Ml82A, false, PicaHalfDot) => 80,
        (MicrolineModel.Ml82A, false, _) => 132,
        (MicrolineModel.Ml82A, true, PicaHalfDot) => 64,
        (MicrolineModel.Ml82A, true, _) => 106,
        (_, false, PicaHalfDot) => 136,
        (_, false, _) => 224,
        (_, true, PicaHalfDot) => 80,
        _ => 132
    };

    private void Add(byte code)
    {
        if (code == 0x7F)
        {
            return;
        }

        if (_line.Count == 0)
        {
            if (_lineEnd == LineEnd.Full) { FeedLines(1); }
            _lineEnd = LineEnd.Done;
            _lineHalfDot = _halfDot;
            _isLineShort = _isShort;
            _placesLeft = Capacity;
        }

        LineCell cell = new(code, _isWide && _placesLeft > 1);
        _line.Add(cell);
        _placesLeft -= cell.Width;
        if (_placesLeft == 0)
        {
            PrintGathered();
            _lineEnd = LineEnd.Full;
            if (_fedSteps != 0)
            {
                FeedLines(1);
                _lineEnd = LineEnd.FullAndFed;
            }
        }
    }

    private void Return()
    {
        if (_line.Count != 0)
        {
            PrintGathered();
            bool isFed = _fedSteps != 0;
            if (isFed || FeedsAfterReturn) { FeedLines(1); }
            _lineEnd = isFed && !FeedsAfterReturn ? LineEnd.Fed : LineEnd.Done;
        }
        else if (_lineEnd == LineEnd.Full)
        {
            if (FeedsAfterReturn) { FeedLines(1); }
            _lineEnd = LineEnd.Done;
        }
        else if (_lineEnd == LineEnd.FullAndFed)
        {
            _lineEnd = FeedsAfterReturn ? LineEnd.Done : LineEnd.Fed;
        }
    }

    private void LineFeed() => Skip(lines: 1);

    private void PrintGathered()
    {
        _fedSteps = PrintLine(_line, LineStart, _lineHalfDot, _lineSteps);
        _line.Clear();
        if (_deselects)
        {
            _deselects = false;
            _isSelected = false;
        }
    }
}
