// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.Intrinsics;

namespace Retrocore.Machines.Pc;

/// <content>The channel clock and scanout between CRT controller transitions.</content>
public sealed partial class Cga
{
    // Bound the work of the next observation. The card has no interrupt, and its wait is a count.
    private const int ClockBatch = 4096;

    // A byte's four pixels, each two dots, as the indices of their colors.
    private static readonly ulong[] s_pairs = MakePairs();

    private int _owed;
    private int _readyAfter;

    private int CharacterDots => (Mode & HighResolution) != 0 ? 8 : 16;

    /// <inheritdoc/>
    public void Clock()
    {
        if (++_owed == ClockBatch) { CatchUp(); }
    }

    private void CatchUp()
    {
        int clocks = _owed;
        if (clocks == 0) { return; }
        _owed = 0;
        _readyAfter = Math.Max(0, _readyAfter - clocks);

        int dots = clocks * PcTiming.DotsPerClock;
        int width = CharacterDots;
        int left = width - ((_counter - LowClockStep) & (width - 1));
        if (left <= dots)
        {
            // Snow spoils the 8-dot character at counter step 0. Both left and _snowDots end at a character boundary.
            int snow = width == 8 && _snowDots > 0 ? (_snowDots - left) / 8 : -1;
            Scan(1 + ((dots - left) / width), width, ((_counter + left) & 0x0F) == LowClockStep, snow);
        }

        _counter = (_counter + dots) & 0x0F;
        _snowDots = Math.Max(0, _snowDots - dots);
    }

    private void Scan(int characters, int width, bool isLowClock, int snow)
    {
        while (characters > 0)
        {
            int count = 0;
            if (_beam.CanRun(_crtc.HorizontalSync, _crtc.VerticalSync))
            {
                count = Math.Min(characters, _crtc.QuietCharacters);
                if (snow >= 0) { count = Math.Min(count, snow); }
            }

            if (count == 0)
            {
                _crtc.Tick();
                Draw(ref _beam, _scanned, _crtc, isLowClock, isSnow: snow == 0);
                count = 1;
            }
            else
            {
                DrawRun(count, width);
            }

            characters -= count;
            snow -= count;
            isLowClock ^= width == 8 && (count & 1) != 0;
        }
    }

    // Draws the characters after the last one, which change nothing but the address.
    private void DrawRun(int count, int width)
    {
        int x = _beam.Dot + width - CgaBeam.FirstDot;
        int address = _crtc.Address + 1;
        _crtc.SkipQuietCharacters(count);
        _beam.Dot += count * width;
        if (!_beam.IsInFrame) { return; }

        // Only whole characters show.
        int first = x < 0 ? (width - 1 - x) / width : 0;
        int end = Math.Min(count, (FrameWidth - x) / width);
        if (first >= end) { return; }
        address += first;
        Span<byte> dots = _scanned.Dots.AsSpan((_beam.Line * FrameWidth) + x + (first * width), (end - first) * width);
        bool isGraphics = (Mode & Graphics) != 0;
        int kind = ((Mode & BlackAndWhite) != 0 ? CgaComposite.Monochrome : 0) | (isGraphics ? 0 : CgaComposite.Text);
        if (!_crtc.DisplayEnable || (Mode & Enable) == 0)
        {
            dots.Fill(Blank(_crtc, isGraphics, kind));
        }
        else if (!isGraphics)
        {
            for (; !dots.IsEmpty; dots = dots[width..], address++)
            {
                int cell = (address & 0x1FFF) << 1;
                DrawCharacter(dots[..width], _memory[cell], _memory[cell + 1], kind, _crtc);
            }
        }
        else if (width == 8)
        {
            int bank = (_crtc.RowAddress & 1) << 13;
            for (; !dots.IsEmpty; dots = dots[8..], address++)
            {
                int cell = ((address & 0x0FFF) << 1) | bank;
                DrawPixels(dots[..8], (_memory[cell] << 8) | _memory[cell + 1], kind);
            }
        }
        else if ((Mode & WideGraphics) != 0)
        {
            int bank = (_crtc.RowAddress & 1) << 13;
            byte on = (byte)(kind | (ColorSelect & 0x0F));
            for (; !dots.IsEmpty; dots = dots[16..], address++)
            {
                int cell = ((address & 0x0FFF) << 1) | bank;
                CgaFrame.DrawTextDots(dots[..8], _memory[cell], on, (byte)kind);
                CgaFrame.DrawTextDots(dots[8..16], _memory[cell + 1], on, (byte)kind);
            }
        }
        else
        {
            int bank = (_crtc.RowAddress & 1) << 13;
            Vector128<byte> colors = Vector128.CreateScalarUnsafe(FourColors(kind)).AsByte();
            for (; !dots.IsEmpty; dots = dots[16..], address++)
            {
                int cell = ((address & 0x0FFF) << 1) | bank;
                Vector128<byte> pixels = Vector128.Create(s_pairs[_memory[cell]], s_pairs[_memory[cell + 1]]).AsByte();
                Vector128.Shuffle(colors, pixels).CopyTo(dots);
            }
        }
    }

    private uint FourColors(int kind)
    {
        uint colors = 0;
        for (int pixel = 0; pixel < 4; pixel++) { colors |= (uint)(kind | FourColor(pixel)) << (pixel * 8); }
        return colors;
    }

    private static ulong[] MakePairs()
    {
        ulong[] pairs = new ulong[256];
        for (int value = 0; value < pairs.Length; value++)
        {
            for (int dot = 0; dot < 8; dot++)
            {
                pairs[value] |= (ulong)((value >> (6 - ((dot >> 1) * 2))) & 3) << (dot * 8);
            }
        }

        return pairs;
    }
}
