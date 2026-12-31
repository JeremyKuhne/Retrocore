// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.AtariST;

// How the ST's Shifter decides when four words become pixels, for the lines where that isn't every fourth word.
//
// Jorge Cwik read the logic from the chip (atari-forum.com, "ST Chipset decap", t=29658, March 2016 to September 2017):
//
// - Each LOAD pushes a word into a queue of four, dropping the oldest, and counts up to four and no further.
// - A counter of 4 bits counts pixels at the resolution's rate: 8, 16 or 32 MHz. As it wraps, if four words have been
//   counted, all four move to the shift registers and the count of words is cleared. Nothing else clears it but reset.
// - The pixel counter waits at 4 in the border and starts after a line's first LOAD. It stops at the first such reload
//   after the display ends, so a line that ends with words left over leaves it running into the next.
// - The shift registers are chained by the resolution: the third and fourth into the first and second in medium, and
//   all four in high.
//
// Two compatibility rules depart from that reading (AtariSTTiming.md S9 and S19):
// - MPPView needs low-rate counting and shifting until the first reload when counting starts in high resolution.
// - Alien 2c describes a lost word at a left opening; SHFORSTV needs the counter to stop if this empties the count.
//
// Medium resolution counts to its first wrap in half the time, when only two words have come, so its first reload is two
// clocks after low's and its lines start four dots to the right. That is this logic's result, not a measurement: Cwik
// says that the two differ by an amount that the wake state changes by a dot. Every medium line is followed here.
//
// So a medium-resolution pulse as a line starts moves the wrap. Alien of ST-Connexion measured the picture 13, 9, 5 or
// 1 pixels to the right for four such pulses (the same thread, May 2016). That is what the clocks here give: a word's
// LOAD begins 8 clocks after its modeled fetch, and a write counts 4 clocks after its bus
// cycle starts. The first and last are Troed's, for a comparison at 4 and a LOAD at 12 (see StGlue).
//
// Cwik counts LOAD at its ending edge. LoSTE and ULM's stabilizer put it one clock after the modeled beginning;
// this is also when a waiting pixel counter starts. See AtariSTTiming.md.
// In some wake states of a real Shifter, a LOAD close to a reload is lost instead,
// which shows every other 16 pixels as border; that isn't modeled. Nor is the STE's Shifter, which nobody has published
// a reading of, so it still starts each line's words afresh.
public sealed partial class StShifter
{
    private const int GroupPixels = 16;

    // What the pixel counter holds until a line's first LOAD, and the clocks from that LOAD until it counts.
    private const int CounterStart = 4;
    private const int StartClocks = 1;

    // Dots, two a clock, from the shift registers' output to the picture. With the 21 clocks from the
    // first fetch of a line in low resolution to its first reload, it is Delay.
    private const int OutputDots = 2 * (Delay - 21);
    private const int SlotDots = 2 * StGlue.SlotClocks;

    // The slots after which the shift registers and the dots after them are empty.
    private const int DrainSlots = DelaySlots + Planes;

    // A one in each of four words.
    private const ulong EachWord = 0x0001_0001_0001_0001;

    // Four bits as eight dots, the first in the low byte, two for each bit: a plane of four low-resolution pixels.
    private static readonly ulong[] s_nibbleDots = MakeNibbleDots();

    // The words that have arrived, and the shift registers, the first of each at the top.
    private ulong _queue;
    private ulong _shift;

    // The dots out of the shift registers in the last three slots, one color number a byte.
    private ulong _oldestDots;
    private ulong _olderDots;
    private ulong _newestDots;
    private bool _tracksReloads;

    // The word that arrives in the next slot, and the one after it, which was fetched last.
    private bool _hasWord;
    private ushort _word;
    private bool _hasLater;
    private ushort _later;
    private int _queued;
    private int _pixelCount;
    private bool _isCounting;
    private bool _startsInHigh;
    private bool _opensLeft;

    // The slots since the display's last fetch.
    private int _idleSlots = DrainSlots;

    // The dots that a medium-resolution line starts after a low one.
    private int MediumDots => Resolution == 1 && !_isEnhanced && !_isMonochrome ? 4 : 0;

    // Whether words of an ordinary line are in the Shifter that a change can act on, or enough of them to matter.
    private bool HoldsWords => _isLoading ? _loaded > 2 : _idleSlots < DrainSlots && _loaded != 0;

