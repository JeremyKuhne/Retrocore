// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media;
using Retrocore.Media.Sinclair;

namespace Retrocore.Machines.Spectrum;

/// <summary>
///  The cassette recorder at the Spectrum's EAR and MIC sockets: a tape played or recorded, or a recording's sound.
/// </summary>
/// <remarks>
///  <para>
///   The Spectrum can't start a recorder, so its user presses PLAY when the program that loads is listening. Here the
///   recorder does that itself: a tape runs from when a program with interrupts off reads the ULA's port in a tight
///   loop, <see cref="PollsToStart"/> times without a break, until <see cref="MillisecondsToStop"/> ms after the last
///   such read. A program that waits for a key reads the port so too, but as a rule with interrupts on.
///  </para>
///  <para>
///   A <c>.wav</c> recording gives the levels that a coupling capacitor and a comparator make of its sound
///   (<see cref="WaveTape.Levels"/>).
///  </para>
/// </remarks>
public sealed class SpectrumCassette
{
    /// <summary>
    ///  The reads of the port, each soon after the last, that start the tape.
    /// </summary>
    public const int PollsToStart = 64;

    /// <summary>
    ///  How long after the last read of a loop the tape stops.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The ROM's LOAD reads nothing for a second after it first hears the pilot tone.
    ///  </para>
    /// </remarks>
    public const int MillisecondsToStop = 1200;

    // The most T-states between two reads of a loop. The ROM's reads are 59 apart within a pulse, and a delay of some
    // 400 comes before each pulse's first.
    private const int LoopCycles = 1000;

    private readonly int _clockHertz;
    private readonly int _cyclesToStop;
    private readonly Func<bool> _is48K;

    private SpectrumTape? _tape;
    private SpectrumTapeSignal? _signal;
    private IEnumerator<(bool Level, int Length)>? _pulses;
    private SpectrumTapeListener? _listener;
    private WaveTape? _wave;
    private ulong[] _levels = [];
    private long _frame;
    private int _frameRemainder;

    // The time left of the pulse being played, in the signal's units times the clock's hertz.
    private long _left;

    // The T-states since the last read and since the last in a loop, and the reads in the loop so far.
    private int _sinceRead = LoopCycles;
    private int _sinceLoop;
    private int _polls;

    /// <summary>
    ///  Creates the recorder.
    /// </summary>
    /// <param name="timing">The machine's timing.</param>
    /// <param name="is48K">Whether the machine is a 16K or 48K one, or a 128 locked to be like one.</param>
    internal SpectrumCassette(SpectrumTiming timing, Func<bool> is48K)
    {
        _clockHertz = timing.ClockHertz;
        _cyclesToStop = (int)((long)MillisecondsToStop * _clockHertz / 1000);
        _is48K = is48K;
    }

    /// <summary>
    ///  Gets whether the tape plays, records or is stopped.
    /// </summary>
    public TapeMode Mode { get; private set; }

    /// <summary>
    ///  Gets whether the tape moves.
    /// </summary>
    public bool IsMoving { get; private set; }

    /// <summary>
    ///  Gets the level the computer hears.
    /// </summary>
    public bool Input { get; private set; }

    /// <summary>
    ///  Gets whether the playing tape has run out.
    /// </summary>
    public bool AtEnd { get; private set; }

    /// <summary>
    ///  Gets the bytes of the blocks played or recorded so far, or the samples of a recording played so far.
    /// </summary>
    public long Position => _wave is { } wave
        ? Math.Min(_frame, wave.Frames)
        : _tape?.Blocks.Take(_signal?.Block ?? int.MaxValue).Sum(block => (long)block.Length) ?? 0;

    /// <summary>
    ///  Gets the bytes of the blocks on the tape, or the samples of a recording.
    /// </summary>
    public long Length => _wave?.Frames ?? _tape?.Blocks.Sum(block => (long)block.Length) ?? 0;

