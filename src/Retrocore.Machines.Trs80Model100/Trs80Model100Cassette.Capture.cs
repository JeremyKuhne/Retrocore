// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Trs80Model100;

public sealed partial class Trs80Model100Cassette
{
    /// <summary>
    ///  Captures the deck's state.
    /// </summary>
    /// <returns>The snapshot.</returns>
    internal Snapshot CaptureState() =>
        new(_tape, _sinceChange, _untilChange, _position, _output, _level, _recorded, Mode, Motor);

    /// <summary>
    ///  Restores a state from <see cref="CaptureState"/>, with the same tape in the deck.
    /// </summary>
    /// <param name="snapshot">The snapshot.</param>
    internal void RestoreState(Snapshot snapshot)
    {
        _tape = snapshot.Tape;
        _sinceChange = snapshot.SinceChange;
        _untilChange = snapshot.UntilChange;
        _position = snapshot.Position;
        _output = snapshot.Output;
        _level = snapshot.Level;
        _recorded = snapshot.Recorded;
        Mode = snapshot.Mode;
        Motor = snapshot.Motor;
    }
}