    // Pixels a clock. Setting both of the resolution's bits stops the pixel clock (Cwik and Troed, the same thread).
    private int PixelRate => Resolution == 3 ? 0 : 1 << Resolution;

    private void SetResolution(byte resolution)
    {
        if (resolution == Resolution) { return; }
        if (HoldsWords || (_isLoading && resolution is 1 or 3)) { TrackReloads(); }
        Resolution = resolution;
    }

    // The word count is cleared; the pixel counter only outside the display.
    private void ResetReload()
    {
        if (HoldsWords) { TrackReloads(); }
        _queued = 0;
        if (!_isLoading) { _isCounting = false; }
    }

    // Starts following the reloads, from the state that ordinary slots have got to in low resolution or before a reload.
    private void TrackReloads()
    {
        if (_tracksReloads || _isEnhanced || _isMonochrome) { return; }
        _tracksReloads = true;
        _queued = 0;
        _isCounting = false;
        _opensLeft = false;
        _hasWord = false;
        _hasLater = false;
        _shift = 0;
        _oldestDots = 0;
        _olderDots = 0;
        _newestDots = 0;

        // Every fourth word has been reloaded so far, so starting two groups back gives the same state.
        int first = Math.Max(0, (((_loaded - 1) / Planes) - 2) * Planes);
        for (int i = first; i < _loaded; i++) { AdvanceSlot(fetches: true, _line[i]); }
        for (int i = Math.Min(_idleSlots, DrainSlots); i > 0; i--) { AdvanceSlot(fetches: false, 0); }
    }

    // Draws slots while following the reloads.
    private void TrackedSlots(int count)
    {
        int row = Row();
        Span<uint> line = (uint)row < (uint)_lines && Resolution != StGlue.MonochromeMode
            ? _drawing.AsSpan(row * _columns, _columns) : default;

        bool isBlank = IsBlank;
        int column = Column();
        int left = Math.Max(0, column);
        int right = Math.Min(line.Length, column + (count * SlotDots));
        if (left < right) { MarkDrawn((row * _columns) + left, right - left); }
        ReadOnlySpan<uint> colors = _colors;
        // The GLUE ends a run before anything can observe its fetches, and tracking does not need _line's history.
        Span<ushort> words = _isLoading && count > 1 ? _line.AsSpan(0, count) : default;
        if (!words.IsEmpty) { _memory.FetchVideo(words); }
        bool opensLeft = _isLoading && _glue.Position == StGlue.SlotClocks;
        int nextWord = 0;
        for (; count > 0; count--, column += SlotDots)
        {
            ushort word = !_isLoading ? (ushort)0 : words.IsEmpty ? _memory.FetchVideo() : words[nextWord++];
            AdvanceSlot(_isLoading, word, opensLeft);
            opensLeft = false;
            uint pending = _pendingColors;
            _pendingColors = 0;
            if ((uint)column >= (uint)line.Length) { continue; }

            const int shift = 8 * (OutputDots % SlotDots);
            ulong dots = (_oldestDots >> (64 - shift)) | (_olderDots << shift);
            Span<uint> output = line.Slice(column, SlotDots);
            if (isBlank)
            {
                output.Fill(s_black);
                continue;
            }

            for (int dot = 0; dot < output.Length; dot++)
            {
                output[dot] = colors[(int)(dots >> (8 * dot)) & 15];
            }

            for (int dot = 0; pending != 0 && dot < 2; dot++)
            {
                int index = (int)(dots >> (8 * dot)) & 15;
                if ((pending & (1u << index)) != 0) { output[dot] = _oldColors[index]; }
            }
        }

        // Back to ordinary slots once nothing is left of this line for the next.
        if (_isLoading || _hasWord || _hasLater || _isCounting || _queued != 0) { return; }
        if ((_oldestDots | _olderDots | _newestDots | _shift) != 0) { return; }
        _tracksReloads = false;
        _next = -1;
        _isShowing = false;
        _loaded = 0;
        _lead = 0;
        _idleSlots = DrainSlots;
    }

