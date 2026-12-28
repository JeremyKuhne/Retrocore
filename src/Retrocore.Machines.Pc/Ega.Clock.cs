// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.Intrinsics;

namespace Retrocore.Machines.Pc;

/// <content>The channel clock, the interrupt deadline, and scanout between CRT controller transitions.</content>
public sealed partial class Ega
{
    // Bound the work of the next observation even when there is no interrupt to schedule.
    private const int ClockBatch = 4096;

    // One extra character for panning.
    private readonly byte[] _line = new byte[EgaFrame.MaximumWidth + MaximumDots];
    private int _owed;
    private int _deadline = ClockBatch;
    private int _readyAfter;

    private bool IsFastClock => (Miscellaneous & 0x04) != 0;

    /// <inheritdoc/>
    public void Clock()
    {
        if (++_owed == _deadline) { CatchUp(); }
    }

    private int ClocksForDots(int dots) => IsFastClock
        ? (int)((((long)dots * FastClocks) - _fraction + FastDots - 1) / FastDots)
        : (dots + PcTiming.DotsPerClock - 1) / PcTiming.DotsPerClock;

    // READY counts down even with the sequencer stopped. Reset, like a clock select write, can change its rate.
    private void Schedule()
    {
        _readyAfter = _readyDots > 0 ? ClocksForDots(_readyDots) : 0;
        _deadline = ClockBatch;
        if (_isRunning && _crtc.CharactersUntilInterrupt is int characters)
        {
            int dots = _dotsLeft + ((characters - 1) * _characterDots);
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

        int dots = clocks * PcTiming.DotsPerClock;
        if (IsFastClock)
        {
            int fraction = _fraction + (clocks * FastDots);
            dots = fraction / FastClocks;
            _fraction = fraction - (dots * FastClocks);
        }

        if (_readyDots > 0) { _readyDots -= dots; }
        if (_isRunning)
        {
            _turn = (_turn + dots) & (TurnDots - 1);
            _dotsLeft -= dots;
            if (_dotsLeft <= 0)
            {
                int width = _characterDots;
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
            // A register write or reset can change a sync that the beam hasn't seen yet.
            bool isQuiet = _lastWidth == width
                && _beam.HorizontalSync == _crtc.HorizontalSync
                && _beam.VerticalSync == _crtc.VerticalSync;

            int count = isQuiet ? Math.Min(characters, _crtc.QuietCharacters) : 0;
            if (count != 0 && DrawRun(count, width))
            {
                _beam.Dot += count * width;
                _crtc.SkipQuietCharacters(count);
                characters -= count;
                continue;
            }

            int previousWidth = _lastWidth;
            _crtc.Tick();
            _lastWidth = width;
            _output = Draw(ref _beam, _scanned, _crtc, previousWidth);
            characters--;
        }
    }

    private bool DrawRun(int count, int width)
    {
        EgaBeam beam = _beam;
        beam.Dot += width;
        int dots = count * width;
        Span<byte> target = _scanned.At(in beam, dots);
        int kind = (Miscellaneous & NegativeVertical) != 0 ? EgaFrame.SixBits : 0;
        if (_crtc.Blank || !_crtc.DisplayEnable || !IsPictureOn)
        {
            _output = (byte)(_crtc.Blank ? kind : _overscan | kind);
            target.Fill(_output);
        }
        else
        {
            if (target.Length != dots) { return false; }
            int pixels = _characterPixels;
            int shift = Panning(pixels);
            int cells = shift == 0 ? count : count + 1;
            int cell = _crtc.Cell + 1;
            Span<byte> line = _line.AsSpan(0, cells * pixels);
            if ((_memory.Graphics[6] & GraphicsMode) == 0 && (_memory.Sequencer[1] & LongLoad) == 0)
            {
                DrawTextCells(line, cell, pixels, kind);
            }
            else
            {
                for (int index = 0; index < cells; index++)
                {
                    DrawCell(line.Slice(index * pixels, pixels), _crtc, cell + index, kind);
                }
            }

            ReadOnlySpan<byte> shown = line.Slice(shift, count * pixels);
            if (width == pixels)
            {
                shown.CopyTo(target);
            }
            else
            {
                for (int pixel = 0; pixel < shown.Length; pixel++)
                {
                    target[pixel * 2] = target[(pixel * 2) + 1] = shown[pixel];
                }
            }

            // Input status 1 reports the first dot of the last character.
            _output = target[^width];
        }

        _scanned.Repeat(in beam, target);
        return true;
    }

    private void DrawTextCells(Span<byte> pixels, int cell, int width, int kind)
    {
        Vector128<byte> index = Vector128.Create((byte)0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15)
            & Vector128.Create((byte)_planeEnable);

        Span<byte> colors = stackalloc byte[16];
        (Vector128.Shuffle(Vector128.Create(_palette), index) | Vector128.Create((byte)kind)).CopyTo(colors);
        bool blinks = (_attributeMode & Blink) != 0;
        bool isHidden = blinks && IsBlinkOff;
        bool isUnderline = (_attributeMode & MonochromeAttribute) != 0
            && _crtc.RowScan == (_crtc.Registers[0x14] & 0x1F);

        bool isLine = (_attributeMode & LineGraphics) != 0;
        bool showsCursor = (_crtc.Fields & 8) == 0;
        for (; !pixels.IsEmpty; pixels = pixels[width..], cell++)
        {
            uint planes = _memory.Fetch(_crtc.AddressAt(cell));
            int character = (byte)planes;
            int attribute = (byte)(planes >> 8);
            int shape = _memory.FetchFont(attribute, character, _crtc.RowScan) << 1;
            if (isLine && (character & 0xE0) == 0xC0) { shape |= (shape >> 1) & 1; }
            if (isUnderline && (attribute & 7) == 1) { shape = 0x1FF; }
            if (isHidden && (attribute & 0x80) != 0) { shape = 0; }
            if (showsCursor && _crtc.IsCursorAt(cell)) { shape = 0x1FF; }
            byte on = colors[attribute & 0x0F];
            byte off = colors[(attribute >> 4) & (blinks ? 7 : 15)];
            CgaFrame.DrawTextDots(pixels[..8], shape >> 1, on, off);
            if (width == 9) { pixels[8] = (shape & 1) != 0 ? on : off; }
        }
    }
}
