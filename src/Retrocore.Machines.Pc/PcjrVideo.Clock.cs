// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Machines.Pc;

/// <content>The dot clock, and the characters that are drawn together.</content>
public sealed partial class PcjrVideo
{
    // Bounds the work of the next observation.
    private const int MostOwed = 4096 * PcTiming.DotsPerClock;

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
        int dots = _dot + _owed;
        _owed = 0;
        int width = CharacterDots;
        int characters = dots / width;
        _dot = dots % width;

        // The last one is drawn by itself, as the status shows its colors.
        while (characters > 0)
        {
            int count = _beam.CanRun(_crtc.HorizontalSync, _crtc.VerticalSync)
                ? Math.Min(characters - 1, _crtc.QuietCharacters)
                : 0;

            if (count == 0)
            {
                _crtc.Tick();
                Draw(ref _beam, _scanned, _dots.AsSpan(0, width), _crtc);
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
        _due = Math.Clamp((_crtc.CharactersToVerticalSync * CharacterDots) - _dot, 1, MostOwed);

    private void FindShownMemory()
    {
        // The page's bit 14 counts only while the row address doesn't take its place.
        _shownMask = ((Pages & 0x80) != 0 ? 0x18000 : 0x1C000) & (_memory.Length - 1);
        _shownAddress = FetchAddress(0, 0) & _shownMask;
    }

    // Draws the characters after the last one, which change nothing but the address.
    private void DrawRun(int count, int width)
    {
        int cell = _crtc.Address + 1;
        _crtc.SkipQuietCharacters(count);
        Span<byte> dots = _beam.Run(_scanned, width, count, out int hidden);
        if (dots.IsEmpty) { return; }
        if ((_reset & AnyReset) != 0 || _address >= PaletteAddress || !_crtc.DisplayEnable || (Mode & Enable) == 0)
        {
            Shade(dots, _crtc);
        }
        else
        {
            cell += hidden;
            for (int x = 0; x < dots.Length; x += width, cell++)
            {
                DrawCell(dots.Slice(x, width), cell & 0x3FFF, _crtc);
            }
        }

        ulong flags = KindFlags;
        if (flags == 0) { return; }
        for (; !dots.IsEmpty; dots = dots[8..])
        {
            BinaryPrimitives.WriteUInt64LittleEndian(dots, flags | BinaryPrimitives.ReadUInt64LittleEndian(dots));
        }
    }
}
