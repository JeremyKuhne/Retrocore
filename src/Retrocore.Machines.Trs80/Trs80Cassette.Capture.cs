// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Trs80;

public sealed partial class Trs80Cassette
{
    /// <summary>
    ///  Captures the cassette interface's state: the motor, the latch and the level written, where playback is on the
    ///  tape, and the bits a recording has heard but not yet written to it.
    /// </summary>
    /// <returns>The snapshot.</returns>
    /// <exception cref="NotSupportedException">
    ///  The interface has a 1500 baud circuit, which it does not capture.
    /// </exception>
    /// <remarks>
    ///  <para>
    ///   The tape itself is the drive's medium: a restore needs the same tape, unchanged, which also means the same
    ///   mode, as the drive's playing, recording and ejecting each change its mount generation. The Model I's
    ///   interface has no 1500 baud circuit, so its capture never throws.
    ///  </para>
    /// </remarks>
    internal Snapshot CaptureState()
    {
        if (_highSpeed is not null)
        {
            throw new NotSupportedException("The 1500 baud cassette interface's state is not captured.");
        }

        return new(
            new State
            {
                MotorOn = MotorOn,
                Recording = _recording,
                Latch = _latch,
                OutputLevel = _outputLevel,
                Time = _time,
                Byte = _byte,
                Bit = _bit,
                CellStart = _cellStart,
                DataPending = _dataPending,
                LastClock = _lastClock,
                CellHasData = _cellHasData
            },
            _tape,
            [.. _bits]);
    }

    /// <summary>
    ///  Restores a state from <see cref="CaptureState"/>.
    /// </summary>
    /// <param name="snapshot">The snapshot.</param>
    internal void RestoreState(Snapshot snapshot)
    {
        State state = snapshot.State;
        MotorOn = state.MotorOn;
        _recording = state.Recording;
        _latch = state.Latch;
        _outputLevel = state.OutputLevel;
        _time = state.Time;
        _byte = state.Byte;
        _bit = state.Bit;
        _cellStart = state.CellStart;
        _dataPending = state.DataPending;
        _lastClock = state.LastClock;
        _cellHasData = state.CellHasData;
        _tape = snapshot.Tape;
        _bits.Clear();
        _bits.AddRange(snapshot.Bits);
    }
}
