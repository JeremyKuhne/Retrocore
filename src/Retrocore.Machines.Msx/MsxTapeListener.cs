// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Trs80;

namespace Retrocore.Machines.Msx;

/// <summary>
///  Hears the signal the BIOS writes on a tape and puts its blocks on a <c>.cas</c> tape.
/// </summary>
/// <remarks>
///  <para>
///   Each bit starts as the signal goes low (<see cref="MsxTapeSignal"/>), so the cycles are timed from one fall to the
///   next. A run of <see cref="HeaderCycles"/> alike is a header, whose cycle, the one of a 1, gives the baud rate, as
///   the BIOS finds it; the first cycle more than half as long again is a start bit. The two stop bits are part of the
///   run that the next start bit ends. Anything else, such as a program's own way of writing, isn't kept.
///  </para>
/// </remarks>
/// <param name="tape">The tape, which blocks are appended to.</param>
internal sealed class MsxTapeListener(CassetteImage tape)
{
    /// <summary>
    ///  The cycles alike that make a header: a quarter of the shortest at 1200 baud.
    /// </summary>
    public const int HeaderCycles = 1_000;

    private bool _high;
    private int _time;

    // A header's or a 1's cycle, in T-states, and how many like it have come together.
    private int _cycle;
    private int _run;

    // Whether a header has been heard, so bytes follow, and whether its marker is still to be written.
    private bool _inBlock;
    private bool _marker;

    // The byte being heard: its bits so far, how many are left, and whether half of a 1 has come.
    private int _byte;
    private int _bits;
    private bool _half;

    /// <summary>
    ///  Hears a T-state of the signal.
    /// </summary>
    /// <param name="high">Its level.</param>
    public void Tick(bool high)
    {
        _time++;
        bool fell = _high && !high;
        _high = high;
        if (!fell) { return; }
        int time = _time;
        _time = 0;
        if (_bits > 0) { Bit(time); }
        else { Between(time); }
    }

    // A cycle outside a byte.
    private void Between(int time)
    {
        if (_run > 0 && Math.Abs(time - _cycle) < _cycle / 4)
        {
            if (++_run == HeaderCycles)
            {
                _inBlock = true;
                _marker = true;
            }

            return;
        }

        if (_inBlock && IsZero(time))
        {
            _byte = 0;
            _bits = 8;
            _half = false;
            return;
        }

        // A silence, or a signal of another speed.
        _inBlock = false;
        _marker = false;
        _cycle = time;
        _run = 1;
    }

    // A cycle of a byte's bits.
    private void Bit(int time)
    {
        bool zero = IsZero(time);
        bool one = Math.Abs(time - _cycle) < _cycle / 4;
        if (!one && (_half || !zero))
        {
            // Not a bit: the signal broke off.
            _bits = 0;
            _run = 0;
            _inBlock = false;
            return;
        }

        if (!zero && !_half)
        {
            _half = true;
            return;
        }

        _byte = (_byte >> 1) | (zero ? 0 : 0x80);
        _half = false;
        if (--_bits > 0) { return; }
        Append((byte)_byte);
        _run = 1;
    }

    // A 0's cycle is twice a 1's.
    private bool IsZero(int time) => time > _cycle * 3 / 2 && time < _cycle * 3;

    private void Append(byte value)
    {
        if (_marker)
        {
            _marker = false;
            while (tape.Bytes.Count % MsxTapeSignal.Marker.Length != 0) { tape.Append(0); }
            foreach (byte part in MsxTapeSignal.Marker) { tape.Append(part); }
        }

        tape.Append(value);
    }
}
