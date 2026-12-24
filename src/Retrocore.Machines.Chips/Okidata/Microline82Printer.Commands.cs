// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Microline82Printer
{
    // How many runs of lines and channels the memory for the vertical format has, and how many lines a run has.
    private const int MostFormatEntries = 53;
    private const int MostRunLines = 128;

    // Where the channels of the vertical format are, in lines from its start, and how many lines it has.
    private readonly List<(int Channel, int Line)> _channels = [];
    private int _formatLines;

    // How many runs and channels it has, and how many lines the run that it ends with has so far, 0 after a channel.
    private int _formatEntries;
    private int _runLines;

    // The line of it that the paper is at.
    private int _formatLine;

    private InputPhase _phase;
    private int _tens;
    private bool _isSelected = true;
    private bool _deselects;

    private int _lineSteps = WideLineSteps;

    // How many lines the next page has, whether ESC F has set it, and how many are left of this one.
    private int _pageLines;
    private bool _hasOwnLength;
    private int _linesLeft;

    // The page length that the switch on the panel gives, in lines as they are now.
    private int SwitchedPageLines => PageInches * MicrolinePaper.StepsPerInch / _lineSteps;

    /// <inheritdoc/>
    private protected override void Take(byte value)
    {
        if (!_isSelected)
        {
            if (value == 0x11) { _isSelected = true; }
            return;
        }

        // Commands know the codes after ESC with their eighth bit set too, and digits by their lower four.
        InputPhase phase = _phase;
        _phase = InputPhase.Text;
        int digit = value & 0x0F;
        switch (phase)
        {
            case InputPhase.Text:
                if (value >= 0x20) { Add(value); }
                else { Control(value); }
                break;
            case InputPhase.Command:
                Command((byte)(value & 0x7F));
                break;
            case InputPhase.Channel:
                SkipToChannel(value);
                break;
            case InputPhase.SkipTens:
                _tens = digit;
                _phase = InputPhase.SkipOnes;
                break;
            case InputPhase.SkipOnes:
                int skipped = (10 * _tens) + digit;
                if (skipped != 0) { Skip(skipped); }
                break;
            case InputPhase.LengthTens:
                _tens = digit;
                _phase = InputPhase.LengthOnes;
                break;
            case InputPhase.LengthOnes:
                int lines = (10 * _tens) + digit;
                _hasOwnLength = lines != 0;
                _pageLines = _hasOwnLength ? lines : SwitchedPageLines;
                break;
            case InputPhase.Format:
                AddToFormat(value);
                break;
        }
    }

    /// <inheritdoc/>
    private protected override void FinishPage()
    {
        PrintGathered();
        _fedSteps = 0;
        _lineEnd = LineEnd.Done;
        _isSelected = true;
        SetTopOfForm();
    }

    private void Control(byte code)
    {
        switch (code)
        {
            case 0x0A:
                LineFeed();
                break;
            case 0x0B:
                _phase = InputPhase.Channel;
                break;
            case 0x0C:
                PrintGathered();
                FeedLines(_linesLeft);
                break;
            case 0x0D:
                Return();
                break;
            case 0x13:
                if (_line.Count == 0) { _isSelected = false; }
                else { _deselects = true; }
                break;
            case 0x14:
                if (_line.Count == 0)
                {
                    _channels.Clear();
                    _formatLines = 0;
                    _formatEntries = 0;
                    _runLines = 0;
                    _formatLine = 0;
                    _phase = InputPhase.Format;
                }

                break;
            case 0x18:
                _line.Clear();
                _isWide = false;
                break;
            case 0x1B:
                _phase = InputPhase.Command;
                break;
            case 0x1D:
                _halfDot = CondensedHalfDot;
                _isWide = false;
                break;
            case 0x1E:
                _halfDot = PicaHalfDot;
                _isWide = false;
                break;
            case 0x1F:
                _isWide = true;
                break;
        }
    }

    private void Command(byte code)
    {
        switch (code)
        {
            case 0x0B:
                _phase = InputPhase.SkipTens;
                break;
            case (byte)'5':
                SetTopOfForm();
                break;
            case (byte)'6':
                SetLineSteps(WideLineSteps);
                break;
            case (byte)'8':
                SetLineSteps(CloseLineSteps);
                break;
            case (byte)'A':
                _isShort = false;
                break;
            case (byte)'B':
                _isShort = true;
                break;
            case (byte)'F':
                _phase = InputPhase.LengthTens;
                break;
        }
    }

    private void SetLineSteps(int steps)
    {
        _lineSteps = steps;
        if (!_hasOwnLength) { _pageLines = SwitchedPageLines; }
    }

    private void SetTopOfForm()
    {
        _linesLeft = _pageLines;
        _formatLine = 0;
    }

    // A space is a line, and a channel is at the line that the spaces before it come to.
    private void AddToFormat(byte code)
    {
        int channel = code & 0x0F;
        if (!IsChannelCode(code))
        {
            _phase = InputPhase.Format;
            return;
        }

        if (channel == 0x0F)
        {
            return;
        }

        if (channel != 0)
        {
            _channels.Add((channel, _formatLines));
            _formatEntries++;
            _runLines = 0;
        }
        else if (_runLines < MostRunLines)
        {
            if (_runLines == 0) { _formatEntries++; }
            _runLines++;
            _formatLines++;
        }

        // The first code of the last entry ends the format, even a space that others follow.
        if (_formatEntries < MostFormatEntries) { _phase = InputPhase.Format; }
    }

    // Goes to the next line that has the channel, a whole format on when it is the one that the paper is at. One that
    // the format doesn't have is passed over.
    private void SkipToChannel(byte code)
    {
        if (!IsChannelCode(code) || _formatLines == 0)
        {
            return;
        }

        int lines = int.MaxValue;
        foreach ((int channel, int line) in _channels)
        {
            if (channel != (code & 0x0F)) { continue; }
            int distance = (line - _formatLine + _formatLines) % _formatLines;
            lines = Math.Min(lines, distance == 0 ? _formatLines : distance);
        }

        if (lines != int.MaxValue) { EndLine(lines); }
    }

    // A space, a channel or the end of the format, with or without the eighth bit.
    private static bool IsChannelCode(byte code) => (code & 0x60) == 0x20;

    // The line that graphics have fed for a line feed to come is the first of those that ESC VT skips.
    private void Skip(int lines)
    {
        if (_line.Count == 0 && _lineEnd is LineEnd.Fed or LineEnd.FullAndFed)
        {
            _lineEnd = LineEnd.Done;
            lines--;
            if (lines == 0) { return; }
        }

        EndLine(lines);
    }

    private void EndLine(int lines)
    {
        PrintGathered();
        FeedLines(lines);
    }

    private void FeedLines(int lines)
    {
        _lineEnd = LineEnd.Done;

        // The paper has moved a part of the way already for the lower half of graphics.
        Feed((lines * _lineSteps) - _fedSteps);
        _fedSteps = 0;
        _linesLeft -= lines;
        while (_linesLeft <= 0) { _linesLeft += _pageLines; }
        if (_formatLines != 0) { _formatLine = (_formatLine + lines) % _formatLines; }
    }
}
