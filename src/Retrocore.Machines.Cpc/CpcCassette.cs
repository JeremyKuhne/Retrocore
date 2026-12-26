// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Media;
using Retrocore.Media.Sinclair;

namespace Retrocore.Machines.Cpc;

/// <summary>
///  The CPC's cassette recorder, a 464's own or one at the other models' socket: a tape played or recorded, or a
///  recording's sound.
/// </summary>
/// <remarks>
///  <para>
///   The computer runs the motor, so with PLAY or RECORD pressed the tape moves while it has the motor on. The motor
///   goes on for <see cref="MicrosecondsToStop"/> after: each time the firmware reads the keyboard it sets the 8255's
///   mode, which clears port C and the motor's bit with it, and then sets the bit again. A block that tells the player
///   to stop doesn't stop the tape, as the computer does that.
///  </para>
/// </remarks>
public sealed class CpcCassette : ISpectrumTapeRecorder
{
    /// <summary>
    ///  How long the motor's relay takes to let go, which is the model's choice.
    /// </summary>
    public const int MicrosecondsToStop = 2000;

    /// <summary>
    ///  How long a tape is silent before its image starts, which is the model's choice.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The firmware lets the motor come up to speed for some 2.35 seconds, by its ROM, before it listens for a
    ///   record's leader, which lasts little more than half of that at its faster speed. A cassette starts with some
    ///   blank tape, but some images of one start with the leader.
    ///  </para>
    /// </remarks>
    public const int MillisecondsBefore = 2400;

    private const int CyclesBefore = MillisecondsBefore * (CpcBus.ClockHertz / 1000);
    private const int CyclesToStop = MicrosecondsToStop * (CpcBus.ClockHertz / 1_000_000);

    private readonly SpectrumTapePlayer _player = new(CpcBus.ClockHertz, is48K: () => false);
    private SpectrumTape? _recorded;
    private CpcTapeListener? _listener;
    private int _blank;
    private int _sinceMotor = CyclesToStop;

    /// <summary>
    ///  Creates the recorder, with no tape in it.
    /// </summary>
    internal CpcCassette() { }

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
        _sinceMotor = CyclesToStop;
        IsMoving = false;
    }

    /// <summary>
    ///  Runs one T-state with a tape in.
    /// </summary>
    /// <param name="motor">Whether the computer has the motor on.</param>
    /// <param name="output">The level the computer writes.</param>
    internal void Tick(bool motor, bool output)
    {
        if (motor) { _sinceMotor = 0; }
        else if (_sinceMotor < CyclesToStop) { _sinceMotor++; }
        if (_sinceMotor == CyclesToStop)
        {
            if (IsMoving) { _listener?.End(); }
            IsMoving = false;
            return;
        }

        IsMoving = !AtEnd;
        if (_listener is { } listener) { listener.Tick(output); }
        else if (_blank > 0) { _blank--; }
        else if (IsMoving) { _player.Tick(); }
    }
}
