// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Sinclair;

/// <summary>
///  Plays a tape, or a recording's sound, at a machine's clock.
/// </summary>
/// <remarks>
///  <para>
///   A <c>.wav</c> recording gives the levels that a coupling capacitor and a comparator make of its sound
///   (<see cref="WaveTape.Levels"/>).
///  </para>
/// </remarks>
/// <param name="clockHertz">The clock that <see cref="Tick"/> counts.</param>
/// <param name="is48K">
///  Whether a "stop the tape if in 48K mode" block stops, as <see cref="SpectrumTapeSignal"/> asks.
/// </param>
public sealed class SpectrumTapePlayer(int clockHertz, Func<bool>? is48K = null)
{
    private SpectrumTape? _tape;
    private SpectrumTapeSignal? _signal;
    private IEnumerator<(bool Level, int Length)>? _pulses;
    private WaveTape? _wave;
    private ulong[] _levels = [];
    private long _frame;
    private int _frameRemainder;

    // The time left of the pulse being played, in the signal's units times the clock's hertz.
    private long _left;

    /// <summary>
    ///  Gets the level the computer hears.
    /// </summary>
    public bool Level { get; private set; }

    /// <summary>
    ///  Gets whether the tape has run out.
    /// </summary>
    public bool AtEnd { get; private set; }

    /// <summary>
    ///  Gets the bytes of the blocks played so far, or the samples of a recording.
    /// </summary>
    public long Position => _wave is { } wave
        ? Math.Min(_frame, wave.Frames)
        : _tape?.Blocks.Take(_signal?.Block ?? 0).Sum(block => (long)block.Length) ?? 0;

    /// <summary>
    ///  Gets the bytes of the blocks on the tape, or the samples of a recording.
    /// </summary>
    public long Length => _wave?.Frames ?? _tape?.Size ?? 0;

    /// <summary>
    ///  Puts a tape in to play from its start.
    /// </summary>
    /// <param name="tape">The tape.</param>
    /// <exception cref="InvalidDataException">It has a block that can't be played.</exception>
    public void Load(SpectrumTape tape)
    {
        ArgumentNullException.ThrowIfNull(tape);
        if (SpectrumTapeSignal.HasUnplayable(tape))
        {
            throw new InvalidDataException("The tape has a CSW recording in it, which can't be played.");
        }

        Unload();
        _tape = tape;
        _signal = new(tape, is48K);
        _pulses = _signal.Play().GetEnumerator();
    }

    /// <summary>
    ///  Puts a recording in to play from its start.
    /// </summary>
    /// <param name="recording">The recording.</param>
    public void Load(WaveTape recording)
    {
        ArgumentNullException.ThrowIfNull(recording);
        Unload();
        _wave = recording;
        _levels = recording.Levels();
    }

    /// <summary>
    ///  Takes the tape out.
    /// </summary>
    public void Unload()
    {
        _tape = null;
        _signal = null;
        _pulses = null;
        _wave = null;
        _levels = [];
        _frame = 0;
        _frameRemainder = 0;
        _left = 0;
        Level = false;
        AtEnd = false;
    }

    /// <summary>
    ///  Plays one tick of the clock.
    /// </summary>
    /// <returns>Whether the tape goes on: not at its end, nor where it tells the player to stop.</returns>
    public bool Tick() => _wave is { } wave ? PlayWave(wave) : PlayPulses();

    private bool PlayPulses()
    {
        _left -= SpectrumTapeSignal.UnitsPerSecond;
        while (_left <= 0)
        {
            if (_pulses is not { } pulses || !pulses.MoveNext())
            {
                AtEnd = true;
                Level = false;
                return false;
            }

            (Level, int length) = pulses.Current;
            if (length == 0)
            {
                _left = 0;
                return false;
            }

            _left += (long)length * clockHertz;
        }

        return true;
    }

    private bool PlayWave(WaveTape wave)
    {
        _frameRemainder += wave.SampleRate;
        if (_frameRemainder < clockHertz) { return true; }
        _frameRemainder -= clockHertz;
        _frame++;
        AtEnd = _frame >= wave.Frames;
        Level = !AtEnd && (_levels[(int)(_frame >> 6)] & (1UL << (int)(_frame & 63))) != 0;
        return !AtEnd;
    }
}
