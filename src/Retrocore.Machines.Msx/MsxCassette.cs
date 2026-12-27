// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media;
using Retrocore.Media.Trs80;

namespace Retrocore.Machines.Msx;

/// <summary>
///  The MSX's cassette recorder: a <c>.cas</c> tape played or recorded as the BIOS's signal, or a recording's sound,
///  played from a <c>.wav</c> file. The tape moves only while the computer runs the motor.
/// </summary>
/// <remarks>
///  <para>
///   Software does the whole of it: the BIOS turns the signal's level and times what it reads. On the SVI-728 the
///   8255's PC4 runs the motor (low is on), PC5 is what is written, and bit 7 of the sound chip's port A is what is
///   read (STM-728-004). A tape plays at 1200 baud whichever rate it was recorded at, as a <c>.cas</c> file doesn't
///   say; the BIOS finds the rate itself.
///  </para>
///  <para>
///   A recording gives the levels that a coupling capacitor and a comparator make of its sound
///   (<see cref="WaveTape.Levels"/>). The input rests low with no tape and past its end, as MAME's does; the
///   schematic's input transistor, biased on, agrees.
///  </para>
/// </remarks>
public sealed class MsxCassette
{
    private CassetteImage? _tape;
    private MsxTapeSignal? _signal;
    private MsxTapeListener? _listener;

    // The clocks left of the half cycle being played, in the signal's units a second.
    private long _left;

    // Whether the half cycle being played is a cycle's second, high one.
    private bool _high = true;

    private WaveTape? _wave;
    private ulong[] _levels = [];
    private long _frame;
    private int _frameRemainder;

    /// <summary>
    ///  Gets or sets what to call when playback or recording starts.
    /// </summary>
    internal Action? Wake { get; set; }

    /// <summary>
    ///  Gets whether the tape plays, records or is stopped.
    /// </summary>
    public TapeMode Mode { get; private set; }

    /// <summary>
    ///  Gets the level the computer reads.
    /// </summary>
    public bool Input { get; private set; }

    /// <summary>
    ///  Gets whether the playing tape has run out.
    /// </summary>
    public bool AtEnd { get; private set; }

    /// <summary>
    ///  Gets the bytes of the file played or recorded so far, or the samples of a recording played so far.
    /// </summary>
    public long Position => _wave is { } wave
        ? Math.Min(_frame, wave.Frames)
        : _signal?.Position ?? _tape?.Bytes.Count ?? 0;

    /// <summary>
    ///  Gets the bytes on the tape, or the samples of a recording.
    /// </summary>
    public long Length => _wave?.Frames ?? _tape?.Bytes.Count ?? 0;

    /// <summary>
    ///  Puts a tape in to play from its start.
    /// </summary>
    /// <param name="tape">The tape.</param>
    internal void Play(CassetteImage tape)
    {
        ArgumentNullException.ThrowIfNull(tape);
        Stop();
        _tape = tape;
        _signal = new(tape);
        Mode = TapeMode.Playing;
        Wake?.Invoke();
    }

    /// <summary>
    ///  Puts a recording in to play from its start.
    /// </summary>
    /// <param name="recording">The recording.</param>
    internal void Play(WaveTape recording)
    {
        ArgumentNullException.ThrowIfNull(recording);
        Stop();
        _wave = recording;
        _levels = recording.Levels();
        Mode = TapeMode.Playing;
        Wake?.Invoke();
    }

    /// <summary>
    ///  Puts a tape in to record onto the end of.
    /// </summary>
    /// <param name="tape">The tape.</param>
    internal void Record(CassetteImage tape)
    {
        ArgumentNullException.ThrowIfNull(tape);
        Stop();
        _tape = tape;
        _listener = new(tape);
        Mode = TapeMode.Recording;
        Wake?.Invoke();
    }

    /// <summary>
    ///  Stops and takes the tape out.
    /// </summary>
    internal void Stop()
    {
        _tape = null;
        _signal = null;
        _listener = null;
        _left = 0;
        _high = true;
        _wave = null;
        _levels = [];
        _frame = 0;
        _frameRemainder = 0;
        Mode = TapeMode.Stopped;
        Input = false;
        AtEnd = false;
    }

    /// <summary>
    ///  Runs one Z80 clock with the motor on.
    /// </summary>
    /// <param name="output">The level the computer writes.</param>
    internal void Tick(bool output)
    {
        if (_signal is { } signal) { PlaySignal(signal); }
        else if (_wave is { } wave) { PlayWave(wave); }
        else { _listener?.Tick(output); }
    }

    private void PlaySignal(MsxTapeSignal signal)
    {
        if (AtEnd) { return; }
        _left -= MsxTapeSignal.UnitsPerSecond;
        if (_left > 0) { return; }
        int half = signal.Next();
        if (half == 0)
        {
            AtEnd = true;
            Input = false;
            return;
        }

        _left += (long)half * MsxTiming.ClockHertz;
        _high = !_high;
        Input = _high;
    }

    private void PlayWave(WaveTape wave)
    {
        _frameRemainder += wave.SampleRate;
        if (_frameRemainder < MsxTiming.ClockHertz) { return; }
        _frameRemainder -= MsxTiming.ClockHertz;
        _frame++;
        AtEnd = _frame >= wave.Frames;
        Input = !AtEnd && (_levels[(int)(_frame >> 6)] & (1UL << (int)(_frame & 63))) != 0;
    }
}
