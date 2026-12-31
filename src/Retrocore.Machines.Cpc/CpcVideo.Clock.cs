// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Cpc;

/// <content>The clock, and the characters that are drawn together.</content>
public sealed partial class CpcVideo
{
    // Bounds the work of the next observation.
    private const int MostOwed = 4096;

    // The blocks of 16K that the 6845 can address.
    private const int VideoBlocks = 4;

    // The microseconds not drawn yet, and how many there can be before the interrupt could be asked for.
    private int _owed;
    private int _due = 1;

    // The blocks of RAM that may be read for what is owed, a bit for each.
    private int _shownBlocks;

    /// <summary>
    ///  Counts one microsecond, a character of the 6845's, and draws what is owed when the interrupt could be asked for.
    /// </summary>
    internal void Advance()
    {
        if (++_owed >= _due) { CatchUpAndFindNext(); }
    }

    /// <summary>
    ///  Draws what is owed if it may show a block of the RAM, which is about to change.
    /// </summary>
    /// <param name="block">The block of 16K, 0 to 7.</param>
    internal void CatchUpBeforeWrite(int block)
    {
        if ((_shownBlocks & (1 << block)) != 0) { CatchUp(); }
    }

    /// <summary>
    ///  Draws the microseconds that have passed.
    /// </summary>
    internal void CatchUp()
    {
        if (_owed != 0) { CatchUpAndFindNext(); }
    }

    private void CatchUpAndFindNext()
    {
        int characters = _owed;
        _owed = 0;
        while (characters > 0)
        {
            int count = Math.Min(characters, _beam.QuietCharacters(_crtc));
            if (count == 0)
            {
                Step();
                count = 1;
            }
            else
            {
                DrawRun(count);
            }

            characters -= count;
        }

        FindNextInterrupt();
    }

    // Finds the first microsecond in which the interrupt could be asked for: the end of the horizontal sync that makes
    // 52, or of the second after the vertical sync starts. The first may be at once, and the others are a line apart,
    // but for the one after a sync that is on now: it started where the register said then, which may have changed.
    private void FindNextInterrupt()
    {
        if (!_beam.HasSeen(_crtc))
        {
            // The 6845 was written or reset, and the beam hasn't seen what that changed.
            _due = 1;
            return;
        }

        int line = _crtc[0] + 1;
        int early = _crtc.HorizontalSync ? line : 0;
        int due = (InterruptLines - 1 - _lines) * line;
        due = Math.Min(
            due,
            _syncLines > 0 ? (_syncLines - 1) * line : _crtc.CharactersToVerticalSync + ((SyncLines - 1) * line) - 1);

        _due = Math.Clamp(due + 1 - early, 1, MostOwed);
        FindShownBlocks(line);
    }

    // Finds the blocks of RAM that the characters until then can be in: what the last one read, the rest of the line, the
    // rows from the one being shown on, and those of the next frame. A line whose end was moved to before where it had got
    // to goes round the 6845's column counter first, so its characters can be far from the start of the row.
    private void FindShownBlocks(int line)
    {
        // In interlace sync and video mode a row takes half its lines.
        int rows = (_due / (line * ((_crtc[9] / 2) + 1))) + 2;
        int length = (rows * _crtc[1]) + 0x100;
        _shownBlocks = (1 << (_beam.Next.Address >> 14))
            | (1 << (_beam.Shown.Address >> 14))
            | Blocks(_crtc.Address, 0x200)
            | Blocks(_crtc.RowStart, length)
            | Blocks(_crtc.StartAddress, length);

        static int Blocks(int start, int length)
        {
            int blocks = 0;
            int last = (start + length) >> 12;
            for (int block = start >> 12; block <= last; block++)
            {
                blocks |= 1 << (block & (VideoBlocks - 1));
            }

            return blocks;
        }
    }

    // Draws the characters after the last one, which change nothing but the address.
    private void DrawRun(int count)
    {
        int cell = _crtc.Address;
        int row = _crtc.RowAddress;
        int left = _beam.Dot + CharacterDots - FirstDot;
        int line = _beam.Line - FirstLine;
        CpcCharacter first = _beam.Next;
        _crtc.SkipQuietCharacters(count);
        _beam.Skip(count);
        _beam.ShownMode = _mode;
        _beam.Shown = _beam.Next with { Address = ScreenAddress((cell + count - 1) & 0x3FFF, row) };
        _beam.Next = new(_crtc);
        if (_mode == EarlyMode && !_beam.IsBlack) { DrawFirstDot(first, _frame, line, left); }
        int start = Math.Max(left, 0);
        int end = Math.Min(left + (count * CharacterDots), FrameWidth);
        if ((uint)line >= Lines || start >= end) { return; }
        Span<uint> dots = _frame.AsSpan((line * FrameWidth) + start, end - start);
        if (_beam.IsBlack)
        {
            dots.Fill(s_palette[BlackColour]);
            return;
        }

        if (!_beam.Next.IsDisplayed)
        {
            dots.Fill(_dots[BorderPen]);
            return;
        }

        ulong[] table = s_pens[_mode];
        int finish = left + (count * CharacterDots);
        if (_mode == EarlyMode)
        {
            // The dots are one ahead of the other modes', so the last is the next character's.
            if (end == finish) { dots[^1] = FirstDotOf(_beam.Next); }
            left--;
            finish--;
        }

        cell += (start - left) / CharacterDots;
        left += (start - left) / CharacterDots * CharacterDots;
        Span<uint> part = stackalloc uint[CharacterDots];
        for (; left < Math.Min(end, finish); left += CharacterDots, cell++)
        {
            int address = ScreenAddress(cell, row);
            if (left >= start && left <= FrameWidth - CharacterDots)
            {
                DrawBytes(_frame.AsSpan((line * FrameWidth) + left, CharacterDots), address, table);
            }
            else
            {
                DrawBytes(part, address, table);
                int before = Math.Max(start - left, 0);
                CopyDots(part[before..], _frame, line, left + before);
            }
        }
    }
}
