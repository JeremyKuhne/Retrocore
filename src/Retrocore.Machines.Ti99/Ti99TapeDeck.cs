// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media;

namespace Retrocore.Machines.Ti99;

/// <summary>
///  A cassette recorder on the TI-99/4A's cable, CS1's or CS2's: it plays a recording into the console or records
///  the console's tape output, moving only while the console runs its motor (and, to play, PLAY is down).
/// </summary>
/// <remarks>
///  <para>
///   A recording plays through a cassette input's coupling and comparator (<see cref="WaveTape.Levels"/>, the shared
///   model, documented against the Color Computer's tones and not checked against the TI's circuit), so the
///   console's own routine times the signal, as it would a real tape's. Recording keeps the tape output's level at
///   <see cref="RecordingRate"/> samples a second, a square wave at half scale either way.
///  </para>
/// </remarks>
public sealed class Ti99TapeDeck
{
    /// <summary>
    ///  The samples a second of a recording the deck makes.
    /// </summary>
    public const int RecordingRate = 44_100;

    // The swing of a recorded level, either side of silence.
    private const short RecordedSwing = 16_000;

    // A recording that plays: its comparator levels, a bit a sample, its samples a second, and how far it has played,
    // in processor clocks.
    private ulong[] _levels = [];
    private int _frames;
    private int _rate;
    private long _clocks;

    // A recording being made: its levels, a bit a sample, and its samples so far.
    private readonly List<ulong> _recorded = [];
    private long _recordedFrames;

    /// <summary>
    ///  Gets whether the deck plays, records or is stopped.
    /// </summary>
    public TapeMode Mode { get; private set; }

    /// <summary>
    ///  Gets whether PLAY is down: a tape put in to play waits with it up, not moving, until <see cref="PressPlay"/>.
    /// </summary>
    public bool PlayDown { get; private set; }

    /// <summary>
    ///  Gets the level the playing recording gives the comparator now; past its end it rests high, as with none.
    /// </summary>
    public bool Input { get; private set; } = true;

    /// <summary>
    ///  Gets whether a playing recording has run out.
    /// </summary>
    public bool AtEnd => Mode == TapeMode.Playing && Frame >= _frames;

    /// <summary>
    ///  Gets the samples played or recorded so far.
    /// </summary>
    public long Position => Mode == TapeMode.Recording ? _recordedFrames : Math.Min(Frame, _frames);

    // The sample the playing recording is at.
    private long Frame => (long)((Int128)_clocks * _rate / Ti99Console.ProcessorHz);

    /// <summary>
    ///  Puts in a recording to play from its start, with PLAY up.
    /// </summary>
    /// <param name="recording">The recording.</param>
    public void Play(WaveTape recording)
    {
        ArgumentNullException.ThrowIfNull(recording);
        Stop();
        _levels = recording.Levels();
        _frames = recording.Frames;
        _rate = recording.SampleRate;
        Mode = TapeMode.Playing;
    }

    /// <summary>
    ///  Presses PLAY, if a recording waits for it.
    /// </summary>
    public void PressPlay()
    {
        if (Mode != TapeMode.Playing || PlayDown) { return; }
        PlayDown = true;
        Update();
    }

    /// <summary>
    ///  Starts recording onto a blank tape.
    /// </summary>
    public void Record()
    {
        Stop();
        Mode = TapeMode.Recording;
    }

    /// <summary>
    ///  Stops and removes the tape; what was recorded is lost unless <see cref="Recording"/> took it first.
    /// </summary>
    public void Stop()
    {
        Mode = TapeMode.Stopped;
        PlayDown = false;
        _levels = [];
        _frames = 0;
        _rate = 0;
        _clocks = 0;
        _recorded.Clear();
        _recordedFrames = 0;
        Input = true;
    }

    /// <summary>
    ///  Makes a WAV file of what has been recorded.
    /// </summary>
    /// <returns>The file's bytes: 16-bit mono at <see cref="RecordingRate"/>.</returns>
    public byte[] Recording()
    {
        byte[] wave = WaveFile.Create(_recordedFrames, RecordingRate);
        for (long frame = 0; frame < _recordedFrames; frame++)
        {
            bool high = (_recorded[(int)(frame >> 6)] & (1UL << (int)(frame & 63))) != 0;
            WaveFile.Put(wave, frame, high ? RecordedSwing : (short)-RecordedSwing);
        }

        return wave;
    }

    /// <summary>
    ///  Moves the tape on while its motor runs: a recording plays on, once PLAY is down, or the tape output's level is
    ///  recorded.
    /// </summary>
    /// <param name="clocks">The processor clocks that passed.</param>
    /// <param name="output">
    ///  The tape output's level over them: the level before the step, so the step that stops the motor still moves
    ///  the tape.
    /// </param>
    internal void Advance(long clocks, bool output)
    {
        if (Mode == TapeMode.Stopped || clocks <= 0) { return; }
        if (Mode == TapeMode.Playing)
        {
            if (!PlayDown) { return; }
            _clocks += clocks;
            Update();
            return;
        }

        long before = (long)((Int128)_clocks * RecordingRate / Ti99Console.ProcessorHz);
        _clocks += clocks;
        long after = (long)((Int128)_clocks * RecordingRate / Ti99Console.ProcessorHz);
        for (long frame = before; frame < after; frame++)
        {
            int word = (int)(frame >> 6);
            if (word == _recorded.Count) { _recorded.Add(0); }
            if (output) { _recorded[word] |= 1UL << (int)(frame & 63); }
        }

        _recordedFrames = after;
    }

    private void Update()
    {
        long frame = Frame;
        Input = frame >= _frames || (_levels[(int)(frame >> 6)] & (1UL << (int)(frame & 63))) != 0;
    }
}
