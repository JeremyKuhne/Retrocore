// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Tandy1000;

/// <content>The dot clock, and the characters that are drawn together.</content>
public sealed partial class Tandy1000Video
{
    // Bounds the work of the next observation.
    private const int MostOwed = 4096 * Tandy1000Timing.DotsPerSlowClock;

    // The dots not drawn yet, and how many there can be before the vertical sync could change.
    private int _owed;
    private int _due = 1;

    // The bits of a RAM address that say whether the 6845 can fetch it, and what they are then.
    private int _shownMask;
    private int _shownAddress;

    /// <summary>
    ///  Runs some dots of the 14.31818 MHz clock.
    /// </summary>
    /// <param name="dots">The dots.</param>
    internal void Advance(int dots)
    {
        _owed += dots;
        if (_owed >= _due) { CatchUp(); }
    }

    private void CatchUp()
    {
        if (_owed == 0) { return; }
        int dots = _dots + _owed;
        _owed = 0;
        int width = CharacterDots;
        int characters = dots / width;
        _dots = dots % width;
        while (characters > 0)
        {
            int count = _beam.CanRun(_crtc.HorizontalSync, _crtc.VerticalSync)
                ? Math.Min(characters, _crtc.QuietCharacters)
                : 0;

            if (count == 0)
            {
                _crtc.Tick();
                Draw(ref _beam, _scanned, _crtc);
                count = 1;
            }
            else
            {
                DrawRun(count, width);
            }

            characters -= count;
        }

        FindNextSync();
    }

    private void FindNextSync() =>
        _due = Math.Clamp((_crtc.CharactersToVerticalSync * CharacterDots) - _dots, 1, MostOwed);

    // The bits of the page that no row address takes the place of, for each address mode of FetchAddress.
    private void FindShownMemory()
    {
        _shownMask = (_extendedPages & 1) != 0
            ? (Pages >> 6) == 0 && (Mode & Graphics) == 0 ? 0x18000 : 0x10000
            : (Pages & 0x80) != 0 ? 0x18000 : 0x1C000;

        _shownAddress = FetchAddress(0, 0) & _shownMask;
    }

    // Draws the characters after the last one, which change nothing but the address.
    private void DrawRun(int count, int width)
    {
        int cell = _crtc.Address + 1;
        _crtc.SkipQuietCharacters(count);
        Span<byte> dots = _beam.Run(_scanned, width, count, out int hidden);
        if (!dots.IsEmpty) { DrawCells(dots, width, cell + hidden, _crtc); }
    }
}
