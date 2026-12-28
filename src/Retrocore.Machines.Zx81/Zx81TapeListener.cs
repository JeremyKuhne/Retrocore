// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Sinclair;

namespace Retrocore.Machines.Zx81;

/// <summary>
///  Hears what a ZX80's or ZX81's <c>SAVE</c> writes to a cassette and puts each program on a tape.
/// </summary>
/// <remarks>
///  <para>
///   The machine has one signal for the television and the cassette, whose low level is the synchronizing pulse. The
///   ROM's <c>SAVE</c> ends that pulse and starts it again as a program does the vertical one: a bit is four or nine
///   short high levels with low ones as short between them, and then a longer low one (<see cref="Zx81Tape"/>). The
///   pictures' own pulses have other lengths, so they aren't heard as bits, and end a program.
///  </para>
/// </remarks>
/// <param name="tape">The tape, which programs are appended to.</param>
internal sealed class Zx81TapeListener(SpectrumTape tape)
{
    // The T-states of a level in a bit: the ZX81's are 492 and 483.
    private const int ShortestLevel = 250;
    private const int LongestLevel = 1000;

    // The longest low level after a bit, 4872 of the ZX81's, and some more after a byte.
    private const int LongestGap = 20_000;

    // A program has the system variables at least.
    private const int FewestBytes = 16;

    private readonly List<byte> _bytes = [];
    private bool _level;
    private int _time;
    private int _pulses;

    // The byte's bits so far, after a 1 that comes out of the top when all eight are in.
    private int _byte = 1;

    /// <summary>
    ///  Gets whether a program is being heard.
    /// </summary>
    public bool IsHearing => _bytes.Count > 0;

    /// <summary>
    ///  Hears a T-state of the signal.
    /// </summary>
    /// <param name="level">Its level: whether there is no synchronizing pulse.</param>
    public void Tick(bool level)
    {
        if (level == _level)
        {
            if (_time <= LongestGap) { _time++; }
            if (_time == LongestLevel + 1) { EndPulses(); }
            if (_time == LongestGap) { End(); }
            return;
        }

        bool isInBit = _time is >= ShortestLevel and <= LongestLevel;
        if (_level)
        {
            if (isInBit) { _pulses++; }
            else { End(); }
        }
        else if (_time < ShortestLevel)
        {
            End();
        }

        _level = level;
        _time = 1;
    }

    /// <summary>
    ///  Ends the program being heard, as stopping the tape does.
    /// </summary>
    public void End()
    {
        // After the last bit the ROM's return to SLOW makes a pulse, too, which is no bit's.
        if (_bytes.Count >= FewestBytes && _byte == 1 && !tape.IsWriteProtected)
        {
            Zx81Tape.Append(tape, [.. _bytes]);
        }

        _bytes.Clear();
        _byte = 1;
        _pulses = 0;
    }

    // A level longer than a bit's: a low one after the bit's pulses ends it, and a high one is no part of one.
    private void EndPulses()
    {
        if (_level || _pulses is not (Zx81Tape.ZeroPulses or Zx81Tape.OnePulses))
        {
            End();
            return;
        }

        _byte = (_byte << 1) | (_pulses == Zx81Tape.OnePulses ? 1 : 0);
        _pulses = 0;
        if (_byte < 0x100) { return; }
        _bytes.Add((byte)_byte);
        _byte = 1;
    }
}
