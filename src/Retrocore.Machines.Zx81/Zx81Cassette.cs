// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Media;
using Retrocore.Media.Sinclair;

namespace Retrocore.Machines.Zx81;

/// <summary>
///  The cassette recorder at the machine's EAR and MIC sockets: a tape played or recorded, or a recording's sound.
/// </summary>
/// <remarks>
///  <para>
///   The computer can't start a recorder, so its user presses PLAY when <c>LOAD</c> is listening. Here the recorder does
///   that itself, as the Spectrum's does: a tape runs from when a program reads the tape's port in a tight loop,
///   <see cref="PollsToStart"/> times without a break, until <see cref="MillisecondsToStop"/> ms after the last such
///   read. The ROM reads the keyboard only nine times to a picture. In <c>SLOW</c>, whose NMIs would break into the
///   loop, the tape stands still.
///  </para>
/// </remarks>
public sealed class Zx81Cassette : ISpectrumTapeRecorder
{
    /// <summary>
    ///  The reads of the port, each soon after the last, that start the tape.
    /// </summary>
    public const int PollsToStart = 64;

    /// <summary>
    ///  How long after the last read of a loop the tape stops, which is the model's choice.
    /// </summary>
    public const int MillisecondsToStop = 100;

    /// <summary>
    ///  How long a tape is silent before its image starts, which is the model's choice.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   <c>LOAD</c> takes a program's start only after silence, which tells it from the middle of one: some 5 ms on a
    ///   ZX81 and half a second on a ZX80, by their ROMs. <c>SAVE</c> writes seconds of it first, but an image can start
    ///   with the program.
    ///  </para>
    /// </remarks>
    public const int MillisecondsBefore = 600;

    // The most T-states between two reads of a loop. The ZX81's ROM's are 68 apart as it waits for a bit.
    private const int LoopCycles = 1000;

    private const int CyclesBefore = MillisecondsBefore * (Zx81Machine.ClockHertz / 1000);
    private const int CyclesToStop = MillisecondsToStop * (Zx81Machine.ClockHertz / 1000);

    private readonly SpectrumTapePlayer _player = new(Zx81Machine.ClockHertz);

    private SpectrumTape? _recorded;
    private Zx81TapeListener? _listener;

    // The T-states since the last read and since the last in a loop, and the reads in the loop so far.
    private int _sinceRead = LoopCycles;
    private int _sinceLoop;
    private int _polls;

    // The T-states of silence left.
    private int _blank;

    /// <summary>
    ///  Creates the recorder, with no tape in it.
    /// </summary>
    internal Zx81Cassette() { }

    /// <inheritdoc/>
    public TapeMode Mode { get; private set; }

    /// <inheritdoc/>
    public bool IsMoving { get; private set; }

    /// <summary>
    ///  Gets the level the computer hears.
    /// </summary>
    public bool Input => _player.Level;

    /// <summary>
    ///  Gets whether the playing tape has run out.
    /// </summary>
    public bool AtEnd => _player.AtEnd;

    /// <inheritdoc/>
    public long Position => _recorded?.Size ?? _player.Position;

    /// <inheritdoc/>
    public long Length => _recorded?.Size ?? _player.Length;

    /// <inheritdoc/>
    public void Play(SpectrumTape tape)
    {
        _player.Load(tape);
        EndRecording();
        _blank = CyclesBefore;
        Mode = TapeMode.Playing;
    }

    /// <inheritdoc/>
    public void Play(WaveTape recording)
    {
        _player.Load(recording);
        EndRecording();
        _blank = CyclesBefore;
        Mode = TapeMode.Playing;
    }

    /// <inheritdoc/>
    public void Record(SpectrumTape tape)
    {
        ArgumentNullException.ThrowIfNull(tape);
        if (tape.IsWriteProtected) { throw new InvalidOperationException("The tape is write protected."); }
        Stop();
        _recorded = tape;
        _listener = new(tape);
        Mode = TapeMode.Recording;
    }

    /// <inheritdoc/>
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
    ///  Tells the recorder that the computer reads the tape's port, which it isn't told of in <c>SLOW</c>.
    /// </summary>
    internal void Read()
    {
        _polls = _sinceRead < LoopCycles ? Math.Min(_polls + 1, PollsToStart) : 1;
        _sinceRead = 0;
        if (_polls < PollsToStart) { return; }
        _sinceLoop = 0;
        if (Mode == TapeMode.Playing && !AtEnd) { IsMoving = true; }
    }

    /// <summary>
    ///  Runs one T-state with a tape in.
    /// </summary>
    /// <param name="output">The level the computer writes: whether it makes no vertical synchronizing pulse.</param>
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
        // A tape that stops itself is started again by a program that is still listening.
        bool goesOn = ++_sinceLoop <= CyclesToStop;
        if (_blank > 0) { _blank--; }
        else if (goesOn) { goesOn = _player.Tick(); }
        if (!goesOn)
        {
            IsMoving = false;
            _polls = 0;
        }
    }
}
