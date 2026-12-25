// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media;

namespace Retrocore.Machines.Ti99;

/// <summary>
///  A cassette recorder on the TI-99/4A's cable, CS1's or CS2's: it plays a tape into the console or records the
///  console's tape output onto one, moving only while the console runs its motor (and, to play, PLAY is down).
/// </summary>
/// <remarks>
///  <para>
///   A tape (<see cref="LevelTape"/>) holds the levels the console's comparator reads, a bit a sample, so the
///   console's own routine times the signal, as it would a real tape's. Recording adds the tape output's level to the
///   end of the tape at its <see cref="LevelTape.SampleRate"/>.
///  </para>
/// </remarks>
public sealed class Ti99TapeDeck
{
    // The sample the tape has reached, and processor clocks times SampleRate not yet turned into a sample.
    private long _frame;
    private long _frameRemainder;

    // The samples recorded since recording started.
    private long _recorded;

    /// <summary>
    ///  Gets whether the deck plays, records or is stopped.
    /// </summary>
    public TapeMode Mode { get; private set; }

    /// <summary>
    ///  Gets the tape in the deck, or null.
    /// </summary>
    public LevelTape? Tape { get; private set; }

    /// <summary>
    ///  Gets whether PLAY is down: a tape put in to play waits with it up, not moving, until <see cref="PressPlay"/>.
    /// </summary>
    public bool PlayDown { get; private set; }

    /// <summary>
    ///  Gets the level the playing tape gives the comparator now; past its end it rests high, as with none.
    /// </summary>
    public bool Input { get; private set; } = true;

    /// <summary>
    ///  Gets whether a playing tape has run out.
    /// </summary>
    public bool AtEnd => Mode == TapeMode.Playing && Tape is { } tape && Frame >= tape.Frames;

    /// <summary>
    ///  Gets the samples played so far, or the tape's samples while it records.
    /// </summary>
    public long Position
    {
        get
        {
            if (Tape is not { } tape) { return 0; }
            return Mode == TapeMode.Recording ? tape.Frames : Math.Min(Frame, tape.Frames);
        }
    }

    /// <summary>
    ///  Gets the tape's samples.
    /// </summary>
    public long Length => Tape?.Frames ?? 0;

    // The sample the playing tape is at.
    private long Frame => Tape is not null ? _frame : 0;

    /// <summary>
    ///  Puts in a tape to play from its start, with PLAY up.
    /// </summary>
    /// <param name="tape">The tape.</param>
    public void Play(LevelTape tape)
    {
        ArgumentNullException.ThrowIfNull(tape);
        Stop();
        Tape = tape;
        Mode = TapeMode.Playing;
    }

    /// <summary>
    ///  Presses PLAY, if a tape waits for it.
    /// </summary>
    public void PressPlay()
    {
        if (Mode != TapeMode.Playing || PlayDown) { return; }
        PlayDown = true;
        Update();
    }

    /// <summary>
    ///  Puts in a tape to record onto the end of, while the motor runs.
    /// </summary>
    /// <param name="tape">
    ///  The tape, a blank one to make a recording; one with samples keeps them before what is added.
    /// </param>
    public void Record(LevelTape tape)
    {
        ArgumentNullException.ThrowIfNull(tape);
        Stop();
        Tape = tape;
        Mode = TapeMode.Recording;
    }

    /// <summary>
    ///  Stops and takes the tape out.
    /// </summary>
    public void Stop()
    {
        Mode = TapeMode.Stopped;
        Tape = null;
        PlayDown = false;
        _frame = 0;
        _frameRemainder = 0;
        _recorded = 0;
        Input = true;
    }

    /// <summary>
    ///  Moves the tape on while its motor runs: a tape plays on, once PLAY is down, or the tape output's level is
    ///  recorded.
    /// </summary>
    /// <param name="clocks">The processor clocks that passed.</param>
    /// <param name="output">
    ///  The tape output's level over them: the level before the step, so the step that stops the motor still moves
    ///  the tape.
    /// </param>
    internal void Advance(long clocks, bool output)
    {
        if (Tape is not { } tape || clocks <= 0) { return; }
        if (Mode == TapeMode.Playing)
        {
            if (!PlayDown) { return; }
            long before = _frame;
            AdvanceFrame(clocks, tape.SampleRate);
            if (_frame != before)
            {
                Input = tape.Level(_frame);
            }

            return;
        }

        AdvanceFrame(clocks, tape.SampleRate);
        if (_frame != _recorded)
        {
            tape.Append(_frame - _recorded, output);
            _recorded = _frame;
        }
    }

    private void AdvanceFrame(long clocks, int sampleRate)
    {
        if (clocks <= 1_000_000_000L)
        {
            _frameRemainder += clocks * sampleRate;
            if (_frameRemainder >= Ti99Console.ProcessorHz)
            {
                long delta = _frameRemainder / Ti99Console.ProcessorHz;
                _frameRemainder -= delta * Ti99Console.ProcessorHz;
                _frame += delta;
            }

            return;
        }

        Int128 scaled = ((Int128)clocks * sampleRate) + _frameRemainder;
        _frame += (long)(scaled / Ti99Console.ProcessorHz);
        _frameRemainder = (long)(scaled % Ti99Console.ProcessorHz);
    }

    private void Update() => Input = Tape?.Level(_frame) ?? true;
}
