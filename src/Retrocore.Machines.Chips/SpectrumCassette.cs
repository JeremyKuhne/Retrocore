// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media;
using Retrocore.Media.Sinclair;

namespace Retrocore.Machines.Chips;

/// <summary>
///  The cassette recorder at the EAR and MIC sockets of a Spectrum or a Jupiter Ace: a tape played or recorded, or a
///  recording's sound.
/// </summary>
/// <remarks>
///  <para>
///   The computer can't start a recorder, so its user presses PLAY when the program that loads is listening. Here the
///   recorder does that itself: a tape runs from when a program with interrupts off reads the tape's port in a tight
///   loop, <see cref="PollsToStart"/> times without a break, until <see cref="MillisecondsToStop"/> ms after the last
///   such read. A program that waits for a key reads the port so too, but as a rule with interrupts on.
///  </para>
/// </remarks>
public sealed class SpectrumCassette : ISpectrumTapeRecorder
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
    ///   The Spectrum's LOAD reads nothing for a second after it first hears the pilot tone.
    ///  </para>
    /// </remarks>
    public const int MillisecondsToStop = 1200;

    // The most T-states between two reads of a loop. The Spectrum's ROM's are 59 apart within a pulse, and a delay of
    // some 400 comes before each pulse's first.
    private const int LoopCycles = 1000;

    private readonly int _cyclesToStop;
    private readonly SpectrumTapePlayer _player;

    private SpectrumTape? _recorded;
    private SpectrumTapeListener? _listener;

    // The T-states since the last read and since the last in a loop, and the reads in the loop so far.
    private int _sinceRead = LoopCycles;
    private int _sinceLoop;
    private int _polls;

    /// <summary>
    ///  Creates the recorder.
    /// </summary>
    /// <param name="clockHertz">The T-states in a second.</param>
    /// <param name="is48K">
    ///  Whether a tape stops where it says that one stops for a 16K or 48K Spectrum, or a 128 locked to be like one;
    ///  null for always.
    /// </param>
    public SpectrumCassette(int clockHertz, Func<bool>? is48K = null)
    {
        _cyclesToStop = (int)((long)MillisecondsToStop * clockHertz / 1000);
        _player = new(clockHertz, is48K);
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
    public bool Input => _player.Level;

    /// <summary>
    ///  Gets whether the playing tape has run out.
    /// </summary>
    public bool AtEnd => _player.AtEnd;

    /// <summary>
    ///  Gets the bytes of the blocks played or recorded so far, or the samples of a recording played so far.
    /// </summary>
    public long Position => _recorded?.Size ?? _player.Position;

    /// <summary>
    ///  Gets the bytes of the blocks on the tape, or the samples of a recording.
    /// </summary>
    public long Length => _recorded?.Size ?? _player.Length;

    /// <summary>
    ///  Puts a tape in to play from its start.
    /// </summary>
    /// <param name="tape">The tape.</param>
    /// <exception cref="InvalidDataException">It has a block that can't be played.</exception>
    public void Play(SpectrumTape tape)
    {
        _player.Load(tape);
        EndRecording();
        Mode = TapeMode.Playing;
    }

    /// <summary>
    ///  Puts a recording in to play from its start.
    /// </summary>
    /// <param name="recording">The recording.</param>
    public void Play(WaveTape recording)
    {
        _player.Load(recording);
        EndRecording();
        Mode = TapeMode.Playing;
    }

    /// <summary>
    ///  Puts a tape in to record onto the end of.
    /// </summary>
    /// <param name="tape">The tape.</param>
    /// <exception cref="InvalidOperationException">The tape is write protected.</exception>
    public void Record(SpectrumTape tape)
    {
        ArgumentNullException.ThrowIfNull(tape);
        if (tape.IsWriteProtected) { throw new InvalidOperationException("The tape is write protected."); }
        Stop();
        _recorded = tape;
        _listener = new(tape);
        Mode = TapeMode.Recording;
    }

    /// <summary>
    ///  Stops and takes the tape out.
    /// </summary>
    public void Stop()
    {
        EndRecording();
        _player.Unload();
        Mode = TapeMode.Stopped;
    }

    private void EndRecording()
    {
        _listener?.End();
        _recorded = null;
        _listener = null;
        _polls = 0;
        IsMoving = false;
    }

    /// <summary>
    ///  Tells the recorder that the computer reads the tape's port.
    /// </summary>
    /// <param name="interrupts">Whether it takes interrupts.</param>
    public void Read(bool interrupts)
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
    public void Tick(bool output)
    {
        if (_listener is { } listener)
        {
            listener.Tick(output);
            IsMoving = listener.IsHearing;
            return;
        }

        if (_sinceRead < LoopCycles) { _sinceRead++; }
        if (!IsMoving) { return; }
        // A tape that stops itself is started again by a program that is still listening.
        if (++_sinceLoop > _cyclesToStop || !_player.Tick()) { Halt(); }
    }

    private void Halt()
    {
        IsMoving = false;
        _polls = 0;
    }
}
