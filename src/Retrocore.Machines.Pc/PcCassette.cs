// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media;

namespace Retrocore.Machines.Pc;

/// <summary>
///  The cassette recorder on an IBM PC's cassette port, which plays a tape into the machine or records what it sends,
///  while the machine runs the motor.
/// </summary>
/// <remarks>
///  <para>
///   From "Cassette Interface" in the <i>IBM Personal Computer Technical Reference</i> (April 1983). Software does all
///   of it: port B's bit 3 closes the motor's relay with a 0, the timer's counter 2 makes the signal, a cycle of 1 ms
///   for a 1 and of 0.5 ms for a 0, and port C's bit 4 is the level that a comparator makes of the recorder's sound,
///   whose changes the BIOS times. With the motor off, the relay gives the machine what it sends.
///  </para>
///  <para>
///   PLAY or RECORD stays down, as on a recorder whose motor the machine runs. The tape's levels are the machine's:
///   the BIOS looks only at the time from one change to the next, so it doesn't matter which way up they are.
///  </para>
/// </remarks>
public sealed class PcCassette
{
    private long _frame;
    private long _remainder;

    /// <summary>
    ///  Gets or sets the callback when a tape is inserted or removed.
    /// </summary>
    internal Action? Wake { get; set; }

    /// <summary>
    ///  Gets the tape in the recorder, or null.
    /// </summary>
    public LevelTape? Tape { get; private set; }

    /// <summary>
    ///  Gets whether the tape plays, records or is stopped.
    /// </summary>
    public TapeMode Mode { get; private set; }

    /// <summary>
    ///  Gets whether the machine runs the motor.
    /// </summary>
    public bool Motor { get; internal set; }

    /// <summary>
    ///  Gets the level that the recorder gives the machine, low without a tape that plays.
    /// </summary>
    public bool Input { get; private set; }

    /// <summary>
    ///  Gets whether a tape that plays has run out.
    /// </summary>
    public bool AtEnd => Mode == TapeMode.Playing && Tape is { } tape && _frame >= tape.Frames;

    /// <summary>
    ///  Gets the samples played so far, or the tape's while it records.
    /// </summary>
    public long Position => Mode == TapeMode.Recording ? Length : Math.Min(_frame, Length);

    /// <summary>
    ///  Gets the tape's samples.
    /// </summary>
    public long Length => Tape?.Frames ?? 0;

    /// <summary>
    ///  Puts a tape in and presses PLAY.
    /// </summary>
    /// <param name="tape">The tape, which plays from its start.</param>
    internal void Play(LevelTape tape) => Put(tape, TapeMode.Playing);

    /// <summary>
    ///  Puts a tape in and presses RECORD.
    /// </summary>
    /// <param name="tape">The tape, which recording adds to.</param>
    internal void Record(LevelTape tape) => Put(tape, TapeMode.Recording);

    /// <summary>
    ///  Stops and takes the tape out.
    /// </summary>
    internal void Stop()
    {
        Tape = null;
        Mode = TapeMode.Stopped;
        _frame = 0;
        _remainder = 0;
        Input = false;
        Wake?.Invoke();
    }

    /// <summary>
    ///  Runs one of the processor's clocks.
    /// </summary>
    /// <param name="output">The level that the machine sends.</param>
    internal void Clock(bool output)
    {
        if (!Motor || Tape is not { } tape) { return; }

        // The clock is 105/22 MHz.
        _remainder += tape.SampleRate * 22L;
        if (_remainder < 105_000_000) { return; }
        long frames = _remainder / 105_000_000;
        _remainder -= frames * 105_000_000;
        if (Mode == TapeMode.Recording)
        {
            tape.Append(frames, output);
            return;
        }

        _frame += frames;
        Input = _frame < tape.Frames && tape.Level(_frame);
    }

    private void Put(LevelTape tape, TapeMode mode)
    {
        ArgumentNullException.ThrowIfNull(tape);
        Stop();
        Tape = tape;
        Mode = mode;
        Wake?.Invoke();
    }
}
