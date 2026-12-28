// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <content>The channel clock and scanout between CRT controller transitions.</content>
public sealed partial class Mda
{
    // The dots of the 16.257 MHz crystal in one of the 8088's clocks, 52.5/11 MHz.
    private const int DotRate = 59609;
    private const int ClockRate = 17500;
    private const int CharacterDots = 9;

    // The dot that grants the bus, the dots from there to the end of its cycle, and the select delay from T2.
    private const int GrantDot = 3;
    private const int GrantDots = 6;
    private const int SelectDots = 2;

    // Bound the work of the next observation. READY is a count and the display has no interrupt.
    private const int ClockBatch = 4096;

    private int _owed;
    private int _readyAfter;
    private int _dot;
    private int _fraction;

    /// <inheritdoc/>
    public void Clock()
    {
        Printer.Clock();
        ClockPicture();
    }

    /// <summary>
    ///  Advances the display clock without advancing the printer port.
    /// </summary>
    internal void ClockPicture()
    {
        if ((Mode & HighResolution) != 0 && ++_owed == ClockBatch) { CatchUp(); }
    }

    private void Hold()
    {
        CatchUp();
        int grant = (GrantDot - _dot - SelectDots + (2 * CharacterDots)) % CharacterDots;
        int dots = SelectDots + grant + GrantDots;
        // Only running clocks pay off the wait; stopping the display freezes the divider too.
        _readyAfter = ((dots * ClockRate) - _fraction + DotRate - 1) / DotRate;
    }

    private void CatchUp()
    {
        int clocks = _owed;
        if (clocks == 0) { return; }
        _owed = 0;
        _readyAfter = Math.Max(0, _readyAfter - clocks);

        int fraction = _fraction + (clocks * DotRate);
        int dots = fraction / ClockRate;
        _fraction = fraction - (dots * ClockRate);
        dots += _dot;
        int characters = dots / CharacterDots;
        _dot = dots - (characters * CharacterDots);
        Scan(characters);
    }

    private void Scan(int characters)
    {
        while (characters > 0)
        {
            // Present the first character to the beam before relying on settled controller outputs.
            _crtc.Tick();
            _output = Draw(ref _beam, _scanned, _crtc);

            int count = --characters == 0 ? 0 : Math.Min(characters, _crtc.QuietCharacters);
            if (count != 0 && DrawRun(count))
            {
                characters -= count;
            }
        }
    }

    private bool DrawRun(int count)
    {
        EgaBeam beam = _beam;
        beam.Dot += CharacterDots;
        int dots = count * CharacterDots;
        Span<byte> target = _scanned.At(in beam, dots);
        if (!_crtc.DisplayEnable)
        {
            // The character before is dark too, so the status port's dots stay as they are.
            target.Clear();
        }
        else if (target.Length == dots)
        {
            int cell = _crtc.Address + 1;
            int row = _crtc.RowAddress;
            for (; !target.IsEmpty; target = target[CharacterDots..], cell++)
            {
                _output = DrawCharacter(target[..CharacterDots], cell, row, cursor: false);
            }
        }
        else if (target.IsEmpty)
        {
            // The status port still sees the last character, even off the glass.
            Span<byte> last = stackalloc byte[CharacterDots];
            _output = DrawCharacter(last, _crtc.Address + count, _crtc.RowAddress, cursor: false);
        }
        else
        {
            return false;
        }

        _beam.Dot += dots;
        _crtc.SkipQuietCharacters(count);
        return true;
    }
}
