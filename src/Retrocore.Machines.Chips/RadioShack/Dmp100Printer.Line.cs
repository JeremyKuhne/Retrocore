// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Chips;

public sealed partial class Dmp100Printer
{
    private const int LineColumns = 480;
    private const int CharacterColumns = 6;

    // The dots of a column.
    private const int Dots = 7;

    // The paper's steps: a line of characters, one of a picture, and those before an underline's pass.
    private const int CharacterLineSteps = 3;
    private const int GraphicLineSteps = 2;
    private const int UnderlineSteps = 2;

    // The mechanism's times: columns a second at 18 to a turn of the platen, or on the way back, and milliseconds.
    private const int ColumnsPerSecond = 300;
    private const int ReturnColumnsPerSecond = 1200;
    private const int MillisecondsPerSecond = 1000;
    private const int StartMilliseconds = 160;
    private const int StepMilliseconds = 66;
    private const int ReadyMilliseconds = 66;

    // The printer's memory for a line: each column's dots, bit 0 the top one, and what they are of.
    private readonly byte[] _dots = new byte[LineColumns];
    private readonly bool[] _isPicture = new bool[LineColumns];
    private readonly bool[] _hasUnderline = new bool[LineColumns];
    private readonly List<(int Column, int Width, char Character, PrintedStyles Styles)> _characters = [];

    // The next column, and the one after the last that is written.
    private int _column;
    private int _end;

    // How far an underline that waits for its pass goes, and how far out the head is.
    private int _underlineEnd;
    private int _head;

    private void AddCharacter(byte code)
    {
        int copies = _isWide ? 2 : 1;
        int width = CharacterColumns * copies;
        if (_column + width > LineColumns) { WrapLine(); }
        int start = _column;
        _characters.RemoveAll(other => other.Column < start + width && start < other.Column + other.Width);

        // 127 is a blank too.
        char character = code == 0x7F ? ' ' : (char)code;
        _characters.Add((start, width, character, _isUnderlined ? PrintedStyles.Underline : PrintedStyles.None));

        ReadOnlySpan<byte> columns = Dmp100Font.Columns(code);
        for (int column = 0; column < width; column++)
        {
            int index = column / copies;
            Write(index < columns.Length ? columns[index] : (byte)0, isPicture: false);
        }

        WrapFullLine();
    }

    private void AddPicture(byte value)
    {
        int column = _column;
        _characters.RemoveAll(other => other.Column <= column && column < other.Column + other.Width);
        Write((byte)(value & 0x7F), isPicture: true);
        WrapFullLine();
    }

    private void Write(byte dots, bool isPicture)
    {
        _dots[_column] = dots;
        _isPicture[_column] = isPicture;
        _hasUnderline[_column] |= _isUnderlined;
        _column++;
        _end = Math.Max(_end, _column);
        if (_isUnderlined) { _underlineEnd = Math.Max(_underlineEnd, _column); }
    }

    private void WrapFullLine()
    {
        if (_column == LineColumns) { WrapLine(); }
    }

    private void WrapLine()
    {
        PrintLine();
        FeedLine();
    }

    // Prints what is gathered but for its underlines. The next column is the line's first; the head is still out.
    private void PrintLine()
    {
        if (_end != 0)
        {
            foreach ((int column, int width, char character, PrintedStyles styles) in _characters)
            {
                _paper.Mark(
                    column * Dmp100Paper.GridColumns,
                    width * Dmp100Paper.GridColumns,
                    character,
                    styles);
            }

            for (int column = 0; column < _end; column++)
            {
                if (_dots[column] != 0) { Strike(column, _dots[column], _isPicture[column]); }
            }

            PassOver(_end);
            _characters.Clear();
            Array.Clear(_dots);
            Array.Clear(_isPicture);
            _end = 0;
        }

        _column = 0;
    }

    private void FeedLine()
    {
        int steps = _isGraphic ? GraphicLineSteps : CharacterLineSteps;
        if (_underlineEnd != 0)
        {
            GoBack(UnderlineSteps);
            steps -= UnderlineSteps;
            for (int column = 0; column < _underlineEnd; column++)
            {
                if (_hasUnderline[column]) { Strike(column, dots: 1, isPicture: false); }
            }

            PassOver(_underlineEnd);
            Array.Clear(_hasUnderline);
            _underlineEnd = 0;
        }

        GoBack(steps);
    }

    /// <inheritdoc/>
    private protected override void EndLine()
    {
        PrintLine();
        if (_underlineEnd != 0) { FeedLine(); }
        else { GoBack(steps: 0); }
    }

    private void PassOver(int columns)
    {
        _head = columns;
        Work(StartMilliseconds, MillisecondsPerSecond);
        Work(columns, ColumnsPerSecond);
        _paper.TearOff();
    }

    // Feeds the paper while the head, if it is out, goes back to the left.
    private void GoBack(int steps)
    {
        _paper.Feed(steps);
        int time = steps * StepMilliseconds;
        if (_head != 0)
        {
            time = Math.Max(time, _head * MillisecondsPerSecond / ReturnColumnsPerSecond) + ReadyMilliseconds;
            _head = 0;
        }

        Work(time, MillisecondsPerSecond);
    }

    private void Strike(int column, byte dots, bool isPicture) =>
        _paper.Strike(column * Dmp100Paper.GridColumns, dots, isPicture);
}
