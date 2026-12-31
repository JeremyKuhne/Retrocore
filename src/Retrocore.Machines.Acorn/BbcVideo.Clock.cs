// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Acorn;

/// <content>The clock, and the characters that are drawn together.</content>
public sealed partial class BbcVideo
{
    // Bounds the work of the next observation.
    private const int MostCharacters = 2048;

    // The most characters that a skew can hold the cursor back by.
    private const int MostSkew = 2;

    // The 2 MHz cycles not drawn yet, and how many there can be before the vertical sync could change.
    private int _owed;
    private int _due = 1;

    // Whether the last cycle was the second half of a 1 MHz cycle.
    private bool _phase;

    // The blocks of 1K of RAM that may be read for the cycles until then, a bit for each.
    private uint _shownBlocks;

    /// <summary>
    ///  Counts one 2 MHz cycle, and draws what is owed when the vertical sync could change.
    /// </summary>
    /// <param name="phase">
    ///  Whether this is the second half of a 1 MHz cycle, when the slow 6845 clock ticks: every other time.
    /// </param>
    /// <returns>Whether the vertical sync may have changed.</returns>
    internal bool Advance(bool phase)
    {
        _phase = phase;
        if (++_owed < _due) { return false; }
        CatchUp();
        FindNextSync();
        return true;
    }

    /// <summary>
    ///  Draws what is owed if it may show a byte of RAM, which is about to change.
    /// </summary>
    /// <param name="address">The byte's address in RAM.</param>
    internal void CatchUpBeforeWrite(int address)
    {
        if ((_shownBlocks & (1u << (address >> 10))) != 0) { CatchUp(); }
    }

    /// <summary>
    ///  Draws the cycles that have passed.
    /// </summary>
    internal void CatchUp()
    {
        int cycles = _owed;
        if (cycles == 0) { return; }
        _owed = 0;
        _due -= cycles;

        // The 6845 steps in every cycle, or as the second half of a 1 MHz cycle ends.
        int stride = FastClock ? 1 : 2;
        int trailing = FastClock || _phase ? 0 : 1;
        int characters = (cycles - trailing + stride - 1) / stride;
        _beam.Cycle += cycles - trailing - (characters * stride);

        // The 6845 may have been written since the last character was drawn.
        if (characters > 0) { _beam.EndCharacter(_crtc.EndsDisplayed); }
        while (characters > 0)
        {
            int count = Math.Min(Math.Min(characters, _crtc.QuietCharacters), CharactersWithoutCursor);
            if (count == 0 || !TryDrawRun(count, stride))
            {
                _beam.Cycle += stride;
                _crtc.Tick();
                Draw(ref _beam, _scanned, _crtc, _teletext);
                count = 1;
            }

            characters -= count;
        }

        _beam.Cycle += trailing;
    }

    // The characters from here that are sure not to show the cursor, nor those before them that a skew holds back.
    private int CharactersWithoutCursor
    {
        get
        {
            int cursor = _crtc.CursorAddress;
            for (int back = 0; back <= MostSkew; back++)
            {
                if (_beam.HasCursor(back)) { return 0; }
            }

            return _crtc.Displayed ? (cursor - _crtc.Address - 1) & 0x3FFF : int.MaxValue;
        }
    }

    // Finds the first cycle in which the vertical sync could change.
    private void FindNextSync()
    {
        int characters = Math.Min(_crtc.CharactersToVerticalSync, MostCharacters);
        _due = FastClock ? characters : (characters * 2) - (_phase ? 0 : 1);
        FindShownBlocks(characters);
    }

    // Finds the blocks of RAM that the characters until then can be in: those still in the pipeline, and the rows from the
    // one being shown on. The next frame starts no sooner than the sync could change, but for one that goes on into it,
    // which can show anything. A line whose end or display's end was moved to before where it had got to goes round the
    // 6845's column counter first, so it can show 256 more.
    private void FindShownBlocks(int characters)
    {
        if (_crtc.VerticalSync)
        {
            _shownBlocks = uint.MaxValue;
            return;
        }

        int rows = (characters / ((_crtc[0] + 1) * (_crtc[9] + 1))) + 2;
        _shownBlocks = Blocks(_crtc.RowStart, (rows * _crtc[1]) + 0x100);
        for (int back = 0; back <= TeletextDelay; back++) { _shownBlocks |= Blocks(_beam.Delayed(back).Address, 0); }

        uint Blocks(int start, int length)
        {
            uint blocks = 0;
            int last = (start + length) >> 8;
            for (int page = start >> 8; page <= last; page++)
            {
                // A page of the 6845's is 256 bytes of teletext, or 2K of eight raster lines.
                int address = (page << 8) & 0x3FFF;
                blocks |= ((address & 0x2000) != 0 ? 1u : 3u) << (ScreenAddress(address, line: 0) >> 10);
            }

            return blocks;
        }
    }

    // Draws the characters after the last one if nothing but the address changes in them, or returns false.
    private bool TryDrawRun(int count, int stride)
    {
        int skew = Teletext ? TeletextDelay : _crtc.DisplaySkew == 3 ? 0 : _crtc.DisplaySkew;
        bool displayed = _crtc.Displayed;
        bool display = displayed && _crtc.DisplaySkew != 3;
        int address = _crtc.Address;
        int line = _crtc.RowAddress;
        if (_beam.HorizontalSync != _crtc.HorizontalSync
            || _beam.VerticalSync != _crtc.VerticalSync
            || _beam.Interlaced != _crtc.Interlaced
            || _beam.Display != display
            || _beam.CursorLeft != 0
            || !_beam.LeadsTo(skew, address, line, displayed))
        {
            return false;
        }

        _crtc.SkipQuietCharacters(count);
        _beam.CursorSegment = 0;
        for (int character = Math.Max(1, count - TeletextDelay); character <= count; character++)
        {
            _beam.Push((address + character) & 0x3FFF, line, displayed, cursor: false);
        }

        // The characters that are whole on the frame.
        int width = stride * 8;
        int x = (_beam.Cycle + stride - FirstCycle) * 8;
        _beam.Cycle += count * stride;
        int row = _beam.PixelRow;
        int start = x < 0 ? Math.Min(count, (width - 1 - x) / width) : 0;
        int end = row < 0 || x >= FrameWidth ? start : Math.Clamp((FrameWidth - x) / width, start, count);
        Span<uint> pixels = _scanned.AsSpan(end == start ? 0 : (row * FrameWidth) + x + (start * width), (end - start) * width);
        if (!display)
        {
            // They all give the teletext chip the same character, which changes nothing after the first.
            if (Teletext) { _beam.Dots = _teletext.Character(0x40, (line & 1) != 0); }
            pixels.Fill(BlackRgba);
            return true;
        }

        address += 1 - skew;
        if (Teletext)
        {
            bool odd = (line & 1) != 0;
            for (int character = 0; character < count; character++)
            {
                int code = _ram[ScreenAddress(address + character, line)] & 0x7F;
                ushort dots = _beam.Dots = _teletext.Character(code, odd);
                if (character < start || character >= end) { continue; }
                DrawTeletext(pixels[..width], dots, _teletext, cursor: false);
                pixels = pixels[width..];
            }

            return true;
        }

        if ((line & 8) != 0)
        {
            pixels.Fill(BlackRgba);
            return true;
        }

        for (address += start; !pixels.IsEmpty; pixels = pixels[width..], address++)
        {
            DrawBitmap(pixels[..width], _ram[ScreenAddress(address, line)], invert: 0);
        }

        return true;
    }
}