    // Runs a slot: the word fetched two slots ago arrives, and the pixel clock runs for four clocks.
    private void AdvanceSlot(bool fetches, ushort word, bool opensLeft = false)
    {
        int clocks = StGlue.SlotClocks;
        ulong dots = 0;
        int at = 0;
        if (_hasWord)
        {
            // Until LOAD ends, reloads still see the old words.
            if (_isCounting && (_pixelCount == GroupPixels || _pixelCount + PixelRate > GroupPixels))
            {
                RunPixels(StartClocks, ref dots, ref at);
                clocks -= StartClocks;
            }

            _queue = (_queue << WordPixels) | _word;
            _queued = Math.Min(_queued + 1, Planes);
            if (!_isCounting)
            {
                Shift(StartClocks * PixelRate, ref dots, ref at);
                clocks -= StartClocks;
                _isCounting = true;
                _pixelCount = CounterStart;
                _startsInHigh = Resolution == StGlue.MonochromeMode;
            }
        }

        // A left opening discards one held word one slot before its first LOAD (AtariSTTiming.md S19).
        if (_opensLeft && _queued > 0 && --_queued == 0) { _isCounting = false; }
        _opensLeft = opensLeft;
        _hasWord = _hasLater;
        _word = _later;
        _hasLater = fetches;
        _later = word;
        RunPixels(clocks, ref dots, ref at);

        _oldestDots = _olderDots;
        _olderDots = _newestDots;
        _newestDots = dots;
    }

    private void RunPixels(int clocks, ref ulong dots, ref int at)
    {
        // MPPView needs the low count before the first high-start reload (AtariSTTiming.md S9).
        bool slowStart = _isCounting && _startsInHigh && Resolution == StGlue.MonochromeMode;
        int pixels = clocks * (slowStart ? 1 : PixelRate);
        while (true)
        {
            // A wrap at the end of a run waits for the next pixel clock.
            if (_isCounting && _pixelCount == GroupPixels)
            {
                _pixelCount = 0;
                if (_queued == Planes)
                {
                    _shift = _queue;
                    _queued = 0;
                    _isCounting = _hasWord;
                    _startsInHigh = false;
                    if (slowStart) { pixels *= PixelRate; }
                }
            }

            if (pixels == 0) { break; }
            int run = _isCounting ? Math.Min(pixels, GroupPixels - _pixelCount) : pixels;
            Shift(run, ref dots, ref at);
            _pixelCount += run;
            pixels -= run;
            if (pixels == 0) { break; }
        }
    }

    // Shifts pixels out, at most a slot's. The color numbers of high resolution are left 0, since a color monitor shows
    // none.
    private void Shift(int pixels, ref ulong dots, ref int at)
    {
        ulong shift = _shift;
        int resolution = Resolution;
        if (resolution >= StGlue.MonochromeMode)
        {
            _shift = shift << pixels;
            return;
        }

        if (shift == 0 || pixels == 0)
        {
            at += pixels << (1 - resolution);
            return;
        }

        ulong shown;
        int count = pixels;
        ulong rest = (shift << pixels) & (EachWord * (ushort)(0xFFFF << pixels));
        if (resolution == 0)
        {
            ulong first = s_nibbleDots[(int)(shift >> 60)];
            ulong second = s_nibbleDots[(int)(shift >> 44) & 15];
            ulong third = s_nibbleDots[(int)(shift >> 28) & 15];
            ulong fourth = s_nibbleDots[(int)(shift >> 12) & 15];
            shown = first | (second << 1) | (third << 2) | (fourth << 3);
            count *= 2;
        }
        else
        {
            shown = s_planeBits[(int)(shift >> 56)] | (s_planeBits[(int)(shift >> 40) & 0xFF] << 1);

            // The third and fourth words follow the first and second.
            rest |= ((shift >> (WordPixels - pixels)) & (EachWord * ((1UL << pixels) - 1))) << 32;
        }

        _shift = rest;
        dots |= (shown & (ulong.MaxValue >> (64 - (8 * count)))) << (8 * at);
        at += count;
    }

    private static ulong[] MakeNibbleDots()
    {
        ulong[] dots = new ulong[16];
        for (int bits = 0; bits < dots.Length; bits++)
        {
            for (int i = 0; i < 4; i++)
            {
                dots[bits] |= (ulong)((bits >> (3 - i)) & 1) * 0x101 << (16 * i);
            }
        }

        return dots;
    }
}
