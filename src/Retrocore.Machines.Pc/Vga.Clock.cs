// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <content>The channel clock, the dot clock and deadlines for the card's output lines.</content>
public sealed partial class Vga
{
    // Bound the work the next observer may have to do, even if nobody is watching the card.
    private const int ClockBatch = 4096;
    private int _owed;
    private int _deadline = ClockBatch;
    private int _readyAfter;

    private int Fraction => (Miscellaneous & 0x04) != 0 ? FastParts : SlowParts;

    /// <inheritdoc/>
    public void Clock()
    {
        if (++_owed == _deadline) { CatchUp(); }
    }

    private int ClocksForDots(int dots)
    {
        int rate = (WholeDots * DotParts) + Fraction;
        return (int)((((long)dots * DotParts) - _parts + rate - 1) / rate);
    }

    private void Schedule()
    {
        _deadline = ClockBatch;
        if (_isRunning && _crtc.CharactersUntilInterrupt is int characters)
        {
            int dots = _dotsLeft + ((characters - 1) * CharacterDots);
            _deadline = Math.Clamp(ClocksForDots(dots), 1, ClockBatch);
        }
    }

    private void CatchUp()
    {
        int clocks = _owed;
        if (clocks == 0) { return; }
        _owed = 0;
        _deadline -= clocks;
        _readyAfter = Math.Max(0, _readyAfter - clocks);

        int parts = _parts + (clocks * Fraction);
        int carries = parts / DotParts;
        _parts = parts - (carries * DotParts);
        int dots = (clocks * WholeDots) + carries;
        if (_readyDots > 0) { _readyDots -= dots; }
        if (_isRunning)
        {
            _turn = (_turn + dots) & (TurnDots - 1);
            _dotsLeft -= dots;
            if (_dotsLeft <= 0)
            {
                int width = CharacterDots;
                int characters = 1 - (_dotsLeft / width);
                _dotsLeft += characters * width;
                Scan(characters, width);
            }
        }

        if (_deadline == 0) { Schedule(); }
    }

    private void Scan(int characters, int width)
    {
        while (characters > 0)
        {
            int previousWidth = _lastWidth;
            _crtc.Tick();
            _lastWidth = width;
            _frameDots += previousWidth;
            if (_beam.Advance(previousWidth, _crtc, _scanned)) { EndFrame(); }
            int extra = --characters == 0 ? 0 : Math.Min(characters, _crtc.QuietCharacters);
            if (extra != 0 && DrawRun(extra + 1, width))
            {
                _crtc.SkipQuietCharacters(extra);
                _beam.Dot += extra * width;
            }
            else
            {
                _output = Draw(in _beam, _scanned, _crtc);
                for (int cell = 0; cell < extra; cell++)
                {
                    _crtc.SkipQuietCharacters(1);
                    _beam.Dot += width;
                    _output = Draw(in _beam, _scanned, _crtc);
                }
            }

            characters -= extra;
            _frameDots += extra * width;
            _isDark = _crtc.IsBlank;
        }
    }
}