    /// <summary>
    ///  Puts a tape in to play from its start.
    /// </summary>
    /// <param name="tape">The tape.</param>
    /// <exception cref="InvalidDataException">It has a block that can't be played.</exception>
    internal void Play(SpectrumTape tape)
    {
        ArgumentNullException.ThrowIfNull(tape);
        if (SpectrumTapeSignal.HasUnplayable(tape))
        {
            throw new InvalidDataException("The tape has a CSW recording in it, which can't be played.");
        }

        Stop();
        _tape = tape;
        _signal = new(tape, _is48K);
        _pulses = _signal.Play().GetEnumerator();
        Mode = TapeMode.Playing;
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
    }

    /// <summary>
    ///  Puts a tape in to record onto the end of.
    /// </summary>
    /// <param name="tape">The tape.</param>
    /// <exception cref="InvalidOperationException">The tape is write protected.</exception>
    internal void Record(SpectrumTape tape)
    {
        ArgumentNullException.ThrowIfNull(tape);
        if (tape.IsWriteProtected) { throw new InvalidOperationException("The tape is write protected."); }
        Stop();
        _tape = tape;
        _listener = new(tape);
        Mode = TapeMode.Recording;
    }

    /// <summary>
    ///  Stops and takes the tape out.
    /// </summary>
    internal void Stop()
    {
        _listener?.End();
        _tape = null;
        _signal = null;
        _pulses = null;
        _listener = null;
        _wave = null;
        _levels = [];
        _frame = 0;
        _frameRemainder = 0;
        _left = 0;
        _polls = 0;
        Mode = TapeMode.Stopped;
        IsMoving = false;
        Input = false;
        AtEnd = false;
    }

    /// <summary>
    ///  Tells the recorder that the computer reads the ULA's port.
    /// </summary>
    /// <param name="interrupts">Whether it takes interrupts.</param>
    internal void Read(bool interrupts)
    {
        if (interrupts)
        {
            _polls = 0;
            return;
        }

        _polls = _sinceRead < LoopCycles ? Math.Min(_polls + 1, PollsToStart) : 1;
        _sinceRead = 0;
        if (_polls < PollsToStart) { return; }
        _sinceLoop = 0;
        if (Mode == TapeMode.Playing && !AtEnd) { IsMoving = true; }
    }

    /// <summary>
    ///  Runs one T-state.
    /// </summary>
    /// <param name="output">The level the computer writes.</param>
    internal void Tick(bool output)
    {
        if (_listener is { } listener)
        {
            listener.Tick(output);
            IsMoving = listener.IsHearing;
            return;
        }

        if (_sinceRead < LoopCycles) { _sinceRead++; }
        if (!IsMoving) { return; }
        if (++_sinceLoop > _cyclesToStop)
        {
            Halt();
            return;
        }

        if (_wave is { } wave) { PlayWave(wave); }
        else { PlayPulses(); }
    }

    private void PlayPulses()
    {
        _left -= SpectrumTapeSignal.UnitsPerSecond;
        while (_left <= 0)
        {
            if (_pulses is not { } pulses || !pulses.MoveNext())
            {
                AtEnd = true;
                Input = false;
                Halt();
                return;
            }

            (Input, int length) = pulses.Current;
            if (length == 0)
            {
                // The tape stops itself; a program that is still listening starts it again.
                _left = 0;
                Halt();
                return;
            }

            _left += (long)length * _clockHertz;
        }
    }

    private void PlayWave(WaveTape wave)
    {
        _frameRemainder += wave.SampleRate;
        if (_frameRemainder < _clockHertz) { return; }
        _frameRemainder -= _clockHertz;
        _frame++;
        AtEnd = _frame >= wave.Frames;
        Input = !AtEnd && (_levels[(int)(_frame >> 6)] & (1UL << (int)(_frame & 63))) != 0;
        if (AtEnd) { Halt(); }
    }

    private void Halt()
    {
        IsMoving = false;
        _polls = 0;
    }
}
