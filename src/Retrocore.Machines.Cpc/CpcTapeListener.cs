// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Sinclair;

namespace Retrocore.Machines.Cpc;

/// <summary>
///  Hears the signal the firmware writes to a cassette and puts its records on a tape, with the silence before each.
/// </summary>
/// <remarks>
///  <para>
///   A record is 2048 1 bits, a 0 bit, and then bytes from bit 7 down. A bit is a period of low level and an equal one
///   of high, twice as long for a 1 as for a 0, at any speed from 700 to 2500 baud (<i>CPC 464/664/6128 Firmware</i>,
///   SOFT 968, 8.2, 8.3 and 8.5). The 1 bits of the leader say what the speed is. A record ends when the signal keeps
///   one level for longer than any bit does. Anything else, such as a program's own way of writing, isn't kept.
///  </para>
///  <para>
///   The firmware makes the 1s in the data a little longer and the 0s shorter, against what a real recorder does to
///   them (8.5). The tape has them as they would read back, a 0 half as long as a 1.
///  </para>
/// </remarks>
/// <param name="tape">The tape, which records are appended to.</param>
internal sealed class CpcTapeListener(SpectrumTape tape)
{
    /// <summary>
    ///  The pulses alike that make a leader.
    /// </summary>
    public const int LeaderPulses = 256;

    private const int CyclesPerMicrosecond = CpcBus.ClockHertz / 1_000_000;
    private const int CyclesPerMillisecond = CpcBus.ClockHertz / 1000;

    // A 1's pulses are twice a 0's, which CAS SET SPEED takes from 130 to 480 microseconds (SOFT 968).
    private const int ShortestOne = 2 * 120 * CyclesPerMicrosecond;
    private const int LongestOne = 2 * 500 * CyclesPerMicrosecond;

    // The longest that a 1's pulse can be made is 255 microseconds more.
    private const int Rest = LongestOne + (300 * CyclesPerMicrosecond);

    private readonly List<byte> _bytes = [];
    private bool _level;
    private int _time;

    // The leader's pulses so far, and how long they are together.
    private int _pulses;
    private long _length;

    private int _syncs;
    private int _firstPulse;
    private int _byte = 1;

    // How long the tape has moved, when the last record ended and when the leader started.
    private long _now;
    private long _ended;
    private long _started;

    /// <summary>
    ///  Hears a T-state of the signal.
    /// </summary>
    /// <param name="level">Its level.</param>
    public void Tick(bool level)
    {
        _now++;
        if (_time <= Rest) { _time++; }
        if (level != _level)
        {
            _level = level;
            Pulse(_time);
            _time = 0;
        }
        else if (_time == Rest)
        {
            End();
        }
    }

    /// <summary>
    ///  Ends the record being heard, as stopping the tape does.
    /// </summary>
    public void End()
    {
        // The last pulse has no edge after it when the signal then rests.
        if (_firstPulse > 0) { Bit(_firstPulse * 2); }
        int lastBits = 8;
        if (_byte > 1)
        {
            lastBits = int.Log2(_byte);
            _bytes.Add((byte)(_byte << (8 - lastBits)));
        }

        if (_bytes.Count > 0)
        {
            if (!tape.IsWriteProtected) { Append(lastBits); }
            _ended = _now - _time;
            _bytes.Clear();
        }

        _syncs = 0;
        _firstPulse = 0;
        _byte = 1;
        StartLeader(0);
    }

    private void Append(int lastBits)
    {
        long silence = (_started - _ended) / CyclesPerMillisecond;
        if (silence > 0) { tape.AppendPause((int)Math.Min(silence, ushort.MaxValue)); }

        // The leader's first period, which is low, starts with the silence and so isn't counted.
        ushort one = Units(_length / (double)_pulses);
        ushort zero = Units(_length / (2.0 * _pulses));
        int pulses = Math.Min((_pulses + 1) & ~1, ushort.MaxValue - 1);
        tape.Append([.. _bytes], lastBits, new(one, zero, zero, zero, one, (ushort)pulses));
    }

    private static ushort Units(double cycles) =>
        (ushort)Math.Round(cycles * SpectrumTapeSignal.UnitsPerSecond / CpcBus.ClockHertz);

    private void StartLeader(int length)
    {
        bool isPulse = length is > ShortestOne and < LongestOne;
        _pulses = isPulse ? 1 : 0;
        _length = isPulse ? length : 0;
        _started = _now - _length;
    }

    private void Pulse(int length)
    {
        if (_syncs == 2)
        {
            Data(length);
            return;
        }

        // Against the leader's mean, a pulse is one more of it, or half as long for the 0 bit. The firmware makes the
        // leader's last 1 longer, as one in the data.
        long scaled = (long)length * _pulses;
        if (_syncs == 0 && _pulses > 0 && Math.Abs(scaled - _length) * 4 < _length)
        {
            _pulses++;
            _length += length;
        }
        else if (_pulses >= LeaderPulses && IsZero(length))
        {
            _syncs++;
        }
        else
        {
            _syncs = 0;
            StartLeader(length);
        }
    }

    private void Data(int length)
    {
        if (_firstPulse == 0)
        {
            _firstPulse = length;
            return;
        }

        int both = _firstPulse + length;
        _firstPulse = 0;
        Bit(both);
    }

    private void Bit(int length)
    {
        // The byte's bits follow a 1 that comes out of the top when all eight are in.
        _byte = (_byte << 1) | (IsZero(length / 2) ? 0 : 1);
        if (_byte < 0x100) { return; }
        _bytes.Add((byte)_byte);
        _byte = 1;
    }

    // Whether a pulse is a 0's: shorter than halfway between it and the leader's, a 1's.
    private bool IsZero(int length) => (long)length * _pulses * 4 < _length * 3;
}
