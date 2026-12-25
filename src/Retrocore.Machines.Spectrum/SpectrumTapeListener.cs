// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Sinclair;

namespace Retrocore.Machines.Spectrum;

/// <summary>
///  Hears the signal the ROM's SAVE writes and puts its blocks on a tape.
/// </summary>
/// <remarks>
///  <para>
///   A block is a pilot tone, two short pulses, and two equal pulses to a bit from each byte's bit 7 (<i>The Complete
///   Spectrum ROM Disassembly</i>, "The 'SA-BYTES' subroutine"). It ends when the signal keeps one level for longer
///   than a bit does. Anything else, such as a program's own way of writing, isn't kept.
///  </para>
/// </remarks>
/// <param name="tape">The tape, which blocks are appended to.</param>
internal sealed class SpectrumTapeListener(SpectrumTape tape)
{
    /// <summary>
    ///  The pulses alike that make a pilot tone.
    /// </summary>
    public const int PilotPulses = 256;

    private const int ShortestPilot = 1900;
    private const int LongestPilot = 2500;
    private const int LongestSync = 1000;
    private const int LongestData = 2600;

    // Half a 0 and half a 1 together: the two pulses of a bit take more for a 1 and less for a 0.
    private const int BitLimit = 855 + 1710;

    private readonly List<byte> _bytes = [];
    private bool _level;
    private int _time;
    private int _pilot;
    private int _syncs;
    private int _firstPulse;
    private int _byte = 1;

    /// <summary>
    ///  Gets whether a block is being heard.
    /// </summary>
    public bool IsHearing => _pilot >= PilotPulses;

    /// <summary>
    ///  Hears a T-state of the signal.
    /// </summary>
    /// <param name="level">Its level.</param>
    public void Tick(bool level)
    {
        _time++;
        if (level != _level)
        {
            _level = level;
            Pulse(_time);
            _time = 0;
        }
        else if (_time == LongestData && _syncs == 2)
        {
            End();
        }
    }

    /// <summary>
    ///  Ends the block being heard, as stopping the tape does.
    /// </summary>
    public void End()
    {
        // The last pulse has no edge after it when the signal then rests.
        if (_firstPulse > 0) { Bit(_firstPulse * 2); }
        if (_bytes.Count > 0) { tape.Append([.. _bytes.Take(ushort.MaxValue)]); }
        _bytes.Clear();
        _pilot = 0;
        _syncs = 0;
        _firstPulse = 0;
        _byte = 1;
    }

    private void Pulse(int length)
    {
        if (_syncs < 2)
        {
            if (_syncs == 0 && length is > ShortestPilot and < LongestPilot) { _pilot++; }
            else if (_pilot >= PilotPulses && length < LongestSync) { _syncs++; }
            else { _pilot = _syncs = 0; }
            return;
        }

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
        _byte = (_byte << 1) | (length > BitLimit ? 1 : 0);
        if (_byte < 0x100) { return; }
        _bytes.Add((byte)_byte);
        _byte = 1;
    }
}
