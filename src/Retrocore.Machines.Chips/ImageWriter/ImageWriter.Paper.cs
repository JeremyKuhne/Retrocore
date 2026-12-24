// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class ImageWriter
{
    private const int StepsAtSixLines = ImageWriterPaper.StepsPerInch / 6;
    private const int StepsAtEightLines = ImageWriterPaper.StepsPerInch / 8;
    private const int DefaultFormLines = 66;
    private const int MaximumFormLines = 96;

    // A line of the form: the vertical tabs B to F are bits 1 to 5. The first line and the last that is printed on, the
    // top and the bottom of the form, have bit 0; the bottom has bit 1 too, and nothing else.
    private const byte FormMark = 0x01;
    private const byte FormBottom = 0x03;
    private const byte FormCodeBase = 0x40;

    // What the ImageWriter II skips around a perforation, up to the top of the form: half an inch on each side of it when
    // the top is set half an inch below it, as the manual asks for (chapter 2).
    private const int SkippedSteps = ImageWriterPaper.StepsPerInch;

    private byte[] _form = [];
    private int _formLine;
    private int _lineSteps;
    private bool _isReverse;
    private bool _keepsPlaceOnLineFeed;

    // The ImageWriter II counts no lines, but the paper's steps: the form's length and how far down it the paper is.
    private int _pageSteps;
    private int _pagePlace;

    private int FeedStepsPerSecond => IsSecond ? 576 : 240;

    private bool SkipsPerforation => IsSecond && (_switchesB & 0x04) == 0;

    // The form at power-up: a page of lines that are all printed on, with the tab B on every sixth, and
    // the paper at its top.
    private void ResetForm()
    {
        _form = new byte[DefaultFormLines];
        for (int line = 6; line < _form.Length; line += 6)
        {
            _form[line] = 0x02;
        }

        _form[0] = FormMark;
        _form[^1] = FormBottom;
        _formLine = 0;
    }

    // Moves the paper by lines. The form counts them up whichever way the paper goes.
    private void Feed(int lines)
    {
        int steps = lines * _lineSteps;
        _paper.Feed(_isReverse ? -steps : steps);
        _formLine = (_formLine + lines) % _form.Length;
        Work(steps, FeedStepsPerSecond);
    }

    // Moves the ImageWriter II's paper by steps, and on past the perforation when it is to be skipped.
    private void FeedSteps(int steps)
    {
        Move(_isReverse ? -steps : steps);
        if (SkipsPerforation && !_isReverse && _pagePlace >= _pageSteps - SkippedSteps && _pageSteps > SkippedSteps)
        {
            Move(_pageSteps - _pagePlace);
        }

        void Move(int distance)
        {
            _paper.Feed(distance);
            _pagePlace = (((_pagePlace + distance) % _pageSteps) + _pageSteps) % _pageSteps;
            Work(Math.Abs(distance), FeedStepsPerSecond);
        }
    }

    // Goes to the next line; after the bottom of the first printer's form that is the top of the next.
    private void FeedLine()
    {
        if (IsSecond) { FeedSteps(_lineSteps); }
        else if (_form[_formLine] == FormBottom) { FeedForm(); }
        else { Feed(1); }
    }

    // The ImageWriter II's paper goes back to the top of the form that it is on when it feeds in reverse.
    private void FeedForm()
    {
        if (!IsSecond) { Feed(_form.Length - _formLine); }
        else if (!_isReverse) { FeedSteps(_pageSteps - _pagePlace); }
        else { FeedSteps(_pagePlace == 0 ? _pageSteps : _pagePlace); }
    }

    // Goes down to the next line of the form that a tab is on. Without one it goes to the bottom, or
    // from there to the next top.
    private void FeedToTab(int tab)
    {
        for (int line = _formLine + 1; line < _form.Length; line++)
        {
            if (_form[line] == FormBottom || (_form[line] & tab) != 0)
            {
                Feed(line - _formLine);
                return;
            }
        }

        FeedForm();
    }

    private void TakeLineCount(byte value)
    {
        switch ((char)value)
        {
            case >= '1' and <= '?' when _canFeed:
                EndLine();
                for (int count = value - '0'; count > 0; count--)
                {
                    FeedLine();
                }

                break;
            case >= 'A' and <= 'F' when !IsSecond:
                EndLine();
                FeedToTab(FormMark << (value - 'A'));
                break;
        }
    }

    // Takes the pairs of characters that give a form's lines, from its top to the top of the next one, or the 0 that
    // restores the form at power-up.
    private void TakeForm(byte value)
    {
        if (_arguments.Count == 0 && value == '0')
        {
            _phase = InputPhase.Text;
            ResetForm();
            return;
        }

        const byte TopCode = FormCodeBase | FormMark;
        if (value != RecordSeparator)
        {
            // What doesn't start as a form does, or never ends, isn't one.
            _arguments.Add(value);
            if (_arguments[0] != TopCode || _arguments.Count == BufferSize) { _phase = InputPhase.Text; }
            return;
        }

        _phase = InputPhase.Text;
        int lines = (_arguments.Count / 2) - 1;
        if (lines < 1 || _arguments[2 * lines] != TopCode)
        {
            return;
        }

        byte[] form = new byte[Math.Min(lines, MaximumFormLines)];
        for (int line = 0; line < form.Length; line++)
        {
            form[line] = (byte)(_arguments[2 * line] & ~FormCodeBase);
        }

        _form = form;
        _formLine = 0;
    }
}
